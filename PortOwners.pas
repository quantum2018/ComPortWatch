unit PortOwners;

{ 串口占用检测：找出"当前哪个进程打开了 COMx"。
  ==========================================================================
  Windows 没有现成 API 回答这个问题，做法和 Sysinternals 的 handle.exe /
  Process Explorer 一样，纯用户态、不需要驱动：

    1) NtQuerySystemInformation(SystemExtendedHandleInformation)
       拿到全系统的句柄表（每个条目含所属 PID、句柄值、对象类型索引）；
    2) 只处理 File 类型，再用 GetFileType 过滤出 FILE_TYPE_CHAR
       —— 串口属于字符设备，这一步把几万个文件/管道句柄排除掉，
       也顺带避开了"查询命名管道对象名会卡住"的已知问题；
    3) DuplicateHandle 到本进程，NtQueryObject(ObjectNameInformation)
       读出句柄指向的设备对象名，例如 \Device\Serial0、\Device\USBSER000；
    4) QueryDosDevice('COM3') 把 COM 名映射到同一个设备对象名；
    5) 用 QueryFullProcessImageName 把 PID 变成 exe 名。

  限制（README「串口占用检测」一节也有说明）：
    · 普通权限只能看同用户进程的句柄，系统服务/其他用户的进程打不开；
      结果里会漏掉它们（aIncomplete 会返回 True）。
    · 串口允许共享打开，所以同一端口可能同时出现在多个进程名下。
    · 个别虚拟串口驱动不提供 DOS 设备名映射，这类端口查不到占用者。
    · 只反映"持有句柄"，不等于"正在收发数据"。

  对外只有一个函数：
    QueryPortOwners  →  'COM3=chrome.exe (PID 1234)' 形式的端口→占用者表
}

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

{ 返回当前被进程持有的串口。每行的格式是 'COM3=chrome.exe (PID 1234)'；
  同一端口有多个进程时占用者之间用 ', ' 分隔；没人用的端口不会出现。
  调用者负责释放返回的 TStringList。
  aIncomplete = True 表示有进程句柄因权限不足无法查看，结果可能不完整。 }
function QueryPortOwners(out aIncomplete: Boolean): TStringList;

implementation

uses
  Windows;

const
  cSystemExtendedHandleInformation = 64;
  cObjectNameInformation          = 1;
  cStatusInfoLengthMismatch       = -1073741820;  // 0xC0000004 的有符号形式
  cProcessDupHandle               = $0040;
  cProcessQueryLimitedInformation = $1000;
  cDuplicateSameAccess            = $00000002;
  cFileTypeChar                   = 2;            // FILE_TYPE_CHAR，串口属于这一类
  { NtQueryObject 的超时：个别驱动（控制台/虚拟设备）会长时间不返回，
    超过这个时间就放弃该对象，后续扫描也不再查它 }
  cNameQueryTimeoutMs             = 250;

type
  TNtStatus = LongInt;

  TNtUnicodeString = record
    Length: Word;
    MaximumLength: Word;
    Buffer: PWideChar;
  end;

  TObjectNameInformation = record
    Name: TNtUnicodeString;
  end;
  PObjectNameInformation = ^TObjectNameInformation;

  { 一次对象名查询的上下文；放在堆上，因为超时后线程还会继续用它 }
  TNameQuery = record
    Handle: THandle;
    Name: string;
  end;
  PNameQuery = ^TNameQuery;

  { SYSTEM_HANDLE_TABLE_ENTRY_INFO_EX（x64 下 40 字节；用 SizeOf 取步长） }
  TSystemHandleEntryEx = record
    Object_: Pointer;
    UniqueProcessId: PtrUInt;
    HandleValue: PtrUInt;
    GrantedAccess: DWORD;
    CreatorBackTraceIndex: Word;
    ObjectTypeIndex: Word;
    HandleAttributes: DWORD;
    Reserved: DWORD;
  end;
  PSystemHandleEntryEx = ^TSystemHandleEntryEx;

function NtQuerySystemInformation(SystemInformationClass: DWORD;
  SystemInformation: Pointer; SystemInformationLength: DWORD;
  ReturnLength: PDWORD): TNtStatus; stdcall;
  external 'ntdll.dll' name 'NtQuerySystemInformation';
function NtQueryObject(Handle: THandle; ObjectInformationClass: DWORD;
  ObjectInformation: Pointer; ObjectInformationLength: DWORD;
  ReturnLength: PDWORD): TNtStatus; stdcall;
  external 'ntdll.dll' name 'NtQueryObject';

var
  { File 对象类型索引各 Windows 版本不同（本机 Win11 是 37），所以启动后
    用"打开一个已知文件、再从自己的句柄表里反查"的办法动态取得，只做一次。 }
  GFileTypeIndex: Word;
  GFileTypeIndexKnown: Boolean;
  { 已知会让 NtQueryObject 长时间不返回的对象（按对象指针记）。后续扫描
    直接跳过，避免每 5 秒都重新踩一次；每个坏对象最多泄漏一个查询线程。 }
  GBadObjects: TList;

{ 宽字符缓冲（不是以 #0 结尾的普通字符串）→ UTF-8 string }
function WideBufToStr(aBuf: PWideChar; aChars: Integer): string;
var
  u: UnicodeString;
begin
  Result := '';
  if (aBuf = nil) or (aChars <= 0) then
    Exit;
  SetLength(u, aChars);
  Move(aBuf^, u[1], aChars * SizeOf(WideChar));
  Result := string(UTF8Encode(u));
end;

{ 取一份全系统句柄表快照。调用者用 FreeMem 释放 aBuffer。 }
function AcquireHandleSnapshot(out aBuffer: Pointer; out aCount: PtrUInt): Boolean;
var
  size, needed: DWORD;
  status: TNtStatus;
  attempts: Integer;
begin
  aBuffer := nil;
  aCount := 0;
  size := 1024 * 1024;
  attempts := 0;
  repeat
    Inc(attempts);
    GetMem(aBuffer, size);
    needed := 0;
    status := NtQuerySystemInformation(cSystemExtendedHandleInformation,
      aBuffer, size, @needed);
    if status = cStatusInfoLengthMismatch then
    begin
      FreeMem(aBuffer);
      aBuffer := nil;
      if needed > size then
        size := needed + 64 * 1024
      else
        size := size * 2;
    end
    else if status <> 0 then
    begin
      FreeMem(aBuffer);
      aBuffer := nil;
      Exit(False);
    end;
  until (aBuffer <> nil) or (attempts >= 8);

  if aBuffer = nil then
    Exit(False);

  { SYSTEM_HANDLE_INFORMATION_EX: NumberOfHandles、Reserved 各一个 ULONG_PTR }
  aCount := PPtrUInt(aBuffer)^;
  Result := True;
end;

{ 打开一个已知文件，在句柄表里反查它的 ObjectTypeIndex。
  失败返回 False，此时调用方只能遍历全部句柄（仍然正确，只是稍慢）。 }
function DetectFileTypeIndex(out aIndex: Word): Boolean;
var
  exePath: array[0..MAX_PATH] of WideChar;
  hFile: THandle;
  buf: Pointer;
  count, i: PtrUInt;
  entry: PSystemHandleEntryEx;
  myPid: DWORD;
begin
  Result := False;
  aIndex := 0;

  if GetModuleFileNameW(0, @exePath, MAX_PATH) = 0 then
    Exit;
  hFile := CreateFileW(@exePath, GENERIC_READ,
    FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING,
    FILE_ATTRIBUTE_NORMAL, 0);
  if hFile = INVALID_HANDLE_VALUE then
    Exit;
  try
    if not AcquireHandleSnapshot(buf, count) then
      Exit;
    try
      myPid := GetCurrentProcessId;
      entry := PSystemHandleEntryEx(PtrUInt(buf) + 2 * SizeOf(PtrUInt));
      for i := 0 to count - 1 do
      begin
        if (entry^.UniqueProcessId = myPid) and
           (entry^.HandleValue = PtrUInt(hFile)) then
        begin
          aIndex := entry^.ObjectTypeIndex;
          Result := True;
          Break;
        end;
        Inc(PByte(entry), SizeOf(TSystemHandleEntryEx));
      end;
    finally
      FreeMem(buf);
    end;
  finally
    CloseHandle(hFile);
  end;
end;

{ 读出句柄指向的对象名，例如 '\Device\Serial0'；失败返回 '' }
function QueryObjectName(aHandle: THandle): string;
var
  buf: Pointer;
  needed: DWORD;
  status: TNtStatus;
  info: PObjectNameInformation;
  p: Integer;
begin
  Result := '';
  GetMem(buf, 64 * 1024);
  try
    needed := 0;
    status := NtQueryObject(aHandle, cObjectNameInformation, buf, 64 * 1024,
      @needed);
    if status <> 0 then
      Exit;
    info := PObjectNameInformation(buf);
    if (info^.Name.Buffer = nil) or (info^.Name.Length = 0) then
      Exit;
    Result := WideBufToStr(info^.Name.Buffer, info^.Name.Length div 2);
    { 个别驱动（本机 CH343 被 scomm 打开时）返回的 UNICODE_STRING 长度
      包含尾部填充的 #0，直接和 QueryDosDevice 的设备名比较会不相等，
      结果就是端口明明被占用却显示不出来。对象名里不可能有 NUL，
      截到第一个 NUL 为止。 }
    p := Pos(#0, Result);
    if p > 0 then
      Result := Copy(Result, 1, p - 1);
  finally
    FreeMem(buf);
  end;
end;

{ 查询线程：只做一件事——调用 NtQueryObject。放在独立线程里，是为了给
  调用方一个"最多等 250 ms"的能力（NtQueryObject 本身没有超时参数）。 }
function NameQueryThread(aParam: Pointer): DWORD; stdcall;
begin
  Result := 0;
  try
    PNameQuery(aParam)^.Name := QueryObjectName(PNameQuery(aParam)^.Handle);
  except
    { 线程里的异常不能影响主程序；名字保持空串 }
  end;
end;

{ 带超时的对象名查询。aHandle 的所有权交给本函数：
    · 查询成功 / 命中黑名单 / 线程创建失败 → 关闭 aHandle；
    · 超时 → 不关闭，句柄留给仍卡在 NtQueryObject 里的线程。
  aObject 是句柄指向的对象指针，用来记住"这个对象不能查"。 }
function QueryObjectNameTimed(aHandle: THandle; aObject: PtrUInt;
  out aName: string): Boolean;
var
  q: PNameQuery;
  th: THandle;
  tid: DWORD;
begin
  Result := False;
  aName := '';
  tid := 0;

  if GBadObjects.IndexOf(Pointer(aObject)) >= 0 then
  begin
    CloseHandle(aHandle);
    Exit;
  end;

  New(q);
  q^.Handle := aHandle;
  q^.Name := '';
  th := CreateThread(nil, 0, @NameQueryThread, q, 0, tid);
  if th = 0 then
  begin
    Dispose(q);
    CloseHandle(aHandle);
    Exit;
  end;

  if WaitForSingleObject(th, cNameQueryTimeoutMs) = WAIT_OBJECT_0 then
  begin
    aName := q^.Name;
    Dispose(q);
    CloseHandle(th);
    CloseHandle(aHandle);
    Result := True;
  end
  else
  begin
    { 线程还卡在 NtQueryObject：q、句柄都留给它，不再重复查这个对象。
      CloseHandle(th) 只减少一个线程句柄，不影响线程继续运行。 }
    GBadObjects.Add(Pointer(aObject));
    CloseHandle(th);
  end;
end;

{ COM1..COM256 → 设备对象名（小写比较）。例如 COM1=\Device\Serial0。
  个别驱动会返回多个目标（#0 分隔），只取第一个。 }
procedure BuildComDeviceMap(aMap: TStringList);
var
  i, n, p: Integer;
  portName: string;
  buf: array[0..1023] of WideChar;
  dev: string;
begin
  aMap.Clear;
  for i := 1 to 256 do
  begin
    portName := 'COM' + IntToStr(i);
    n := QueryDosDeviceW(PWideChar(UnicodeString(portName)), @buf, Length(buf));
    if n = 0 then
      Continue;
    dev := WideBufToStr(@buf, n);
    p := Pos(#0, dev);
    if p > 0 then
      dev := Copy(dev, 1, p - 1);
    dev := Trim(dev);
    if dev <> '' then
      aMap.Add(portName + '=' + dev);
  end;
end;

{ 对象名 → 它对应的 COM 名；不匹配返回 '' }
function MatchPort(const aObjectName: string; aMap: TStringList): string;
var
  i: Integer;
  dev: string;
begin
  Result := '';
  if aObjectName = '' then
    Exit;
  for i := 0 to aMap.Count - 1 do
  begin
    dev := aMap.ValueFromIndex[i];
    if Length(aObjectName) < Length(dev) then
      Continue;
    if not SameText(Copy(aObjectName, 1, Length(dev)), dev) then
      Continue;
    { 完整相等，或者是它下面的子对象；不能把 \Device\Serial01 当成 Serial0 }
    if (Length(aObjectName) > Length(dev)) and
       (aObjectName[Length(dev) + 1] <> '\') then
      Continue;
    Exit(aMap.Names[i]);
  end;
end;

{ 把 PID 变成 'chrome.exe (PID 1234)'；进程已退出或无权打开时只留 PID }
function ProcessDisplayName(aPid: DWORD): string;
var
  hp: THandle;
  buf: array[0..MAX_PATH] of WideChar;
  size: DWORD;
  exe: string;
begin
  hp := OpenProcess(cProcessQueryLimitedInformation, False, aPid);
  if hp = 0 then
    Exit('PID ' + IntToStr(aPid));
  try
    size := MAX_PATH;
    if QueryFullProcessImageNameW(hp, 0, @buf, @size) then
      exe := ExtractFileName(WideBufToStr(@buf, size))
    else
      exe := '';
  finally
    CloseHandle(hp);
  end;
  if exe = '' then
    Result := 'PID ' + IntToStr(aPid)
  else
    Result := exe + ' (PID ' + IntToStr(aPid) + ')';
end;

function QueryPortOwners(out aIncomplete: Boolean): TStringList;
var
  map, seen, procHandles, procNames: TStringList;
  buf: Pointer;
  count, i: PtrUInt;
  entry: PSystemHandleEntryEx;
  devName, port, ownerText, key: string;
  hp, dup: THandle;
  myPid: DWORD;
  consoleMode: DWORD;
  cacheIdx, k: Integer;
  myProc: THandle;
begin
  Result := TStringList.Create;
  Result.CaseSensitive := False;
  Result.NameValueSeparator := '=';
  Result.Sorted := True;
  aIncomplete := False;
  consoleMode := 0;

  if not GFileTypeIndexKnown then
  begin
    GFileTypeIndexKnown := DetectFileTypeIndex(GFileTypeIndex);
    if not GFileTypeIndexKnown then
      GFileTypeIndex := 0;
  end;

  map := TStringList.Create;
  seen := TStringList.Create;
  procHandles := TStringList.Create;
  procNames := TStringList.Create;
  try
    map.CaseSensitive := False;
    seen.CaseSensitive := False;
    seen.Sorted := True;
    seen.Duplicates := dupIgnore;
    procHandles.CaseSensitive := False;
    procHandles.Sorted := True;
    procNames.CaseSensitive := False;
    procNames.Sorted := True;

    BuildComDeviceMap(map);
    if map.Count = 0 then
      Exit;

    if not AcquireHandleSnapshot(buf, count) then
      Exit;
    try
      myPid := GetCurrentProcessId;
      myProc := GetCurrentProcess;
      if count = 0 then
        Exit;
      entry := PSystemHandleEntryEx(PtrUInt(buf) + 2 * SizeOf(PtrUInt));
      for i := 0 to count - 1 do
      begin
        { 类型索引已知时先过滤，几万个非 File 句柄直接跳过 }
        if GFileTypeIndexKnown and (entry^.ObjectTypeIndex <> GFileTypeIndex) then
        begin
          Inc(PByte(entry), SizeOf(TSystemHandleEntryEx));
          Continue;
        end;

        if entry^.UniqueProcessId = myPid then
        begin
          Inc(PByte(entry), SizeOf(TSystemHandleEntryEx));
          Continue;
        end;

        { 每个 PID 只打开一次；失败就记 0，后面同 PID 的句柄不再重试 }
        cacheIdx := procHandles.IndexOf(IntToStr(entry^.UniqueProcessId));
        if cacheIdx < 0 then
        begin
          hp := OpenProcess(cProcessDupHandle, False, entry^.UniqueProcessId);
          if hp = 0 then
          begin
            if GetLastError = ERROR_ACCESS_DENIED then
              aIncomplete := True;
          end;
          procHandles.AddObject(IntToStr(entry^.UniqueProcessId),
            TObject(Pointer(PtrUInt(hp))));
          cacheIdx := procHandles.IndexOf(IntToStr(entry^.UniqueProcessId));
        end
        else
          hp := THandle(PtrUInt(procHandles.Objects[cacheIdx]));

        if hp = 0 then
        begin
          Inc(PByte(entry), SizeOf(TSystemHandleEntryEx));
          Continue;
        end;

        dup := 0;
        if DuplicateHandle(hp, THandle(entry^.HandleValue), myProc, @dup,
             0, False, cDuplicateSameAccess) then
        begin
          if GetFileType(dup) = cFileTypeChar then
          begin
            { 控制台/伪控制台句柄不可能是串口，而且它们的 NtQueryObject
              是已知的挂起来源（本机 pwsh 的控制台句柄就是这样卡住的），
              直接关掉，不再查询 }
            if GetConsoleMode(dup, consoleMode) then
              CloseHandle(dup)
            else if QueryObjectNameTimed(dup, PtrUInt(entry^.Object_),
              devName) then
            begin
              port := MatchPort(devName, map);
              if port <> '' then
              begin
                key := port + '#' + IntToStr(entry^.UniqueProcessId);
                if seen.IndexOf(key) < 0 then
                begin
                  seen.Add(key);
                  ownerText := procNames.Values[IntToStr(entry^.UniqueProcessId)];
                  if ownerText = '' then
                  begin
                    ownerText := ProcessDisplayName(entry^.UniqueProcessId);
                    procNames.Values[IntToStr(entry^.UniqueProcessId)] := ownerText;
                  end;
                  cacheIdx := Result.IndexOfName(port);
                  if cacheIdx < 0 then
                    Result.Add(port + '=' + ownerText)
                  else
                    Result[cacheIdx] := port + '=' +
                      Result.ValueFromIndex[cacheIdx] + ', ' + ownerText;
                end;
              end;
            end;
            { 超时：dup 留给仍在 NtQueryObject 里的查询线程，这里不能关 }
          end
          else
            CloseHandle(dup);
        end;

        Inc(PByte(entry), SizeOf(TSystemHandleEntryEx));
      end;
    finally
      FreeMem(buf);
    end;
  finally
    for k := 0 to procHandles.Count - 1 do
      if procHandles.Objects[k] <> nil then
        CloseHandle(THandle(PtrUInt(procHandles.Objects[k])));
    procNames.Free;
    procHandles.Free;
    seen.Free;
    map.Free;
  end;
end;

initialization
  GBadObjects := TList.Create;

finalization
  GBadObjects.Free;

end.

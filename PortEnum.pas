unit PortEnum;

{ 串口枚举：读出 Windows 当前认为"存在"的所有 COM 端口。
  ==========================================================================
  两个数据源合并：
    · SetupAPI 的设备类 "Ports"（设备管理器用的就是它），能拿到友好名称，
      例如 "USB-SERIAL CH340 (COM6)"。
    · 注册表 HKLM\HARDWARE\DEVICEMAP\SERIALCOMM，这是"哪些端口分到了 COM 名"
      的权威列表。
  友好名称优先取 SetupAPI 的，取不到就退回端口名——保证列表既不缺项也不错项。

  注意：本单元与旧 Fresnel 版逐字节相同（含 PORTSIM 测试钩子：如果 exe 同目录
  存在 simulate-port.txt，就把里面写的端口当成真实存在，供测试用）。 }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

type
  { One COM port that is present right now. }
  TPortInfo = class
  public
    PortName: string;      // 'COM6'
    FriendlyName: string;  // 'USB-SERIAL CH340 (COM6)'
    DeviceDesc: string;    // 'USB-SERIAL CH340'
    constructor Create(const aPortName, aFriendlyName, aDeviceDesc: string);
  end;

{ Returns every present COM port, sorted by the numeric part of the name
  (COM1, COM2, ..., COM10) instead of alphabetically. The caller owns the
  returned TList and the TPortInfo objects in it. }
function EnumComPorts: TList;

{ Frees the list and every TPortInfo in it. }
procedure FreePortList(aList: TList);

{ 'COM6' out of 'USB-SERIAL CH340 (COM6)'. Returns '' when there is none. }
function ExtractPortName(const aText: string): string;

{ The numeric part of 'COM6', i.e. 6; -1 when the name is not COMn. }
function PortNumber(const aPortName: string): Integer;

implementation

uses
  Windows, Registry, StrUtils;

// ---------------------------------------------------------------------------
//  SetupAPI bindings. FPC 3.2.2 ships no setupapi unit, so the four entry points
//  we need are declared here. setupapi.dll is part of every Windows install.
// ---------------------------------------------------------------------------

const
  GUID_DEVCLASS_PORTS: TGUID = '{4D36E978-E325-11CE-BFC1-08002BE10318}';
  DIGCF_PRESENT     = $00000002;
  SPDRP_DEVICEDESC  = $00000000;
  SPDRP_FRIENDLYNAME = $0000000C;

type
  TDevInfoSet = Pointer;
  TSPDevInfoData = record
    cbSize: DWORD;
    ClassGuid: TGUID;
    DevInst: DWORD;
    Reserved: PtrUInt;
  end;

function SetupDiGetClassDevsW(ClassGuid: PGUID; Enumerator: PWideChar;
  hwndParent: HWND; Flags: DWORD): TDevInfoSet;
  stdcall; external 'setupapi.dll' name 'SetupDiGetClassDevsW';
function SetupDiEnumDeviceInfo(DeviceInfoSet: TDevInfoSet; MemberIndex: DWORD;
  var DeviceInfoData: TSPDevInfoData): BOOL;
  stdcall; external 'setupapi.dll' name 'SetupDiEnumDeviceInfo';
function SetupDiGetDeviceRegistryPropertyW(DeviceInfoSet: TDevInfoSet;
  const DeviceInfoData: TSPDevInfoData; Property_: DWORD;
  PropertyRegDataType: PDWORD; PropertyBuffer: PByte;
  PropertyBufferSize: DWORD; RequiredSize: PDWORD): BOOL;
  stdcall; external 'setupapi.dll' name 'SetupDiGetDeviceRegistryPropertyW';
function SetupDiDestroyDeviceInfoList(DeviceInfoSet: TDevInfoSet): BOOL;
  stdcall; external 'setupapi.dll' name 'SetupDiDestroyDeviceInfoList';

// ---------------------------------------------------------------------------
//  helpers
// ---------------------------------------------------------------------------

{ Converts a null terminated wide string to UTF-8 without relying on implicit
  PWideChar conversions. }
function WideToStr(const aW: PWideChar): string;
var
  u: UnicodeString;
  n: Integer;
begin
  Result := '';
  if aW = nil then
    Exit;
  n := lstrlenW(aW);
  if n <= 0 then
    Exit;
  SetLength(u, n);
  Move(aW^, u[1], n * SizeOf(WideChar));
  Result := UTF8Encode(u);
end;

{ Reads one string property of one device, e.g. SPDRP_FRIENDLYNAME. }
function GetDevicePropString(aSet: TDevInfoSet; const aData: TSPDevInfoData;
  aProperty: DWORD): string;
var
  buf: array[0..1023] of WideChar;
begin
  Result := '';
  FillChar(buf, SizeOf(buf), 0);
  if SetupDiGetDeviceRegistryPropertyW(aSet, aData, aProperty, nil,
       PByte(@buf), SizeOf(buf), nil) then
    Result := Trim(WideToStr(@buf));
end;

{ Port name -> friendly name, from the Ports device class. }
function SetupApiPorts: TStringList;
var
  aSet: TDevInfoSet;
  data: TSPDevInfoData;
  i: DWORD;
  friendly, desc, port: string;
begin
  Result := TStringList.Create;
  Result.CaseSensitive := False;
  Result.NameValueSeparator := '=';

  aSet := SetupDiGetClassDevsW(@GUID_DEVCLASS_PORTS, nil, 0, DIGCF_PRESENT);
  if (aSet = nil) or (aSet = Pointer(INVALID_HANDLE_VALUE)) then
    Exit;
  try
    i := 0;
    while True do
    begin
      FillChar(data, SizeOf(data), 0);
      data.cbSize := SizeOf(data);
      if not SetupDiEnumDeviceInfo(aSet, i, data) then
        Break;

      friendly := GetDevicePropString(aSet, data, SPDRP_FRIENDLYNAME);
      desc := GetDevicePropString(aSet, data, SPDRP_DEVICEDESC);

      port := ExtractPortName(friendly);
      if port = '' then
        port := ExtractPortName(desc);

      if port <> '' then
      begin
        if friendly = '' then
          friendly := port;
        Result.Values[port] := friendly;
      end;

      Inc(i);
    end;
  finally
    SetupDiDestroyDeviceInfoList(aSet);
  end;
end;

{ The COM names Windows has currently assigned, from the registry. }
function SerialCommPorts: TStringList;
var
  reg: TRegistry;
  names: TStringList;
  i: Integer;
begin
  Result := TStringList.Create;
  names := TStringList.Create;
  reg := TRegistry.Create(KEY_READ);
  try
    reg.RootKey := HKEY_LOCAL_MACHINE;
    if reg.OpenKeyReadOnly('\HARDWARE\DEVICEMAP\SERIALCOMM') then
    begin
      reg.GetValueNames(names);
      for i := 0 to names.Count - 1 do
        Result.Add(Trim(reg.ReadString(names[i])));
    end;
  finally
    names.Free;
    reg.Free;
  end;
end;

procedure SortPorts(aList: TList);
var
  i, j: Integer;
  cur: TPortInfo;
begin
  // insertion sort; the list is tiny and this keeps the sort stable
  for i := 1 to aList.Count - 1 do
  begin
    cur := TPortInfo(aList[i]);
    j := i - 1;
    while (j >= 0) and
          (PortNumber(TPortInfo(aList[j]).PortName) > PortNumber(cur.PortName)) do
    begin
      aList[j + 1] := aList[j];
      Dec(j);
    end;
    aList[j + 1] := cur;
  end;
end;

// ---------------------------------------------------------------------------
//  TPortInfo
// ---------------------------------------------------------------------------

constructor TPortInfo.Create(const aPortName, aFriendlyName, aDeviceDesc: string);
begin
  inherited Create;
  PortName := aPortName;
  FriendlyName := aFriendlyName;
  DeviceDesc := aDeviceDesc;
end;

// ---------------------------------------------------------------------------
//  public helpers
// ---------------------------------------------------------------------------

function PortNumber(const aPortName: string): Integer;
var
  s: string;
begin
  Result := -1;
  if Length(aPortName) <= 3 then
    Exit;
  if not SameText(Copy(aPortName, 1, 3), 'COM') then
    Exit;
  s := Copy(aPortName, 4, MaxInt);
  if not TryStrToInt(s, Result) then
    Result := -1;
end;

function ExtractPortName(const aText: string): string;
var
  p1, p2: Integer;
  inner: string;
begin
  Result := '';
  // friendly names end with " (COM6)"
  p1 := LastDelimiter('(', aText);
  if p1 = 0 then
    Exit;
  p2 := PosEx(')', aText, p1 + 1);
  if p2 = 0 then
    Exit;
  inner := Trim(Copy(aText, p1 + 1, p2 - p1 - 1));
  if PortNumber(inner) >= 0 then
    Result := inner;
end;

procedure FreePortList(aList: TList);
var
  i: Integer;
begin
  if aList = nil then
    Exit;
  for i := 0 to aList.Count - 1 do
    TObject(aList[i]).Free;
  aList.Free;
end;

function EnumComPorts: TList;
var
  friendly, commPorts: TStringList;
  i: Integer;
  port, fname: string;
  seen: TStringList;
begin
  Result := TList.Create;
  friendly := SetupApiPorts;
  commPorts := SerialCommPorts;
  seen := TStringList.Create;
  try
    seen.CaseSensitive := False;
    seen.Sorted := True;
    seen.Duplicates := dupIgnore;

    // 1) every port Windows has a COM name for
    for i := 0 to commPorts.Count - 1 do
    begin
      port := commPorts[i];
      if port = '' then
        Continue;
      if seen.IndexOf(port) >= 0 then
        Continue;
      fname := friendly.Values[port];
      if fname = '' then
        fname := port;
      Result.Add(TPortInfo.Create(port, fname, ''));
      seen.Add(port);
    end;

    // 2) anything SetupAPI sees that the registry list missed
    for i := 0 to friendly.Count - 1 do
    begin
      port := friendly.Names[i];
      if port = '' then
        Continue;
      if seen.IndexOf(port) >= 0 then
        Continue;
      Result.Add(TPortInfo.Create(port, friendly.ValueFromIndex[i], ''));
      seen.Add(port);
    end;

    SortPorts(Result);

    {$IFDEF PORTSIM}
    { Verification build only: when a marker file sits next to the executable,
      a phantom port is reported, so the add/remove detection path can be
      exercised without physical hardware. Never defined in a shipped build. }
    if FileExists(ExtractFilePath(ParamStr(0)) + 'simulate-port.txt') then
      Result.Add(TPortInfo.Create('COM99', 'USB-SERIAL CH340 (COM99)',
        'USB-SERIAL CH340'));
    {$ENDIF}
  finally
    friendly.Free;
    commPorts.Free;
    seen.Free;
  end;
end;

end.

unit PortNotify;

{ 设备变更通知：靠 WM_DEVICECHANGE 驱动，有变化才刷新，不做轮询。
  ==========================================================================
  工作方式：
    · 在 UI 线程上建一个隐藏的顶层窗口（自己的窗口过程）。Windows 会把
      WM_DEVICECHANGE 广播给每个顶层窗口，所以隐藏的顶层窗口也能收到
      DBT_DEVNODES_CHANGED（设备树任何变化：插入、移除、启用/禁用、装驱动）。
    · 另外对 GUID_DEVINTERFACE_COM 口注册 RegisterDeviceNotification，可以拿到更
      具体的 DBT_DEVICEARRIVAL / DBT_DEVICEREMOVECOMPLETE。
    · LCL 的消息循环是 PeekMessage(hWnd=0) 后 DispatchMessage，所以发给这个窗口的
      消息会正常派发——不需要挂 LCL 的窗口过程，本单元也不含任何控件库代码。

  How it works:
    * A hidden top-level window with our own window procedure is created on the
      UI thread. Windows broadcasts WM_DEVICECHANGE to every top-level window,
      so a hidden top-level window receives DBT_DEVNODES_CHANGED for any change
      of the device tree (arrival, removal, enable/disable, driver install).
    * In addition we RegisterDeviceNotification for GUID_DEVINTERFACE_COMPORT,
      which delivers the more specific DBT_DEVICEARRIVAL /
      DBT_DEVICEREMOVECOMPLETE with the device path.
    * The LCL message loop runs PeekMessage(..., hWnd=0, ...) followed by
      DispatchMessage, so messages for this window are dispatched normally --
      there is no need to hook the LCL window procedure, and this unit contains
      no toolkit specific code at all.

  事件是成串来的（插一个 USB 转串口会连发好几条消息），所以收到消息不直接回调：
  先起一个 250 ms 的一次性定时器，等它到点只回调一次，这就算"去抖"。

  这个隐藏窗口还兼作"单实例"的通知窗口：已经有一个实例在跑时，第二次启动的
  进程往这个窗口 post 一条注册消息（ComPortWatch.ShowInstance），本单元把它转成
  OnShowRequest 回调，由主窗体把窗口从托盘叫回来。类名 ComPortWatchNotify 是
  ComPortWatch.lpr 里 FindWindow 的目标，改类名要两处一起改。

  同一个窗口也承载全局热键：EnableHotkey 调 RegisterHotKey 把组合键绑到这个窗口，
  按下时收到 WM_HOTKEY，再回调 OnHotkey（主窗体用它把窗口从托盘唤到前台）。
  热键注册到隐藏窗口而不是主窗体，是因为窗口隐藏/最小化时它照样存在、照样收消息；
  组合键由 MainUnit.pas 的常量指定。 }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Windows;

type
  { Called once per device-change burst, on the UI thread. }
  TPortNotifyEvent = procedure of object;

  TPortNotifier = class
  private
    FWindow: HWND;
    FDevNotify: Pointer;
    FOnChange: TPortNotifyEvent;
    FOnShowRequest: TPortNotifyEvent;
    FOnHotkey: TPortNotifyEvent;
    FShowMsg: UINT;
    FTimerArmed: Boolean;
    FRunning: Boolean;
    FEventCount: Integer;
    { 已注册的全局热键 ID；0 表示没注册（注销后也归 0） }
    FHotkeyId: Integer;
    FHotkeyError: DWORD;
    function GetHotkeyRegistered: Boolean;
    procedure ArmRefresh;
    procedure FireRefresh;
    function GetRegistered: Boolean;
  public
    constructor Create;
    destructor Destroy; override;
    { Starts listening. Harmless to call more than once. }
    procedure Start;
    procedure Stop;
    { 注册一个全局热键（Win32 的 fsModifiers / vk）。成功返回 True；失败时
      HotkeyError 里是 GetLastError，通常是 1409（已被别的程序或系统占用）。
      可以重复调用：会先注销上一次注册的组合。 }
    function EnableHotkey(aModifiers, aVirtualKey: UINT): Boolean;
    procedure DisableHotkey;
    property OnChange: TPortNotifyEvent read FOnChange write FOnChange;
    { 第二个实例启动时请求把主窗口叫回来（单实例）；没挂就当没这回事 }
    property OnShowRequest: TPortNotifyEvent read FOnShowRequest write FOnShowRequest;
    { 全局热键被按下（在 UI 线程上回调） }
    property OnHotkey: TPortNotifyEvent read FOnHotkey write FOnHotkey;
    property HotkeyRegistered: Boolean read GetHotkeyRegistered;
    property HotkeyError: DWORD read FHotkeyError;
    property Running: Boolean read FRunning;
    { Number of WM_DEVICECHANGE messages seen, rounded down to bursts. }
    property EventCount: Integer read FEventCount;
    { True when RegisterDeviceNotification succeeded. Even when it did not, the
      DBT_DEVNODES_CHANGED broadcast still reaches the window and Running stays
      true. }
    property Registered: Boolean read GetRegistered;
  end;

implementation

const
  cClassName  = 'ComPortWatchNotify';
  cDebounceMs = 250;
  cDebounceId = 1;
  { 全局热键在本窗口里的 ID；一个窗口可以注册多个热键，这里只需要一个 }
  cHotkeyId   = 1;
  { 单实例用的注册消息名，必须和 ComPortWatch.lpr 里的常量一致 }
  cShowRequestMessage = 'ComPortWatch.ShowInstance';

  { These DBT_* constants are not in FPC's Windows unit. }
  DBT_DEVNODES_CHANGED       = $0007;
  DBT_CONFIGCHANGED          = $0018;
  DBT_DEVICEARRIVAL          = $8000;
  DBT_DEVICEREMOVECOMPLETE   = $8004;
  DBT_DEVTYP_VOLUME          = 2;
  DBT_DEVTYP_DEVICEINTERFACE = 5;

  DEVICE_NOTIFY_WINDOW_HANDLE = 0;

  { Serial port device interface class. }
  GUID_DEVINTERFACE_COMPORT: TGUID = '{86E0D1E0-8089-11D0-9CE4-08003E301F73}';

type
  TDevBroadcastHdr = packed record
    dbch_size: DWORD;
    dbch_devicetype: DWORD;
    dbch_reserved: DWORD;
  end;
  PDevBroadcastHdr = ^TDevBroadcastHdr;

  TDevBroadcastDeviceInterface = packed record
    dbcc_size: DWORD;
    dbcc_devicetype: DWORD;
    dbcc_reserved: DWORD;
    dbcc_classguid: TGUID;
    dbcc_name: array[0..255] of AnsiChar;
  end;
  PDevBroadcastDeviceInterface = ^TDevBroadcastDeviceInterface;

function RegisterDeviceNotificationW(hRecipient: THandle; lpBuffer: Pointer;
  dwFlags: DWORD): Pointer; stdcall;
  external 'user32.dll' name 'RegisterDeviceNotificationW';
function UnregisterDeviceNotification(hHandle: Pointer): BOOL; stdcall;
  external 'user32.dll' name 'UnregisterDeviceNotification';

function PortNotifyWndProc(aHandle: HWND; aMsg: UINT; aWParam: WPARAM;
  aLParam: LPARAM): LRESULT; stdcall;
var
  obj: TPortNotifier;
  hdr: PDevBroadcastHdr;
begin
  obj := TPortNotifier(GetWindowLongPtr(aHandle, GWLP_USERDATA));

  if aMsg = WM_DEVICECHANGE then
  begin
    if obj <> nil then
      case aWParam of
        DBT_DEVNODES_CHANGED, DBT_DEVICEARRIVAL, DBT_DEVICEREMOVECOMPLETE,
        DBT_CONFIGCHANGED:
          begin
            { A plain volume arrival (a USB stick) is not interesting: it only
              shows up as DEVICEINTERFACE/VOLUME, while a real device-tree
              change is also reported as DBT_DEVNODES_CHANGED with no lParam. }
            if aLParam <> 0 then
            begin
              hdr := PDevBroadcastHdr(aLParam);
              if hdr^.dbch_devicetype = DBT_DEVTYP_VOLUME then
              begin
                Result := DefWindowProc(aHandle, aMsg, aWParam, aLParam);
                Exit;
              end;
            end;
            Inc(obj.FEventCount);
            obj.ArmRefresh;
            Result := 1;    { handled }
            Exit;
          end;
      end;
    Result := DefWindowProc(aHandle, aMsg, aWParam, aLParam);
    Exit;
  end;

  if aMsg = WM_TIMER then
  begin
    if (obj <> nil) and (aWParam = cDebounceId) then
    begin
      obj.FireRefresh;
      Result := 0;
      Exit;
    end;
    Result := DefWindowProc(aHandle, aMsg, aWParam, aLParam);
    Exit;
  end;

  { 全局热键：窗口隐藏/最小化时也照样收到，主窗体据此把窗口唤到前台 }
  if (obj <> nil) and (aMsg = WM_HOTKEY) then
  begin
    if (obj.FHotkeyId <> 0) and (aWParam = UINT(obj.FHotkeyId)) then
    begin
      if Assigned(obj.FOnHotkey) then
        obj.FOnHotkey();
      Result := 0;
      Exit;
    end;
    Result := DefWindowProc(aHandle, aMsg, aWParam, aLParam);
    Exit;
  end;

  { 单实例：第二个实例启动时发来的"叫回来"消息 }
  if (obj <> nil) and (obj.FShowMsg <> 0) and (aMsg = obj.FShowMsg) then
  begin
    if Assigned(obj.FOnShowRequest) then
      obj.FOnShowRequest();
    Result := 0;
    Exit;
  end;

  Result := DefWindowProc(aHandle, aMsg, aWParam, aLParam);
end;

{ TPortNotifier }

constructor TPortNotifier.Create;
var
  wc: TWNDClassA;
  hInst: HMODULE;
begin
  inherited Create;
  FShowMsg := RegisterWindowMessage(cShowRequestMessage);
  hInst := GetModuleHandle(nil);

  FillChar(wc, SizeOf(wc), 0);
  wc.style := 0;
  wc.lpfnWndProc := @PortNotifyWndProc;
  wc.hInstance := hInst;
  wc.lpszClassName := cClassName;
  { Fails harmlessly when the class is already registered. }
  RegisterClassA(wc);

  { A hidden top-level window: top-level so that the system broadcasts
    WM_DEVICECHANGE to it, hidden so nothing is ever visible. }
  FWindow := CreateWindowExA(0, cClassName, 'ComPortWatchNotify', WS_POPUP,
    0, 0, 0, 0, 0, 0, hInst, nil);
  if FWindow <> 0 then
    SetWindowLongPtr(FWindow, GWLP_USERDATA, PtrInt(Self));
end;

destructor TPortNotifier.Destroy;
begin
  Stop;
  if FWindow <> 0 then
  begin
    DestroyWindow(FWindow);
    FWindow := 0;
  end;
  inherited Destroy;
end;

procedure TPortNotifier.Start;
var
  filter: TDevBroadcastDeviceInterface;
begin
  if FRunning or (FWindow = 0) then
    Exit;
  FillChar(filter, SizeOf(filter), 0);
  filter.dbcc_size := SizeOf(filter);
  filter.dbcc_devicetype := DBT_DEVTYP_DEVICEINTERFACE;
  filter.dbcc_classguid := GUID_DEVINTERFACE_COMPORT;
  FDevNotify := RegisterDeviceNotificationW(FWindow, @filter,
    DEVICE_NOTIFY_WINDOW_HANDLE);
  { Even if the registration failed, the DBT_DEVNODES_CHANGED broadcast still
    reaches this window, so the notifier keeps working. }
  FRunning := True;
end;

procedure TPortNotifier.Stop;
begin
  { 热键绑在本窗口上：窗口销毁前先显式注销，避免残留一个指向已销毁窗口的热键 }
  DisableHotkey;
  if FDevNotify <> nil then
  begin
    UnregisterDeviceNotification(FDevNotify);
    FDevNotify := nil;
  end;
  if FTimerArmed and (FWindow <> 0) then
  begin
    KillTimer(FWindow, cDebounceId);
    FTimerArmed := False;
  end;
  FRunning := False;
end;

function TPortNotifier.GetRegistered: Boolean;
begin
  Result := FDevNotify <> nil;
end;

{ 注册全局热键。窗口在构造时已经建好，所以 FormCreate 里就能直接调用；
  失败不影响设备变更通知，只是主窗体唤不回来而已。 }
function TPortNotifier.EnableHotkey(aModifiers, aVirtualKey: UINT): Boolean;
begin
  DisableHotkey;
  Result := False;
  if FWindow = 0 then
  begin
    FHotkeyError := ERROR_INVALID_WINDOW_HANDLE;
    Exit;
  end;
  FHotkeyError := 0;
  if RegisterHotKey(FWindow, cHotkeyId, aModifiers, aVirtualKey) then
  begin
    FHotkeyId := cHotkeyId;
    Result := True;
  end
  else
    FHotkeyError := GetLastError;
end;

procedure TPortNotifier.DisableHotkey;
begin
  if FHotkeyId = 0 then
    Exit;
  if FWindow <> 0 then
    UnregisterHotKey(FWindow, FHotkeyId);
  FHotkeyId := 0;
end;

function TPortNotifier.GetHotkeyRegistered: Boolean;
begin
  Result := FHotkeyId <> 0;
end;

procedure TPortNotifier.ArmRefresh;
begin
  if FTimerArmed or (FWindow = 0) then
    Exit;
  FTimerArmed := True;
  SetTimer(FWindow, cDebounceId, cDebounceMs, nil);
end;

procedure TPortNotifier.FireRefresh;
begin
  if FWindow <> 0 then
    KillTimer(FWindow, cDebounceId);
  FTimerArmed := False;
  if Assigned(FOnChange) then
    FOnChange();
end;

end.

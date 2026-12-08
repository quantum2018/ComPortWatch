program ComPortWatch;

{ ComPortWatch —— 串口监视器（LCL 版，不依赖 Fresnel）
  ==========================================================================
  功能一览（详细说明见 MainUnit.pas 开头的注释）：
    · 列出本机当前所有串口（COM），显示设备友好名称，按端口号排序
    · 串口增删时立即收到系统通知（WM_DEVICECHANGE），不轮询
    · 每 30 秒做一次兜底扫描，补"设备树没变化"的虚拟串口
    · 新增/移除时弹托盘气泡，新增的行高亮 10 秒
    · 串口变化历史：窗口下方文本框 + 同目录的 ComPortWatch-history.log
    · 关窗口进托盘常驻，托盘菜单可打开/退出
    · 单实例：已经在运行时，再次双击只会把那个窗口（含收进托盘的）叫到前台，
      然后自己退出，不会出现第二个托盘图标/第二份日志
    · 深色主题、DPI 感知（按屏幕缩放原生渲染）

  这里是程序入口：先做单实例检查，再初始化 LCL、创建主窗体、跑消息循环。
  exe 里嵌了两份资源：ComPortWatch.res（工程资源：图标 + 清单）和 appicon.res
  （程序图标 MAINICON），由下面的两条 R 编译指令引入。 }

{$mode objfpc}{$H+}

uses
  Interfaces, Forms, Windows, MainUnit;

{$R *.res}
{$R appicon.res}

const
  { 单实例判定用的命名互斥体。Local\ 前缀表示"只在当前登录会话里唯一"：
    同一用户重复启动必然互斥，另一个用户/远程会话里可以各跑一个。 }
  cInstanceMutex = 'Local\ComPortWatch.SingleInstance';

  { 通知"已有实例"把窗口叫回来的注册消息。两个进程用同一个字符串，
    RegisterWindowMessage 会返回同一个 ID。 }
  cShowInstanceMessage = 'ComPortWatch.ShowInstance';

  { 消息发给哪个窗口：用 PortNotify 那个隐藏窗口的类名。
    主窗口的类名是 LCL 通用的 "Window"，按它找不到；按标题找又怕标题被改，
    而这个隐藏窗口的类名是我们自己注册的，最稳。 }
  cNotifyWindowClass = 'ComPortWatchNotify';

  { FPC 的 Windows 单元没带这两个，手工声明 }
  ASFW_ANY = DWORD($FFFFFFFF);

function AllowSetForegroundWindow(dwProcessId: DWORD): BOOL; stdcall;
  external 'user32.dll' name 'AllowSetForegroundWindow';

var
  Mutex: THandle;
  LastErr: DWORD;
  Wnd: HWND;
  MsgId: Cardinal;
  I: Integer;

begin
  Mutex := CreateMutex(nil, False, PChar(cInstanceMutex));
  LastErr := GetLastError;

  { CreateMutex 失败（包括权限不足）时无法保证"只跑一个"，宁可退出，
    也绝不启动第二个实例。 }
  if Mutex = 0 then
    Halt(0);

  if LastErr = ERROR_ALREADY_EXISTS then
  begin
    { 已经有实例在跑：把注册消息发给它，然后自己退出。
      最多等 3 秒，是为了覆盖"第一个实例刚启动、通知窗口还没建出来"的情况；
      正常（已在运行时）第一次 FindWindow 就命中，不会真的等。 }
    MsgId := RegisterWindowMessage(PChar(cShowInstanceMessage));
    Wnd := 0;
    for I := 1 to 30 do
    begin
      Wnd := FindWindowA(cNotifyWindowClass, nil);
      if Wnd <> 0 then
        Break;
      Sleep(100);
    end;
    if Wnd <> 0 then
    begin
      { 允许对方抢前台，否则 Windows 只会让任务栏按钮闪一下 }
      AllowSetForegroundWindow(ASFW_ANY);
      PostMessage(Wnd, MsgId, 0, 0);
    end;
    CloseHandle(Mutex);
    Halt(0);
  end;

  Application.Initialize;
  Application.CreateForm(TMainForm, MainForm);
  Application.Run;
  CloseHandle(Mutex);
end.

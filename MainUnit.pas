unit MainUnit;

{ ===========================================================================
  主窗口单元 —— 程序的全部界面逻辑都在这里
  ===========================================================================

  一、程序是做什么的
  ---------------------------------------------------------------------------
  一个"串口监视器"：列出本机当前所有的串口（COM），并在系统增加或移除串口
  时立刻得到通知、刷新列表、弹一条托盘气泡，同时把这次变化记进窗口下方的
  历史框和一个日志文件。每个串口行还会跟出当前打开它的进程（占用检测，
  见 PortOwners.pas 与 TPortOwnerScanThread）。

  二、界面上有哪几块（自上而下，布局全在 MainUnit.lfm 里）
  ---------------------------------------------------------------------------
    TitleLabel      大标题「端口 (COM 和 LPT)」
    SubLabel        一行说明
    Btn             立即刷新 按钮（手动触发一次读取）
    TreeBox         端口列表，TPaintBox 自绘（见 PortList.pas）
    HistoryLabel    历史区标题
    HistoryHost     历史框宿主，内嵌 RichEdit；新增行绿、移除行蓝
    StatusLabel     「共 N 个串口 · 新增 COM9 (时间)」
    LiveLabel       「事件驱动监听中 · 设备变更事件 N 次 · 兜底扫描 N 次」

  三、怎么知道串口变了（两条路，都不轮询）
  ---------------------------------------------------------------------------
  1) 主路：PortNotify.pas 建一个隐藏窗口，向系统注册 COM 端口类的设备通知，
     收到 WM_DEVICECHANGE 后做 250 ms 去抖，再回调本单元的 DoDeviceChange。
  2) 兜底：一个 30 秒的 TTimer（DoFallbackScan），只应付"设备树没变化但串口
     出现/消失"的虚拟串口；没有变化时不会重绘界面。

  两条路最后都走 RefreshPorts：重新枚举 → 和上一次的"签名"比较 → 只有真的变了
  才更新界面（RenderPorts）、写历史（AppendHistory）、弹气泡（ShowChangeBalloon）。

  占用检测是另一条独立的路：程序打开/关闭串口不会产生 WM_DEVICECHANGE，
  所以后台扫描线程每 5 秒读一次系统句柄表（QueryPortOwners），只更新列表
  行尾的占用者文字，不写历史、不弹气泡。

  四、托盘（关窗口不等于退出）
  ---------------------------------------------------------------------------
  点窗口的关闭按钮只是 Hide 到托盘，由 TTrayIcon 常驻；右键菜单「打开/退出」，
  左键单击也能把窗口叫回来。只有菜单里的「退出」或系统关机才真正结束进程。
  窗口在托盘里、最小化或被别的窗口盖住时，按全局热键 Alt+Win+S 也能把它唤到前台
  （RegisterHotKey 注册在 PortNotify 的隐藏窗口上，见 PortNotify.pas）。

  五、其它约定
  ---------------------------------------------------------------------------
  · DPI 感知：窗口按屏幕 DPI 用设备像素布局，见 NormalizeDesignScale 与
    AppTheme.US()；代码里的尺寸常量都是 96 dpi 的设计值。
  · 深色主题：标题栏调用 DWM 的深色属性；Memo 的滚动条和托盘菜单用 uxtheme
    的深色主题（EnableDarkControls / ThemeControlDark）。
  · 列表顺序按“端口出现顺序”而不是 COM 号：先出现的在前，新出现（含重插的）
    追加到末尾；最后新增的端口保持整行高亮，直到下一个新端口出现。
  · 语言/主题：中文 / English、深色 / 浅色，右上角标签和托盘菜单都能切；
    选择保存在 HKCU\Software\ComPortWatch（AppSettings.pas）。
  · 所有界面文本都是中文，与旧 Fresnel 版逐字一致。

  六、代码地图（按本文件的出现顺序）
  ---------------------------------------------------------------------------
    FormCreate/FormDestroy      启动装配、释放
    SetUpTray / ShowFromTray    托盘图标与"从托盘唤回"（第二实例、全局热键也走这里）
    AppendHistory / AppendToLog 历史：进文本框 + 落盘
    ClearHistoryPanelClick      「清除历史记录」按钮：清文本框 + 删日志文件
    ResolveLogFile/LoadHistoryTail  日志路径选择、启动回读
    DoStartupScroll/ScrollHistoryToEnd  让历史框停在最新一行
    ShowChangeBalloon           托盘气泡
    HighlightTimeout            取消新增行的高亮
    FormCloseQuery              关窗口 → 隐藏
    托盘菜单回调                 TrayClick / 打开 / 退出
    AppQueryEndSession          允许系统关机
    SystemUsesDarkMode          读注册表判断系统是否深色
    NormalizeDesignScale        .lfm 设计 PPI → 屏幕 PPI
    EnableDarkTitleBar          深色标题栏
    BtnClick / TreeBox*         按钮与列表的鼠标事件
    TakeSnapshot                枚举并生成"签名"字符串
    UpdateLive / DoDeviceChange / DoFallbackScan
    RefreshPorts                核心：比较、更新界面、记历史、弹气泡
    RenderPorts                 把结果画到列表并更新状态行
    ApplyOwnerScan             接收后台扫描结果并重画列表
    RenderRows                  用缓存的端口数据 + 占用结果重画列表

  七、版本变更记录（每次递增 cAppVersion 时在这里加一行，单行不换行）
  ---------------------------------------------------------------------------
  【2026-11-02】【1.0.0】【引入版本号并显示在标题栏，历史记录行加 ▲/▼ 方向箭头】
  【2026-11-08】【1.1.0】【新增串口占用检测：读系统句柄表，在每行后显示占用进程与 PID】
  【2026-11-08】【2.0.0】【版本号统一升到 2.x，串口占用检测并入 2.x 系列】
  【2026-11-08】【2.0.1】【修复启动无窗口：NtQueryObject 改为限时查询并跳过控制台句柄】
  【2026-11-08】【2.0.2】【安全与稳定性加固：单实例失败即退出、占用扫描移到后台线程、DLL 只从 System32 加载】
  【2026-11-09】【2.1.0】【历史框改单行不折行，窗口加宽并支持响应式布局】
  【2026-11-09】【2.1.1】【修复 COM5 被 scomm 占用却漏报（对象名尾部 NUL）】
  【2026-11-09】【2.2.0】【端口变化历史按类型着色：新增行绿色、移除行蓝色（RichEdit）】
  【2026-11-09】【2.2.1】【修复新增串口高亮误染下一行文字】
  【2026-11-10】【2.2.2】【修复历史行首字符颜色与整行不一致（显式设置字体/字号/颜色）】
  【2026-11-10】【2.2.3】【修复历史行首逐行漏色（行分隔统一用 #13）】
  【2026-11-16】【2.3.0】【新增全局快捷键 Win+N：托盘/最小化/被遮挡时唤回窗口】
  【2026-11-16】【2.3.1】【主程序注释增加版本变更记录，每次版本变更加一行】
  【2026-11-19】【2.3.2】【全局快捷键改为 Alt+Win+S（Win+N 在 Win11 下被系统占用）】
  【2026-12-07】【2.4.0】【端口列表按出现顺序排序，最新端口固定在末尾并保持高亮】
  【2026-12-07】【2.5.0】【新增中英文切换与深色/浅色两套主题，可保存选择】
  【2026-12-07】【2.6.0】【新增设置窗口：语言、主题、呼出快捷键均可配置并保存】
  【2026-12-07】【2.6.1】【语言/主题切换统一到设置窗口，主界面只保留设置按钮】
  【2026-12-07】【2.6.2】【设置窗口字体大小与主窗口一致】
  =========================================================================== }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, StdCtrls, ExtCtrls, Graphics, Menus,
  Dialogs, AppTheme, AppSettings, SettingsForm, PortList, PortNotify, PortEnum,
  PortOwners, HistoryView;

type
{ 主窗口：控件字段由 .lfm 按名字绑定，方法见上面"代码地图" }

  TPortOwnerResultEvent = procedure(aOwners: TStringList;
    aIncomplete: Boolean) of object;

  { 占用扫描线程：QueryPortOwners 要读全系统句柄表，个别驱动查询会慢。
    放到后台线程后，窗口、按钮和托盘不会被扫描拖住；结果用 Synchronize
    回到主线程更新界面。 }
  TPortOwnerScanThread = class(TThread)
  private
    FOnResult: TPortOwnerResultEvent;
    FOwners: TStringList;
    FIncomplete: Boolean;
    procedure Deliver;
  protected
    procedure Execute; override;
  public
    constructor Create(aOnResult: TPortOwnerResultEvent);
  end;

  { TMainForm }

  TMainForm = class(TForm)
    HistoryLabel: TLabel;
    HistoryHost: TPanel;
    ClearHistoryPanel: TPanel;
    TitleLabel: TLabel;
    SubLabel: TLabel;
    Btn: TPanel;
    TreeBox: TPaintBox;
    StatusLabel: TLabel;
    LiveLabel: TLabel;
    TrayIcon: TTrayIcon;
    TrayMenu: TPopupMenu;
    OpenItem: TMenuItem;
    ExitItem: TMenuItem;
    { 右上角只保留一个「设置」入口；语言、主题、快捷键都在设置窗口里 }
    SettingsLabel: TLabel;
    { 托盘菜单里的设置项 }
    SettingsItem: TMenuItem;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    { 点关闭按钮只隐藏窗口，程序留在托盘继续跑 }
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure BtnClick(Sender: TObject);
    { 清空历史：文本框和日志文件一起清，见实现里的说明 }
    procedure ClearHistoryPanelClick(Sender: TObject);
    procedure TrayClick(Sender: TObject);
    procedure OpenItemClick(Sender: TObject);
    procedure ExitItemClick(Sender: TObject);
    { 右上角设置入口 }
    procedure SettingsLabelClick(Sender: TObject);
    procedure SettingsItemClick(Sender: TObject);
    procedure OpenSettings;
    function ApplySettingsFromDialog(aLanguage: TLanguage; aTheme: TThemeKind;
      aModifiers, aVK: Cardinal; const aHotkeyText: string): Boolean;
    procedure TreeBoxPaint(Sender: TObject);
    procedure TreeBoxMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure TreeBoxMouseWheel(Sender: TObject; Shift: TShiftState;
      WheelDelta: Integer; MousePos: TPoint; var Handled: Boolean);
  private
    FPorts: TPortList;
    FHistory: THistoryView;
    Notifier: TPortNotifier;
    FallbackTimer: TTimer;
    { 几秒后清掉"新增端口"那行的高亮 }
    FHighlightTimer: TTimer;
    FSnapshot: string;         // 当前界面上的端口签名（COM1=名字#13…），用来判断变没变
    FPortNames: TStringList;   // 当前界面上的端口名，做差集用
    { 端口的“出现顺序”：先出现的在前，后出现的追加到末尾（与 COM 号无关）。
      端口拔掉后从这里删掉，重插时重新排到末尾，所以最新出现的端口总在列表最后。 }
    FPortOrder: TStringList;
    { 最后一次新增的端口：它的行高亮一直保留，直到下一个新端口出现 }
    FLastAddedPort: string;
    { 占用检测：端口→占用者文本（COM3=chrome.exe (PID 1234)），由后台
      扫描线程刷新；占用变化不影响 FSnapshot，也不写历史/弹气泡 }
    FOwners: TStringList;
    FOwnerSignature: string;
    { 当前端口数据（PortName=FriendlyName），占用刷新时据此重绘，不重新枚举 }
    FCurrentPorts: TStringList;
    FOwnerThread: TPortOwnerScanThread;
    { 窗体正在销毁：扫描线程的结果不再回主线程 }
    FShuttingDown: Boolean;
    FLastDiff: string;
    FLastChange: string;
    { 本次检测到的变化的文字内容；为空表示没变化，也就不弹气泡 }
    FChangeText: string;
    FFallbackScans: Integer;
    { .lfm 里设计的客户区尺寸，已换算成屏幕像素 }
    FDesignClientW: Integer;
    FDesignClientH: Integer;
    { 响应式布局的基准：窗口放大时把多出来的宽/高分给两个文本框 }
    FBaseClientW: Integer;
    FBaseClientH: Integer;
    FBaseTreeW: Integer;
    FBaseTreeH: Integer;
    FBaseHistoryW: Integer;
    FBaseHistoryH: Integer;
    FBaseHistoryTop: Integer;
    FBaseHistoryLabelTop: Integer;
    FBaseClearTop: Integer;
    FBaseClearLeft: Integer;
    FBaseStatusTop: Integer;
    FBaseLiveTop: Integer;
    { 历史日志文件的完整路径；空串表示没有可写位置 }
    FLogFile: string;
    { 一次性定时器：等窗口建好后把历史框滚到最新 }
    FStartupScrollTimer: TTimer;
    { 只有托盘菜单「退出」和系统关机才置位；平时关窗口都会被拦下来隐藏 }
    FQuitting: Boolean;
    { 窗口拉伸/最大化：两个文本框跟着变大，状态行跟着底部走 }
    procedure FormResize(Sender: TObject);
    procedure SetUpTray;
    procedure ShowFromTray;
    { 语言/主题：设置并保存到 HKCU，然后刷新界面 }
    procedure SetLanguage(aLang: TLanguage);
    procedure SetTheme(aTheme: TThemeKind);
    { 刷新所有静态文本、菜单项和动态状态行 }
    procedure ApplyLanguage;
    { 按当前主题重设窗口、控件、标题栏、历史框和列表的颜色 }
    procedure ApplyTheme;
    procedure ApplyTitleBarTheme;
    { 状态行「共 N 个串口 · …」的文字；RenderPorts 和语言切换都会调用 }
    procedure UpdateStatusText;
    { 追加一条变化：进历史框，同时写日志文件 }
    procedure AppendHistory(const aKind, aText: string);
    { 决定日志文件放哪：优先 exe 所在目录 }
    function ResolveLogFile: string;
    { 启动时把日志最后若干行读回历史框，重启后还能看到之前的变化 }
    procedure LoadHistoryTail;
    procedure AppendToLog(const aLine: string);
    { 等窗口真正建好后把历史框滚到最新一行 }
    procedure DoStartupScroll(Sender: TObject);
    procedure ScrollHistoryToEnd;
    { 弹一条系统托盘气泡，说明刚发生了什么变化 }
    procedure ShowChangeBalloon;
    procedure HighlightTimeout(Sender: TObject);
    procedure AppQueryEndSession(var Cancel: Boolean);
    { 告诉 DWM 这个窗口是深色的，标题栏才会画成深底白字。不声明的话，在深色
      桌面上活动时会用浅色主题的文字色，也就是深色栏上的黑字，几乎看不见 }
    procedure NormalizeDesignScale;
    procedure EnableDarkTitleBar;
    procedure DoDeviceChange;
    procedure DoFallbackScan(Sender: TObject);
    { 重新读一遍端口；没变化就不动界面（aForce 为真时强制刷新） }
    procedure RefreshPorts(aForce: Boolean);
    { 把当前端口名同步进 FPortOrder：拔掉的删掉，新出现的追加到末尾 }
    procedure SyncPortOrder(aNames: TStrings);
    { 按 FPortOrder 的出现顺序重排枚举结果（稳定插入排序） }
    procedure SortPortsByOrder(aPorts: TList);
    { 只把最后新增的端口设为高亮（10 秒倒计时结束后用） }
    procedure SetLastHighlight;
    function TakeSnapshot(out aPorts: TList): string;
    procedure RenderPorts(aPorts: TList);
    { 用缓存的端口数据 + 最新占用结果重画列表 }
    procedure RenderRows;
    { 后台扫描线程把最新结果交回来；只有显示文本变化时才重画 }
    procedure ApplyOwnerScan(aOwners: TStringList; aIncomplete: Boolean);
    procedure UpdateLive;
  public
  end;

var
  MainForm: TMainForm;

implementation

uses
  Windows, Registry;

{$R *.lfm}


{ 深色标题栏的属性号：Windows 10 1809-1909 用 19，更新的系统用 20 }
const
  cDarkTitleBarAttr    = 20;
  cDarkTitleBarAttrOld = 19;
  { Windows 11：自定义标题栏/文字颜色（35=标题栏，36=文字） }
  cCaptionColorAttr    = 35;
  cTextColorAttr       = 36;
  { LoadLibraryEx：只从 System32 搜索，避免应用目录里的同名 DLL 被加载 }
  cLoadLibrarySearchSystem32 = $00000800;

type
  TDwmSetWindowAttribute = function(aHandle: HWND; aAttribute: DWORD;
    aData: Pointer; aSize: DWORD): LongInt; stdcall;

{ 动态加载 dwmapi.dll。静态导入会让加载器先搜索应用目录，本程序又常以
  管理员运行、目录可能可写，存在 DLL 劫持风险；这里固定从 System32 取。 }
function SetDwmWindowAttribute(aHandle: HWND; aAttribute: DWORD;
  aData: Pointer; aSize: DWORD): LongInt;
var
  lib: HMODULE;
  fn: TDwmSetWindowAttribute;
begin
  Result := -2147467259;  // E_FAIL
  lib := LoadLibraryExW('dwmapi.dll', 0, cLoadLibrarySearchSystem32);
  if lib = 0 then
    Exit;
  fn := TDwmSetWindowAttribute(GetProcAddress(lib, 'DwmSetWindowAttribute'));
  if Assigned(fn) then
    Result := fn(aHandle, aAttribute, aData, aSize);
end;

const
  { 兜底扫描间隔。正常路径是事件驱动，这里只补"设备树没变化但串口出现"的情况 }
  cFallbackInterval = 30000;

  { 新增端口那一行保持高亮的时长（毫秒） }
  cHighlightMs = 10000;

  { 占用检测的扫描间隔：占用变化不产生设备变更消息，只能定时查。
     扫描经过 File 类型 + 字符设备两层过滤，正常一次约 60 ms；放到后台
     线程是为了让个别慢驱动/挂起查询不影响窗口。 }
  cOwnerScanInterval = 5000;

  { 程序版本号：显示在窗口标题末尾（FormCreate 里拼上去）。
    这是唯一的版本来源，升级时只改这一处。 }
  cAppVersion = '2.6.2';

  { 全局呼出热键：默认 Alt+Win+S，可在「设置」窗口修改并保存到 AppSettings
    （GHotkeyModifiers / GHotkeyVK / GHotkeyText）。注册在 PortNotify 的隐藏
    窗口上，窗口收进托盘、最小化或被别的窗口盖住时都能按。若组合键已被系统/
    别的程序占用，注册会失败，LiveLabel 和设置窗口都会提示换一个。 }

{ TPortOwnerScanThread }

constructor TPortOwnerScanThread.Create(aOnResult: TPortOwnerResultEvent);
begin
  inherited Create(True);        { 挂起创建，设置好回调后再由主线程 Start }
  FOnResult := aOnResult;
  FreeOnTerminate := False;      { FormDestroy 不等待、不释放，避免卡住退出 }
end;

procedure TPortOwnerScanThread.Deliver;
begin
  try
    if Assigned(FOnResult) then
      FOnResult(FOwners, FIncomplete);
  finally
    FreeAndNil(FOwners);
  end;
end;

procedure TPortOwnerScanThread.Execute;
var
  owners: TStringList;
  incomplete: Boolean;
  i: Integer;
begin
  while not Terminated do
  begin
    owners := nil;
    incomplete := False;
    try
      owners := QueryPortOwners(incomplete);
    except
      owners := nil;             { 扫描失败：下一轮再试 }
    end;

    if Terminated then
    begin
      owners.Free;
      Break;
    end;

    if owners <> nil then
    begin
      FOwners := owners;
      FIncomplete := incomplete;
      try
        Synchronize(@Deliver);   { 回主线程更新界面 }
      except
        FreeAndNil(FOwners);
      end;
    end;

    { 5 秒间隔分成 20 片，退出时最多等 250 ms }
    for i := 1 to (cOwnerScanInterval div 250) do
    begin
      if Terminated then
        Break;
      Sleep(250);
    end;
  end;
end;


{ 让 uxtheme 用深色 / 浅色绘制标准控件 }
procedure SetAppThemeMode(aDark: Boolean); forward;
procedure EnableDarkControls; forward;
procedure ThemeControlDark(aHandle: HWND); forward;
procedure ThemeControlLight(aHandle: HWND); forward;

{ 主窗口：控件字段由 .lfm 按名字绑定，方法见上面"代码地图" }

procedure TMainForm.FormCreate(Sender: TObject);
begin
  { 先读回上次的语言/主题，再设置标题和界面文本。 }
  LoadSettings;

  { 标题栏末尾带上版本号。放在最前面：托盘提示（SetUpTray 里取 Caption）、
    任务栏、Alt+Tab 用的都是这个 Caption，一处改完全都带上。 }
  Caption := L('串口监视 — 端口 (COM 和 LPT)',
    'ComPortWatch — Ports (COM & LPT)') + ' v' + cAppVersion;

  { 程序是 DPI 感知的，所以一切都按设备像素排布。
    客户区大小直接取 .lfm 里的设计值（在 IDE 里拉大窗体就会生效）：
    先记住设计值 → 按"屏幕 PPI / 设计 PPI"把整个布局换算到屏幕 →
    等窗口建出来之后再应用一次。原因是窗口还不存在时，LCL 推算非客户区
    （边框）会算错，直接用流进来的尺寸窗口会变形。 }
  EnableDarkControls;
  FDesignClientW := ClientWidth;
  FDesignClientH := ClientHeight;
  InitUiScale(Screen.PixelsPerInch);
  NormalizeDesignScale;

  HandleNeeded;
  EnableDarkTitleBar;
  ClientWidth := FDesignClientW;
  ClientHeight := FDesignClientH;

  { 记录响应式布局的基准。最大化/拉伸时把新增宽度给两个文本框，新增高度
    一半给端口列表、一半给历史框；不允许缩到基准以下。 }
  FBaseClientW := ClientWidth;
  FBaseClientH := ClientHeight;
  FBaseTreeW := TreeBox.Width;
  FBaseTreeH := TreeBox.Height;
  FBaseHistoryW := HistoryHost.Width;
  FBaseHistoryH := HistoryHost.Height;
  FBaseHistoryTop := HistoryHost.Top;
  FBaseHistoryLabelTop := HistoryLabel.Top;
  FBaseClearTop := ClearHistoryPanel.Top;
  FBaseClearLeft := ClearHistoryPanel.Left;
  FBaseStatusTop := StatusLabel.Top;
  FBaseLiveTop := LiveLabel.Top;

  { 历史框是 RichEdit 子窗口，按行着色；必须在 LoadHistoryTail 之前建好 }
  FHistory := THistoryView.Create(HistoryHost);

  Constraints.MinWidth := Width;
  Constraints.MinHeight := Height;
  OnResize := @FormResize;

  FPorts := TPortList.Create;

  FPortNames := TStringList.Create;
  FPortNames.CaseSensitive := False;
  FPortOrder := TStringList.Create;
  FPortOrder.CaseSensitive := False;
  FLastAddedPort := '';
  FSnapshot := '';
  FLastChange := '';
  FFallbackScans := 0;

  { 占用检测的缓存与当前端口数据；必须在第一次 RefreshPorts 之前建好 }
  FCurrentPorts := TStringList.Create;
  FCurrentPorts.CaseSensitive := False;
  FCurrentPorts.NameValueSeparator := '=';
  FOwners := TStringList.Create;
  FOwners.CaseSensitive := False;
  FOwners.NameValueSeparator := '=';
  FOwnerSignature := '';
  FShuttingDown := False;

  { 先读一次，作为初始状态 }
  RefreshPorts(True);

  { 占用检测放到后台线程：窗口先显示，扫描不阻塞 UI。
    线程启动后立即扫一次，之后每 5 秒一次；结果 Synchronize 回主线程。 }
  FOwnerThread := TPortOwnerScanThread.Create(@ApplyOwnerScan);
  FOwnerThread.Start;

  { 主路：注册设备变更通知（WM_DEVICECHANGE），有变化时回调 DoDeviceChange }
  Notifier := TPortNotifier.Create;
  Notifier.OnChange := @DoDeviceChange;
  { 单实例：第二个实例启动时通过通知窗口发来"叫回来"的消息，直接复用托盘唤回 }
  Notifier.OnShowRequest := @ShowFromTray;
  { 全局热键：窗口在托盘/最小化/被遮挡时按 Alt+Win+S 唤到前台；失败只影响唤回，
    状态会显示在底部的监听行里（见 UpdateLive） }
  Notifier.OnHotkey := @ShowFromTray;
  Notifier.EnableHotkey(GHotkeyModifiers, GHotkeyVK);
  Notifier.Start;

  { 兜底：30 秒一次的慢扫描，只应付"设备树没变化"的虚拟串口 }
  FallbackTimer := TTimer.Create(Self);
  FallbackTimer.Interval := cFallbackInterval;
  FallbackTimer.OnTimer := @DoFallbackScan;
  FallbackTimer.Enabled := True;

  { 新增行的高亮倒计时，默认 10 秒后自动取消 }
  FHighlightTimer := TTimer.Create(Self);
  FHighlightTimer.Interval := cHighlightMs;
  FHighlightTimer.OnTimer := @HighlightTimeout;
  FHighlightTimer.Enabled := False;

  UpdateLive;

  { 历史记录：窗口里的文本框 + 只追加的日志文件 }
  FLogFile := ResolveLogFile;
  LoadHistoryTail;
  { 此刻 Memo 的窗口还没建出来，现在要求滚动会被丢掉；等窗体起来后再来一次 }
  FStartupScrollTimer := TTimer.Create(Self);
  FStartupScrollTimer.Interval := 100;
  FStartupScrollTimer.OnTimer := @DoStartupScroll;
  FStartupScrollTimer.Enabled := True;

  { 托盘图标与右键菜单；同时挂上"系统关机时允许关窗"的回调 }
  Application.AddOnQueryEndSessionHandler(@AppQueryEndSession);
  SetUpTray;

  { 按当前语言/主题刷新静态文本与颜色（此时窗口、历史框、列表都已创建） }
  ApplyTheme;
  ApplyLanguage;
end;

{ 释放：摘掉关机回调、隐藏托盘图标、停掉两个定时器、释放通知器与列表 }
procedure TMainForm.FormDestroy(Sender: TObject);
begin
  Application.RemoveOnQueryEndSessionHandler(@AppQueryEndSession);
  if TrayIcon <> nil then
    TrayIcon.Visible := False;
  if FallbackTimer <> nil then
  begin
    FallbackTimer.Enabled := False;
    FreeAndNil(FallbackTimer);
  end;
  if FHighlightTimer <> nil then
  begin
    FHighlightTimer.Enabled := False;
    FreeAndNil(FHighlightTimer);
  end;
  { 后台扫描线程只通知停止，不等待、不 Free：它可能正卡在系统调用里，
    等它会让“退出”无响应；进程结束时由系统清理这个线程对象。 }
  FShuttingDown := True;
  if FOwnerThread <> nil then
  begin
    FOwnerThread.Terminate;
    FOwnerThread := nil;
  end;
  FreeAndNil(FHistory);
  FreeAndNil(Notifier);
  FreeAndNil(FPortOrder);
  FreeAndNil(FPortNames);
  FreeAndNil(FCurrentPorts);
  FreeAndNil(FOwners);
  FreeAndNil(FPorts);
end;

{ 装上托盘图标（从 exe 资源里取），并让它常驻 }
procedure TMainForm.SetUpTray;
begin
  { 窗体创建期间 Application.Icon 还是空的，所以直接从 exe 的 MAINICON 资源
    里读图标（见 appicon.rc / app-icon.ico）；同一个图标随后也交给标题栏用 }
  if (Application.Icon <> nil) and (Application.Icon.Handle <> 0) then
    TrayIcon.Icon.Assign(Application.Icon)
  else
  begin
    try
      TrayIcon.Icon.LoadFromResourceName(HInstance, 'MAINICON');
    except
      { 这个构建里没有图标资源：托盘就留空图标 }
    end;
    if TrayIcon.Icon.Handle <> 0 then
    begin
      Application.Icon.Assign(TrayIcon.Icon);
      Icon.Assign(TrayIcon.Icon);
    end;
  end;
  TrayIcon.Hint := Caption;
  TrayIcon.Visible := True;
end;

{ ---- 语言与主题 ---- }

procedure TMainForm.SetLanguage(aLang: TLanguage);
begin
  if GLanguage = aLang then
    Exit;
  GLanguage := aLang;
  SaveSettings;
  ApplyLanguage;
end;

procedure TMainForm.SetTheme(aTheme: TThemeKind);
begin
  if GTheme = aTheme then
    Exit;
  GTheme := aTheme;
  SaveSettings;
  ApplyTheme;
end;

procedure TMainForm.SettingsLabelClick(Sender: TObject);
begin
  if Sender = nil then ;
  OpenSettings;
end;

procedure TMainForm.SettingsItemClick(Sender: TObject);
begin
  if Sender = nil then ;
  OpenSettings;
end;

{ 打开设置窗口。窗口打开期间先注销全局热键，否则用户想录制当前组合键时
  会被这个热键先截走。设置成功后在窗口关闭时重新注册新组合键。 }
procedure TMainForm.OpenSettings;
var
  dlg: TSettingsForm;
  oldMods, oldVK: Cardinal;
  oldText: string;
  ok: Boolean;
begin
  oldMods := GHotkeyModifiers;
  oldVK := GHotkeyVK;
  oldText := GHotkeyText;
  Notifier.DisableHotkey;
  ok := False;
  dlg := TSettingsForm.Create(Self);
  try
    dlg.SetCurrent(GLanguage, GTheme, GHotkeyModifiers, GHotkeyVK, GHotkeyText);
    dlg.OnApply := @ApplySettingsFromDialog;
    ok := dlg.ShowModal = mrOk;
  finally
    dlg.Free;
  end;

  if ok then
  begin
    { ApplySettingsFromDialog 已经验证并保存了新值，这里正式注册 }
    if not Notifier.EnableHotkey(GHotkeyModifiers, GHotkeyVK) then
    begin
      GHotkeyModifiers := oldMods;
      GHotkeyVK := oldVK;
      GHotkeyText := oldText;
      SaveSettings;
      Notifier.EnableHotkey(oldMods, oldVK);
      UpdateLive;
      MessageDlg(L('快捷键注册失败', 'Hotkey unavailable'),
        Format(L('无法注册 %s，可能已被其他程序占用。',
          'Could not register %s; it may be in use by another program.'),
          [oldText]), mtWarning, [mbOK], 0);
    end
    else
      { 注册成功后刷新底部监听行，否则可能还显示“被占用” }
      UpdateLive;
  end
  else
    Notifier.EnableHotkey(oldMods, oldVK);
end;

{ 设置窗口点「确定」时调用：先验证快捷键能注册，再保存语言/主题/热键。
  验证完把热键重新注销，让对话框在用户继续操作时不会拦截按键。 }
function TMainForm.ApplySettingsFromDialog(aLanguage: TLanguage;
  aTheme: TThemeKind; aModifiers, aVK: Cardinal;
  const aHotkeyText: string): Boolean;
begin
  Notifier.DisableHotkey;
  if not Notifier.EnableHotkey(aModifiers, aVK) then
  begin
    MessageDlg(L('快捷键注册失败', 'Hotkey unavailable'),
      Format(L('无法注册 %s，可能已被其他程序占用。请换一个组合键。',
        'Could not register %s; it may be in use by another program. Choose another combination.'),
        [aHotkeyText]), mtWarning, [mbOK], 0);
    Result := False;
    Exit;
  end;
  Notifier.DisableHotkey;

  GHotkeyModifiers := aModifiers;
  GHotkeyVK := aVK;
  GHotkeyText := aHotkeyText;
  GLanguage := aLanguage;
  GTheme := aTheme;
  SaveSettings;

  ApplyTheme;
  ApplyLanguage;
  Result := True;
end;

{ 刷新所有静态文本、菜单项、标题和动态状态行。历史框里已经写好的行不重译，
  只有新写入的行使用当前语言。 }
procedure TMainForm.ApplyLanguage;
begin
  Caption := L('串口监视 — 端口 (COM 和 LPT)',
    'ComPortWatch — Ports (COM & LPT)') + ' v' + cAppVersion;

  TitleLabel.Caption := L('端口 (COM 和 LPT)', 'Ports (COM && LPT)');
  SubLabel.Caption := L(
    '列出当前存在的串口，由系统的设备变更消息驱动更新。',
    'Lists the serial ports that exist now; updates are driven by device-change messages.');
  Btn.Caption := L('立即刷新', 'Refresh');
  HistoryLabel.Caption := L('端口变化历史：', 'Port change history:');
  ClearHistoryPanel.Caption := L('清除历史记录', 'Clear history');
  SettingsLabel.Caption := L('设置', 'Settings');
  SettingsLabel.AutoSize := True;
  FormResize(nil);

  OpenItem.Caption := L('打开(&O)', 'Open(&O)');
  ExitItem.Caption := L('退出(&X)', 'Exit(&X)');
  SettingsItem.Caption := L('设置(&S)', 'Settings(&S)');

  TrayIcon.Hint := Caption;

  UpdateStatusText;
  RenderRows;
  UpdateLive;
end;

{ 按当前主题重设所有颜色，并重新绘制列表和历史框。 }
procedure TMainForm.ApplyTheme;
begin
  { uxtheme 的全局首选模式：深色 / 浅色。老系统没有这个导出，自动忽略。 }
  SetAppThemeMode(GTheme = themeDark);

  Color := ThemeBodyBg;

  TitleLabel.Font.Color := ThemeText;
  SubLabel.Font.Color := ThemeText;
  HistoryLabel.Font.Color := ThemeText;
  StatusLabel.Font.Color := ThemeText;
  LiveLabel.Font.Color := ThemeText;
  SettingsLabel.Font.Color := ThemeText;

  Btn.Font.Color := ThemeText;
  Btn.Color := ThemeBtnBg;
  ClearHistoryPanel.Font.Color := ThemeText;
  ClearHistoryPanel.Color := ThemeBtnBg;

  TreeBox.Font.Color := ThemeText;
  HistoryHost.Color := ThemeCardBg;
  HistoryHost.Font.Color := ThemeText;

  if FHistory <> nil then
  begin
    FHistory.ApplyTheme;
    if GTheme = themeDark then
      ThemeControlDark(FHistory.Handle)
    else
      ThemeControlLight(FHistory.Handle);
  end;

  if (TrayMenu <> nil) and (TrayMenu.Handle <> 0) then
  begin
    if GTheme = themeDark then
      ThemeControlDark(TrayMenu.Handle)
    else
      ThemeControlLight(TrayMenu.Handle);
  end;

  ApplyTitleBarTheme;
  RenderRows;
end;

{ 深色主题 → 深色标题栏；浅色主题 → 浅色标题栏。 }
procedure TMainForm.ApplyTitleBarTheme;
var
  darkOn: LongBool;
  captionColor, textColor: COLORREF;
begin
  darkOn := GTheme = themeDark;
  if SetDwmWindowAttribute(Handle, cDarkTitleBarAttr, @darkOn,
       SizeOf(darkOn)) <> 0 then
    SetDwmWindowAttribute(Handle, cDarkTitleBarAttrOld, @darkOn,
      SizeOf(darkOn));

  { 只把 DWMWA_USE_IMMERSIVE_DARK_MODE 设成 False 会跟随系统主题：系统是深色时
    标题栏仍然深色。Windows 11 上再显式指定标题栏/文字颜色，浅色主题才能真的
    变成浅色；深色主题也用窗口底色，和界面连成一体。旧系统不支持这两个属性，
    调用失败就保持系统默认。 }
  if darkOn then
  begin
    captionColor := COLORREF(cBodyBg);
    textColor := COLORREF(cText);
  end
  else
  begin
    captionColor := COLORREF(cBodyBgLight);
    textColor := COLORREF(cTextLight);
  end;
  SetDwmWindowAttribute(Handle, cCaptionColorAttr, @captionColor,
    SizeOf(captionColor));
  SetDwmWindowAttribute(Handle, cTextColorAttr, @textColor,
    SizeOf(textColor));

  { 设置属性后刷新非客户区，否则 DWM 可能继续用旧标题栏颜色 }
  SetWindowPos(Handle, 0, 0, 0, 0, 0,
    SWP_NOMOVE or SWP_NOSIZE or SWP_NOZORDER or SWP_FRAMECHANGED);
end;

{ 状态行「共 N 个串口 · …」的文字；语言切换时直接重算，不必重新枚举。 }
procedure TMainForm.UpdateStatusText;
begin
  if StatusLabel = nil then
    Exit;
  if FLastDiff <> '' then
    StatusLabel.Caption := Format(
      L('共 %d 个串口 · %s  (%s)', '%d ports · %s  (%s)'),
      [FCurrentPorts.Count, FLastDiff, FormatDateTime('hh:nn:ss', Now)])
  else
    StatusLabel.Caption := Format(
      L('共 %d 个串口 · 初始读取 (%s)', '%d ports · initial read (%s)'),
      [FCurrentPorts.Count, FormatDateTime('hh:nn:ss', Now)]);
end;

{ 记录一次变化：往历史框追加一行，格式是【时间】【▲ 新增 / ▼ 移除】【端口内容】，
  同时把同样一行写进日志文件。内部 aKind 仍用中文标识，显示/写盘时按当前语言。 }
procedure TMainForm.AppendHistory(const aKind, aText: string);
var
  line, kind: string;
  histKind: THistoryKind;
begin
  { 内部仍用中文标识判断方向；显示/写盘时按当前语言 }
  if aKind = '新增' then
    kind := L('▲ 新增', '▲ Added')
  else if aKind = '移除' then
    kind := L('▼ 移除', '▼ Removed')
  else
    kind := aKind;
  line := Format('【%s】【%s】【%s】',
    [FormatDateTime('yyyy-mm-dd hh:nn:ss', Now), kind, aText]);
  if FHistory <> nil then
  begin
    { 新增行绿色、移除行蓝色；HistoryView 内部只保留最近 500 行并滚到最新 }
    if aKind = '新增' then
      histKind := hkAdd
    else if aKind = '移除' then
      histKind := hkRemove
    else
      histKind := hkOther;
    FHistory.AddLine(line, histKind);
  end;
  AppendToLog(line);
end;

procedure TMainForm.AppendToLog(const aLine: string);
const
  cBom: array[0..2] of AnsiChar = #$EF#$BB#$BF;   // UTF-8 BOM，记事本打开中文不乱码
var
  fs: TFileStream;
  bytes: AnsiString;
begin
  if FLogFile = '' then
    Exit;
  try
    if FileExists(FLogFile) then
      fs := TFileStream.Create(FLogFile, fmOpenWrite or fmShareDenyNone)
    else
    begin
      fs := TFileStream.Create(FLogFile, fmCreate);
      fs.WriteBuffer(cBom, SizeOf(cBom));
    end;
    try
      fs.Seek(0, soEnd);
      bytes := aLine + LineEnding;
      if bytes <> '' then
        fs.WriteBuffer(bytes[1], Length(bytes));
    finally
      fs.Free;
    end;
  except
    { 日志写不进去也绝不能影响界面 }
  end;
end;

function TMainForm.ResolveLogFile: string;
var
  candidate, appDir, probe: string;
  fs: TFileStream;
begin
  { exe 所在目录可写就放那儿；装到 Program Files 之类的地方写不了，就退到
    用户数据目录 %LOCALAPPDATA%\ComPortWatch\ }
  candidate := ExtractFilePath(ParamStr(0)) + 'ComPortWatch-history.log';
  { 用"建一个临时文件再删掉"的方式探测可写性，这样光是启动程序不会留下空日志 }
  probe := candidate + '.tmp';
  try
    fs := TFileStream.Create(probe, fmCreate);
    fs.Free;
    SysUtils.DeleteFile(probe);
    Result := candidate;
    Exit;
  except
    { 这里写不了，往下走用用户目录 }
  end;
  appDir := SysUtils.GetEnvironmentVariable('LOCALAPPDATA');
  if appDir = '' then
    appDir := GetTempDir(False);
  appDir := IncludeTrailingPathDelimiter(appDir) + 'ComPortWatch';
  ForceDirectories(appDir);
  Result := IncludeTrailingPathDelimiter(appDir) + 'ComPortWatch-history.log';
end;

procedure TMainForm.LoadHistoryTail;
const
  cKeep = 200;
var
  sl: TStringList;
  first: Integer;
begin
  if (FHistory = nil) or (FLogFile = '') or (not FileExists(FLogFile)) then
    Exit;
  sl := TStringList.Create;
  try
    try
      sl.LoadFromFile(FLogFile);
    except
      Exit;
    end;
    if sl.Count > 0 then
      sl[0] := StringReplace(sl[0], #$EF#$BB#$BF, '', []);
    first := 0;
    if sl.Count > cKeep then
      first := sl.Count - cKeep;
    FHistory.SetLines(sl, first);
    ScrollHistoryToEnd;
  finally
    sl.Free;
  end;
end;

{ 清空历史：窗口里的文本框和磁盘上的日志文件一起清掉。
  只清文本框是不够的——下次启动时 LoadHistoryTail 会把日志里的旧记录读回来，
  等于没清；所以必须连文件一起删（下次真发生一次变化时，AppendToLog 会重建
  文件并重新写 UTF-8 BOM）。删了就找不回来，所以先弹一句确认。 }
procedure TMainForm.ClearHistoryPanelClick(Sender: TObject);
begin
  if FHistory = nil then
    Exit;
  { 用 QuestionDlg 而不是 MessageDlg：LCL 没有加载语言包，MessageDlg 会显示
    英文的 Yes/No；这里直接给出中文按钮，并把「取消」设为默认（回车不会误删） }
  if QuestionDlg(L('清除历史记录', 'Clear history'),
    L('窗口里的历史记录和日志文件会被一起清空，且无法恢复。确定要继续吗？',
      'The history in the window and the log file will be deleted permanently. Continue?'),
    mtConfirmation, [mrYes, L('清除', 'Clear'), mrNo, L('取消', 'Cancel'),
      'IsDefault'], 0) <> mrYes then
    Exit;

  FHistory.Clear;

  if FLogFile <> '' then
    try
      if FileExists(FLogFile) then
        SysUtils.DeleteFile(FLogFile);
    except
      { 删不掉也不能让界面崩：下次变化会继续往原文件追加 }
    end;
end;

{ 让 Windows 把标准控件（历史框的滚动条、托盘右键菜单）按当前主题绘制。
  uxtheme 只按序号导出这个函数，取不到就跳过——老系统保持默认外观，不影响功能。 }
procedure SetAppThemeMode(aDark: Boolean);
type
  TSetPreferredAppMode = function(aMode: Integer): Integer; stdcall;
var
  lib: THandle;
  setMode: TSetPreferredAppMode;
begin
  lib := LoadLibraryExW('uxtheme.dll', 0, cLoadLibrarySearchSystem32);
  if lib = 0 then
    Exit;
  setMode := TSetPreferredAppMode(GetProcAddress(lib, PChar(135)));
  if Assigned(setMode) then
  begin
    if aDark then
      setMode(2)   { 2 = ForceDark }
    else
      setMode(3);  { 3 = ForceLight }
  end;
end;

{ 默认深色模式（initialization 里先设置，FormCreate 再按保存的主题调整） }
procedure EnableDarkControls;
begin
  SetAppThemeMode(True);
end;

{ 把单个控件切到"深色主题"变体。只设全局首选模式还不够：编辑框的滚动条必须
  按窗口单独上主题，否则还是浅色的。 }
procedure ThemeControlDark(aHandle: HWND);
type
  TSetWindowTheme = function(aWnd: HWND; aSubAppName, aSubIdList: PWideChar):
    HRESULT; stdcall;
  TAllowDarkModeForWindow = function(aWnd: HWND; aAllow: BOOL): BOOL; stdcall;
var
  lib: THandle;
  allow: TAllowDarkModeForWindow;
  setTheme: TSetWindowTheme;
begin
  if aHandle = 0 then
    Exit;
  lib := LoadLibraryExW('uxtheme.dll', 0, cLoadLibrarySearchSystem32);
  if lib = 0 then
    Exit;
  allow := TAllowDarkModeForWindow(GetProcAddress(lib, PChar(133)));
  if Assigned(allow) then
    allow(aHandle, True);
  setTheme := TSetWindowTheme(GetProcAddress(lib, 'SetWindowTheme'));
  if Assigned(setTheme) then
    setTheme(aHandle, 'DarkMode_Explorer', nil);
end;

{ 把单个控件恢复成系统浅色主题（在深色主题之后切回浅色时用）。 }
procedure ThemeControlLight(aHandle: HWND);
type
  TSetWindowTheme = function(aWnd: HWND; aSubAppName, aSubIdList: PWideChar):
    HRESULT; stdcall;
  TAllowDarkModeForWindow = function(aWnd: HWND; aAllow: BOOL): BOOL; stdcall;
var
  lib: THandle;
  allow: TAllowDarkModeForWindow;
  setTheme: TSetWindowTheme;
begin
  if aHandle = 0 then
    Exit;
  lib := LoadLibraryExW('uxtheme.dll', 0, cLoadLibrarySearchSystem32);
  if lib = 0 then
    Exit;
  allow := TAllowDarkModeForWindow(GetProcAddress(lib, PChar(133)));
  if Assigned(allow) then
    allow(aHandle, False);
  setTheme := TSetWindowTheme(GetProcAddress(lib, 'SetWindowTheme'));
  if Assigned(setTheme) then
    setTheme(aHandle, 'Explorer', nil);
end;

procedure TMainForm.DoStartupScroll(Sender: TObject);
begin
  if FStartupScrollTimer <> nil then
  begin
    FStartupScrollTimer.Enabled := False;
    FreeAndNil(FStartupScrollTimer);
  end;
  { 历史框的 RichEdit 子窗口建好后才能上主题；按当前主题取值 }
  if FHistory <> nil then
  begin
    if GTheme = themeDark then
      ThemeControlDark(FHistory.Handle)
    else
      ThemeControlLight(FHistory.Handle);
    FHistory.UpdateBounds;
  end;
  ScrollHistoryToEnd;
end;

{ 把光标放到末尾并让视图滚过去（HistoryView 内部会发 EM_SCROLLCARET +
  WM_VSCROLL/SB_BOTTOM）。 }
procedure TMainForm.ScrollHistoryToEnd;
begin
  if FHistory <> nil then
    FHistory.ScrollToEnd;
end;

{ 从托盘把窗口叫回来：还原最小化、显示、置前。
  托盘单击、托盘菜单「打开」、第二个实例启动、全局热键 Alt+Win+S 都走这里。 }
procedure TMainForm.ShowFromTray;
var
  fgWnd: HWND;
  fgThread, myThread: DWORD;
begin
  if WindowState = wsMinimized then
    WindowState := wsNormal;
  Show;
  BringToFront;
  { 先把它提到非置顶窗口的最前面；前台锁定下 SetForegroundWindow 可能被拒绝，
    再用 AttachThreadInput 临时连到当前前台线程，系统才会接受置前请求。 }
  SetWindowPos(Handle, HWND_TOP, 0, 0, 0, 0,
    SWP_NOMOVE or SWP_NOSIZE or SWP_SHOWWINDOW);

  fgWnd := GetForegroundWindow;
  myThread := GetCurrentThreadId;
  if (fgWnd <> 0) and (fgWnd <> Handle) then
  begin
    fgThread := GetWindowThreadProcessId(fgWnd, nil);
    if (fgThread <> 0) and (fgThread <> myThread) and
       AttachThreadInput(myThread, fgThread, True) then
    begin
      try
        BringWindowToTop(Handle);
        SetForegroundWindow(Handle);
      finally
        AttachThreadInput(myThread, fgThread, False);
      end;
    end;
  end;
  { 兜底：上面各步都没成功时再请求一次；已经在前台时这次调用没有副作用 }
  SetForegroundWindow(Handle);
  { 前台锁定的极端情况下 SetForegroundWindow 仍会被拒。这时短暂置顶再取消置顶，
    至少把窗口提到所有普通窗口之上，用户一眼就能看到它（真实热键场景一般
    不会走到这里，Windows 会把热键输入算作前台权限）。 }
  if GetForegroundWindow <> Handle then
  begin
    SetWindowPos(Handle, HWND_TOPMOST, 0, 0, 0, 0,
      SWP_NOMOVE or SWP_NOSIZE or SWP_SHOWWINDOW);
    SetWindowPos(Handle, HWND_NOTOPMOST, 0, 0, 0, 0,
      SWP_NOMOVE or SWP_NOSIZE or SWP_SHOWWINDOW);
  end;
end;

{ 在刚读到的端口列表里找某个端口的友好名称（找不到就返回端口名本身） }
function PortFriendlyName(aPorts: TList; const aPortName: string): string;
var
  i: Integer;
  p: TPortInfo;
begin
  for i := 0 to aPorts.Count - 1 do
  begin
    p := TPortInfo(aPorts[i]);
    if SameText(p.PortName, aPortName) then
      Exit(p.FriendlyName);
  end;
  Result := aPortName;
end;

{ 已经拔掉的端口在系统里查不到了，只能从"上一次的签名"里找名字。
  签名里每行形如 COM6=USB-SERIAL CH340 (COM6)。 }
function PortFriendlyNameIn(const aSnapshot, aPortName: string): string;
var
  lines: TStringList;
  i, eq: Integer;
  line: string;
begin
  Result := aPortName;
  if aSnapshot = '' then
    Exit;
  lines := TStringList.Create;
  try
    lines.Text := aSnapshot;
    for i := 0 to lines.Count - 1 do
    begin
      line := lines[i];
      eq := Pos('=', line);
      if (eq > 1) and SameText(Copy(line, 1, eq - 1), aPortName) then
        Exit(Copy(line, eq + 1, MaxInt));
    end;
  finally
    lines.Free;
  end;
end;

{ 用托盘气泡把这次变化告诉用户（FChangeText 为空时什么都不做） }
procedure TMainForm.ShowChangeBalloon;
begin
  if (TrayIcon = nil) or (not TrayIcon.Visible) or (FChangeText = '') then
    Exit;
  TrayIcon.BalloonTitle := L('串口变化', 'Port change');
  TrayIcon.BalloonHint := FChangeText;
  TrayIcon.BalloonFlags := bfInfo;
  TrayIcon.BalloonTimeout := 6000;
  TrayIcon.ShowBalloonHint;
end;

{ 高亮倒计时到点：只保留最后新增端口的高亮，其余新增端口恢复普通背景。
  最后新增的端口会一直高亮，直到下一个新端口出现（或它被拔掉）。 }
procedure TMainForm.HighlightTimeout(Sender: TObject);
begin
  if Sender = nil then ;
  if FHighlightTimer <> nil then
    FHighlightTimer.Enabled := False;
  if (FLastAddedPort <> '') and (FPortNames.IndexOf(FLastAddedPort) >= 0) then
    SetLastHighlight
  else
  begin
    FLastAddedPort := '';
    FPorts.SetHighlights(nil);
  end;
  TreeBox.Invalidate;
end;

{ 关窗口前拦一道：不是"真退出"就只隐藏，返回 CanClose=False }
procedure TMainForm.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  if FQuitting then
    Exit;
  { 关窗口只是隐藏：程序继续在托盘里跑，随时可以从托盘叫回来 }
  CanClose := False;
  Hide;
end;

{ 托盘图标被单击/双击：把窗口叫回来 }
procedure TMainForm.TrayClick(Sender: TObject);
begin
  ShowFromTray;
end;

{ 托盘菜单「打开」 }
procedure TMainForm.OpenItemClick(Sender: TObject);
begin
  ShowFromTray;
end;

procedure TMainForm.ExitItemClick(Sender: TObject);
begin
  { 托盘菜单「退出」：只有这里（和系统关机）才真的结束进程 }
  FQuitting := True;
  Close;
end;

{ 收到 Windows 的关机/注销请求：放行并标记为真退出 }
procedure TMainForm.AppQueryEndSession(var Cancel: Boolean);
begin
  { 系统关机时必须放行：否则关窗口被拦下来，关机就会卡住 }
  Cancel := False;
  FQuitting := True;
end;

{ 系统的"应用模式"是不是深色（读 HKCU\...\Themes\Personalize\AppsUseLightTheme） }
function SystemUsesDarkMode: Boolean;
var
  reg: TRegistry;
begin
  Result := False;
  reg := TRegistry.Create(KEY_READ);
  try
    reg.RootKey := HKEY_CURRENT_USER;
    if reg.OpenKeyReadOnly('\Software\Microsoft\Windows\CurrentVersion\' +
         'Themes\Personalize') and reg.ValueExists('AppsUseLightTheme') then
      Result := reg.ReadInteger('AppsUseLightTheme') = 0;
  finally
    reg.Free;
  end;
end;

{ 窗口拉伸或最大化时重新分配空间：
    宽度增量 → 端口列表和历史框同时加宽；
    高度增量 → 一半给端口列表，一半给历史框；
    状态行/监听行跟着窗口底部走。基准尺寸在 FormCreate 里记录。 }
procedure TMainForm.FormResize(Sender: TObject);
var
  dw, dh, topGrow: Integer;
begin
  if Sender = nil then ;
  if (FBaseClientW <= 0) or (FBaseClientH <= 0) then
    Exit;

  dw := ClientWidth - FBaseClientW;
  dh := ClientHeight - FBaseClientH;
  if dw < 0 then
    dw := 0;
  if dh < 0 then
    dh := 0;
  topGrow := dh div 2;

  TreeBox.Width := FBaseTreeW + dw;
  TreeBox.Height := FBaseTreeH + topGrow;

  HistoryHost.Width := FBaseHistoryW + dw;
  HistoryHost.Top := FBaseHistoryTop + topGrow;
  HistoryHost.Height := FBaseHistoryH + (dh - topGrow);

  HistoryLabel.Top := FBaseHistoryLabelTop + topGrow;
  ClearHistoryPanel.Top := FBaseClearTop + topGrow;
  ClearHistoryPanel.Left := FBaseClearLeft + dw;

  StatusLabel.Top := FBaseStatusTop + dh;
  LiveLabel.Top := FBaseLiveTop + dh;

  { 右上角只保留设置按钮，始终贴右 }
  if SettingsLabel <> nil then
    SettingsLabel.Left := ClientWidth - SettingsLabel.Width - US(16);

  if FHistory <> nil then
    FHistory.UpdateBounds;
end;

{ 把 .lfm 里的布局从"设计器 PPI"换算到"屏幕 PPI"。
  IDE 按它所在屏幕的缩放保存窗体（200% 屏上就是 192 dpi：坐标翻倍、字号 -28），
  而 LCL 那套自动缩放对本工程并不可靠，所以在这里显式换算：
  屏幕 PPI / 设计 PPI，本机是 192/192 = 1（不用动），换到 100% 屏会减半。 }
procedure TMainForm.NormalizeDesignScale;
var
  factor: Double;
  i: Integer;
  c: TControl;
begin
  if DesignTimePPI <= 0 then
    Exit;
  factor := Screen.PixelsPerInch / DesignTimePPI;
  FDesignClientW := Round(FDesignClientW * factor);
  FDesignClientH := Round(FDesignClientH * factor);
  if factor = 1 then
    Exit;
  Font.Height := Round(Font.Height * factor);
  for i := 0 to ControlCount - 1 do
  begin
    c := Controls[i];
    c.Left := Round(c.Left * factor);
    c.Top := Round(c.Top * factor);
    c.Width := Round(c.Width * factor);
    c.Height := Round(c.Height * factor);
    if c.Font.Height <> 0 then
      c.Font.Height := Round(c.Font.Height * factor);
  end;
end;

procedure TMainForm.EnableDarkTitleBar;
begin
  { 兼容旧调用点：标题栏现在完全跟随应用主题，而不是系统桌面主题 }
  ApplyTitleBarTheme;
end;

{ 「立即刷新」按钮：强制重新读一次端口并更新监听状态行 }
procedure TMainForm.BtnClick(Sender: TObject);
begin
  if Sender = nil then ;
  RefreshPorts(True);
  UpdateLive;
end;

{ 列表重绘：交给 PortList 画（行、箭头、滚动滑块都在那个单元里） }
procedure TMainForm.TreeBoxPaint(Sender: TObject);
begin
  if Sender = nil then ;
  FPorts.PaintTo(TreeBox.Canvas, TreeBox.Font, TreeBox.Width, TreeBox.Height);
end;

{ 点列表：目前只有点根行左侧的箭头会折叠/展开 }
procedure TMainForm.TreeBoxMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if Sender = nil then ;
  if (Button = mbLeft) and ((X >= 0) or (X < 0)) and FPorts.MouseDown(Y) then
    TreeBox.Invalidate;
end;

{ 列表里的滚轮：滚动内容，内容不够高时返回 False 让系统继续处理 }
procedure TMainForm.TreeBoxMouseWheel(Sender: TObject; Shift: TShiftState;
  WheelDelta: Integer; MousePos: TPoint; var Handled: Boolean);
begin
  if (Sender = nil) or (Shift = []) or (MousePos.X = -1) then ;
  if FPorts.MouseWheel(WheelDelta) then
  begin
    TreeBox.Invalidate;
    Handled := True;
  end;
end;

{ 枚举一次当前所有串口，并拼出"签名"字符串（每行 COM1=友好名称）。
  只要签名没变，就说明端口没有任何增减，界面完全不用动。 }
function TMainForm.TakeSnapshot(out aPorts: TList): string;
var
  i: Integer;
  p: TPortInfo;
begin
  aPorts := EnumComPorts;
  Result := '';
  for i := 0 to aPorts.Count - 1 do
  begin
    p := TPortInfo(aPorts[i]);
    Result := Result + p.PortName + '=' + p.FriendlyName + #13;
  end;
end;

{ 刷新底部那行"监听状态"：事件次数、兜底扫描次数、最后一次变化的时间 }
procedure TMainForm.UpdateLive;
var
  events: Integer;
  s: string;
begin
  if LiveLabel = nil then
    Exit;
  if Notifier <> nil then
  begin
    events := Notifier.EventCount;
    s := L('事件驱动监听中', 'Event-driven listening');
  end
  else
  begin
    events := 0;
    s := L('未启动监听', 'Not listening');
  end;
  s := Format(L('%s · 设备变更事件 %d 次 · 兜底扫描 %d 次',
    '%s · %d device-change events · %d fallback scans'),
    [s, events, FFallbackScans]);
  { 全局热键的状态：注册成功就是操作提示，失败也在这里说明，免得用户以为
    按键坏了（常见原因：组合键被系统或其他程序占用，Win32 错误 1409） }
  if Notifier <> nil then
  begin
    if Notifier.HotkeyRegistered then
      s := s + ' · ' + L('快捷键 ' + GHotkeyText + ' 唤出',
        'hotkey ' + GHotkeyText)
    else
      s := s + ' · ' + L('快捷键 ' + GHotkeyText + ' 被占用',
        'hotkey ' + GHotkeyText + ' unavailable');
  end;
  if FLastChange <> '' then
    s := s + ' · ' + L('最后变更 ', 'last change ') + FLastChange;
  LiveLabel.Caption := s;
end;

{ 设备变更通知的回调（来自 PortNotify 的去抖后调用） }
procedure TMainForm.DoDeviceChange;
begin
  { 通知器已经把一串事件去抖成一次回调，所以这里直接刷新即可 }
  RefreshPorts(False);
  UpdateLive;
end;

{ 兜底扫描（每 30 秒）：只补"设备树没变化"的情况，端口没变就不重绘 }
procedure TMainForm.DoFallbackScan(Sender: TObject);
begin
  if Sender = nil then ;
  Inc(FFallbackScans);
  RefreshPorts(False);      { 只有端口真的变了才重绘 }
  UpdateLive;
end;

{ 把当前端口名同步进 FPortOrder：拔掉的删掉，新出现的追加到末尾。
  重插一个端口时它已经被删除过，所以会重新排到列表最后。 }
procedure TMainForm.SyncPortOrder(aNames: TStrings);
var
  i: Integer;
begin
  for i := FPortOrder.Count - 1 downto 0 do
    if aNames.IndexOf(FPortOrder[i]) < 0 then
      FPortOrder.Delete(i);
  for i := 0 to aNames.Count - 1 do
    if FPortOrder.IndexOf(aNames[i]) < 0 then
      FPortOrder.Add(aNames[i]);
end;

{ 按 FPortOrder 里的出现顺序重排枚举结果。插入排序，列表很小；
  不在顺序表里的端口（理论上不会发生）放最后。 }
procedure TMainForm.SortPortsByOrder(aPorts: TList);
var
  i, j, key: Integer;
  cur: TPortInfo;

  function OrderIndex(const aPortName: string): Integer;
  begin
    Result := FPortOrder.IndexOf(aPortName);
    if Result < 0 then
      Result := MaxInt;
  end;

begin
  for i := 1 to aPorts.Count - 1 do
  begin
    cur := TPortInfo(aPorts[i]);
    key := OrderIndex(cur.PortName);
    j := i - 1;
    while (j >= 0) and (OrderIndex(TPortInfo(aPorts[j]).PortName) > key) do
    begin
      aPorts[j + 1] := aPorts[j];
      Dec(j);
    end;
    aPorts[j + 1] := cur;
  end;
end;

{ 只把最后新增的端口设为高亮；FLastAddedPort 为空时等于清空高亮。 }
procedure TMainForm.SetLastHighlight;
var
  one: TStringList;
begin
  one := TStringList.Create;
  try
    if FLastAddedPort <> '' then
      one.Add(FLastAddedPort);
    FPorts.SetHighlights(one);
  finally
    one.Free;
  end;
end;

procedure TMainForm.RefreshPorts(aForce: Boolean);
var
  ports: TList;
  snap: string;
  i: Integer;
  newNames: TStringList;
  added, removed: TStringList;
begin
  ports := nil;
  snap := TakeSnapshot(ports);
  try
    if (not aForce) and (snap = FSnapshot) then
      Exit;                       // nothing to do, do not touch the UI

    { 算出这次"新增了哪些、移除了哪些"，状态行、气泡和历史都用这份结果 }
    newNames := TStringList.Create;
    added := TStringList.Create;
    removed := TStringList.Create;
    try
      newNames.CaseSensitive := False;
      added.CaseSensitive := False;
      removed.CaseSensitive := False;

      for i := 0 to ports.Count - 1 do
        newNames.Add(TPortInfo(ports[i]).PortName);

      if FSnapshot <> '' then
      begin
        for i := 0 to newNames.Count - 1 do
          if FPortNames.IndexOf(newNames[i]) < 0 then
            added.Add(newNames[i]);
        for i := 0 to FPortNames.Count - 1 do
          if newNames.IndexOf(FPortNames[i]) < 0 then
            removed.Add(FPortNames[i]);
      end;

      FLastDiff := '';
      if added.Count > 0 then
        FLastDiff := FLastDiff + L('新增 ', 'added ') + added.CommaText;
      if removed.Count > 0 then
      begin
        if FLastDiff <> '' then
          FLastDiff := FLastDiff + L('，', ', ');
        FLastDiff := FLastDiff + L('移除 ', 'removed ') + removed.CommaText;
      end;

      { 气泡的文字内容：友好名称比 COMx 有用；已经拔掉的端口要从旧签名里取名字，
        所以这两段必须在下面替换 FSnapshot 之前跑完。 }
      FChangeText := '';
      if (added.Count + removed.Count > 0) and (added.Count + removed.Count <= 3) then
      begin
        for i := 0 to added.Count - 1 do
          FChangeText := FChangeText + L('新增 ', 'Added ') +
            PortFriendlyName(ports, added[i]) + #13#10;
        for i := 0 to removed.Count - 1 do
          FChangeText := FChangeText + L('移除 ', 'Removed ') +
            PortFriendlyNameIn(FSnapshot, removed[i]) + #13#10;
      end
      else if added.Count + removed.Count > 3 then
        FChangeText := FLastDiff;     { 一次插了一整排（比如扩展坞），只报摘要 }

      { 每个变化写一行历史，最新的在最后；"移除"的名字同样取自旧签名 }
      for i := 0 to added.Count - 1 do
        AppendHistory('新增', PortFriendlyName(ports, added[i]));
      for i := 0 to removed.Count - 1 do
        AppendHistory('移除', PortFriendlyNameIn(FSnapshot, removed[i]));

      { 同步“出现顺序”并按它重排：新端口追加到末尾，最后出现的总在最后 }
      SyncPortOrder(newNames);
      SortPortsByOrder(ports);

      { 新增的那几行整行高亮；10 秒后只保留最后新增的那一个，直到下一个
        新端口出现（用户要求，2026-12-07） }
      if added.Count > 0 then
      begin
        FLastAddedPort := added[added.Count - 1];
        FPorts.SetHighlights(added);
        if FHighlightTimer <> nil then
        begin
          FHighlightTimer.Enabled := False;    { 重新开始倒计时 }
          FHighlightTimer.Enabled := True;
        end;
      end
      else if FLastAddedPort <> '' then
      begin
        if newNames.IndexOf(FLastAddedPort) < 0 then
        begin
          { 最后新增的端口已经拔掉：高亮和记忆一起清掉 }
          FLastAddedPort := '';
          if FHighlightTimer <> nil then
            FHighlightTimer.Enabled := False;
          FPorts.SetHighlights(nil);
        end
        else if (FHighlightTimer = nil) or (not FHighlightTimer.Enabled) then
          { 没有新增、倒计时也结束了：只保留最后新增端口的高亮 }
          SetLastHighlight;
      end
      else
        FPorts.SetHighlights(nil);

      FPortNames.Assign(newNames);
    finally
      newNames.Free;
      added.Free;
      removed.Free;
    end;

    FSnapshot := snap;
    if FLastDiff <> '' then
      FLastChange := FormatDateTime('hh:nn:ss', Now);
    RenderPorts(ports);
    if FChangeText <> '' then
      ShowChangeBalloon;
  finally
    FreePortList(ports);
  end;
end;

{ 把结果画到列表，并更新"共 N 个串口…"那行状态 }
procedure TMainForm.RenderPorts(aPorts: TList);
var
  i: Integer;
begin
  { 存一份当前端口数据，占用检测刷新时可以据此重绘，而不用重新枚举设备 }
  FCurrentPorts.Clear;
  for i := 0 to aPorts.Count - 1 do
    FCurrentPorts.Add(TPortInfo(aPorts[i]).PortName + '=' +
      TPortInfo(aPorts[i]).FriendlyName);

  RenderRows;
  UpdateStatusText;
end;

{ 用缓存的端口数据 + 最新占用结果重画列表。
  每行是 "友好名称" +（绿色）"  ·  chrome.exe (PID 1234)"；
  没有占用者时只画名称，保持原样。 }
procedure TMainForm.RenderRows;
var
  i: Integer;
  names, codes, owners: TStringList;
  ownerText: string;
begin
  { 列表按 names 每项画一行；codes 存对应行的端口名（判断高亮），
    owners 存该行的占用者文字（由 PortList 用绿色单独绘制） }
  names := TStringList.Create;
  codes := TStringList.Create;
  owners := TStringList.Create;
  try
    for i := 0 to FCurrentPorts.Count - 1 do
    begin
      ownerText := '';
      if FOwners <> nil then
        ownerText := FOwners.Values[FCurrentPorts.Names[i]];
      names.Add(FCurrentPorts.ValueFromIndex[i]);
      codes.Add(FCurrentPorts.Names[i]);
      owners.Add(ownerText);
    end;
    if names.Count = 0 then
    begin
      names.Add(L('(当前系统没有串口)', '(no serial ports)'));
      codes.Add('');
      owners.Add('');
    end;

    FPorts.SetContent(Format(
      L('端口 (COM 和 LPT) — %d 个', 'Ports (COM & LPT) — %d'),
      [FCurrentPorts.Count]), names, codes, owners);
    TreeBox.Invalidate;
  finally
    names.Free;
    codes.Free;
    owners.Free;
  end;
end;

{ 后台扫描线程把结果交回主线程。占用状态变化不产生设备变更消息，所以
  线程每 5 秒扫一次；它不是端口增删，不写历史、不弹气泡，只在显示文本
  真的变了时重画列表。 }
procedure TMainForm.ApplyOwnerScan(aOwners: TStringList;
  aIncomplete: Boolean);
var
  sig: string;
begin
  if FShuttingDown or (aOwners = nil) or (FOwners = nil) then
    Exit;
  { incomplete = 有进程句柄因权限不足看不到（普通权限下的系统服务等）。
    结果里只列出能看到的占用者，不额外打扰界面。 }
  if aIncomplete then ;
  sig := aOwners.Text;
  if sig <> FOwnerSignature then
  begin
    FOwnerSignature := sig;
    FOwners.Assign(aOwners);
    RenderRows;
  end;
end;

initialization
  { 默认深色模式；FormCreate 里 LoadSettings + ApplyTheme 会按保存的主题再切一次。
    必须在任何窗口创建之前设置才有效果，所以放在单元的 initialization 里。 }
  EnableDarkControls;

end.

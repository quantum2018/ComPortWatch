# ComPortWatch — 串口监视（LCL 版）

`PortMon` 的**无 Fresnel** 重写版：同一个串口监视工具，功能与界面保持一致，但界面层改用
Lazarus 标准 LCL 控件绘制，不再依赖 Fresnel 控件集、不再需要随程序分发 `sk4d.dll`，
也不再需要那套为 Fresnel 专门编译的 Lazarus。

![左侧为原 Fresnel 版，右侧为本版](docs/side-by-side.png)

---

## 1. 快速开始

直接双击 `ComPortWatch.exe` 即可运行。

- **不需要 `sk4d.dll`**（exe 只导入 `user32 / gdi32 / advapi32 / setupapi` 等系统 DLL）
- 窗口 480×580（比旧版窄 1/3），加了历史区之后是 600×645 逻辑像素
  （v2.1.0 加宽，便于长串口名在历史框里单行显示），位置 (300,160)
- 窗口标题末尾带版本号（当前 **v2.5.0**）；版本常量是 `MainUnit.pas` 里的
  `cAppVersion`，升级只改这一处，标题栏/任务栏/托盘提示会一起变。
  **每次修改都要递增版本号**（功能/大改 x.y.0，修复 x.y.z），并同步更新本文与交接文档；
  同时要在 `MainUnit.pas` 顶部「七、版本变更记录」里补一行
  `【时间戳】【版本号】【变更说明】`（单行不换行）
- 树形列表、`立即刷新` 按钮、状态行与监听状态行，文本与旧版逐字一致
- **端口列表按出现顺序**：先出现的端口在前，新出现（包括拔掉后重插）追加到列表末尾；
  最后新增的端口保持整行高亮，直到下一个新端口出现
- **`清除历史记录` 按钮**（历史区标题右侧）：点一下弹中文确认框，确认后清空文本框
  并删掉日志文件；选「取消」（默认按钮）什么都不做
- **托盘常驻**：点窗口的关闭按钮只是收进托盘，程序继续运行；右键托盘图标有
  `打开` / `退出` 两项，左键单击图标也能把窗口叫回来
- **全局热键 `Alt+Win+S`**：窗口收在托盘、最小化或被别的窗口盖住时，按一下就会
  还原、显示并抢到前台；底部监听行会显示 `快捷键 Alt+Win+S 唤出`
- **中英文切换 / 深色·浅色主题**：主界面右上角 `中文 / English`、`深色 / 浅色`
  两个标签，点一下立即切换；托盘右键菜单里也有 `语言` / `主题` 子菜单。
  选择保存在 `HKCU\Software\ComPortWatch`，下次启动继续使用
- **单实例**：同一时间只允许跑一个。已经在运行时（包括收进托盘的）再次双击，
  只会把那个窗口叫回前台，第二个进程立刻退出——不会出现两个托盘图标、两份日志。
  CreateMutex 本身失败（包括权限不足）时也直接退出，绝不启动第二个实例
- **端口变化历史**：每次增删端口往窗口下部的只读文本框追加一行
  `【时间戳】【▲ 新增 / ▼ 移除】【端口内容】`，并同步追加到同目录的 `ComPortWatch-history.log`
- **串口占用检测**：列表每行后显示当前打开该串口的进程，例如
  `通信端口 (COM1)  ·  python.exe (PID 32044)`；占用状态每 5 秒刷新一次，
  不打开端口、不干扰通信。详见「串口占用检测」一节

### 托盘

![托盘菜单](docs/tray-menu.png)

- 关闭窗口 → 收进托盘（任务栏按钮同时消失，第 9 节有实测数据）
- 托盘图标 + 右键菜单 `打开(O)` / `语言` / `主题` / `退出(X)`；菜单项在 `MainUnit.lfm` 里，可在 IDE 里改
- 左键单击托盘图标 = 打开窗口
- **全局热键 `Alt+Win+S`**：窗口在托盘里、最小化或被别的窗口盖住时，按一下就会还原、
  显示并抢到前台。热键注册在设备通知的隐藏窗口上（`PortNotify.pas`），所以窗口隐藏时
  也照样收得到；`MOD_NOREPEAT` 保证按住不放只触发一次。底部监听行显示
  `快捷键 Alt+Win+S 唤出`；组合键被系统/别的程序占用而注册失败时显示
  `快捷键 Alt+Win+S 被占用`，其余功能不受影响。组合键在 `MainUnit.pas` 的
  `cHotkeyModifiers` / `cHotkeyVK` / `cHotkeyText` 三个常量里改
  （Win11 下 `Win+N` 被系统通知中心占用，v2.3.2 起换成 `Alt+Win+S`）
- 只有 `退出` 才真正结束进程；系统关机时也会正常退出（注册了 `OnQueryEndSession`）
- 图标用 Flaticon 的 VGA/DB 接头图标（**Vga icons created by Nendra Wahyu - Flaticon**，免费授权，
  按要求在此署名）：蓝色圆角底 + 浅绿接头本体（9 个引脚点 + 2 个固定孔）。原图 512×512 存在
  `docs/icon-source.png`，编译前裁掉空白边、按 94% 占比缩放出 16/24/32/48/64/128/256 七档 `.ico`
  （256 那档用 PNG 压缩），再经 `appicon.rc` 打成 `MAINICON` 资源嵌进 exe——窗口标题栏、任务栏、
  托盘三处共用同一个图标，不需要外部文件
- 这个"色块 + 图形"的造型在 16 px 也认得出（纯线条或纯黑的图标在 16 px 就糊/看不见了）。
  托盘里是原生 32 px 渲染（程序已改为感知 DPI），不再是被位图放大的 16 px 图标
- 其它候选图标（`vga.png`、`vga2.png`、`vga4.png`、`vga-cable.png`、`icon1.png` 等）留在
  `docs/icon-candidates/`，想换回来告诉我用哪个即可

### 串口变化气泡

串口增加或减少时，托盘会弹出一个气泡（Win10/11 上就是右下角那种系统通知）：

![新增串口](docs/balloon-added.png)
![移除串口](docs/balloon-removed.png)

- 内容是**友好名称**，不是裸的 `COMx`：`新增 USB-SERIAL CH340 (COM99)` / `移除 USB-SERIAL CH340 (COM99)`
- 端口刚消失时已经查不到它的名字了，所以从上一份快照（`FSnapshot`）里取
- 一次变化超过 3 个（比如整台 hub 插上）时只显示简短摘要，避免气泡被撑爆
- 只有列表**真的变了**才弹：点 `立即刷新` 而没变化、启动时首次读取，都不会弹
- 标题固定 `串口变化`，显示 6 秒，图标是提示样式

### 新增串口的行高亮

新出现的串口那一行会整行铺一层**黄绿色**背景（`#8CAE2A`），行文字同时换成深色
（`#1A1D21`）以保证对比度，效果像 list / grid 里的行选中：

![新增串口的高亮行](docs/new-port-highlight.png)

- 只高亮**新增**的行；移除的行已经不存在，无从高亮
- 连续来多个串口时一起高亮，倒计时重新开始
- **10 秒后只保留最后新增那一个端口的高亮**，其余新增端口恢复普通背景；
  最后新增的高亮一直保留，直到下一个新端口出现（或它被拔掉）。
  这是 v2.4.0 起的行为，方便一眼看到最新出现的端口
- 时长是 `MainUnit.pas` 里的 `cHighlightMs`（默认 10000 ms）；底色和高亮行的文字色是
  `AppTheme.pas` 里的 `cRowHighlight` / `cRowHighlightText`，都可直接改

### 端口变化历史

窗口下半部分是一个只读的**富文本历史框**（`HistoryHost` + `HistoryView`），
每检测到一次端口变化就追加一行，格式为
**`【时间戳】【▲ 新增 / ▼ 移除】【端口内容】`**，并同步写进日志文件：

![端口变化历史](docs/port-history.png)

- **每一行按类型着色**：`▲ 新增` 用绿色（`#4ADE80`），`▼ 移除` 用蓝色（`#5AA9FF`），
  旧日志里无法识别的行保持默认浅灰
- 底层是 Windows RichEdit 控件：保留文本选择、`Ctrl+C` 复制、鼠标滚轮、
  竖向/横向滚动条；长行不折行
- 每行同时显式指定 `CFM_FACE`/`CFM_SIZE`/`CFM_COLOR`：时间戳里的数字/括号
  不会走字体回退，避免看起来像“头几个字符是另一种颜色”（v2.2.2）
- 行与行之间内部用 `#13` 分隔：RichEdit 会把 CRLF 归一化成单个段落符，
  用 `#13#10` 会让 `FLineStart` 每行多算 1 个字符，导致第 2 行开始行首
  漏色（v2.2.3）

- 时间戳用 `yyyy-mm-dd hh:nn:ss`，端口内容就是列表里显示的那行友好名称
  （"移除"的端口已经不在系统里了，名字从变化前的快照里取）
- 日志文件是 **`ComPortWatch-history.log`**，默认与 exe 同目录；exe 所在目录不可写时
  （例如装在 `Program Files`）自动退到 `%LOCALAPPDATA%\ComPortWatch\`
- 文件用 UTF-8 **带 BOM** 写，第一行前面会有三个字节，用记事本/Excel 打开中文不会乱码；
  程序只在真正发生一次变化时才创建该文件（只是启动不会留下空文件）
- 每次写日志都是追加后立即关闭，不会长时间占用文件；写失败也不影响界面
- 启动时会把日志**最后 200 行**读回文本框，所以重启后还能看到之前的变化；
  文本框本身最多保留 500 行，超出后丢最旧的（日志文件里是全量的）
- 文本框带竖向滚动条，鼠标滚轮、拖动滚动条、方向键都能翻看更早的记录
- **新的一条总是出现在视图里**：追加后自动滚到底部，启动回读后也直接停在最新一行
  （早期版本把滚动条设成 `ssNone`，Win32 下这会让滚轮和内部滚动一起失效，已修正）
- 滚动条和托盘菜单用深色绘制：`FormCreate` 里调用 uxtheme 的 `SetPreferredAppMode(ForceDark)`，
  系统不支持时自动退回浅色，不影响功能
- 想清空历史：点历史区右上角的 **`清除历史记录`** ——确认后文本框清空、`.log` 一并删除
  （删了就找不回来，所以先弹一句确认，默认按钮是「取消」）；也可以关掉程序后手动删掉这个 `.log`

![清除历史记录确认框](docs/clear-history-dialog.png)

相关代码都在 `MainUnit.pas`：`AppendHistory`（拼一行、进文本框、落盘）、
`AppendToLog`（追加写文件）、`ResolveLogFile`（选路径）、`LoadHistoryTail`（启动回读）、
`ClearHistoryPanelClick`（清空文本框 + 删日志）。

### 串口占用检测

每个串口行后面会跟出**当前打开它的进程**：

```
通信端口 (COM1)  ·  python.exe (PID 32044)
USB-SERIAL CH340 (COM6)  ·  SerialChart.exe (PID 8124)
```

![串口占用者用绿色显示](docs/port-owner.png)

- 占用者用**绿色**绘制（`AppTheme.cOwnerText`，`#4ADE80`），端口名称保持原来的
  浅灰；新增端口那一行是黄绿底，占用者自动换成深绿（`cOwnerTextOnHighlight`，
  `#14532D`）以保证对比度
- 格式是 `友好名称  ·  进程名 (PID n)`；没被占用的端口**不加任何后缀**，
  保持原来的样子
- 同一端口允许被多个进程共享打开，此时占用者用 `, ` 并列；同一进程打开
  多次只显示一次
- **不打开端口**：程序只读系统句柄表，从不 `CreateFile` 串口，所以不会改变
  DTR/RTS，也不会把 Arduino 之类的设备复位
- 占用状态变化（某个程序打开/关闭串口）**不产生 `WM_DEVICECHANGE`**，
  因此由后台扫描线程每 5 秒查一次（`cOwnerScanInterval`）。占用变化不是端口
  增删，所以不写历史、不弹气泡，只在显示文字真的变了时重画列表
- 扫描在**后台线程**执行，正常一次约 60 ms；个别驱动的 `NtQueryObject` 会长时间
  不返回（例如 pwsh7 的控制台/终端设备句柄），程序对这类查询有 **250 ms 超时**，
  超时后把该对象加入跳过列表，不会卡住界面（v2.0.1 引入，v2.0.2 起扫描整体
  移出 UI 线程）
- 控制台/伪控制台句柄（`GetConsoleMode` 成功）直接跳过：它们不可能是串口，
  也是上述挂起的主要来源
- 扫描线程在 `FormCreate` 末尾启动，立即扫一次，之后每 5 秒一次；窗口显示
  不依赖扫描完成
- **权限**：普通权限只能看到同用户进程的句柄，系统服务/其他用户的程序
  占用的端口查不出来。需要完整结果时**以管理员身份运行**本程序
- 极少数虚拟串口驱动不提供 DOS 设备名映射，这类端口查不到占用者；
  程序会安静地不显示后缀，不会误报
- 个别 USB 串口驱动返回的对象名带尾部 NUL 填充（本机 CH343 被 scomm 打开时
  是 `\Device\Serial\0…`）；v2.1.1 起按 C 字符串语义截断到第一个 NUL，
  否则 COM5 这类端口会漏报
- 行尾文字超出列表宽度时会被裁剪，靠后的并列占用者可能看不全
  （第一个进程名和 PID 在最前面，不受影响）

实现原理（`PortOwners.pas`，与 Sysinternals 的 `handle.exe` 同一套办法）：

1. `NtQuerySystemInformation(SystemExtendedHandleInformation)` 拿全系统句柄表；
2. 只留 `File` 类型，再用 `GetFileType = FILE_TYPE_CHAR` 过滤出字符设备
   （串口属于这一类；管道会被排除，也避开了查询命名管道对象名会卡住的问题）；
3. `DuplicateHandle` + `NtQueryObject(ObjectNameInformation)` 读出设备对象名，
   例如 `\Device\Serial0`、`\Device\USBSER000`、`\Device\BthModem0`；
4. `QueryDosDevice('COMx')` 把 COM 名映射到同一个设备对象名；
5. `QueryFullProcessImageName` 把 PID 变成 `xxx.exe (PID n)`。

涉及代码：`PortOwners.pas`（句柄枚举、设备名匹配）、`MainUnit.pas` 的
`DoOwnerScan`（定时扫描与变化比较）、`RenderRows`（把占用者拼进行文本）。

## 2. 编译

只需要本机现有的 Lazarus（`C:\lazarus`，5.0RC1 分支 + FPC 3.2.2），**不需要 Fresnel 包**：

```bat
set PATH=C:\lazarus\fpc\3.2.2\bin\x86_64-win64;%PATH%
C:\lazarus\lazbuild.exe --lazarusdir=C:\lazarus ^
    "ComPortWatch.lpi"
```

产物为同目录下的 `ComPortWatch.exe`；中间文件在 `lib\`（可整个删除，会重新生成）。

**发布构建**：`.lpi` 里 `CompilerOptions/Linking/Debugging` 已关掉调试信息
（`GenerateDebugInfo=False`、`UseLineInfoUnit=False`、`DebugInfoType=dsNone`），
所以产物只有约 **2.8 MB**（带调试信息时是 26 MB）。需要单步调试时把 `GenerateDebugInfo` 改回
`True`、`DebugInfoType` 改回 `dsDwarf3` 即可，记得先删 `lib\`。

## 3. 用 Lazarus IDE 编辑界面

`MainUnit.lfm` 是保留的窗体资源，里面全部是**标准 LCL 组件**（`TLabel` / `TPanel` / `TPaintBox`），
所以在 IDE 里可以直接打开 `MainUnit.pas` 进入设计器查看、拖动、改文字、改字体，
不需要安装任何自建组件包。

改完保存即可：窗口尺寸、控件位置、字号全部以 `.lfm` 为准（`FormCreate` 读的是窗体资源里
的 `ClientWidth/ClientHeight`，见第 8 节），你在设计器里拉大窗口、加控件都会直接生效。

> 注意：**手工**改 `.lfm` 之后要动一下 `MainUnit.pas` 的时间戳（或删 `lib\`）再编译，
> 否则 FPC 认为单元没变、不会重新打包窗口资源，改动看不到（IDE 里改会自动处理）。

## 4. 文件说明

| 文件 | 职责 |
| --- | --- |
| `ComPortWatch.lpr` | 程序入口：单实例检查（命名互斥体）+ 标准 LCL 启动序列 |
| `ComPortWatch.lpi` | 工程文件，只依赖 `LCL` 包 |
| `MainUnit.pas` | 窗口逻辑：刷新编排、状态行、托盘、事件与兜底扫描接线 |
| `MainUnit.lfm` | 窗体资源：布局、文字、字体、颜色、托盘菜单（IDE 可编辑） |
| `app-icon.ico` | 程序图标：16/24/32/48/64/128/256 七档，256 那档用 PNG 压缩 |
| `docs/icon-source.png` | 图标原图（512×512，Flaticon 的 Vga 图标，署名见第 1 节） |
| `appicon.rc` | 资源脚本：把图标注册成 `MAINICON` |
| `appicon.res` | `appicon.rc` 的编译产物，由 `fpcres` 生成，`ComPortWatch.lpr` 里 `{$R}` 引入 |
| `PortList.pas` | 端口列表的绘制对象（画到 `TPaintBox` 上） |
| `AppSettings.pas` | 语言/主题状态、`L()` 双语文本、读写 `HKCU\Software\ComPortWatch` |
| `AppTheme.pas` | 深色/浅色调色板、主题颜色函数、度量常量（从旧版截图采样） |
| `PortEnum.pas` | 串口枚举：SetupAPI + 注册表双数据源（**与旧版逐字节相同**） |
| `PortNotify.pas` | 设备变更通知：隐藏窗口 + `WM_DEVICECHANGE` + 250 ms 去抖 |
| `PortOwners.pas` | 串口占用检测：系统句柄表 → 设备对象名 → COM 名 → 进程名 |
| `HistoryView.pas` | 端口变化历史：RichEdit 子窗口 + 按行着色（新增绿/移除蓝） |
| `ComPortWatch.res` | 工程资源（图标 + 清单） |
| `ComPortWatch-history.log` | 运行时生成：端口变化日志（与 exe 同目录；不可写时在 `%LOCALAPPDATA%\ComPortWatch\`） |
| `docs\` | 界面截图与对比图 |

`PortEnum.pas` 是原样复制的，连 `{$IFDEF PORTSIM}` 测试钩子也保留着，用法见旧版交接文档第 7 节。

## 4.1 代码导读

九个源文件的开头都有一段中文说明，先看那里再读代码：

| 文件 | 开头说明讲了什么 |
| --- | --- |
| `MainUnit.pas` | **程序功能总览**：界面有哪几块、怎么感知串口变化（事件驱动 + 兜底扫描）、托盘逻辑、DPI、语言/主题切换的约定，以及一份"代码地图"（按顺序列出每个方法干什么） |
| `ComPortWatch.lpr` | 程序入口，以及功能清单的一句话版本 |
| `AppSettings.pas` | 界面语言/主题状态、`L()` 双语文本，以及保存到 `HKCU\Software\ComPortWatch` 的格式 |
| `PortList.pas` | 端口列表为什么是自绘的（TPaintBox），度量从哪来，对外有哪几个方法 |
| `PortEnum.pas` | 串口枚举的两个数据源（SetupAPI / 注册表）怎么合并，含 `PORTSIM` 测试钩子说明 |
| `PortNotify.pas` | `WM_DEVICECHANGE` 通知怎么收（隐藏顶层窗口）、怎么去抖（250 ms） |
| `PortOwners.pas` | 串口占用检测：为什么用句柄表、两级过滤、设备名映射、权限限制 |
| `HistoryView.pas` | 历史框为什么用 RichEdit、逐行着色怎么做、字体/滚动条怎么设置 |
| `AppTheme.pas` | 颜色/尺寸常量的来源，以及 `US()` 的 DPI 换算约定 |

每个方法前面还有一行中文注释说明它做什么；数值常量（30 秒兜底、10 秒高亮等）也都标注了单位。

## 5. 行为与旧版一致

这些逻辑是从旧版原样搬过来的，没有改动：

- **枚举**：注册表 `HKLM\HARDWARE\DEVICEMAP\SERIALCOMM` 保完整 + SetupAPI（`GUID_DEVCLASS_PORTS`）
  补友好名称，取并集去重，按端口号数字排序（COM1 → COM6 → COM11）；这只是枚举顺序，
  界面显示顺序由 `MainUnit` 的“出现顺序”再排一次
- **事件驱动，不轮询**：隐藏顶层窗口收 `DBT_DEVNODES_CHANGED`，另加
  `RegisterDeviceNotification(GUID_DEVINTERFACE_COMPORT)`；250 ms 一次性定时器聚合突发；
  过滤 `DBT_DEVTYP_VOLUME`（插 U 盘不触发刷新）
- **30 秒兜底扫描**（`cFallbackInterval = 30000`）
- **签名比对**：端口列表拼成签名字符串，相同就直接返回，不碰界面，所以不闪屏
- **状态行文本**：`共 N 个串口 · 初始读取 (hh:nn:ss)` / `共 N 个串口 · 新增 COMx  (hh:nn:ss)`
- **第二行文本**：`事件驱动监听中 · 设备变更事件 N 次 · 兜底扫描 N 次 · 最后变更 hh:nn:ss`

## 6. 界面是怎么复刻的

界面不是"照着感觉做的"，配色和尺寸都是从旧版运行截图里**逐像素采样**出来的：

| 项目 | 值 |
| --- | --- |
| 窗体背景 | `#1A1D21` |
| 列表背景 | `#23272E` |
| 全部文字 | `#E4E7EB` |
| 按钮底色 | `#333A42` |
| 字体 | `Microsoft YaHei UI`，字号 14 / 15 / 12 px |
| 列表行高 / 缩进 | 24 px / 子项 17 px（根行文字 x=14，子项 x=31） |
| 各元素位置 | 标题 15、副标题 41、按钮 65、列表 99（432×300）、状态 412、事件行 438、提示 465/483 |

字体用 `TFont.Height := -N`（负值＝像素）而不是 `Size`（磅），这样才和 CSS 的 `font-size` 对齐。

对比图：

- 全窗口左右对比：`docs/side-by-side.png`
- 列表区域 2 倍放大对比：`docs/compare-port-list-2x.png`

### 为什么列表是自己画的

原生 `TTreeView` 带出浅色滚动条、系统边框和自带的展开方块，放在深色窗口里很扎眼
（实测见开发记录）。所以列表用一个 `TPaintBox` + `PortList.pas` 自绘：24 px 行、自定义
箭头折叠、必要时画一条 4 px 的滚动滑块。除它以外都是标准控件。

### 关于旧的底部提示文字

旧版窗口底部有两行说明（"插拔串口设备时由 WM_DEVICECHANGE 立即通知……每 30 秒另做一次兜底扫描……"），
原先用 `HintLabel` + `HintLabel2` 两个标签拼出 CSS 的断行效果（CSS 能在任意汉字间断行，
`TLabel.WordWrap` 只在空格处断，所以拆成两个）。这两行已按需求**删除**，窗口高度也随之从
1369 收到 1290（设备像素）。要恢复的话，在 `.lfm` 里加两个 `TLabel` 并调回 `ClientHeight` 即可，
代码里没有引用它们。

### 历史框单行与响应式布局（v2.1.0）

- 历史框设为 `WordWrap=False`、`ScrollBars=ssBoth`：一条记录永远占一行，
  长端口名（例如 `Prolific USB-to-Serial Comm Port (COM15)`）不再折成两行，
  超出宽度时用底部的水平滚动条查看。
- 默认客户区从 520×645 放宽到 **600×645** 逻辑像素；历史框宽度 1128 设备像素
  （200% 屏），常见长名称可以完整显示。
- 窗口最大化或手动拉伸时由 `FormResize` 重新分配：
  - 宽度增量同时加给端口列表和历史框；
  - 高度增量一半给端口列表、一半给历史框；
  - `清除历史记录` 按钮随右边距移动，状态行/监听行跟着窗口底部走。
- 基准尺寸在 `FormCreate` 里从 `.lfm` 加载后记录，`Constraints.MinWidth/MinHeight`
  防止缩到基准以下。

![最大化时两个文本框随窗口扩展](docs/layout-maximized.png)

## 7. 与旧版的差异

1. **标题栏显示的是真正的标题**（`串口监视 — 端口 (COM 和 LPT)`）。旧版固定显示 `FormTitle`，
   是 Fresnel 的 bug（见旧交接文档 6.1），这版顺带修好了。
2. **文字渲染是 GDI ClearType**，旧版是 Skia 灰度抗锯齿。字号和墨迹包围盒一致，但笔画的
   次像素着色略有不同。
3. **按钮没有 1 px 描边**：`TPanel` 按调色板填充，旧版那条 `#454D56` 的细边没有画。
   正文像素位置全部对齐在 1 px 以内。
4. 状态行在粗体下比旧版宽约 11 px（字体渲染差异），不影响布局。
5. **标题栏按深色模式渲染**：主动向 DWM 声明了深色窗口，所以活动/非活动都是白字；
   旧版没有声明，在深色桌面上活动时会变成黑字（详见第 8 节）
6. **单实例**：旧版没有这个限制；这版重复启动只会把已有窗口叫到前台然后退出，
   托盘图标、日志文件都只有一份
7. **标题带版本号、历史带方向箭头**：标题末尾是 ` v2.5.0`；历史行写成
   `【▲ 新增】` / `【▼ 移除】`，旧日志里没有箭头的历史行照原样显示。
8. **显示串口占用者**：旧版没有这个功能。列表行后追加当前打开该串口的
   进程名与 PID，每 5 秒刷新；不需要管理员权限也能看到同用户进程。
9. **历史框单行 + 响应式布局**：历史框不再自动换行，长名称用水平滚动条；
   默认窗口加宽，最大化时端口列表和历史框一起扩展。
10. **历史行按类型着色**：新增行绿色、移除行蓝色；用 RichEdit 实现，保留
    选择/复制和标准滚动行为。

## 8. 踩过的坑（改动前请先读）

### 客户区尺寸：以 `.lfm` 为准，但要等窗口建出来之后再应用一次

LCL 在没有窗口句柄时推算非客户区大小会算错：从 `.lfm` 读进来的客户区尺寸会被当成外层尺寸，
窗口开出来就不是设计的大小。所以 `FormCreate` 的做法是：

1. 先把流进来的 `ClientWidth/ClientHeight`（也就是设计值）存到 `FDesignClientW/H`
2. `NormalizeDesignScale` 把它们按 `Screen.PixelsPerInch / DesignTimePPI` 换算成屏幕像素
3. `HandleNeeded` 建出窗口（此时边框已知）
4. 再 `ClientWidth/ClientHeight := FDesignClient*` 应用一次

这样**窗口大小完全跟着 `.lfm` 走**，在 IDE 里拉大窗体就会直接生效，代码里不再有尺寸常量。

### 只改 `.lfm` 时不会重新编译

窗口资源是编译期由 `{$R *.lfm}` 打进单元里的（`lib\...\MainUnit.compiled`）。手工编辑 `.lfm`
之后如果 `.pas` 没变，FPC 认为单元不用重编，改动就看不到。解决办法：改动一下
`MainUnit.pas`（或删 `lib\`）再编译。在 IDE 里编辑窗体不会遇到这个问题。

### IDE 存盘会把 `.lfm` 按屏幕 DPI 放大

在 200% 缩放的机器上用 IDE 打开并保存窗体，Lazarus 会把布局按 192 dpi 写进 `.lfm`：
`DesignTimePPI = 192`、字号 `-28`、坐标和尺寸全部翻倍，它指望 LCL 在运行时缩回 96 dpi。
LCL 那套自动缩放对本工程的窗体并不可靠（`Loaded` 里只修了字体的 PPI 标记，真正的布局调整没跑），
所以转换放在 `NormalizeDesignScale` 里显式做：`Screen.PixelsPerInch / DesignTimePPI`。



### DPI：感知，自己按屏幕 DPI 缩放

程序清单是 `<dpiAware>True</dpiAware>`（`.lpi` 里 `ProjectOptions/General/XPManifest/DpiAware`），
窗口、文字、图标都由 Windows 按原生 DPI 渲染，不再位图放大——本机是 5120×2880 / 200%，
所以窗口物理尺寸是 954×1151、客户区 928×1080（= 设计值 464×540 × 2），屏幕上的观感和旧版一致，
但边和字都是清晰的。

布局全部换算到设备像素，分两处：

- `.lfm` 里的坐标/字号由 `NormalizeDesignScale` 从**设计器 PPI** 转到**屏幕 PPI**
  （`Screen.PixelsPerInch / DesignTimePPI`；本机 192/192 = 1，96 dpi 屏幕上会减半）
- 代码里的常量（窗口客户区、`PortList` 的行高/缩进/箭头等）是 96 dpi 的设计值，
  统一过 `AppTheme.US()` 乘 `Screen.PixelsPerInch / 96`

新增尺寸常量时记得跟着走 `US()`，否则在高 DPI 上会偏小。

> 已知限制：这是 **system DPI aware**（不是 per-monitor），程序在一个 200% 屏上启动后
> 拖到 100% 显示器不会重新排版——要支持得改成 per-monitor v2 并处理 `WM_DPICHANGED`。

### `TPaintBox` 的字体颜色不会自动继承

自绘时必须自己设颜色。`PortList.PaintTo` 里 `Canvas.Font.Assign(aFont)` 之后强制
`Font.Color := cText`，否则会拿到默认的黑色，深色底上几乎看不见。

### 自绘高亮行的 Brush 会污染下一行文字

`TCanvas.TextOut` 用当前 `Brush` 作为文字背景。`PortList.PaintTo` 给新增行
`FillRect` 黄绿底后，如果只恢复 `Font.Color`，下一行虽然不再 `FillRect`，
`TextOut` 仍会用残留的 `Brush.Color` 画文字背景——表现为“下一行只有文字带
绿底，整行没有变绿”。

v2.2.1 起：背景 `FillRect` 前 `Brush.Style := bsSolid`；画文字前统一
`Brush.Style := bsClear`；滚动条 `FillRect` 前再恢复 `bsSolid`。

### 标题栏：活动时黑字、非活动时白字

现象：窗口标题在**活动**时是黑字（深色标题栏上几乎看不见），**失焦**后反而变白。

原因不在本程序，而在 Windows 的标题栏着色：

- 本机是 Windows 11 + 深色主题，并且打开了"在标题栏上显示主题色"
  （`HKCU\...\Themes\Personalize\ColorPrevalence = 1`），所以标题栏被画成主题色（深蓝）。
- 但一个窗口只有向 DWM 声明过"我是深色窗口"（属性
  `DWMWA_USE_IMMERSIVE_DARK_MODE`），Windows 才会用**深色主题的标题文字色（白）**。
  没声明时它用浅色主题的文字色（黑）画在这个深色标题栏上——于是活动时看不清；
  失焦时 Windows 走另一套非活动配色，反倒白了。
- LCL 源码里没有任何 `DWMWA_` / `DwmSetWindowAttribute` 调用，所以这是每个 LCL 程序的
  默认状态。旧 Fresnel 版同样如此（它的标题栏也是 `#070936` 深色），只是当时没人提。

修法（`MainUnit.pas` 的 `EnableDarkTitleBar`）：窗口建好后调用
`DwmSetWindowAttribute(hwnd, DWMWA_USE_IMMERSIVE_DARK_MODE=20, ...)`，
老系统回退用属性号 19；并且只在系统确实是深色模式时（读 `AppsUseLightTheme = 0`）才做，
浅色桌面上保持系统默认。

![活动（上）与非活动（下）两种状态](docs/title-bar-states.png)

如果希望标题栏不要跟随主题色、而是和窗体背景一个颜色，加两行即可（Win11 22H2+）：

```pascal
DwmSetWindowAttribute(Handle, 35 {DWMWA_CAPTION_COLOR}, @captionColorref, 4);
DwmSetWindowAttribute(Handle, 36 {DWMWA_TEXT_COLOR},    @textColorref,    4);
```

### 托盘：关窗口不能真关

`FormCloseQuery` 里只有 `FQuitting = True` 时才放行，否则 `CanClose := False` 并 `Hide`。
`FQuitting` 只在托盘菜单的"退出"里置位。另外要注册 `Application.AddOnQueryEndSessionHandler`：
否则 Windows 关机时走的是同一套关闭流程，程序会拒绝关闭而卡住关机。

### 图标资源要用 `fpcres` 编

`windres` 需要 `cpp`，本机 FPC 没带，会报 `cannot exec cpp`。改用 FPC 自带的转换器：

```bat
C:\lazarus\fpc\3.2.2\bin\x86_64-win64\fpcres.exe -of res appicon.rc -o appicon.res
```

生成的 `appicon.res` 已经是最终文件，仓库里直接带着；只有改图标时才需要重跑。

### 换了图标但资源管理器还显示旧的

Windows 的图标缓存是**按"文件路径 + 尺寸"分别存**的。实测遇到过：同一个 `.ico`，大图标已经是新的，
列表视图用的 16 px 小图标还是几小时前的版本；`ie4uinit -ClearIconCache` 也清不掉（当时有多个 explorer
进程各持一份缓存）。判断方法：把文件复制成新名字，新路径立刻显示正确 → 就是旧路径的缓存条目。

彻底清理：先 `taskkill /f /im explorer.exe`，再删 `%LOCALAPPDATA%\Microsoft\Windows\Explorer\iconcache_*.db`
和 `%LOCALAPPDATA%\IconCache.db`，最后 `start explorer.exe`（必须先停 explorer，否则文件被占用删不掉）。

本工程在图标改版时直接把 `portmon.ico` 改名为 `app-icon.ico` 绕开了这条缓存（新路径 = 新缓存条目），
`appicon.rc` 里同步改了引用。以后再换图标，遇到同样现象优先试"换个文件名"。

### DLL 只从 System32 加载（管理员运行时的劫持面）

程序经常以管理员身份运行，而本目录可能对普通用户可写。`LoadLibrary('uxtheme.dll')`
和静态导入的 `dwmapi.dll` 会先搜索应用目录；这两个 DLL 都不在 KnownDLLs，
应用目录里放一个同名恶意 DLL 就可能被加载——管理员启动时等于本地提权。

v2.0.2 起：

- `uxtheme.dll` 改用 `LoadLibraryExW(..., LOAD_LIBRARY_SEARCH_SYSTEM32)`；
- `dwmapi.dll` 从静态导入改成动态 `LoadLibraryExW` + `GetProcAddress`；
- 加载失败就降级（深色标题栏/滚动条不变），绝不回退到应用目录搜索。

新增第三方 DLL 时也要走同样的加载方式，不要直接 `LoadLibrary('xxx.dll')`。

### 双击弹 SmartScreen / 没有托盘图标：查目录的完整性标签

症状：exe 在本目录双击时弹「Windows 已保护你的电脑」，起来后关窗口没有托盘图标，
只能任务管理器杀掉；同一个 exe 拷到别的目录就正常。

这跟代码无关，是**目录被打了低完整性标记**（某个沙箱工具的副作用），文件会继承：

```
icacls "…\ComPortWatch" /T | findstr Mandatory
    Mandatory Label\Low Mandatory Level:(OI)(CI)(NW)      ← 目录
    Mandatory Label\Low Mandatory Level:(I)(NW)           ← 目录内每个文件
```

后果有两条：① 由该文件启动的进程会被降成 **Low**，`Shell_NotifyIcon` 向 Medium 的
任务栏注册图标会被 UIPI 拒绝 → 托盘图标建不出来，关窗口只是 Hide，没有退出入口；
② 双击走 `ShellExecuteEx`，低完整性文件被当不可信 → SmartScreen 拦截。

修法（一条命令，可逆）：

```
icacls "…\ComPortWatch" /setintegritylevel (OI)(CI)Medium /T
```

改完用 `findstr Mandatory` 复查应为 `Medium Mandatory Level`，双击进程完整性应为
Medium。写权限来自 DACL（`Everyone:(F)`），清除完整性标签不影响读写。

## 9. 验证结果（本机实测）

| 项目 | 结果 |
| --- | --- |
| 全新编译（删除 `lib\`） | 通过，无错误无警告 |
| 窗口尺寸 | 1226×1361，客户区 1200×1290（含历史区；v2.1.0 加宽前为 1041×1290） |
| 历史框单行 | 长名称（如 `Prolific USB-to-Serial Comm Port (COM15)`） | `WordWrap=False`，整条记录一行显示，底部出现水平滚动条 |
| 最大化布局 | 200% 屏最大化（5146×2826） | 端口列表与历史框同时扩展，状态行贴底；历史记录仍单行 |
| 程序体积 | 2.84 MB（无调试信息；-O1，未 strip） |
| 端口枚举 | 6 个，与设备管理器一致（COM1 / COM3 / COM4 / COM5 / COM6 / COM7） |
| 点击 `立即刷新` | 状态行时间戳刷新（截图像素差分确认） |
| 注入 `WM_DEVICECHANGE` | 事件计数 0 → 1（去抖后触发一次刷新） |
| 点击根行箭头 | 列表折叠/展开（像素差分确认） |
| 标题栏 | 深色模式下 `DWMWA_USE_IMMERSIVE_DARK_MODE = 1`，活动/非活动均为白字 |
| 托盘图标 | 系统托盘出现 `SystemTray.NormalButton`，名字为窗口标题，图标为 `app-icon.ico` |
| 关闭到托盘 | 发 `WM_CLOSE` 后窗口隐藏、进程存活；任务栏按钮从 46 个减到 45 个（只剩托盘项） |
| 托盘菜单 | 右键弹出 `打开(O)` / `语言` / `主题` / `退出(X)` 四项 |
| 语言切换 | 点右上角「中文 / English」或托盘菜单 | 标题、标签、按钮、状态行、监听行、托盘菜单即时切换；英文标题为 `ComPortWatch — Ports (COM & LPT)` |
| 主题切换 | 点右上角「深色 / 浅色」或托盘菜单 | 窗口、卡片、列表、按钮、历史框即时换色；浅色为 `#F5F6F8` / `#FFFFFF` / `#202328` |
| 选择持久化 | 切到 English + 浅色后重启 | 仍为 English + 浅色（`HKCU\Software\ComPortWatch`） |
| 历史行语言 | 切换语言后新增端口 | 新历史行使用当前语言；旧行保留原语言，颜色不变 |
| 菜单 `打开` | 点击后窗口重新显示 |
| 全局热键 Alt+Win+S（托盘） | 窗口收进托盘后按 `Alt+Win+S` | 窗口还原、显示并提到最前；底部监听行显示 `快捷键 Alt+Win+S 唤出` |
| 全局热键 Alt+Win+S（被遮挡） | 用别的窗口盖住本程序后按 `Alt+Win+S` | 窗口提到普通窗口最前；前台锁定被拒时短暂置顶兜底 |
| 全局热键 Alt+Win+S（按住） | 注册参数含 `MOD_NOREPEAT` | 按住不放时系统不重复投递 `WM_HOTKEY` |
| 菜单 `退出` | 点击后进程结束，退出码 0，托盘图标随之消失 |
| 变化气泡（新增） | 用 `PORTSIM` 测试构建造出 `COM99` 后，系统通知显示 `串口变化 / 新增 USB-SERIAL CH340 (COM99)` |
| 变化气泡（移除） | 删掉标记文件后显示 `串口变化 / 移除 USB-SERIAL CH340 (COM99)`（名称来自上一份快照） |
| 新增行高亮 | 新增 `COM99` 后该行整行变为黄绿 `#8CAE2A`、文字转深色（单行 24 px，其余行仍为 `#23272E`）；10 秒后仍保持高亮（最后新增的端口） |
| 端口顺序 | PORTSIM 新增 COM99 | COM99 追加到列表最后（原 5 个端口顺序不变）；移除后再新增仍排在最后 |
| 高亮行边界 | 新增行只染自己的整行 | 相邻行文字背景保持透明，不再被 Brush 染绿（v2.2.1） |
| 变化历史 | 加/拔 COM99 后历史框各多一行，格式 `【2026-11-02 16:10:11】【▲ 新增】【USB-SERIAL CH340 (COM99)】`；同名日志文件同步写入（带 UTF-8 BOM），重启后自动回读 |
| 历史行颜色 | 启动加载历史（含 ▲/▼） | 新增行绿色 `#4ADE80`、移除行蓝色 `#5AA9FF`，其他行浅灰；RichEdit 选择/Ctrl+C 正常 |
| 历史行颜色一致 | 启动加载历史，放大时间戳与正文 | 时间戳、箭头、端口名颜色一致；字体/字号显式设置后不再出现“头几个字符另一种颜色”的观感（v2.2.2） |
| 历史行首字符 | 第 3 行起检查行首 `【2` | v2.2.3 起每一行首字符（含 `【2`）都与整行同色；RichEdit 段落符按 `#13` 计 |
| 历史滚动 | 20 行日志时启动，视图首行索引 12/21（停在最新）；再连发 10 轮增删，首行索引 21/30，最新一条始终在视图内；滚轮下滚 0→6 行生效 |
| `清除历史记录` 按钮 | 真鼠标点击后弹出确认框（按钮为「清除」「取消」，默认「取消」）；点「取消」后 `.log` 仍在，点「清除」后文本框清空且 `.log` 被删除 |
| 单实例 | 连续启动 3 个 `ComPortWatch.exe`：始终只有 1 个进程，第 2、3 个退出码 0；收进托盘后再启动，窗口重新显示并抢到前台 |
| 标题版本号 | 读窗口标题 | `串口监视 — 端口 (COM 和 LPT) v2.5.0` |
| 串口占用（有占用） | 子进程独占打开 COM1 后 5 秒内截图 | 该行变为 `通信端口 (COM1)  ·  python.exe (PID 32044)`；独立控制台测试程序同样输出 `COM1=python.exe (PID 32044)` |
| 占用者颜色 | 占用 COM1 时截图 | 端口名保持浅灰 `#E4E7EB`，`· python.exe (PID …)` 为绿色 `#4ADE80`；其他行颜色不受影响 |
| 对象名尾部 NUL | scomm5.15 打开 COM5 | v2.1.1 显示 `USB-Enhanced-SERIAL CH343 (COM5)  ·  scomm5.15.exe (PID 179328)`；修复前 COM5 没有占用后缀 |
| pwsh7 运行时启动 | pwsh7 窗口打开时以管理员启动 | 窗口正常出现（v2.1.1）；主线程不在 `NtQueryObject`；扫描在后台线程，界面立即可操作 |
| 占用扫描线程 | 连续操作窗口/按钮，同时运行占用扫描 | `SendMessageTimeout(WM_NULL)` 10 次 0 次超时；占用结果每 5 秒更新；扫描线程不阻塞主线程 |
| 串口占用（无占用） | 关闭占用进程后再等 5 秒 | 后缀消失，行文本恢复原样 |
| 串口占用（不干扰通信） | 扫描过程中占用者持续持有 COM1 | 占用者的读写不受影响；本程序不打开任何串口（全程只读句柄表） |
| 历史箭头 | PORTSIM 测试构建造出 COM99 增删 | 文本框与日志文件均为 `【▲ 新增】` / `【▼ 移除】`，时间戳与端口名不变 |
| 依赖 | exe 不含 `sk4d` / `fresnel` 字样，不导入 Fresnel 的 DLL |

## 10. 后续可做

同旧版交接文档第 9 节（显示启用/禁用状态、VID/PID、COM 与 LPT 分组、复制到剪贴板）。
端口占用检测已在 v2.2.3 做了。托盘常驻也已经做了。

如果还要继续做托盘相关的，可以加：端口变化时弹气泡提示（`TrayIcon.BalloonHint`）、
双击托盘图标、或者"启动时最小化到托盘"。

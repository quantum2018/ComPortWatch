# ComPortWatch

<p align="center">
  <b>简体中文</b> | <a href="README.en.md">English</a>
</p>

> 一个轻量、事件驱动的 Windows 串口监视器：实时显示串口增删、当前占用进程和历史记录；托盘常驻，支持全局热键、中英文切换、深浅色主题和设置窗口。尤其适合 ESP32、STM32、Arduino 等多串口嵌入式调试。
>
> **English** — A lightweight, event-driven serial port monitor for Windows with tray support, a configurable global hotkey, bilingual UI, dark/light themes, and a settings dialog. Especially useful for multi-port embedded debugging (ESP32, STM32, Arduino).

<p align="center">
  <img src="docs/ui-main.png" width="560" alt="ComPortWatch 主界面（中文 / 深色主题）">
</p>

[![Version](https://img.shields.io/badge/version-2.6.2-blue)](https://github.com/quantum2018/ComPortWatch/releases/latest)
[![License](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
![Platform](https://img.shields.io/badge/platform-Windows%2010%20%7C%2011%20x64-lightgrey)
![Free Pascal](https://img.shields.io/badge/Free%20Pascal-3.2.2-blue)
![Lazarus](https://img.shields.io/badge/Lazarus-5.0RC1-orange)
![Dependencies](https://img.shields.io/badge/dependencies-LCL%20only-brightgreen)

<p align="center">
  <a href="https://github.com/quantum2018/ComPortWatch/releases/latest">
    <img src="https://img.shields.io/badge/Download_ComPortWatch.exe-v2.6.2-2ea44f?style=for-the-badge&logo=windows" alt="Download ComPortWatch for Windows">
  </a>
</p>

<p align="center">
  <sub>Windows x64 单文件 · 无需 .NET / 运行库 · 不打开串口，不会让 Arduino 复位</sub>
</p>

ComPortWatch 是旧 Fresnel 版串口监视器的 LCL 重写版：不依赖 `sk4d.dll`，单个
`ComPortWatch.exe` 即可运行。它**不打开串口**，只通过 Windows 的设备变更消息和
系统句柄表观察端口，因此不会影响串口通信，也不会让 Arduino 等设备复位。

项目使用 **Free Pascal（Object Pascal）** 编写，在 **Lazarus IDE 5.0RC1 + LCL**
中开发和构建；工程文件是 `ComPortWatch.lpi`。

---

## 目录

- [功能特性](#功能特性)
- [背景](#背景)
- [技术栈](#技术栈)
- [用途与适用场景](#用途与适用场景)
- [界面预览](#界面预览)
- [快速开始](#快速开始)
- [使用说明](#使用说明)
- [配置](#配置)
- [从源码构建](#从源码构建)
- [技术实现](#技术实现)
- [项目结构](#项目结构)
- [版本历史](#版本历史)
- [已知限制](#已知限制)
- [常见问题](#常见问题)
- [官方版本与维护政策](#官方版本与维护政策)
- [贡献](#贡献)
- [致谢](#致谢)
- [License](#license)

---

## 功能特性

### 串口监控

- **双数据源枚举**：SetupAPI 的设备类 `Ports` + 注册表
  `HKLM\HARDWARE\DEVICEMAP\SERIALCOMM`，取并集去重，显示友好名称，例如
  `USB-SERIAL CH340 (COM6)`。
- **事件驱动，不轮询**：隐藏顶层窗口接收 `WM_DEVICECHANGE`，250 ms 去抖；
  另加 30 秒兜底扫描，补“设备树没变化但虚拟串口出现/消失”的情况。
- **签名比对**：每次刷新把端口列表拼成签名，没变化就不碰界面，不闪屏。
- **按出现顺序排列**：老端口在前，新出现（包括拔掉后重插）追加到列表末尾；
  最新出现的端口固定在最后。
- **新增高亮**：新增端口整行高亮；10 秒后只保留最后新增端口的高亮，直到下一个
  新端口出现，方便一眼定位最新端口。

### 串口占用检测

- 每 5 秒读取一次系统句柄表，显示当前打开每个 COM 口的进程，例如
  `python.exe (PID 1234)`。
- 全程只读，不打开串口、不改 DTR/RTS，不影响正在通信的设备。
- 在后台线程执行；个别驱动查询会限时 250 ms，超时的对象加入黑名单，不会卡住界面。
- 普通权限下能看到当前用户进程；管理员权限能看到的占用者更完整。

<p align="center">
  <img src="docs/port-owner-latest.png" width="560" alt="COM1 被 python.exe 占用时的端口列表">
</p>

> 图中列表行尾的绿色文字就是占用者：`python.exe (PID 931812)`。程序只读取系统
> 句柄表，不会打开串口，也不会干扰正在通信的设备。

### 历史与日志

- 窗口下部是只读 RichEdit 历史框：每次端口增删写一行
  `【时间戳】【▲ 新增 / ▼ 移除】【端口内容】`。
- 新增行绿色、移除行蓝色；支持选择、`Ctrl+C`、鼠标滚轮和滚动条。
- 历史框保留最近 500 行；日志文件是全量追加，UTF-8 带 BOM，记事本/Excel 打开
  中文不乱码。
- 启动时自动回读日志最后 200 行，重启后仍能看到之前的变化。
- 日志默认在 exe 同目录；目录不可写时自动退到
  `%LOCALAPPDATA%\ComPortWatch\ComPortWatch-history.log`。
- 「清除历史记录」按钮会同时清空窗口和日志文件，删除前有确认框。

### 托盘与全局热键

- 关闭窗口只是收进托盘，程序继续运行；左键点击托盘图标或菜单「打开」即可唤回。
- 右键菜单：`打开` / `设置` / `退出`。
- **全局热键 `Alt+Win+S`**：窗口在托盘、最小化或被其他窗口盖住时，按下即可
  还原、显示并提到最前，无需先找托盘图标。
- 单实例：已经有实例在运行时，再次双击只会把原窗口叫回来，不会出现第二个托盘
  图标或第二份日志。

### 设置窗口

主界面右上角「设置」或托盘菜单「设置」打开统一设置窗口，集中管理：

- **界面语言**：中文 / English；
- **界面主题**：深色 / 浅色；
- **呼出快捷键**：从预设组合键中选择：

| 组合键 | 说明 |
| --- | --- |
| `Alt+Win+S` | 默认 |
| `Ctrl+Alt+S` | |
| `Ctrl+Shift+S` | |
| `Alt+Shift+S` | |
| `Ctrl+Alt+W` | |
| `Ctrl+Shift+W` | |

- 点「确定」后立即生效并保存；如果选中的快捷键已被其他程序占用，对话框会提示
  并保持打开，换一个再试即可。
- 预设列表在 `SettingsForm.pas` 的 `BuildUi` 里，可按需增删。

<p align="center">
  <img src="docs/settings.png" width="460" alt="设置窗口：语言、主题、呼出快捷键">
</p>

### 中英文切换与主题

- 界面可在 **中文 / English** 之间即时切换；标题、标签、按钮、状态行、托盘菜单、
  气泡和确认框都会更新。
- 提供 **深色 / 浅色** 两套主题；窗口、端口列表、按钮、历史框和标题栏一起换色。
- 语言和主题选择保存在 `HKCU\Software\ComPortWatch`，下次启动继续使用。
- 历史框里已经写入的旧记录保留当时的语言；新记录按当前语言写入。

### 其它

- **DPI 感知**：按屏幕缩放原生渲染，高 DPI 屏文字和图标清晰。
- **无外部依赖**：只使用 FPC 自带的 LCL，不需要 Fresnel、`.NET` 或额外运行库。
- **单文件发布**：图标、清单都嵌在 exe 里。

---

## 背景

ComPortWatch 最早是一个基于 Fresnel 控件集的内部串口监视工具。本仓库是它的
Lazarus LCL 重写版：界面和核心功能保持一致，但去掉了 Fresnel 和 `sk4d.dll`
依赖，单个 exe 就能运行；在此基础上增加了占用检测、历史日志、托盘热键、
中英文切换和深浅色主题。

<p align="center">
  <img src="docs/side-by-side.png" width="720" alt="旧 Fresnel 版（左）与 LCL 版（右）对比">
</p>

---

## 技术栈

| 项目 | 说明 |
| --- | --- |
| 编程语言 | **Object Pascal**，使用 **Free Pascal 3.2.2** 编译（x86_64-win64） |
| 开发环境 | **Lazarus IDE 5.0RC1**；工程文件 `ComPortWatch.lpi` |
| GUI 框架 | **LCL**（Lazarus Component Library），标准 Windows 控件 + 自绘端口列表 |
| 系统接口 | Win32、SetupAPI、DWM、uxtheme、RichEdit、Registry |
| 构建 | `lazbuild ComPortWatch.lpi`，或在 Lazarus IDE 中 Build |
| 发布形态 | 单个原生 Windows x64 exe，无 .NET/运行库/外部 DLL |

---

## 用途与适用场景

ComPortWatch 不是串口终端，也不读写串口数据。它解决的是另一类问题：
**在调试嵌入式设备时，快速确认“系统现在有哪些串口、它们叫什么、被谁占用、
什么时候出现或消失”**。

### 它解决什么问题

- 插上开发板后 Windows 分配的 COM 号变了，烧录工具/脚本还指向旧端口；
- 烧录或串口助手提示“端口被占用 / 无法打开 COMx”，但不知道是哪个程序占着；
- 同时连接多块开发板、USB Hub 或扩展坞，需要一眼看清所有端口和对应设备；
- 设备偶发掉线/重新枚举，想回看它是什么时候消失、什么时候重新出现；
- 调试时不想让监视工具占用串口，更不想因为打开端口触发 DTR/RTS 复位。

### 核心优势

| 优势 | 说明 |
| --- | --- |
| **不占用串口** | 只读系统句柄表，不打开串口、不改 DTR/RTS；不会和串口助手/烧录工具抢端口，监视工具本身也不会让 Arduino/ESP32 复位 |
| **占用者定位** | 每 5 秒显示占用 COM 口的进程名和 PID，直接看到是谁占着端口 |
| **事件驱动** | 设备插拔由 `WM_DEVICECHANGE` 驱动，250 ms 去抖；端口增删即时反映，30 秒兜底扫描补虚拟串口 |
| **多串口友好** | 一次列出全部 COM 口、友好名称和占用者；按出现顺序排列，最新端口固定在末尾并保持高亮 |
| **变化可追溯** | 窗口历史和 UTF-8 日志记录每次增删，可回看“什么时候掉线/重新枚举” |
| **常驻不打扰** | 关闭窗口收进托盘，`Alt+Win+S` 随时唤回；不占任务栏 |
| **零依赖** | 单个 exe，无需 .NET/运行库/外部 DLL；普通权限即可运行（管理员能看到更多占用者） |
| **多环境适配** | 中英文切换、深浅色主题、DPI 感知，适合多显示器和高分屏开发环境 |

### 特别适合的领域

#### 多串口嵌入式开发（ESP32 / STM32 / Arduino 等）

- 同时连接多块开发板、USB 转串口（CH340、CP210x、FTDI、CH343）时，快速确认
  每个 COM 口对应哪块板；
- ESP32 使用 `idf.py monitor`、PlatformIO、Arduino IDE，STM32 使用
  STM32CubeIDE / STM32CubeProgrammer 时，先用 ComPortWatch 确认端口没被其他
  工具占用；
- 串口被占用导致下载失败时，直接看到占用进程，关掉冲突程序即可；
- 监视工具不打开端口，不会触发 ESP32 自动下载电路或 Arduino 的 DTR 复位。

#### 烧录 / 下载失败排查

- 烧录工具报“打不开端口”“访问被拒绝”时，先看占用者列表；
- 确认是串口助手、另一个 IDE、后台服务还是残留进程占着端口；
- 处理完冲突后，端口状态和历史记录都会同步更新。

#### 多设备测试台 / 产线

- 一台机器连接多个 USB 转串口设备时，集中查看所有端口及其占用者；
- 插拔设备后通过历史记录核对枚举顺序和 COM 号分配；
- 适合需要反复插拔、记录端口变化的测试工位。

#### USB 转串口 / 虚拟串口驱动验证

- 安装 CH340、CP210x、FTDI 等驱动后，确认系统是否分配了 COM 口、名称是否正确；
- 检查蓝牙 SPP、虚拟串口对（如 `COM11` / `COM12`）是否正常出现；
- 设备管理器里看不到端口时，用 ComPortWatch 交叉确认系统枚举结果。

#### 串口占用审计

- 不确定某个 COM 口为什么一直打不开时，直接看占用进程和 PID；
- 对需要长时间占用串口的采集程序、测试脚本做占用排查。

### 与串口终端 / IDE 配合使用

ComPortWatch 只负责“端口层”的观察，不传输数据。推荐和下面的工具一起用：

- **串口终端**：PuTTY、Tera Term、SecureCRT、各种串口助手；
- **嵌入式工具**：`idf.py monitor`、PlatformIO、Arduino IDE Serial Monitor、
  STM32CubeIDE；
- **烧录工具**：esptool、STM32CubeProgrammer、AVRDude。

分工：ComPortWatch 负责端口是否存在、被谁占用、什么时候变化；终端/IDE 负责
实际收发数据。

### 典型工作流

1. 启动 ComPortWatch，关闭窗口收进托盘；
2. 插上 ESP32 / STM32 / Arduino 开发板；
3. 托盘气泡提示新增端口，按 `Alt+Win+S` 唤回窗口；
4. 确认新 COM 口、友好名称和占用者；
5. 在烧录工具或 IDE 中选择该端口；
6. 如果烧录失败，回到 ComPortWatch 查看占用者，关闭冲突程序；
7. 需要复现掉线时，查看历史/日志中的时间点。

---

## 界面预览

| 主界面（中文 / 深色） | 设置窗口 |
| --- | --- |
| ![主界面](docs/ui-main.png) | ![设置窗口](docs/settings.png) |

| 串口占用检测 | 端口变化历史 |
| --- | --- |
| ![占用检测](docs/port-owner-latest.png) | ![历史记录](docs/port-history.png) |

<details>
<summary>更多截图（历史记录、新增高亮、托盘气泡）</summary>

| 端口变化历史 | 新增端口高亮 |
| --- | --- |
| ![历史记录](docs/port-history.png) | ![新增高亮](docs/new-port-highlight.png) |

| 新增串口气泡 | 移除串口气泡 |
| --- | --- |
| ![新增气泡](docs/balloon-added.png) | ![移除气泡](docs/balloon-removed.png) |

</details>

> 浅色主题截图中标题栏仍是深色，是因为测试机是 Windows 10 且系统使用深色主题：
> Windows 10 不支持单独强制浅色标题栏，窗口内容区域已经完全是浅色。Windows 11
> 上会尝试 `DWMWA_CAPTION_COLOR` / `DWMWA_TEXT_COLOR`，标题栏也会变浅。

---

## 快速开始

### 系统要求

- Windows 10 / 11，64 位（x64）
- 不需要安装 .NET、Java 或其他运行库
- 运行不需要管理员权限；以管理员运行能看到更完整的串口占用者

### 直接运行

1. 从 [Releases](https://github.com/quantum2018/ComPortWatch/releases/latest) 下载
   `ComPortWatch.exe`（v2.6.2，Windows x64，单文件）；或按[从源码构建](#从源码构建)自行编译。
2. 双击运行。窗口出现后即可查看当前串口列表。
3. 点窗口关闭按钮 → 收进托盘；在托盘菜单里选「退出」才会真正结束进程。
4. 收进托盘后按 `Alt+Win+S` 可以随时把窗口叫回最前。

**校验下载文件（可选）**：

```powershell
Get-FileHash .\ComPortWatch.exe -Algorithm SHA256
# 期望：EA62707A893FA228F43670E8152C0D04139EB8F15F1BFD42936D13A3C8DB8763
```

> **未做代码签名**：首次运行时 Windows SmartScreen 可能提示「已保护你的电脑」。
> 点「更多信息 → 仍要运行」即可，文件哈希应与上面的 SHA256 一致。程序不联网、
> 不写系统目录，源码全部在本仓库，可自行编译核对。

### 首次使用建议

- 插拔一个 USB 转串口设备，观察列表变化、气泡和历史记录。
- 打开一个占用串口的程序（如串口助手），5 秒内列表行尾会出现进程名和 PID。
- 在「设置」窗口切换 **English** 和 **浅色**，确认语言/主题偏好已保存。
- 打开右上角「设置」，可以集中修改语言、主题和 `Alt+Win+S` 呼出快捷键。

---

## 使用说明

### 主界面

| 区域 | 说明 |
| --- | --- |
| 顶部标题 | 端口列表标题与右上角「设置」入口 |
| `立即刷新` / `Refresh` | 立即重新读取端口；没有变化时不重绘 |
| 端口列表 | 每行显示友好名称；右侧绿色文字是占用进程 |
| `端口变化历史` | 最近 500 条端口增删记录，按类型着色 |
| `清除历史记录` | 清空窗口历史和日志文件（需要确认） |
| 状态行 | `共 N 个串口 · 新增/移除 COMx (时间)` |
| 监听行 | 事件计数、兜底扫描次数、快捷键状态和最后变更时间 |

### 端口列表顺序

- 程序启动时，当前已有的端口按 COM 号作为初始顺序；
- 之后新出现的端口追加到末尾；拔掉的端口被移除，重插时重新排到最后；
- 最后新增的端口保持高亮，直到下一个新端口出现或它被拔掉；
- 顺序是**本次运行期间**的出现顺序，重启后按 COM 号重新初始排序。

### 托盘

- **关闭窗口**：只是隐藏，程序继续在托盘运行。
- **左键单击托盘图标**：打开窗口。
- **右键菜单**：
  - `打开`：唤回窗口；
  - `语言`：中文 / English；
  - `主题`：深色 / 浅色；
  - `退出`：真正结束进程（系统关机/注销也会正常退出）。
- 端口增删时弹出系统托盘气泡，显示友好名称。

### 全局热键

默认组合键：**`Alt+Win+S`**（即 `Alt` + `Windows` + `S`）。

- 窗口隐藏、最小化或被其他窗口遮挡时都能触发；
- 按下后窗口还原、显示并提到最前；
- 按住不放不会重复触发（注册时带 `MOD_NOREPEAT`）；
- 如果组合键被其他程序占用，底部监听行会显示
  `快捷键 Alt+Win+S 被占用` / `hotkey Alt+Win+S unavailable`，其余功能不受影响；
- 在「设置」窗口的「呼出快捷键」里可以从预设列表换一个组合键（见
  [设置窗口](#设置窗口)）。

### 语言与主题

- 全部在右上角「设置」窗口里切换：
  - 界面语言：中文 / English；
  - 界面主题：深色 / 浅色。
- 点「确定」后立即生效，不需要重启。
- 选择保存在注册表，下次启动自动恢复。
- 主界面和托盘菜单不再放语言/主题快捷项，入口统一在设置窗口。

### 历史与日志

- 历史行格式：
  - 中文：`【2026-12-07 21:37:48】【▲ 新增】【USB 串行设备 (COM25)】`
  - 英文：`【2026-12-07 21:37:48】【▲ Added】【USB 串行设备 (COM25)】`
- 端口名来自系统设备描述，通常保持系统语言，不随界面语言翻译。
- 日志文件默认路径：`ComPortWatch.exe` 同目录的
  `ComPortWatch-history.log`。
- 如果 exe 所在目录不可写（例如 `Program Files`），日志会写到
  `%LOCALAPPDATA%\ComPortWatch\ComPortWatch-history.log`。
- 日志只追加；每次写完立即关闭，不会长时间占用文件。

---

## 配置

程序在注册表中保存以下设置：

```
HKEY_CURRENT_USER\Software\ComPortWatch
    Language        REG_SZ       zh | en
    Theme           REG_SZ       dark | light
    HotkeyModifiers REG_DWORD    Win32 修饰符（含 MOD_NOREPEAT = $4000）
    HotkeyVK        REG_DWORD    主键虚拟键码
    HotkeyText      REG_SZ       显示文本，如 Alt+Win+S
```

- 未设置或读取失败时使用默认值：中文 + 深色 + `Alt+Win+S`。
- 修改后无需重启；直接在主界面或托盘菜单切换即可。
- 想恢复默认：删除 `HKCU\Software\ComPortWatch` 整个键，或在设置窗口里重新选择。

---

## 从源码构建

项目使用 **Free Pascal** 编写，推荐用 **Lazarus IDE** 打开 `ComPortWatch.lpi`
开发和调试；命令行构建使用 `lazbuild`。

### 依赖

- [Lazarus](https://www.lazarus-ide.org/) 5.0RC1 或兼容版本（含 LCL）
- FPC 3.2.2 x86_64
- 项目只依赖 LCL，不需要安装额外的包

### 命令行构建

在项目根目录执行：

```bat
lazbuild ComPortWatch.lpi
```

如果 `lazbuild` 不在 `PATH`，可以使用 Lazarus 安装目录下的
`lazbuild.exe`（例如 `C:\Lazarus\lazbuild.exe`）。生成 `ComPortWatch.exe`，
中间文件在 `lib\x86_64-win64\`。

### Lazarus IDE

1. 用 Lazarus 打开 `ComPortWatch.lpi`；
2. 选择目标平台 `Win64`；
3. `Run` → `Build`（或 `F9` 编译并运行）。

### 发布

发布时只需要 `ComPortWatch.exe`。图标和清单已经嵌入 exe，不需要附带图片、
DLL 或配置文件。

---

## 技术实现

### 事件驱动，而不是轮询

- `PortNotify.pas` 在 UI 线程创建一个隐藏的顶层窗口，系统会把
  `WM_DEVICECHANGE` 广播给它；同时用 `RegisterDeviceNotification` 注册 COM
  端口设备接口，拿到更具体的事件。
- 事件成串到来时用 250 ms 一次性定时器去抖，只刷新一次。
- 30 秒兜底扫描只处理“设备树没变化但端口出现/消失”的虚拟串口。
- 每次刷新生成端口签名（`COM1=名称#13...`），签名不变就不重绘。

### 串口占用检测

- 用 `NtQuerySystemInformation(SystemExtendedHandleInformation)` 枚举系统句柄；
- 只保留 `File` 类型、`GetFileType = FILE_TYPE_CHAR` 的句柄，跳过控制台/伪控制台；
- `DuplicateHandle` + `NtQueryObject` 读取设备对象名，再用 `QueryDosDevice`
  映射到 `COMx`；
- `QueryFullProcessImageName` 把 PID 转成进程名；
- `NtQueryObject` 放在短命线程中最多等 250 ms，超时的对象指针加入黑名单；
- 整个扫描在后台线程每 5 秒执行一次，结果通过 `Synchronize` 回主线程。

### 历史框

- 使用 Windows RichEdit（`Msftedit.dll` 的 `RICHEDIT50W`，不可用时退回
  `richedit20.dll`），支持逐行着色、选择、复制和滚动；
- 行分隔统一用 `#13`，避免 CRLF 归一化导致行首字符着色偏移；
- 每行显式设置字体、字号和颜色，避免数字/括号走字体回退。

### 语言与主题

- `AppSettings.pas` 提供 `L(中文, English)`、全局 `GLanguage` / `GTheme` 以及
  呼出热键的 `GHotkeyModifiers` / `GHotkeyVK` / `GHotkeyText`；
- `AppTheme.pas` 提供深色/浅色两套颜色常量和 `ThemeXxx()` 函数；
- `PortList.pas`、`HistoryView.pas`、`MainUnit.pas` 绘制时实时取主题颜色；
- 切换语言/主题后调用 `ApplyLanguage` / `ApplyTheme` 重设文本和颜色，
  不需要重建窗口；
- `SettingsForm.pas` 是统一的设置对话框；快捷键使用预设列表，避免与系统热键/
  输入法抢键。设置窗口打开期间会先注销全局热键，确定后由主窗体验证并重新注册。

### DPI 感知

- 清单声明 system DPI aware；
- 所有 96 dpi 设计尺寸通过 `US()` 按屏幕 PPI 换算；
- 窗口默认客户区 1200×1290（逻辑 600×645），最大化时列表和历史框一起扩展。

---

## 项目结构

| 路径 | 说明 |
| --- | --- |
| `ComPortWatch.lpr` | 程序入口：单实例互斥、资源引用、创建主窗体 |
| `MainUnit.pas` / `.lfm` | 主窗口与全部界面逻辑、语言/主题/设置应用 |
| `SettingsForm.pas` | 设置窗口：语言、主题、呼出快捷键预设 |
| `AppSettings.pas` | 语言/主题/快捷键状态、`L()` 双语文本、注册表持久化 |
| `AppTheme.pas` | 深色/浅色调色板、主题颜色函数、DPI 换算 |
| `PortList.pas` | 自绘端口列表（行、箭头、滚动条、高亮） |
| `PortEnum.pas` | 串口枚举（SetupAPI + 注册表），含 `PORTSIM` 测试钩子 |
| `PortNotify.pas` | 隐藏通知窗口、`WM_DEVICECHANGE`、全局热键 |
| `PortOwners.pas` | 串口占用检测（系统句柄表 → 设备名 → 进程名） |
| `HistoryView.pas` | RichEdit 历史框与逐行着色 |
| `ComPortWatch.lpi` | Lazarus 工程文件 |
| `LICENSE` | MIT 许可证 |
| `README.en.md` | English README（与本文互相切换） |
| `app-icon.ico` / `appicon.rc` | 程序图标与资源脚本 |
| `docs/` | 截图、图标源文件和开发文档 |
| `docs/DEVELOPMENT.md` | 早期 README 的技术细节备份（内部开发参考） |

更深入的实现说明、调试记录和历史变更，见 [`docs/DEVELOPMENT.md`](docs/DEVELOPMENT.md)。

---

## 版本历史

| 版本 | 日期 | 主要变更 |
| --- | --- | --- |
| 1.0.0 | 2026-11-02 | 引入版本号并显示在标题栏；历史行加 ▲/▼ 方向箭头 |
| 1.1.0 | 2026-11-08 | 新增串口占用检测（系统句柄表，显示占用进程与 PID） |
| 2.0.0 | 2026-11-08 | 版本号统一到 2.x，占用检测并入 2.x 系列 |
| 2.0.1 | 2026-11-08 | 修复启动无窗口：`NtQueryObject` 改为限时查询并跳过控制台句柄 |
| 2.0.2 | 2026-11-08 | 安全与稳定性加固：单实例失败即退出、占用扫描移到后台线程、DLL 只从 System32 加载 |
| 2.1.0 | 2026-11-09 | 历史框单行不折行，窗口加宽并支持响应式布局 |
| 2.1.1 | 2026-11-09 | 修复 COM5 被 scomm 占用却漏报（对象名尾部 NUL） |
| 2.2.0 | 2026-11-09 | 端口变化历史按类型着色（新增绿 / 移除蓝） |
| 2.2.1 | 2026-11-09 | 修复新增串口高亮误染下一行文字 |
| 2.2.2 | 2026-11-10 | 修复历史行首字符颜色与整行不一致 |
| 2.2.3 | 2026-11-10 | 修复历史行首逐行漏色（行分隔统一用 `#13`） |
| 2.3.0 | 2026-11-16 | 新增全局快捷键 `Win+N` 唤回窗口 |
| 2.3.1 | 2026-11-16 | 主程序注释增加版本变更记录 |
| 2.3.2 | 2026-11-19 | 快捷键改为 `Alt+Win+S`（`Win+N` 在 Win11 被系统占用） |
| 2.4.0 | 2026-12-07 | 端口按出现顺序排序，最新端口固定在末尾并保持高亮 |
| 2.5.0 | 2026-12-07 | 新增中英文切换与深色/浅色两套主题，可保存选择 |
| 2.6.0 | 2026-12-07 | 新增设置窗口：语言、主题、呼出快捷键集中配置并保存 |
| 2.6.1 | 2026-12-07 | 语言/主题切换统一到设置窗口，主界面只保留「设置」入口 |
| 2.6.2 | 2026-12-07 | 设置窗口字体大小与主窗口一致 |

---

## 已知限制

- **只监视“端口是否存在/被谁占用”**：不读取串口数据，不能替代串口调试助手。
- **占用者可见性受权限限制**：普通权限下部分系统服务/其他用户进程的句柄不可见，
  显示结果可能不完整；以管理员运行会更完整。
- **Windows 10 浅色标题栏**：系统使用深色主题时，浅色应用的标题栏仍跟随系统保持
  深色；窗口内容区域是浅色。Windows 11 会尝试自定义标题栏颜色。
- **历史语言混合**：切换语言前写入的历史行保留原语言，只有新行使用当前语言。
- **端口顺序按本次运行的出现顺序**：重启后按当前 COM 号重新初始化。
- **仅支持 Windows x64**：项目使用 Windows API（SetupAPI、DWM、uxtheme 等）。

---

## 常见问题

<details>
<summary><b>托盘里没有图标，或者关闭窗口后找不到程序？</b></summary>

先确认程序进程仍在（任务管理器）。如果托盘图标不可见，可能是 Windows 把图标
收进了隐藏区域；也可以在任务栏设置里把 ComPortWatch 设为始终显示。若 exe 所在
目录被标记为“低完整性”，可能出现 SmartScreen 拦截或托盘图标异常；把 exe 放到
普通目录并解除文件“阻止”即可。详见 `docs/DEVELOPMENT.md` 中「双击弹 SmartScreen /
没有托盘图标：查目录的完整性标签」一节。
</details>

<details>
<summary><b>按 Alt+Win+S 没有反应？</b></summary>

看底部监听行：

- `快捷键 Alt+Win+S 唤出`：注册成功，可以正常使用；
- `快捷键 Alt+Win+S 被占用`：组合键被其他程序或系统占用。打开主界面右上角的
  「设置」或托盘菜单「设置」→「呼出快捷键」，从预设列表换一个组合键即可。
</details>

<details>
<summary><b>为什么端口不是按 COM1、COM2 的顺序显示？</b></summary>

程序按“出现顺序”显示：启动时已有端口按 COM 号初始化，之后新插入/重插的端口
追加到列表最后。这样最新出现的端口总在底部，并保持高亮。重启后会重新按 COM
号初始化。
</details>

<details>
<summary><b>日志文件在哪里？</b></summary>

优先在 `ComPortWatch.exe` 同目录；如果目录不可写，退到
`%LOCALAPPDATA%\ComPortWatch\ComPortWatch-history.log`。点「清除历史记录」会
同时删除窗口内容和日志文件。
</details>

<details>
<summary><b>为什么有些占用进程看不到？</b></summary>

占用检测只读取当前账号有权限访问的句柄。系统服务、其他用户或其他会话中的进程
可能需要管理员权限才能看到。程序不会为了检测而打开串口，也不会干扰通信。
</details>

<details>
<summary><b>怎么恢复默认语言/主题？</b></summary>

删除注册表键 `HKCU\Software\ComPortWatch`，或在「设置」窗口里切回中文 + 深色。
默认值是 `Language=zh`、`Theme=dark`、`Alt+Win+S`。
</details>

<details>
<summary><b>怎么真正退出程序？</b></summary>

窗口关闭只是收进托盘。请右键托盘图标 → `退出`。系统关机/注销时程序也会正常
退出。
</details>

---

## 官方版本与维护政策

- **官方仓库**：<https://github.com/quantum2018/ComPortWatch>
- **官方发布**：<https://github.com/quantum2018/ComPortWatch/releases>
- 官方 `main` 分支和 Release 只由维护者 `quantum2018` 合并/发布；当前仓库没有
  其他协作者，其他人没有直接写权限。
- 本项目采用 **MIT License**：你可以自由下载、复制、fork、修改和分发，但
  fork 或修改版是独立项目，**不得冒充官方 ComPortWatch**，也不应使用官方
  名称/图标误导用户。
- 欢迎 Issue 和 Pull Request；是否合并进官方仓库由维护者决定。

---

## 贡献

- 欢迎提交 Issue 和 Pull Request。
- 修改代码前建议先读 [`docs/DEVELOPMENT.md`](docs/DEVELOPMENT.md)，里面记录了架构、
  历史踩坑和验证方法。
- 每次修改代码请递增 `MainUnit.pas` 的 `cAppVersion`，并在文件头
  「七、版本变更记录」中补一行
  `【时间戳】【版本号】【变更说明】`（单行不换行）。
- 提交前请至少完成一次 `lazbuild ComPortWatch.lpi`，确保零错误。

---

## 致谢

- 图标：**Vga icons created by Nendra Wahyu - Flaticon**，按
  [Flaticon](https://www.flaticon.com/) 免费授权在项目中署名。
- 界面与架构来自旧 Fresnel 版 ComPortWatch 的 LCL 重写。
- 使用 [Lazarus](https://www.lazarus-ide.org/) / Free Pascal 和 LCL 构建。

---

## License

本项目采用 **MIT License** 开源，详见 [`LICENSE`](LICENSE)。

你可以自由使用、修改、分发和商用，但需要保留版权声明和许可证声明。

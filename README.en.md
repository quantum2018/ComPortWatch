# ComPortWatch

<p align="center">
  <b>English</b> | <a href="README.md">简体中文</a>
</p>

> A lightweight, event-driven serial port monitor for Windows: live port add/remove, the process currently owning each port, and a change history. Tray-resident, with a configurable global hotkey, bilingual UI, dark/light themes, and a settings dialog. Especially useful for multi-port embedded debugging (ESP32, STM32, Arduino).

<p align="center">
  <img src="docs/ui-main-en.png" width="560" alt="ComPortWatch main window (English / dark theme)">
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
  <sub>Single Windows x64 executable · no .NET or runtime · never opens the port, so no DTR reset</sub>
</p>

ComPortWatch is an LCL rewrite of the original Fresnel-based serial port monitor.
It does not depend on `sk4d.dll`; a single `ComPortWatch.exe` is enough. It **never
opens the serial ports**. It only observes the Windows device-change messages and
the system handle table, so it does not disturb serial traffic and does not reset
Arduino/ESP32 boards.

The project is written in **Free Pascal (Object Pascal)** and developed/built with
the **Lazarus IDE 5.0RC1 + LCL**; the project file is `ComPortWatch.lpi`.

---

## Contents

- [Features](#features)
- [Background](#background)
- [Tech stack](#tech-stack)
- [Use cases](#use-cases)
- [Screenshots](#screenshots)
- [Quick start](#quick-start)
- [Usage](#usage)
- [Configuration](#configuration)
- [Build from source](#build-from-source)
- [How it works](#how-it-works)
- [Project layout](#project-layout)
- [Version history](#version-history)
- [Known limitations](#known-limitations)
- [FAQ](#faq)
- [Official version and maintenance policy](#official-version-and-maintenance-policy)
- [Contributing](#contributing)
- [Acknowledgements](#acknowledgements)
- [License](#license)

---

## Features

### Port monitoring

- **Two data sources**: the SetupAPI `Ports` device class plus the registry key
  `HKLM\HARDWARE\DEVICEMAP\SERIALCOMM`. Results are merged and de-duplicated, with
  friendly names such as `USB-SERIAL CH340 (COM6)`.
- **Event-driven, no polling**: a hidden top-level window receives
  `WM_DEVICECHANGE`; bursts are debounced for 250 ms. A 30-second fallback scan
  covers virtual ports that appear/disappear without a device-tree change.
- **Signature comparison**: the port list is reduced to a signature; if nothing
  changed, the UI is not touched, so it never flickers.
- **Ordered by appearance**: existing ports stay in front; newly appeared ports
  (including re-plugged ones) are appended to the end.
- **Latest-port highlight**: newly added ports are highlighted. After 10 seconds,
  only the last newly added port keeps its highlight until the next new port appears.

### Port ownership detection

- Every 5 seconds it reads the system handle table and shows which process is
  currently using each COM port, for example `python.exe (PID 1234)`.
- Read-only: it never opens a port and never changes DTR/RTS, so it does not
  disturb a device that is communicating.
- Runs on a background thread. Slow driver queries are limited to 250 ms; timed-out
  objects are blacklisted so the UI never freezes.
- Under normal user rights it shows the current user's processes. Running as
  administrator reveals more owners.

### History and logging

- A read-only RichEdit history pane appends one line per port add/remove:
  `【timestamp】【▲ added / ▼ removed】【port】`.
- Added rows are green, removed rows are blue. Selection, `Ctrl+C`, the mouse
  wheel, and scrollbars work as expected.
- The history pane keeps the last 500 lines; the log file is append-only, encoded
  as UTF-8 with BOM so Notepad/Excel display Chinese correctly.
- On startup the last 200 log lines are loaded back into the window.
- The log defaults to the exe directory; if that is not writable, it falls back to
  `%LOCALAPPDATA%\ComPortWatch\ComPortWatch-history.log`.
- The "Clear history" button clears both the pane and the log file after a
  confirmation prompt.

### Tray and global hotkey

- Closing the window hides it to the tray; the program keeps running. Click the
  tray icon or choose Open to bring it back.
- Tray menu: `Open` / `Settings` / `Exit`.
- **Global hotkey `Alt+Win+S`**: restores, shows, and brings the window to the
  front even when it is hidden, minimized, or covered by other windows.
- Single instance: launching the exe again only brings the existing window
  forward; it never creates a second tray icon or a second log.

### Language, theme, and settings

- **Chinese / English** UI can be switched at runtime. The title, labels, buttons,
  status lines, tray menu, balloons, and dialogs are all updated.
- **Dark / light** themes; the window, port list, buttons, history pane, and title
  bar change together.
- The **Settings** dialog is the single place for language, theme, and the global
  hotkey. The main window only shows a **Settings** entry; there are no separate
  language/theme shortcuts on the main UI or tray menu.
- The hotkey can be changed from a list of presets, so a different machine can
  pick a combination that is not already taken.
- Choices are stored in `HKCU\Software\ComPortWatch` and restored on the next start.
- Old history lines keep the language they were written in; new lines use the
  current language.

### Other

- **DPI aware**: native rendering at the screen scale; crisp on high-DPI displays.
- **No external dependencies**: only the LCL shipped with FPC; no Fresnel, .NET,
  or extra runtime.
- **Single-file distribution**: icon and manifest are embedded in the exe.

---

## Background

ComPortWatch started as an internal serial port monitor built on the Fresnel
widget set. This repository is a Lazarus LCL rewrite: the interface and core
features stay the same, but the Fresnel and `sk4d.dll` dependencies are gone, and
a single exe is enough. On top of that it adds ownership detection, history and
logging, tray/hotkey support, bilingual UI, and dark/light themes.

---

## Tech stack

| Item | Description |
| --- | --- |
| Language | **Object Pascal**, compiled with **Free Pascal 3.2.2** (x86_64-win64) |
| IDE | **Lazarus IDE 5.0RC1**; project file `ComPortWatch.lpi` |
| GUI | **LCL** (Lazarus Component Library), native Windows controls plus a custom-drawn port list |
| System APIs | Win32, SetupAPI, DWM, uxtheme, RichEdit, Registry |
| Build | `lazbuild ComPortWatch.lpi`, or Build in the Lazarus IDE |
| Distribution | A single native Windows x64 exe; no .NET/runtime/external DLL |

---

## Use cases

ComPortWatch is not a serial terminal and does not read or write serial data. It
solves a different problem: **while debugging embedded devices, quickly answer
which serial ports exist, what they are called, who owns them, and when they
appear or disappear.**

### Problems it solves

- A board is plugged in, Windows assigns a different COM number, and the flashing
  tool or script still points to the old port.
- A flashing tool or terminal says "port busy / cannot open COMx", but you cannot
  tell which process is holding it.
- Several boards, USB hubs, or docking stations are connected at once, and you
  need a single view of every port and its device.
- A device occasionally drops off and re-enumerates; you want to know exactly when
  it disappeared and came back.
- You do not want a monitoring tool to hold the port, and you definitely do not
  want opening a monitor to trigger a DTR/RTS reset.

### Core advantages

| Advantage | Description |
| --- | --- |
| **Does not open the port** | Reads only the system handle table; no serial open, no DTR/RTS change. It does not compete with terminals or flashing tools, and the monitor itself never resets an Arduino/ESP32. |
| **Owner identification** | Every 5 seconds it shows the process name and PID that own each COM port. |
| **Event-driven** | Port changes come from `WM_DEVICECHANGE` with a 250 ms debounce; a 30-second fallback scan covers virtual ports. |
| **Multi-port friendly** | Lists every COM port, friendly name, and owner. Ports are ordered by appearance, with the newest one pinned to the end and highlighted. |
| **Traceable changes** | The window history and UTF-8 log record every add/remove, so you can review drop-offs and re-enumerations. |
| **Tray-resident** | The window closes to the tray; `Alt+Win+S` brings it back; no taskbar space is used. |
| **Zero dependencies** | A single exe, no .NET/runtime/external DLL. Normal user rights are enough (administrator reveals more owners). |
| **Adapts to the environment** | Chinese/English UI, dark/light themes, DPI awareness for multi-monitor and high-DPI setups. |

### Where it helps most

#### Multi-port embedded development (ESP32 / STM32 / Arduino)

- When several boards and USB-to-serial adapters (CH340, CP210x, FTDI, CH343) are
  connected, quickly identify which COM port belongs to which board.
- Before running `idf.py monitor`, PlatformIO, Arduino IDE, STM32CubeIDE, or
  STM32CubeProgrammer, confirm that the port is not already held by another tool.
- When downloading fails because the port is busy, see the owner process and close
  the conflicting program.
- Because the monitor never opens the port, it does not trigger the ESP32
  auto-download circuit or the Arduino DTR reset.

#### Troubleshooting flashing/download failures

- When a flasher reports "cannot open port" or "access denied", check the owner list
  first.
- Identify whether a terminal, another IDE, a background service, or a leftover
  process is holding the port.
- After resolving the conflict, the port state and history update automatically.

#### Multi-device test benches and production

- Keep all ports and owners in one view when many USB-to-serial devices are
  connected to one machine.
- Use the history to verify enumeration order and COM-number assignment after
  repeated plug/unplug cycles.
- Suitable for test stations that need repeatable plug/unplug checks.

#### USB-to-serial and virtual COM driver validation

- After installing CH340, CP210x, or FTDI drivers, confirm that Windows assigned a
  COM port and that the name is correct.
- Check Bluetooth SPP and virtual COM pairs such as `COM11` / `COM12`.
- Cross-check the system enumeration result when Device Manager does not show the
  expected port.

#### Port ownership audits

- When a COM port cannot be opened, inspect the owner process and PID directly.
- Investigate ports held for a long time by acquisition programs or test scripts.

### Using it with terminals and IDEs

ComPortWatch only observes the "port layer"; it does not transfer data. It is meant
to be used alongside:

- **Terminals**: PuTTY, Tera Term, SecureCRT, serial assistants.
- **Embedded tools**: `idf.py monitor`, PlatformIO, Arduino IDE Serial Monitor,
  STM32CubeIDE.
- **Flashers**: esptool, STM32CubeProgrammer, AVRDude.

Division of labor: ComPortWatch answers whether a port exists, who owns it, and
when it changes; the terminal/IDE handles the actual data.

### Typical workflow

1. Start ComPortWatch and close its window to the tray.
2. Plug in an ESP32 / STM32 / Arduino board.
3. The tray balloon reports the new port; press `Alt+Win+S` to open the window.
4. Confirm the new COM port, friendly name, and owner.
5. Select that port in the flashing tool or IDE.
6. If flashing fails, return to ComPortWatch, inspect the owner, and close the
   conflicting program.
7. To investigate a drop-off, check the timestamp in the history/log.

---

## Screenshots

| Main window (Chinese / dark) | Settings |
| --- | --- |
| ![Main window](docs/ui-main-en.png) | ![Settings](docs/settings-en.png) |

| Port ownership | Port history |
| --- | --- |
| ![Port ownership](docs/port-owner-en.png) | ![Port history](docs/port-history-en.png) |

<details>
<summary>More screenshots (history, new-port highlight, tray balloons)</summary>

| Port history | New-port highlight |
| --- | --- |
| ![History](docs/port-history-en.png) | ![Highlight](docs/new-port-highlight-en.png) |

| Port-added balloon | Port-removed balloon |
| --- | --- |
| ![Added balloon](docs/balloon-added-en.png) | ![Removed balloon](docs/balloon-removed-en.png) |

</details>

> In the light theme the client area is fully light. On Windows 10 with a dark
> system theme the title bar still follows the system and stays dark; Windows 11
> supports the caption-color attributes used by the code, so the title bar becomes
> light there too.

---

## Quick start

### Requirements

- Windows 10 / 11, 64-bit (x64)
- No .NET, Java, or other runtime required
- No administrator rights needed; running as administrator reveals more owners

### Run

1. Download `ComPortWatch.exe` (v2.6.2, Windows x64, single file) from
   [Releases](https://github.com/quantum2018/ComPortWatch/releases/latest), or
   [build from source](#build-from-source).
2. Double-click it. The current serial ports are listed immediately.
3. Click the window close button → the window moves to the tray. Choose `Exit`
   from the tray menu to really stop the process.
4. While in the tray, press `Alt+Win+S` to bring the window to the front.

**Verify the download (optional)**:

```powershell
Get-FileHash .\ComPortWatch.exe -Algorithm SHA256
# expected: EA62707A893FA228F43670E8152C0D04139EB8F15F1BFD42936D13A3C8DB8763
```

> **Not code-signed**: on first run, Windows SmartScreen may warn "Windows protected
> your PC". Choose **More info → Run anyway**; the file hash should match the SHA256
> above. The program makes no network calls and writes nothing outside its own
> directory, and all source is in this repository.

### First steps

- Plug/unplug a USB-to-serial device and watch the list, balloon, and history.
- Open a program that holds a serial port (for example a terminal); within 5 seconds
  the process name and PID appear at the end of that row.
- Switch to **English** and **Light** in the Settings dialog and confirm the choices
  are remembered.
- Open **Settings** from the top-right corner to change language, theme, and the
  `Alt+Win+S` hotkey in one place.

---

## Usage

### Main window

| Area | Description |
| --- | --- |
| Title bar | Window title with the version and the **Settings** entry |
| `Refresh` | Re-read the ports immediately; no repaint if nothing changed |
| Port list | One row per friendly name; green text on the right is the owner |
| Port history | The last 500 add/remove records, colored by type |
| `Clear history` | Clears both the pane and the log file after confirmation |
| Status line | `N ports · added/removed COMx (time)` |
| Live line | Event count, fallback scans, hotkey state, last change time |

### Port ordering

- At startup, existing ports are ordered by COM number.
- Ports that appear later are appended to the end. Removed ports are dropped;
  re-plugged ports are appended again.
- The last newly added port keeps its highlight until the next new port appears or
  it is removed.
- Ordering is per run; after a restart the initial order is re-established by COM
  number.

### Tray

- **Close window**: hides to tray; the program keeps running.
- **Left-click tray icon**: opens the window.
- **Right-click menu**:
  - `Open`: restore the window;
  - `Settings`: open the settings dialog;
  - `Exit`: really terminate the process (system shutdown/logoff also works).
- Port changes produce a system tray balloon with the friendly names.

### Global hotkey

Default combination: **`Alt+Win+S`** (`Alt` + `Windows` + `S`).

- Works when the window is hidden, minimized, or covered.
- Restores, shows, and brings the window to the front.
- Holding the keys does not repeat (registered with `MOD_NOREPEAT`).
- If the combination is already taken, the live line shows
  `hotkey Alt+Win+S unavailable`; the rest of the program is unaffected.
- Choose another preset in **Settings → Global hotkey** (see
  [Settings](#settings)).

### Language, themes, and settings

- Language and theme are changed in **Settings**, not on the main window or tray.
- Click **Settings** in the top-right corner, choose:
  - **Language**: Chinese / English;
  - **Theme**: Dark / Light;
  - **Global hotkey**: one of the presets.
- Click **OK** to apply immediately; no restart is required.
- Choices are stored in the registry and restored on the next start.

### Settings

<p align="center">
  <img src="docs/settings-en.png" width="460" alt="Settings dialog: language, theme, global hotkey">
</p>

- **Language**: Chinese / English.
- **Theme**: Dark / Light.
- **Global hotkey** presets:

| Combination | Note |
| --- | --- |
| `Alt+Win+S` | default |
| `Ctrl+Alt+S` | |
| `Ctrl+Shift+S` | |
| `Alt+Shift+S` | |
| `Ctrl+Alt+W` | |
| `Ctrl+Shift+W` | |

- If the selected combination cannot be registered (usually because another
  program owns it), a warning is shown and the dialog stays open so you can choose
  another one.
- The preset list is defined in `SettingsForm.pas` (`BuildUi`); add or remove
  entries there if needed.

### History and logs

- History line format:
  - Chinese: `【2026-12-07 21:37:48】【▲ 新增】【USB 串行设备 (COM25)】`
  - English: `【2026-12-07 21:37:48】【▲ Added】【USB 串行设备 (COM25)】`
- Port names come from the system device description and normally stay in the
  system language; they are not translated by the UI language.
- Default log path: `ComPortWatch-history.log` next to `ComPortWatch.exe`.
- If the exe directory is not writable (for example `Program Files`), the log goes
  to `%LOCALAPPDATA%\ComPortWatch\ComPortWatch-history.log`.
- The log is append-only and is closed after every write, so it is not held open.

---

## Configuration

The program stores the following values in the registry:

```
HKEY_CURRENT_USER\Software\ComPortWatch
    Language        REG_SZ       zh | en
    Theme           REG_SZ       dark | light
    HotkeyModifiers REG_DWORD    Win32 modifiers (includes MOD_NOREPEAT = $4000)
    HotkeyVK        REG_DWORD    main virtual-key code
    HotkeyText      REG_SZ       display text, e.g. Alt+Win+S
```

- Defaults when missing or invalid: Chinese + Dark + `Alt+Win+S`.
- Changes apply immediately; no restart is needed.
- To reset everything, delete the `HKCU\Software\ComPortWatch` key or reselect the
  defaults in the Settings dialog.

---

## Build from source

The project is written in **Free Pascal**. The recommended workflow is to open
`ComPortWatch.lpi` in the **Lazarus IDE** for development and debugging; use
`lazbuild` for command-line builds.

### Dependencies

- [Lazarus](https://www.lazarus-ide.org/) 5.0RC1 or a compatible version (with LCL)
- FPC 3.2.2 x86_64
- Only LCL is required; no additional packages

### Command line

From the project root:

```bat
lazbuild ComPortWatch.lpi
```

If `lazbuild` is not on `PATH`, use the one in the Lazarus installation directory
(for example `C:\Lazarus\lazbuild.exe`). The output is `ComPortWatch.exe`; build
intermediates go to `lib\x86_64-win64\`.

### Lazarus IDE

1. Open `ComPortWatch.lpi` in Lazarus.
2. Select the `Win64` target.
3. Run `Build` (or `F9` to build and run).

### Distribution

Publish only `ComPortWatch.exe`. The icon and manifest are embedded; no images,
DLLs, or configuration files are needed next to it.

---

## How it works

### Event-driven instead of polling

- `PortNotify.pas` creates a hidden top-level window on the UI thread. Windows
  broadcasts `WM_DEVICECHANGE` to it; `RegisterDeviceNotification` for the COM
  device interface provides more specific events.
- A 250 ms one-shot timer debounces bursts.
- A 30-second fallback scan handles virtual ports that appear/disappear without a
  device-tree change.
- A signature (`COM1=name#13...`) is generated on each refresh; if it is unchanged,
  the UI is not repainted.

### Port ownership detection

- `NtQuerySystemInformation(SystemExtendedHandleInformation)` enumerates system
  handles.
- Only `File` handles with `GetFileType = FILE_TYPE_CHAR` are kept; console and
  pseudo-console handles are skipped.
- `DuplicateHandle` + `NtQueryObject` read the device object name; `QueryDosDevice`
  maps it to `COMx`.
- `QueryFullProcessImageName` turns the PID into a process name.
- `NtQueryObject` runs in a short-lived thread with a 250 ms limit; timed-out
  object pointers are blacklisted.
- The whole scan runs on a background thread every 5 seconds and reports back to
  the UI thread via `Synchronize`.

### History pane

- Uses the Windows RichEdit control (`Msftedit.dll`, `RICHEDIT50W`, falling back to
  `richedit20.dll`). It supports per-line colors, selection, copy, and scrolling.
- Lines are separated by `#13` to avoid CRLF normalization shifting character
  offsets.
- Font, size, and color are set explicitly per line so digits/brackets do not fall
  back to another font.

### Language, theme, and settings

- `AppSettings.pas` provides `L(Chinese, English)`, `GLanguage`, `GTheme`, and the
  hotkey values; it also reads/writes the registry.
- `AppTheme.pas` provides dark/light palettes and `ThemeXxx()` functions.
- `PortList.pas`, `HistoryView.pas`, and `MainUnit.pas` query theme colors while
  drawing.
- The Settings dialog (`SettingsForm.pas`) collects choices. The main form
  validates and registers the hotkey; a failed registration keeps the dialog open.

### DPI awareness

- The manifest declares system DPI awareness.
- All 96 dpi design sizes are scaled through `US()` using the screen PPI.
- The default client area is 1200×1290 (logical 600×645); when maximized, the port
  list and history pane grow together.

---

## Project layout

| Path | Description |
| --- | --- |
| `ComPortWatch.lpr` | Program entry: single-instance mutex, resources, main form |
| `MainUnit.pas` / `.lfm` | Main window and UI logic, language/theme/settings application |
| `SettingsForm.pas` | Settings dialog: language, theme, hotkey presets |
| `AppSettings.pas` | Language/theme/hotkey state, `L()`, registry persistence |
| `AppTheme.pas` | Dark/light palettes, theme color functions, DPI scaling |
| `PortList.pas` | Custom-drawn port list (rows, chevron, scrollbar, highlight) |
| `PortEnum.pas` | Port enumeration (SetupAPI + registry), including the `PORTSIM` hook |
| `PortNotify.pas` | Hidden notification window, `WM_DEVICECHANGE`, global hotkey |
| `PortOwners.pas` | Port ownership detection (handle table → device name → process) |
| `HistoryView.pas` | RichEdit history pane and per-line coloring |
| `ComPortWatch.lpi` | Lazarus project file |
| `LICENSE` | MIT license |
| `README.en.md` | This English README |
| `app-icon.ico` / `appicon.rc` | Application icon and resource script |
| `docs/` | Screenshots, icon sources, and development notes |
| `docs/DEVELOPMENT.md` | Earlier README technical backup (internal reference) |

For deeper implementation notes, debugging history, and verification data, see
[`docs/DEVELOPMENT.md`](docs/DEVELOPMENT.md) (Chinese).

---

## Version history

| Version | Date | Changes |
| --- | --- | --- |
| 1.0.0 | 2026-11-02 | Version number in the title; ▲/▼ direction markers in history |
| 1.1.0 | 2026-11-08 | Serial port ownership detection (handle table, process + PID) |
| 2.0.0 | 2026-11-08 | Version line unified at 2.x; ownership detection included |
| 2.0.1 | 2026-11-08 | Fixed startup without a window: timed `NtQueryObject`, skip console handles |
| 2.0.2 | 2026-11-08 | Hardening: exit on mutex failure, background owner scan, System32-only DLL loads |
| 2.1.0 | 2026-11-09 | Single-line history, wider window, responsive layout |
| 2.1.1 | 2026-11-09 | Fixed missed scomm ownership of COM5 (trailing NUL in object name) |
| 2.2.0 | 2026-11-09 | Colored history (green added / blue removed) |
| 2.2.1 | 2026-11-09 | Fixed new-port highlight bleeding into the next row |
| 2.2.2 | 2026-11-10 | Fixed inconsistent color on the first characters of a history line |
| 2.2.3 | 2026-11-10 | Fixed per-line missing color at line starts (use `#13` separators) |
| 2.3.0 | 2026-11-16 | Added global `Win+N` hotkey to restore the window |
| 2.3.1 | 2026-11-16 | Added version-change record in the main unit comments |
| 2.3.2 | 2026-11-19 | Changed hotkey to `Alt+Win+S` (`Win+N` is claimed on Windows 11) |
| 2.4.0 | 2026-12-07 | Ports ordered by appearance; latest port pinned and highlighted |
| 2.5.0 | 2026-12-07 | Chinese/English UI and dark/light themes, saved between runs |
| 2.6.0 | 2026-12-07 | Settings dialog for language, theme, and global hotkey |
| 2.6.1 | 2026-12-07 | Language/theme entry unified in Settings; main UI only shows Settings |
| 2.6.2 | 2026-12-07 | Settings dialog font size matches the main window |

---

## Known limitations

- **It only observes the port layer**: it does not read or write serial data and
  is not a replacement for a serial terminal.
- **Owner visibility depends on permissions**: normal user rights may not see
  handles owned by system services or other users. Running as administrator shows
  more.
- **Windows 10 light title bar**: when the system itself uses a dark theme, a
  light-theme app still gets a dark title bar; the client area is light. Windows 11
  supports the caption-color attributes used by the code.
- **History language mixing**: lines written before a language switch keep their
  original language; only new lines use the current language.
- **Port ordering is per run**: after a restart the initial order is based on COM
  numbers again.
- **Windows x64 only**: the code uses SetupAPI, DWM, uxtheme, and other Win32 APIs.

---

## FAQ

<details>
<summary><b>No tray icon, or I cannot find the program after closing it?</b></summary>

Check that the process is still running in Task Manager. If the tray icon is
hidden, Windows may have moved it to the overflow area; configure the taskbar to
always show ComPortWatch. If the exe directory has a low-integrity label, SmartScreen
or tray behavior may be affected; move the exe to a normal folder and unblock the
file. See the "SmartScreen / no tray icon" section of `docs/DEVELOPMENT.md`.
</details>

<details>
<summary><b>Pressing Alt+Win+S does nothing?</b></summary>

Look at the live line:

- `hotkey Alt+Win+S` — registered and working;
- `hotkey Alt+Win+S unavailable` — another program or the system owns the
  combination. Open **Settings → Global hotkey** and choose another preset.
</details>

<details>
<summary><b>Why is the list not ordered by COM1, COM2, ...?</b></summary>

Ports are ordered by appearance: existing ports keep their initial COM order, and
newly plugged/re-plugged ports are appended to the end. This keeps the newest port
at the bottom and highlighted. A restart re-establishes the COM-number order.
</details>

<details>
<summary><b>Where is the log file?</b></summary>

Prefer the directory containing `ComPortWatch.exe`; if it is not writable, the
file is written to `%LOCALAPPDATA%\ComPortWatch\ComPortWatch-history.log`.
`Clear history` also deletes the log file.
</details>

<details>
<summary><b>Why are some owner processes missing?</b></summary>

Ownership detection only sees handles the current account is allowed to query.
System services, other users, or other sessions may require administrator rights.
ComPortWatch never opens a port just to detect its owner.
</details>

<details>
<summary><b>How do I restore the default language/theme?</b></summary>

Delete the `HKCU\Software\ComPortWatch` key, or choose Chinese + Dark in
**Settings**. Defaults are `Language=zh`, `Theme=dark`, `Alt+Win+S`.
</details>

<details>
<summary><b>How do I really exit the program?</b></summary>

Closing the window only hides it to the tray. Use the tray menu → `Exit`. System
shutdown/logoff also closes it normally.
</details>

---

## Official version and maintenance policy

- **Official repository**: <https://github.com/quantum2018/ComPortWatch>
- **Official releases**: <https://github.com/quantum2018/ComPortWatch/releases>
- Only the maintainer `quantum2018` merges into the official `main` branch and
  publishes releases. The repository currently has no other collaborators with
  write access.
- The project is **MIT-licensed**: you may download, copy, fork, modify, and
  redistribute it. Forks and modified builds are independent projects and
  **must not be presented as the official ComPortWatch**, nor use its name/icon
  in a misleading way.
- Issues and pull requests are welcome; the maintainer decides whether a change is
  merged into the official repository.

---

## Contributing

- Issues and pull requests are welcome.
- Before changing code, read [`docs/DEVELOPMENT.md`](docs/DEVELOPMENT.md) (Chinese) for
  architecture, past pitfalls, and verification methods.
- For every code change, increment `cAppVersion` in `MainUnit.pas` and add one line
  to the "version change record" comment near the top of the file:
  `【date】【version】【change】` (single line, no wrapping).
- Run `lazbuild ComPortWatch.lpi` and ensure zero errors before submitting.

---

## Acknowledgements

- Icon: **Vga icons created by Nendra Wahyu - Flaticon**, credited under the
  [Flaticon](https://www.flaticon.com/) free license.
- Interface and architecture are based on the original Fresnel ComPortWatch.
- Built with [Lazarus](https://www.lazarus-ide.org/) / Free Pascal and LCL.

---

## License

This project is released under the **MIT License**. See [`LICENSE`](LICENSE).

You may use, modify, distribute, and use it commercially, provided that the
copyright notice and this permission notice are retained.

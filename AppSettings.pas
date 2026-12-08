unit AppSettings;

{ 语言与主题设置
  ==========================================================================
  · 界面语言：中文 / English，全程序共用 GLanguage，L() 按当前语言返回文本。
  · 界面主题：深色 / 浅色，全程序共用 GTheme，AppTheme 的颜色函数按它取值。
  · 两个选择都保存到 HKCU\Software\ComPortWatch，下次启动继续使用：
      Language = 'zh' | 'en'
      Theme    = 'dark' | 'light'
    写注册表失败时静默忽略，不影响程序运行。

  本单元只依赖 RTL（Classes、Registry），不依赖 LCL 控件，AppTheme 和 MainUnit
  都可以 uses 它。 }

{$mode objfpc}{$H+}

interface

type
  TLanguage = (langZh, langEn);
  TThemeKind = (themeDark, themeLight);

const
  { Win32 热键修饰符（与 Windows 单元一致）：Alt=1、Ctrl=2、Shift=4、Win=8，
    MOD_NOREPEAT=$4000。这里不 uses Windows，直接写数值。 }
  HK_ALT      = 1;
  HK_CONTROL  = 2;
  HK_SHIFT    = 4;
  HK_WIN      = 8;
  HK_NOREPEAT = $4000;

var
  GLanguage: TLanguage = langZh;
  GTheme: TThemeKind = themeDark;
  { 全局呼出热键；默认 Alt+Win+S。设置窗口可以修改并保存。 }
  GHotkeyModifiers: Cardinal = HK_ALT or HK_WIN or HK_NOREPEAT;
  GHotkeyVK: Cardinal = Ord('S');
  GHotkeyText: string = 'Alt+Win+S';

{ 按当前语言选中英文或中文文本 }
function L(const aZh, aEn: string): string;

function LanguageCode: string;
function ThemeCode: string;

{ 从 HKCU 读回上次的选择；读不到就保持默认（中文 + 深色） }
procedure LoadSettings;

{ 把当前选择写回 HKCU；失败静默 }
procedure SaveSettings;

implementation

uses
  SysUtils, Registry;

const
  cRegKey = 'Software\ComPortWatch';

function L(const aZh, aEn: string): string;
begin
  if GLanguage = langEn then
    Result := aEn
  else
    Result := aZh;
end;

function LanguageCode: string;
begin
  if GLanguage = langEn then
    Result := 'en'
  else
    Result := 'zh';
end;

function ThemeCode: string;
begin
  if GTheme = themeLight then
    Result := 'light'
  else
    Result := 'dark';
end;

procedure LoadSettings;
var
  reg: TRegistry;
  s: string;
  m, v: Cardinal;
begin
  reg := TRegistry.Create(KEY_READ);
  try
    reg.RootKey := HKEY_CURRENT_USER;
    if reg.OpenKeyReadOnly(cRegKey) then
    begin
      s := LowerCase(Trim(reg.ReadString('Language')));
      if s = 'en' then
        GLanguage := langEn
      else if s = 'zh' then
        GLanguage := langZh;
      s := LowerCase(Trim(reg.ReadString('Theme')));
      if s = 'light' then
        GTheme := themeLight
      else if s = 'dark' then
        GTheme := themeDark;

      { 快捷键：两个整数 + 一个显示文本。缺失或非法时保持默认 }
      if reg.ValueExists('HotkeyModifiers') and reg.ValueExists('HotkeyVK') then
      begin
        m := Cardinal(reg.ReadInteger('HotkeyModifiers'));
        v := Cardinal(reg.ReadInteger('HotkeyVK'));
        if (m and (HK_ALT or HK_CONTROL or HK_SHIFT or HK_WIN) <> 0) and
           (v >= 1) and (v <= 255) then
        begin
          GHotkeyModifiers := m;
          GHotkeyVK := v;
          s := Trim(reg.ReadString('HotkeyText'));
          if s <> '' then
            GHotkeyText := s;
        end;
      end;
    end;
  except
    { 读不到就用默认值 }
  end;
  reg.Free;
end;

procedure SaveSettings;
var
  reg: TRegistry;
begin
  reg := TRegistry.Create(KEY_WRITE);
  try
    reg.RootKey := HKEY_CURRENT_USER;
    if reg.OpenKey(cRegKey, True) then
    begin
      reg.WriteString('Language', LanguageCode);
      reg.WriteString('Theme', ThemeCode);
      reg.WriteInteger('HotkeyModifiers', Integer(GHotkeyModifiers));
      reg.WriteInteger('HotkeyVK', Integer(GHotkeyVK));
      reg.WriteString('HotkeyText', GHotkeyText);
    end;
  except
    { 写不进去也不能影响界面 }
  end;
  reg.Free;
end;

end.

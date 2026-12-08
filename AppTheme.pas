unit AppTheme;

{ 调色板、字体与度量 —— 全程序的"外观常量"都在这里。
  ==========================================================================
  · 每个颜色和尺寸都是从旧 Fresnel 版窗口的截图上逐像素采样得到的，所以不用
    CSS 也能长得一样。
  · TColor 的字节序是 $00BBGGRR，和右边的 #RRGGBB 注释是反的（不要直接用网页
    上的色值）。
  · 程序是 DPI 感知的：下面的尺寸都是 96 dpi 下的设计值，所有绘制程序都要经过
    US() 乘上"屏幕 PPI / 96"，这样在高 DPI 屏上窗口物理大小一致、边缘也清晰。
  · InitUiScale 在 FormCreate 一开始调用一次，把 gUiScale 定下来。 }

{$mode objfpc}{$H+}

interface

uses
  Classes, Graphics, AppSettings;

const
  { ---- 深色主题（默认） ---- }
  cBodyBg      = TColor($00211D1A);  // #1A1D21  window background
  cCardBg      = TColor($002E2723);  // #23272E  port list background
  cText        = TColor($00EBE7E4);  // #E4E7EB  every piece of text
  cRowHighlight = TColor($002AAE8C); // #8CAE2A  row background of a new port
  cRowHighlightText = TColor($00211D1A); // #1A1D21  text on that row
  { 占用者文字：深色底上用亮绿；新增行是黄绿底，换成深绿才看得清 }
  cOwnerText   = TColor($0080DE4A); // #4ADE80  "chrome.exe (PID 1234)" on card
  cOwnerTextOnHighlight = TColor($002D5314); // #14532D  same text on #8CAE2A
  { 端口变化历史：新增绿、移除蓝（RichEdit 每行单独着色） }
  cHistoryAdd  = TColor($0080DE4A); // #4ADE80
  cHistoryRemove = TColor($00FFA95A); // #5AA9FF
  cBtnBg       = TColor($00423A33);  // #333A42  refresh button face
  cBtnBorder   = TColor($00564D45);  // #454D56  button outline
  cScrollThumb = TColor($00564D45);  // #454D56  scroll thumb in the port list

  { ---- 浅色主题 ---- }
  cBodyBgLight      = TColor($00F8F6F5);  // #F5F6F8
  cCardBgLight      = TColor($00FFFFFF);  // #FFFFFF
  cTextLight        = TColor($00282320);  // #202328
  cRowHighlightLight = TColor($008AE0FF); // #FFE08A
  cRowHighlightTextLight = TColor($00282320); // #202328
  cOwnerTextLight   = TColor($0033801E);  // #1E8033
  cOwnerTextOnHighlightLight = TColor($001E5D0B); // #0B5D1E
  cHistoryAddLight  = TColor($003D8017);  // #17803D
  cHistoryRemoveLight = TColor($00C9631D); // #1D63C9
  cBtnBgLight       = TColor($00ECE7E4);  // #E4E7EC
  cBtnBorderLight   = TColor($00D4CCC7);  // #C7CCD4
  cScrollThumbLight = TColor($00C4BAB4);  // #B4BAC4

  cFontName = 'Microsoft YaHei UI';

  { Metrics of the original port list, at 96 dpi. }
  cRowHeight  = 24;
  cRootTextX  = 14;
  cChildTextX = 14 + 17;   // children are indented by 17 px
  cChevronX   = 2;
  cChevronY   = 10;

var
  { 1.0 at 96 dpi, 2.0 at 192 dpi. Set once at start-up from the screen DPI. }
  gUiScale: Double = 1.0;

{ 当前主题下的颜色。GTheme 变了以后重新调用这些函数即可；
  绘制代码每次都现取，不缓存，所以切换主题只需重画。 }
function ThemeBodyBg: TColor;
function ThemeCardBg: TColor;
function ThemeText: TColor;
function ThemeRowHighlight: TColor;
function ThemeRowHighlightText: TColor;
function ThemeOwnerText: TColor;
function ThemeOwnerTextOnHighlight: TColor;
function ThemeHistoryAdd: TColor;
function ThemeHistoryRemove: TColor;
function ThemeBtnBg: TColor;
function ThemeBtnBorder: TColor;
function ThemeScrollThumb: TColor;

{ Sets the scale factor from the monitor DPI. }
procedure InitUiScale(aDPI: Integer);

{ Scales a 96 dpi design metric to device pixels. }
function US(aValue: Integer): Integer;

implementation

function ThemeBodyBg: TColor;
begin
  if GTheme = themeLight then Result := cBodyBgLight else Result := cBodyBg;
end;

function ThemeCardBg: TColor;
begin
  if GTheme = themeLight then Result := cCardBgLight else Result := cCardBg;
end;

function ThemeText: TColor;
begin
  if GTheme = themeLight then Result := cTextLight else Result := cText;
end;

function ThemeRowHighlight: TColor;
begin
  if GTheme = themeLight then Result := cRowHighlightLight else Result := cRowHighlight;
end;

function ThemeRowHighlightText: TColor;
begin
  if GTheme = themeLight then Result := cRowHighlightTextLight
  else Result := cRowHighlightText;
end;

function ThemeOwnerText: TColor;
begin
  if GTheme = themeLight then Result := cOwnerTextLight else Result := cOwnerText;
end;

function ThemeOwnerTextOnHighlight: TColor;
begin
  if GTheme = themeLight then Result := cOwnerTextOnHighlightLight
  else Result := cOwnerTextOnHighlight;
end;

function ThemeHistoryAdd: TColor;
begin
  if GTheme = themeLight then Result := cHistoryAddLight else Result := cHistoryAdd;
end;

function ThemeHistoryRemove: TColor;
begin
  if GTheme = themeLight then Result := cHistoryRemoveLight else Result := cHistoryRemove;
end;

function ThemeBtnBg: TColor;
begin
  if GTheme = themeLight then Result := cBtnBgLight else Result := cBtnBg;
end;

function ThemeBtnBorder: TColor;
begin
  if GTheme = themeLight then Result := cBtnBorderLight else Result := cBtnBorder;
end;

function ThemeScrollThumb: TColor;
begin
  if GTheme = themeLight then Result := cScrollThumbLight else Result := cScrollThumb;
end;

procedure InitUiScale(aDPI: Integer);
begin
  if aDPI <= 0 then
    aDPI := 96;
  gUiScale := aDPI / 96;
end;

function US(aValue: Integer): Integer;
begin
  Result := Round(aValue * gUiScale);
end;

end.

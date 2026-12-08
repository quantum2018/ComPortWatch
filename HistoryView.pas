unit HistoryView;

{ 端口变化历史的富文本视图。
  ==========================================================================
  LCL 的 TMemo 不能给单行着色，所以这里直接嵌一个 Windows RichEdit 控件：

    · 每行一个颜色：▲ 新增 = 绿色，▼ 移除 = 蓝色，其余保持默认浅灰；
    · 支持标准的竖向/横向滚动条、鼠标滚轮、文本选择与 Ctrl+C 复制；
    · 只保留最近 500 行，日志文件里仍是全量。

  控件是 HistoryHost（TPanel）的子窗口，尺寸跟着 Host 走；Host 的 OnResize
  会转给 UpdateBounds。RichEdit 的类从 Msftedit.dll 取（RICHEDIT50W），
  取不到时退回 riched20.dll 的 RichEdit20W。

  对 MainUnit 的接口：
    AddLine / SetLines / Clear / ScrollToEnd / UpdateBounds / Handle
}

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Controls, Forms, Graphics, Windows, RichEdit, AppTheme;

type
  THistoryKind = (hkOther, hkAdd, hkRemove);

  THistoryView = class(TObject)
  private
    FHost: TWinControl;
    FHandle: HWND;
    FFontHandle: HFONT;
    FLines: TStringList;
    FKinds: array of THistoryKind;
    FLineStart: array of Integer;
    FLineLen: array of Integer;
    FTextLen: Integer;
    FMaxLines: Integer;
    procedure HostResize(Sender: TObject);
    procedure InitCharFormat(var aFormat: CHARFORMAT2W);
    procedure Rebuild;
    procedure ApplyLineColors;
    function KindColor(aKind: THistoryKind): COLORREF;
    function KindOfText(const aText: string): THistoryKind;
  public
    constructor Create(aHost: TWinControl);
    destructor Destroy; override;
    { 追加一行；超过 MaxLines 时丢最旧的。aKind 决定这一行的颜色。 }
    procedure AddLine(const aText: string; aKind: THistoryKind);
    { 用 aLines[aFirst..] 替换全部内容，颜色按行内 ▲/▼ 自动判断。 }
    procedure SetLines(aLines: TStrings; aFirst: Integer);
    procedure Clear;
    { 主题切换后重新设置背景、默认文字色和逐行颜色 }
    procedure ApplyTheme;
    procedure ScrollToEnd;
    procedure UpdateBounds;
    function KindOfLine(const aText: string): THistoryKind;
    property Handle: HWND read FHandle;
  end;

implementation

const
  cLoadLibrarySearchSystem32 = $00000800;

constructor THistoryView.Create(aHost: TWinControl);
var
  lib: HMODULE;
  cls: UnicodeString;
begin
  inherited Create;
  FHost := aHost;
  FMaxLines := 500;
  FLines := TStringList.Create;

  { RichEdit 4.1（Msftedit）优先；老系统退回 RichEdit 2.0。
    两者都只从 System32 加载，避免应用目录 DLL 劫持。 }
  lib := LoadLibraryExW('Msftedit.dll', 0, cLoadLibrarySearchSystem32);
  if lib <> 0 then
    cls := 'RICHEDIT50W'
  else
  begin
    lib := LoadLibraryExW('riched20.dll', 0, cLoadLibrarySearchSystem32);
    cls := RICHEDIT_CLASSW;
  end;
  if lib = 0 then
    Exit;

  FHandle := CreateWindowExW(0, PWideChar(cls), '',
    WS_CHILD or WS_VISIBLE or WS_VSCROLL or WS_HSCROLL or
    ES_MULTILINE or ES_READONLY or ES_AUTOVSCROLL or ES_AUTOHSCROLL or
    ES_NOHIDESEL,
    0, 0, FHost.ClientWidth, FHost.ClientHeight, FHost.Handle, 0,
    GetModuleHandle(nil), nil);
  if FHandle = 0 then
    Exit;

  { 字体跟 HistoryHost 的 .lfm 字体一致（Microsoft YaHei UI / -24）。
    自己建 HFONT，避免依赖 Host.Font.Handle 是否已经实例化。 }
  if FHost.Font.Height <> 0 then
    FFontHandle := CreateFontW(FHost.Font.Height, 0, 0, 0, FW_NORMAL,
      0, 0, 0, DEFAULT_CHARSET, OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS,
      DEFAULT_QUALITY, DEFAULT_PITCH or FF_DONTCARE,
      PWideChar(UnicodeString(FHost.Font.Name)))
  else
    FFontHandle := CreateFontW(-12, 0, 0, 0, FW_NORMAL,
      0, 0, 0, DEFAULT_CHARSET, OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS,
      DEFAULT_QUALITY, DEFAULT_PITCH or FF_DONTCARE,
      PWideChar(UnicodeString(FHost.Font.Name)));
  if FFontHandle <> 0 then
    SendMessageW(FHandle, WM_SETFONT, WPARAM(FFontHandle), 1);
  SendMessageW(FHandle, EM_SETBKGNDCOLOR, 0, LPARAM(COLORREF(ThemeCardBg)));

  FHost.OnResize := @HostResize;
  UpdateBounds;
end;

destructor THistoryView.Destroy;
begin
  if FHost <> nil then
    FHost.OnResize := nil;
  if FHandle <> 0 then
  begin
    DestroyWindow(FHandle);
    FHandle := 0;
  end;
  if FFontHandle <> 0 then
  begin
    DeleteObject(FFontHandle);
    FFontHandle := 0;
  end;
  FreeAndNil(FLines);
  inherited Destroy;
end;

procedure THistoryView.HostResize(Sender: TObject);
begin
  if Sender = nil then ;
  UpdateBounds;
end;

procedure THistoryView.UpdateBounds;
begin
  if FHandle = 0 then
    Exit;
  SetWindowPos(FHandle, 0, 0, 0, FHost.ClientWidth, FHost.ClientHeight,
    SWP_NOZORDER or SWP_NOACTIVATE);
end;

function THistoryView.KindOfText(const aText: string): THistoryKind;
begin
  { 日志可能是中文（▲ 新增 / ▼ 移除）或英文（▲ Added / ▼ Removed）写的，
    按箭头判断，旧日志回读时颜色仍正确。 }
  if Pos('【▲', aText) > 0 then
    Result := hkAdd
  else if Pos('【▼', aText) > 0 then
    Result := hkRemove
  else
    Result := hkOther;
end;

function THistoryView.KindOfLine(const aText: string): THistoryKind;
begin
  Result := KindOfText(aText);
end;

function THistoryView.KindColor(aKind: THistoryKind): COLORREF;
begin
  case aKind of
    hkAdd:    Result := COLORREF(ThemeHistoryAdd);
    hkRemove: Result := COLORREF(ThemeHistoryRemove);
  else
    Result := COLORREF(ThemeText);
  end;
end;

procedure THistoryView.InitCharFormat(var aFormat: CHARFORMAT2W);
begin
  FillChar(aFormat, SizeOf(aFormat), 0);
  aFormat.cbSize := SizeOf(aFormat);
  { 颜色 + 字体一起显式指定：只设颜色时，个别字符（时间戳里的数字/括号）
    可能走字体回退，看起来像“头几个字符颜色不同”。 }
  aFormat.dwMask := CFM_COLOR or CFM_FACE or CFM_SIZE;
  aFormat.dwEffects := 0;
  if FHost.Font.Height <> 0 then
    aFormat.yHeight := Round(Abs(FHost.Font.Height) * 1440 /
      Screen.PixelsPerInch)
  else
    aFormat.yHeight := 180;
  lstrcpynW(@aFormat.szFaceName, PWideChar(UnicodeString(FHost.Font.Name)),
    LF_FACESIZE);
end;

procedure THistoryView.Rebuild;
var
  u, lineU: UnicodeString;
  i: Integer;
  cf: CHARFORMAT2W;
begin
  if FHandle = 0 then
    Exit;

  SetLength(FLineStart, FLines.Count);
  SetLength(FLineLen, FLines.Count);
  u := '';
  for i := 0 to FLines.Count - 1 do
  begin
    lineU := UTF8Decode(FLines[i]);
    FLineStart[i] := Length(u);
    FLineLen[i] := Length(lineU);
    u := u + lineU;
    { RichEdit 会把 CRLF 归一化成单个段落符；这里必须用 #13，否则
      FLineStart 每行会多算 1 个字符，行首字符的着色范围会逐行偏移。 }
    if i < FLines.Count - 1 then
      u := u + #13;
  end;
  FTextLen := Length(u);
  SetWindowTextW(FHandle, PWideChar(u));

  { 先给全文一个可见的默认色，再逐行覆盖；否则 RichEdit 默认黑字在
    深色背景上几乎看不见。 }
  InitCharFormat(cf);
  cf.crTextColor := COLORREF(ThemeText);
  SendMessageW(FHandle, EM_SETCHARFORMAT, SCF_ALL, LPARAM(@cf));

  ApplyLineColors;
  SendMessageW(FHandle, EM_SETSEL, WPARAM(FTextLen), LPARAM(FTextLen));
end;

procedure THistoryView.ApplyLineColors;
var
  cf: CHARFORMAT2W;
  cr: CHARRANGE;
  i: Integer;
begin
  if FHandle = 0 then
    Exit;
  InitCharFormat(cf);

  for i := 0 to FLines.Count - 1 do
  begin
    cf.crTextColor := KindColor(FKinds[i]);
    cr.cpMin := FLineStart[i];
    cr.cpMax := FLineStart[i] + FLineLen[i];
    SendMessageW(FHandle, EM_EXSETSEL, 0, LPARAM(@cr));
    SendMessageW(FHandle, EM_SETCHARFORMAT, SCF_SELECTION, LPARAM(@cf));
  end;
end;

procedure THistoryView.AddLine(const aText: string; aKind: THistoryKind);
var
  i: Integer;
begin
  while FLines.Count >= FMaxLines do
  begin
    FLines.Delete(0);
    if Length(FKinds) > 0 then
    begin
      for i := 0 to High(FKinds) - 1 do
        FKinds[i] := FKinds[i + 1];
      SetLength(FKinds, Length(FKinds) - 1);
    end;
  end;

  FLines.Add(aText);
  SetLength(FKinds, FLines.Count);
  FKinds[FLines.Count - 1] := aKind;
  Rebuild;
  ScrollToEnd;
end;

procedure THistoryView.SetLines(aLines: TStrings; aFirst: Integer);
var
  i: Integer;
begin
  FLines.Clear;
  SetLength(FKinds, 0);
  if aLines <> nil then
  begin
    if aFirst < 0 then
      aFirst := 0;
    for i := aFirst to aLines.Count - 1 do
    begin
      FLines.Add(aLines[i]);
      SetLength(FKinds, FLines.Count);
      FKinds[FLines.Count - 1] := KindOfText(aLines[i]);
    end;
  end;
  Rebuild;
end;

procedure THistoryView.Clear;
begin
  FLines.Clear;
  SetLength(FKinds, 0);
  SetLength(FLineStart, 0);
  SetLength(FLineLen, 0);
  FTextLen := 0;
  if FHandle <> 0 then
    SetWindowTextW(FHandle, '');
end;

{ 主题切换后调用：背景、默认色、逐行颜色都按当前主题重设。
  SCF_ALL 会把逐行颜色一起清掉，所以随后必须 ApplyLineColors。 }
procedure THistoryView.ApplyTheme;
var
  cf: CHARFORMAT2W;
begin
  if FHandle = 0 then
    Exit;
  SendMessageW(FHandle, EM_SETBKGNDCOLOR, 0, LPARAM(COLORREF(ThemeCardBg)));
  InitCharFormat(cf);
  cf.crTextColor := COLORREF(ThemeText);
  SendMessageW(FHandle, EM_SETCHARFORMAT, SCF_ALL, LPARAM(@cf));
  ApplyLineColors;
  { ApplyLineColors 会把选择留在最后一行（浅色主题下是一块蓝色选中），
    这里把光标放回末尾，相当于取消选中；视图仍停在最新一行。 }
  ScrollToEnd;
  InvalidateRect(FHandle, nil, True);
end;

procedure THistoryView.ScrollToEnd;
begin
  if FHandle = 0 then
    Exit;
  SendMessageW(FHandle, EM_SETSEL, WPARAM(FTextLen), LPARAM(FTextLen));
  SendMessageW(FHandle, EM_SCROLLCARET, 0, 0);
  SendMessageW(FHandle, WM_VSCROLL, SB_BOTTOM, 0);
end;

end.

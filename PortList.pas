unit PortList;

{ 深色端口列表：整个列表是"手工画"到一个 TPaintBox 上的。
  ==========================================================================
  · 旧 Fresnel 版用的是 TTreeView；原生树控件会带来浅色滚动条和自己样式的展开
    箭头，放在深色窗口里很突兀，所以这里改成自己画每一行。
  · 数据只有两层：一行标题「端口 (COM 和 LPT) — N 个」，下面每个串口一行。
  · 度量沿用旧版：行高 24 px、标题文字 x=14、子项缩进 x=31、左侧一个可点击的
    折叠箭头、右侧一条 4 px 宽的滚动滑块（内容超出时才出现）。
  · 本单元是一个普通对象（不是组件）：画布、字体和鼠标事件都由窗体持有并转发
    进来，这样窗体在 Lazarus IDE 里仍然可以直接编辑（组件版没法设计期拖放）。

  对外接口：
    SetContent    设置标题文字、每行的显示名、每行对应的端口名、每行的占用者
    SetHighlights 指定哪几个端口对应的行要整行高亮（新增端口用）
    PaintTo       把列表画到给定画布（窗体在 OnPaint 里调用）
    MouseDown     处理点击：点根行箭头则折叠/展开
    MouseWheel    处理滚轮：滚动内容
  所有尺寸常量都来自 AppTheme，并经过 US() 按屏幕 DPI 换算。 }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Graphics, AppTheme;

type
  TPortList = class(TObject)
  private
    FRootText: string;
    FNames: TStringList;
    { Port name behind each row (same order as FNames), and the ports whose row
      is drawn with a highlight background -- a port that just appeared. }
    FRowPorts: TStringList;
    { 每行的占用者文字（与 FNames 对齐，空串表示没人占用），画成绿色 }
    FOwnerTexts: TStringList;
    FHighlight: TStringList;
    FExpanded: Boolean;
    FScrollTop: Integer;
    FViewHeight: Integer;
    function TotalRows: Integer;
    function ContentHeight: Integer;
    function MaxScroll: Integer;
    procedure ClampScroll;
    procedure DrawChevron(aCanvas: TCanvas; aRowTop: Integer);
    procedure DrawScrollThumb(aCanvas: TCanvas; aWidth: Integer);
  public
    constructor Create;
    destructor Destroy; override;
    { aRootText goes in the header row; aNames holds one string per row,
      aPortNames the matching port name ('' for the "no ports" placeholder)
      and aOwnerTexts the green owner text shown after the name ('' for none). }
    procedure SetContent(const aRootText: string; aNames, aPortNames,
      aOwnerTexts: TStrings);
    { Rows to draw with the highlight background; pass nil to clear. }
    procedure SetHighlights(aPortNames: TStrings);
    { Draws the whole list. aFont is the paint box font, kept in the form. }
    procedure PaintTo(aCanvas: TCanvas; aFont: TFont; aWidth, aViewHeight: Integer);
    { Returns True when the click changed something, so the caller repaints. }
    function MouseDown(aY: Integer): Boolean;
    { Returns True when the wheel scrolled, so the caller repaints. }
    function MouseWheel(aDelta: Integer): Boolean;
  end;

implementation

constructor TPortList.Create;
begin
  inherited Create;
  FNames := TStringList.Create;
  FNames.CaseSensitive := False;
  FRowPorts := TStringList.Create;
  FRowPorts.CaseSensitive := False;
  FOwnerTexts := TStringList.Create;
  FOwnerTexts.CaseSensitive := False;
  FHighlight := TStringList.Create;
  FHighlight.CaseSensitive := False;
  FExpanded := True;
  FScrollTop := 0;
  FViewHeight := 0;
  FRootText := '';
end;

destructor TPortList.Destroy;
begin
  FreeAndNil(FNames);
  FreeAndNil(FRowPorts);
  FreeAndNil(FOwnerTexts);
  FreeAndNil(FHighlight);
  inherited Destroy;
end;

procedure TPortList.SetContent(const aRootText: string; aNames, aPortNames,
  aOwnerTexts: TStrings);
begin
  FRootText := aRootText;
  FNames.Assign(aNames);
  FRowPorts.Assign(aPortNames);
  FOwnerTexts.Clear;
  if aOwnerTexts <> nil then
    FOwnerTexts.Assign(aOwnerTexts);
  ClampScroll;
end;

procedure TPortList.SetHighlights(aPortNames: TStrings);
begin
  FHighlight.Clear;
  if aPortNames <> nil then
    FHighlight.Assign(aPortNames);
end;

function TPortList.TotalRows: Integer;
begin
  if FExpanded then
    Result := 1 + FNames.Count
  else
    Result := 1;
end;

function TPortList.ContentHeight: Integer;
begin
  Result := TotalRows * US(cRowHeight);
end;

function TPortList.MaxScroll: Integer;
begin
  Result := ContentHeight - FViewHeight;
  if Result < 0 then
    Result := 0;
end;

procedure TPortList.ClampScroll;
begin
  if FScrollTop > MaxScroll then
    FScrollTop := MaxScroll;
  if FScrollTop < 0 then
    FScrollTop := 0;
end;

procedure TPortList.DrawChevron(aCanvas: TCanvas; aRowTop: Integer);
var
  cx, cy: Integer;
begin
  cx := US(cChevronX);
  cy := aRowTop + US(cChevronY);
  aCanvas.Pen.Color := ThemeText;
  aCanvas.Pen.Width := US(2);
  if FExpanded then
  begin
    aCanvas.MoveTo(cx, cy);
    aCanvas.LineTo(cx + US(4), cy + US(4));
    aCanvas.LineTo(cx + US(8), cy);
  end
  else
  begin
    aCanvas.MoveTo(cx, cy);
    aCanvas.LineTo(cx + US(4), cy + US(4));
    aCanvas.LineTo(cx, cy + US(8));
  end;
  aCanvas.Pen.Width := 1;
end;

procedure TPortList.DrawScrollThumb(aCanvas: TCanvas; aWidth: Integer);
var
  thumbH, thumbTop: Integer;
begin
  if FViewHeight <= 0 then
    Exit;
  thumbH := Round(FViewHeight * FViewHeight / ContentHeight);
  if thumbH < US(20) then
    thumbH := 20;
  if thumbH > FViewHeight then
    thumbH := FViewHeight;
  if MaxScroll > 0 then
    thumbTop := Round((FViewHeight - thumbH) * FScrollTop / MaxScroll)
  else
    thumbTop := 0;
  aCanvas.Brush.Style := bsSolid;
  aCanvas.Brush.Color := ThemeScrollThumb;
  aCanvas.FillRect(aWidth - US(6), thumbTop, aWidth - US(2), thumbTop + thumbH);
end;

procedure TPortList.PaintTo(aCanvas: TCanvas; aFont: TFont;
  aWidth, aViewHeight: Integer);
var
  row, rowTop, textTop, idx, x: Integer;
  highlighted: Boolean;
begin
  FViewHeight := aViewHeight;
  ClampScroll;

  aCanvas.Brush.Color := ThemeCardBg;
  aCanvas.Brush.Style := bsSolid;
  aCanvas.FillRect(0, 0, aWidth, aViewHeight);
  { 文字用透明背景：否则高亮行的 Brush 会残留，下一行的文字也会带上
    黄绿底色（只包住文字，看起来像整行没高亮但文字底色变绿）。 }
  aCanvas.Brush.Style := bsClear;

  aCanvas.Font.Assign(aFont);
  { The palette owns the colour of the list, not the paint box font: the font
    only supplies the face and size. }
  aCanvas.Font.Color := ThemeText;
  textTop := (US(cRowHeight) - aCanvas.TextHeight('Ag')) div 2 - US(1);

  for row := 0 to TotalRows - 1 do
  begin
    rowTop := row * US(cRowHeight) - FScrollTop;
    if (rowTop + US(cRowHeight) <= 0) or (rowTop >= aViewHeight) then
      Continue;
    if row = 0 then
    begin
      DrawChevron(aCanvas, rowTop);
      aCanvas.TextOut(US(cRootTextX), rowTop + textTop, FRootText);
    end
    else
    begin
      idx := row - 1;
      { A port that just appeared gets a highlighted band across the row, the
        way a selected row looks in a list or grid control. The band is light
        enough that the row text has to switch to a dark colour on it. }
      highlighted := (idx < FRowPorts.Count) and (FHighlight.Count > 0) and
        (FHighlight.IndexOf(FRowPorts[idx]) >= 0);
      if highlighted then
      begin
        aCanvas.Brush.Style := bsSolid;
        aCanvas.Brush.Color := ThemeRowHighlight;
        aCanvas.FillRect(0, rowTop, aWidth, rowTop + US(cRowHeight));
        aCanvas.Font.Color := ThemeRowHighlightText;
        { 回到透明背景画文字，避免把 Brush 带到下一行 }
        aCanvas.Brush.Style := bsClear;
      end;
      if idx < FNames.Count then
        aCanvas.TextOut(US(cChildTextX), rowTop + textTop, FNames[idx]);
      { 名称之后紧接着画占用者：单独换成绿色。新增行是黄绿底，用深绿才清楚 }
      if (idx < FNames.Count) and (idx < FOwnerTexts.Count) and
         (FOwnerTexts[idx] <> '') then
      begin
        x := US(cChildTextX) + aCanvas.TextWidth(FNames[idx]);
        if highlighted then
          aCanvas.Font.Color := ThemeOwnerTextOnHighlight
        else
          aCanvas.Font.Color := ThemeOwnerText;
        aCanvas.TextOut(x, rowTop + textTop, '  ·  ' + FOwnerTexts[idx]);
      end;
      { 恢复默认文字色，否则绿色会污染下一行的名称（高亮行也一样） }
      aCanvas.Font.Color := ThemeText;
    end;
  end;

  if MaxScroll > 0 then
    DrawScrollThumb(aCanvas, aWidth);
end;

function TPortList.MouseDown(aY: Integer): Boolean;
begin
  Result := False;
  if (aY + FScrollTop) div US(cRowHeight) = 0 then
  begin
    FExpanded := not FExpanded;
    ClampScroll;
    Result := True;
  end;
end;

function TPortList.MouseWheel(aDelta: Integer): Boolean;
begin
  Result := False;
  if MaxScroll <= 0 then
    Exit;
  FScrollTop := FScrollTop - (aDelta div 120) * (US(cRowHeight) * 3);
  ClampScroll;
  Result := True;
end;

end.

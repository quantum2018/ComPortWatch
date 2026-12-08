unit PortTreeView;

{ The dark port list.

  The Fresnel version used a TTreeView. The data is only ever two levels deep
  (one header row for the "端口 (COM 和 LPT)" device class, one row per port), and
  a native tree control cannot be painted with this palette, so this control
  draws the rows itself and keeps the original metrics: 24 px rows, the header
  text at x=14, children at x=31, a chevron that collapses the list. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Controls, Graphics, AppTheme;

type
  TPortTreeView = class(TCustomControl)
  private
    FRootText: string;
    FNames: TStringList;
    FExpanded: Boolean;
    FScrollTop: Integer;
    function TotalRows: Integer;
    function ContentHeight: Integer;
    function MaxScroll: Integer;
    procedure ClampScroll;
    procedure SetExpanded(aValue: Boolean);
    procedure DrawChevron(aRowTop: Integer);
    procedure DrawScrollThumb;
  public
    constructor Create(aOwner: TComponent); override;
    destructor Destroy; override;
    { aRootText goes in the header row, aNames holds one string per port. }
    procedure SetContent(const aRootText: string; aNames: TStrings);
    property Expanded: Boolean read FExpanded write SetExpanded;
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState;
      X, Y: Integer); override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer;
      MousePos: TPoint): Boolean; override;
  end;

implementation

constructor TPortTreeView.Create(aOwner: TComponent);
begin
  inherited Create(aOwner);
  FNames := TStringList.Create;
  FNames.CaseSensitive := False;
  FExpanded := True;
  FScrollTop := 0;
  FRootText := '';
  DoubleBuffered := True;
  ParentBackground := False;
  Color := cCardBg;
  ApplyUiFont(Font, 14);
end;

destructor TPortTreeView.Destroy;
begin
  FreeAndNil(FNames);
  inherited Destroy;
end;

procedure TPortTreeView.SetContent(const aRootText: string; aNames: TStrings);
begin
  FRootText := aRootText;
  FNames.Assign(aNames);
  ClampScroll;
  Invalidate;
end;

procedure TPortTreeView.SetExpanded(aValue: Boolean);
begin
  if FExpanded = aValue then
    Exit;
  FExpanded := aValue;
  ClampScroll;
  Invalidate;
end;

function TPortTreeView.TotalRows: Integer;
begin
  if FExpanded then
    Result := 1 + FNames.Count
  else
    Result := 1;
end;

function TPortTreeView.ContentHeight: Integer;
begin
  Result := TotalRows * cRowHeight;
end;

function TPortTreeView.MaxScroll: Integer;
begin
  Result := ContentHeight - Height;
  if Result < 0 then
    Result := 0;
end;

procedure TPortTreeView.ClampScroll;
begin
  if FScrollTop > MaxScroll then
    FScrollTop := MaxScroll;
  if FScrollTop < 0 then
    FScrollTop := 0;
end;

procedure TPortTreeView.DrawChevron(aRowTop: Integer);
var
  cx, cy, arm: Integer;
begin
  cx := cChevronX;
  cy := aRowTop + cChevronY;
  arm := 4;                 // the two arms meet this many pixels in and down
  Canvas.Pen.Color := cText;
  Canvas.Pen.Width := 2;
  if FExpanded then
  begin
    Canvas.MoveTo(cx, cy);
    Canvas.LineTo(cx + arm, cy + arm);
    Canvas.LineTo(cx + 2 * arm, cy);
  end
  else
  begin
    Canvas.MoveTo(cx, cy);
    Canvas.LineTo(cx + arm, cy + arm);
    Canvas.LineTo(cx, cy + 2 * arm);
  end;
  Canvas.Pen.Width := 1;
end;

procedure TPortTreeView.DrawScrollThumb;
var
  trackH, thumbH, thumbTop: Integer;
begin
  trackH := Height;
  if trackH <= 0 then
    Exit;
  thumbH := Round(trackH * trackH / ContentHeight);
  if thumbH < 20 then
    thumbH := 20;
  if thumbH > trackH then
    thumbH := trackH;
  if MaxScroll > 0 then
    thumbTop := Round((trackH - thumbH) * FScrollTop / MaxScroll)
  else
    thumbTop := 0;
  Canvas.Brush.Color := cScrollThumb;
  Canvas.FillRect(Width - 6, thumbTop, Width - 2, thumbTop + thumbH);
end;

procedure TPortTreeView.Paint;
var
  row, rowTop, textTop, idx: Integer;
begin
  Canvas.Brush.Color := cCardBg;
  Canvas.FillRect(ClientRect);

  Canvas.Font.Assign(Font);
  textTop := (cRowHeight - Canvas.TextHeight('Ag')) div 2;

  for row := 0 to TotalRows - 1 do
  begin
    rowTop := row * cRowHeight - FScrollTop;
    if (rowTop + cRowHeight <= 0) or (rowTop >= Height) then
      Continue;
    if row = 0 then
    begin
      DrawChevron(rowTop);
      Canvas.TextOut(cRootTextX, rowTop + textTop, FRootText);
    end
    else
    begin
      idx := row - 1;
      if idx < FNames.Count then
        Canvas.TextOut(cChildTextX, rowTop + textTop, FNames[idx]);
    end;
  end;

  if MaxScroll > 0 then
    DrawScrollThumb;
end;

procedure TPortTreeView.MouseDown(Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
begin
  if Button = mbLeft then
  begin
    if (Y + FScrollTop) div cRowHeight = 0 then
      SetExpanded(not FExpanded);
  end;
  inherited MouseDown(Button, Shift, X, Y);
end;

function TPortTreeView.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer;
  MousePos: TPoint): Boolean;
begin
  if MaxScroll <= 0 then
  begin
    Result := inherited DoMouseWheel(Shift, WheelDelta, MousePos);
    Exit;
  end;
  FScrollTop := FScrollTop - (WheelDelta div 120) * (cRowHeight * 3);
  ClampScroll;
  Invalidate;
  Result := True;
end;

end.

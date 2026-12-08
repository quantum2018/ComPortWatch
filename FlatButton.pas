unit FlatButton;

{ A button drawn by hand.

  The LCL button is painted by the Windows theme and ignores Color, so it would
  come out light grey in the middle of a dark window. This control paints the
  same face, outline and caption as the Fresnel stylesheet did, and raises a
  normal OnClick. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Controls, Graphics, AppTheme;

type
  TFlatButton = class(TCustomControl)
  private
    FCaption: string;
    FHot: Boolean;
    FDown: Boolean;
    procedure SetCaption(const aValue: string);
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState;
      X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState;
      X, Y: Integer); override;
    procedure MouseEnter; override;
    procedure MouseLeave; override;
  public
    constructor Create(aOwner: TComponent); override;
    property Caption: string read FCaption write SetCaption;
  end;

implementation

constructor TFlatButton.Create(aOwner: TComponent);
begin
  inherited Create(aOwner);
  FCaption := '';
  FHot := False;
  FDown := False;
  DoubleBuffered := True;
  ParentBackground := False;
  Color := cBtnBg;
  Cursor := crHandPoint;
  ApplyUiFont(Font, 14);
end;

procedure TFlatButton.SetCaption(const aValue: string);
begin
  if FCaption = aValue then
    Exit;
  FCaption := aValue;
  Invalidate;
end;

procedure TFlatButton.Paint;
var
  aRect: TRect;
  style: TTextStyle;
begin
  aRect := ClientRect;

  if FDown then
    Canvas.Brush.Color := cBtnBgDown
  else if FHot then
    Canvas.Brush.Color := cBtnBgHot
  else
    Canvas.Brush.Color := cBtnBg;
  Canvas.FillRect(aRect);

  { 1 px outline, drawn without filling over the face. }
  Canvas.Brush.Style := bsClear;
  Canvas.Pen.Color := cBtnBorder;
  Canvas.Pen.Width := 1;
  Canvas.Rectangle(aRect.Left, aRect.Top, aRect.Right, aRect.Bottom);
  Canvas.Brush.Style := bsSolid;

  Canvas.Font.Assign(Font);
  Canvas.Font.Color := cText;
  style := Canvas.TextStyle;
  style.Alignment := taCenter;
  style.Layout := tlCenter;
  style.SingleLine := True;
  style.Clipping := True;
  Canvas.TextRect(aRect, 0, 0, FCaption, style);
end;

procedure TFlatButton.MouseDown(Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
begin
  if Button = mbLeft then
  begin
    FDown := True;
    Invalidate;
  end;
end;

procedure TFlatButton.MouseUp(Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
var
  inside: Boolean;
begin
  inside := (X >= 0) and (X < Width) and (Y >= 0) and (Y < Height);
  if FDown then
  begin
    FDown := False;
    Invalidate;
    if (Button = mbLeft) and inside then
      Click;
  end;
end;

procedure TFlatButton.MouseEnter;
begin
  FHot := True;
  Invalidate;
end;

procedure TFlatButton.MouseLeave;
begin
  FHot := False;
  FDown := False;
  Invalidate;
end;

end.

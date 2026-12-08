unit SettingsForm;

{ 设置窗口
  ==========================================================================
  主界面右上角的「设置」和托盘菜单「设置」打开这个对话框，集中管理：
    · 界面语言：中文 / English
    · 界面主题：深色 / 浅色
    · 全局呼出快捷键：从预设组合键中选择（默认 Alt+Win+S）

  快捷键用预设列表而不是键盘钩子：不同机器上组合键冲突时，用户只需要在
  列表里换一个，避免录制时被系统热键/输入法干扰。是否注册成功由 MainUnit
  的 OnApply 回调验证；失败时对话框保持打开，方便再换一个。

  窗口用代码创建（没有 .lfm），方便按当前主题着色。 }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, StdCtrls, Graphics, AppSettings, AppTheme;

type
  { 返回 True 表示应用成功，可以关闭对话框；False 表示留在窗口里继续修改。 }
  TSettingsApplyEvent = function(aLanguage: TLanguage; aTheme: TThemeKind;
    aModifiers, aVK: Cardinal; const aHotkeyText: string): Boolean of object;

  TSettingsForm = class(TForm)
  private
    FLanguageCombo: TComboBox;
    FThemeCombo: TComboBox;
    FHotkeyCombo: TComboBox;
    FHintLabel: TLabel;
    FModifiers: Cardinal;
    FVK: Cardinal;
    FHotkeyText: string;
    FPresetMods: array of Cardinal;
    FPresetVK: array of Cardinal;
    FPresetText: TStringList;
    FOnApply: TSettingsApplyEvent;
    procedure BuildUi;
    procedure ApplyThemeColors;
    procedure AddPreset(aMods: Cardinal; aVK: Word; const aText: string);
    procedure OkClick(Sender: TObject);
  public
    constructor Create(aOwner: TComponent); override;
    destructor Destroy; override;
    { 填入当前设置；语言/主题用序号（zh=0/en=1、dark=0/light=1） }
    procedure SetCurrent(aLanguage: TLanguage; aTheme: TThemeKind;
      aModifiers, aVK: Cardinal; const aHotkeyText: string);
    property OnApply: TSettingsApplyEvent read FOnApply write FOnApply;
  end;

implementation

constructor TSettingsForm.Create(aOwner: TComponent);
begin
  inherited CreateNew(aOwner, 0);
  BorderStyle := bsDialog;
  Position := poMainFormCenter;
  Caption := L('设置', 'Settings');
  ClientWidth := US(520);
  ClientHeight := US(430);
  { 字体大小和主窗口一致：直接继承 Owner（MainForm）的字体。
    这样不同 DPI/缩放设置下设置窗口不会比主窗口偏大或偏小。 }
  if (aOwner is TForm) and (TForm(aOwner).Font.Height <> 0) then
    Font.Assign(TForm(aOwner).Font)
  else
  begin
    Font.Name := cFontName;
    Font.Height := -Round(28 * Screen.PixelsPerInch / 192);
  end;
  FPresetText := TStringList.Create;
  BuildUi;
  ApplyThemeColors;
end;

destructor TSettingsForm.Destroy;
begin
  FreeAndNil(FPresetText);
  inherited Destroy;
end;

procedure TSettingsForm.BuildUi;

  function NewLabel(const aCaption: string; aTop, aLeft, aWidth, aHeight: Integer): TLabel;
  begin
    Result := TLabel.Create(Self);
    Result.Parent := Self;
    Result.ParentFont := True;
    Result.AutoSize := False;
    Result.SetBounds(US(aLeft), US(aTop), US(aWidth), US(aHeight));
    Result.Caption := aCaption;
  end;

  function NewCombo(aTop: Integer): TComboBox;
  begin
    Result := TComboBox.Create(Self);
    Result.Parent := Self;
    Result.ParentFont := True;
    Result.SetBounds(US(220), US(aTop), US(260), US(30));
    Result.Style := csDropDownList;
  end;

var
  lab: TLabel;
  okBtn, cancelBtn: TButton;
begin
  lab := NewLabel(L('设置', 'Settings'), 18, 24, ClientWidth - US(48), 38);
  lab.ParentFont := False;
  lab.Font.Assign(Font);
  lab.Font.Style := [fsBold];

  NewLabel(L('界面语言', 'Language'), 78, 24, 180, 28);
  FLanguageCombo := NewCombo(72);
  FLanguageCombo.Items.Add(L('中文', 'Chinese'));
  FLanguageCombo.Items.Add('English');

  NewLabel(L('界面主题', 'Theme'), 128, 24, 180, 28);
  FThemeCombo := NewCombo(122);
  FThemeCombo.Items.Add(L('深色', 'Dark'));
  FThemeCombo.Items.Add(L('浅色', 'Light'));

  NewLabel(L('呼出快捷键', 'Global hotkey'), 178, 24, 180, 28);
  FHotkeyCombo := NewCombo(172);
  { 预设组合键：不同机器上哪个能用就选哪个。默认 Alt+Win+S 排第一。 }
  AddPreset(HK_ALT or HK_WIN or HK_NOREPEAT, Ord('S'), 'Alt+Win+S');
  AddPreset(HK_CONTROL or HK_ALT or HK_NOREPEAT, Ord('S'), 'Ctrl+Alt+S');
  AddPreset(HK_CONTROL or HK_SHIFT or HK_NOREPEAT, Ord('S'), 'Ctrl+Shift+S');
  AddPreset(HK_ALT or HK_SHIFT or HK_NOREPEAT, Ord('S'), 'Alt+Shift+S');
  AddPreset(HK_CONTROL or HK_ALT or HK_NOREPEAT, Ord('W'), 'Ctrl+Alt+W');
  AddPreset(HK_CONTROL or HK_SHIFT or HK_NOREPEAT, Ord('W'), 'Ctrl+Shift+W');

  FHintLabel := NewLabel(
    L('从上面的列表选择一个组合键。' + #13#10 +
      '如果某个组合键已被其他程序占用，换一个再试。',
      'Choose a combination from the list above.' + #13#10 +
      'If one is already in use by another program, choose another.'),
    220, 24, ClientWidth - US(48), 80);
  FHintLabel.WordWrap := True;

  okBtn := TButton.Create(Self);
  okBtn.Parent := Self;
  okBtn.Caption := L('确定', 'OK');
  okBtn.SetBounds(ClientWidth - US(220), ClientHeight - US(64), US(90), US(34));
  okBtn.Default := True;
  okBtn.OnClick := @OkClick;

  cancelBtn := TButton.Create(Self);
  cancelBtn.Parent := Self;
  cancelBtn.Caption := L('取消', 'Cancel');
  cancelBtn.SetBounds(ClientWidth - US(120), ClientHeight - US(64), US(90), US(34));
  cancelBtn.Cancel := True;
  cancelBtn.ModalResult := mrCancel;
end;

procedure TSettingsForm.ApplyThemeColors;
var
  i: Integer;
begin
  Color := ThemeBodyBg;

  if FLanguageCombo <> nil then
  begin
    FLanguageCombo.Color := ThemeCardBg;
    FLanguageCombo.Font.Color := ThemeText;
  end;
  if FThemeCombo <> nil then
  begin
    FThemeCombo.Color := ThemeCardBg;
    FThemeCombo.Font.Color := ThemeText;
  end;
  if FHotkeyCombo <> nil then
  begin
    FHotkeyCombo.Color := ThemeCardBg;
    FHotkeyCombo.Font.Color := ThemeText;
  end;

  for i := 0 to ControlCount - 1 do
    if Controls[i] is TLabel then
      TLabel(Controls[i]).Font.Color := ThemeText;
end;

procedure TSettingsForm.AddPreset(aMods: Cardinal; aVK: Word;
  const aText: string);
var
  n: Integer;
begin
  n := Length(FPresetMods);
  SetLength(FPresetMods, n + 1);
  SetLength(FPresetVK, n + 1);
  FPresetMods[n] := aMods;
  FPresetVK[n] := aVK;
  FPresetText.Add(aText);
  FHotkeyCombo.Items.Add(aText);
end;

procedure TSettingsForm.SetCurrent(aLanguage: TLanguage; aTheme: TThemeKind;
  aModifiers, aVK: Cardinal; const aHotkeyText: string);
var
  i: Integer;
begin
  FLanguageCombo.ItemIndex := Ord(aLanguage);
  FThemeCombo.ItemIndex := Ord(aTheme);

  FModifiers := aModifiers;
  FVK := aVK;
  FHotkeyText := aHotkeyText;

  for i := 0 to High(FPresetMods) do
    if (FPresetMods[i] = aModifiers) and (FPresetVK[i] = aVK) then
    begin
      FHotkeyCombo.ItemIndex := i;
      Exit;
    end;

  { 旧版本/手工配置留下的组合不在预设里，临时加一项，避免显示空白 }
  AddPreset(aModifiers, aVK, aHotkeyText);
  FHotkeyCombo.ItemIndex := FHotkeyCombo.Items.Count - 1;
end;

procedure TSettingsForm.OkClick(Sender: TObject);
var
  lang: TLanguage;
  theme: TThemeKind;
  idx: Integer;
begin
  if Sender = nil then ;
  if FLanguageCombo.ItemIndex = 1 then
    lang := langEn
  else
    lang := langZh;
  if FThemeCombo.ItemIndex = 1 then
    theme := themeLight
  else
    theme := themeDark;

  idx := FHotkeyCombo.ItemIndex;
  if (idx < 0) or (idx > High(FPresetMods)) then
  begin
    FHintLabel.Caption := L('请先选择一个快捷键。', 'Please choose a hotkey first.');
    Exit;
  end;

  FModifiers := FPresetMods[idx];
  FVK := FPresetVK[idx];
  FHotkeyText := FPresetText[idx];

  if Assigned(FOnApply) and
     (not FOnApply(lang, theme, FModifiers, FVK, FHotkeyText)) then
    Exit;

  ModalResult := mrOk;
end;

end.

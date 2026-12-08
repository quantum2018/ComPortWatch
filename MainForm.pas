unit MainForm;

{ The window: title, subtitle, the refresh button, the port list and the three
  status lines.

  This unit is where the Fresnel dependency used to live: the old version built
  the same layout out of Fresnel controls and styled it with a CSS text. Nothing
  here depends on Fresnel any more. The colours, fonts and metrics come from
  AppTheme, which was sampled from the old rendering, so the window keeps its
  appearance; the behaviour (event driven refresh, no polling, signature check
  before repainting) is unchanged. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, StdCtrls, ExtCtrls, Graphics,
  AppTheme, PortTreeView, FlatButton, PortNotify, PortEnum;

type
  { TMainForm }
  TMainForm = class(TForm)
    procedure MainFormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    TitleLabel: TLabel;
    SubLabel: TLabel;
    StatusLabel: TLabel;
    LiveLabel: TLabel;
    HintLabel: TLabel;
    Btn: TFlatButton;
    Tree: TPortTreeView;
    Notifier: TPortNotifier;
    FallbackTimer: TTimer;
    FSnapshot: string;         // signature of what is currently on screen
    FPortNames: TStringList;   // port names currently on screen, for the diff
    FLastDiff: string;
    FLastChange: string;
    FFallbackScans: Integer;
    procedure BuildUI;
    function NewLabel(aTop, aLeft, aPixels: Integer; aBold: Boolean;
      const aText: string): TLabel;
    procedure DoDeviceChange;
    procedure DoFallbackScan(Sender: TObject);
    procedure RefreshClick(Sender: TObject);
    { Re-reads the ports. Repaints only when they changed, unless aForce. }
    procedure RefreshPorts(aForce: Boolean);
    function TakeSnapshot(out aPorts: TList): string;
    procedure RenderPorts(aPorts: TList);
    procedure UpdateLive;
  public
  end;

var
  MainForm: TMainForm;

implementation

{$R *.lfm}

const
  { Safety-net scan interval. The normal path is event driven; this only covers
    a port that appears without a device-tree change. }
  cFallbackInterval = 30000;

  { Vertical anchors. The original stacked its blocks with CSS margins; these
    are the resulting label tops, measured against a screenshot of it. }
  yTitle   = 14;
  ySub     = 40;
  yButton  = 65;
  yTree    = 99;
  yStatus  = 412;
  yLive    = 437;
  yHint    = 465;

  cBtnWidth  = 74;
  cBtnHeight = 27;
  cHintWidth = 672;

  { The window is 720x580 including its frame, i.e. this client area. }
  cClientWidth  = 704;
  cClientHeight = 540;

{ TMainForm }

procedure TMainForm.FormDestroy(Sender: TObject);
begin
  if FallbackTimer <> nil then
  begin
    FallbackTimer.Enabled := False;
    FreeAndNil(FallbackTimer);
  end;
  FreeAndNil(Notifier);
  FreeAndNil(FPortNames);
end;

function TMainForm.NewLabel(aTop, aLeft, aPixels: Integer; aBold: Boolean;
  const aText: string): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Parent := Self;
  Result.Transparent := True;
  Result.AutoSize := True;
  Result.Left := aLeft;
  Result.Top := aTop;
  ApplyUiFont(Result.Font, aPixels, aBold);
  Result.Caption := aText;
end;

procedure TMainForm.BuildUI;
begin
  TitleLabel := NewLabel(yTitle, cMargin, 15, True, '端口 (COM 和 LPT)');

  SubLabel := NewLabel(ySub, cMargin, 12, False,
    '列出当前存在的串口，由系统的设备变更消息驱动更新。');

  Btn := TFlatButton.Create(Self);
  Btn.Parent := Self;
  Btn.Left := cMargin;
  Btn.Top := yButton;
  Btn.Width := cBtnWidth;
  Btn.Height := cBtnHeight;
  Btn.Caption := '立即刷新';
  Btn.OnClick := @RefreshClick;

  Tree := TPortTreeView.Create(Self);
  Tree.Parent := Self;
  Tree.Left := cMargin;
  Tree.Top := yTree;
  Tree.Width := cTreeWidth;
  Tree.Height := cTreeHeight;

  StatusLabel := NewLabel(yStatus, cMargin, 14, True, '正在读取串口…');

  LiveLabel := NewLabel(yLive, cMargin, 12, False, '');

  { The hint is the only label that has to wrap, so it is the only one that is
    not auto sized. }
  HintLabel := TLabel.Create(Self);
  HintLabel.Parent := Self;
  HintLabel.Transparent := True;
  HintLabel.AutoSize := False;
  HintLabel.WordWrap := True;
  HintLabel.Left := cMargin;
  HintLabel.Top := yHint;
  HintLabel.Width := cHintWidth;
  HintLabel.Height := 40;
  ApplyUiFont(HintLabel.Font, 12);
  HintLabel.Caption :=
    '插拔串口设备时由 WM_DEVICECHANGE 立即通知，不做轮询；每 30 秒另做一次兜底扫描，' +
    '以防某些虚拟串口不触发设备树变更。';
end;

procedure TMainForm.MainFormCreate(Sender: TObject);
begin
  Caption := '串口监视 — 端口 (COM 和 LPT)';
  Color := cBodyBg;
  ApplyUiFont(Font, 14);
  ClientWidth := cClientWidth;
  ClientHeight := cClientHeight;

  BuildUI;

  FPortNames := TStringList.Create;
  FPortNames.CaseSensitive := False;
  FSnapshot := '';
  FLastChange := '';
  FFallbackScans := 0;

  { first read }
  RefreshPorts(True);

  { event driven updates }
  Notifier := TPortNotifier.Create;
  Notifier.OnChange := @DoDeviceChange;
  Notifier.Start;

  { slow safety net }
  FallbackTimer := TTimer.Create(Self);
  FallbackTimer.Interval := cFallbackInterval;
  FallbackTimer.OnTimer := @DoFallbackScan;
  FallbackTimer.Enabled := True;

  UpdateLive;
end;

function TMainForm.TakeSnapshot(out aPorts: TList): string;
var
  i: Integer;
  p: TPortInfo;
begin
  aPorts := EnumComPorts;
  Result := '';
  for i := 0 to aPorts.Count - 1 do
  begin
    p := TPortInfo(aPorts[i]);
    Result := Result + p.PortName + '=' + p.FriendlyName + #13;
  end;
end;

procedure TMainForm.UpdateLive;
var
  events: Integer;
  s: string;
begin
  if LiveLabel = nil then
    Exit;
  if Notifier <> nil then
  begin
    events := Notifier.EventCount;
    s := '事件驱动监听中';
  end
  else
  begin
    events := 0;
    s := '未启动监听';
  end;
  s := Format('%s · 设备变更事件 %d 次 · 兜底扫描 %d 次',
    [s, events, FFallbackScans]);
  if FLastChange <> '' then
    s := s + ' · 最后变更 ' + FLastChange;
  LiveLabel.Caption := s;
end;

procedure TMainForm.DoDeviceChange;
begin
  { The notifier already coalesced a burst into one call, so this is cheap. }
  RefreshPorts(False);
  UpdateLive;
end;

procedure TMainForm.DoFallbackScan(Sender: TObject);
begin
  if Sender = nil then ;
  Inc(FFallbackScans);
  RefreshPorts(False);      { repaints only if the ports really changed }
  UpdateLive;
end;

procedure TMainForm.RefreshPorts(aForce: Boolean);
var
  ports: TList;
  snap: string;
  i: Integer;
  newNames: TStringList;
  added, removed: TStringList;
begin
  ports := nil;
  snap := TakeSnapshot(ports);
  try
    if (not aForce) and (snap = FSnapshot) then
      Exit;                       // nothing to do, do not touch the UI

    { Work out what appeared and what disappeared, for the status line. }
    newNames := TStringList.Create;
    added := TStringList.Create;
    removed := TStringList.Create;
    try
      newNames.CaseSensitive := False;
      added.CaseSensitive := False;
      removed.CaseSensitive := False;

      for i := 0 to ports.Count - 1 do
        newNames.Add(TPortInfo(ports[i]).PortName);

      if FSnapshot <> '' then
      begin
        for i := 0 to newNames.Count - 1 do
          if FPortNames.IndexOf(newNames[i]) < 0 then
            added.Add(newNames[i]);
        for i := 0 to FPortNames.Count - 1 do
          if newNames.IndexOf(FPortNames[i]) < 0 then
            removed.Add(FPortNames[i]);
      end;

      FLastDiff := '';
      if added.Count > 0 then
        FLastDiff := FLastDiff + '新增 ' + added.CommaText;
      if removed.Count > 0 then
      begin
        if FLastDiff <> '' then
          FLastDiff := FLastDiff + '，';
        FLastDiff := FLastDiff + '移除 ' + removed.CommaText;
      end;

      FPortNames.Assign(newNames);
    finally
      newNames.Free;
      added.Free;
      removed.Free;
    end;

    FSnapshot := snap;
    if FLastDiff <> '' then
      FLastChange := FormatDateTime('hh:nn:ss', Now);
    RenderPorts(ports);
  finally
    FreePortList(ports);
  end;
end;

procedure TMainForm.RenderPorts(aPorts: TList);
var
  i: Integer;
  names: TStringList;
begin
  names := TStringList.Create;
  try
    for i := 0 to aPorts.Count - 1 do
      names.Add(TPortInfo(aPorts[i]).FriendlyName);
    if names.Count = 0 then
      names.Add('(当前系统没有串口)');

    Tree.SetContent(Format('端口 (COM 和 LPT) — %d 个', [aPorts.Count]), names);
  finally
    names.Free;
  end;

  if StatusLabel <> nil then
  begin
    if FLastDiff <> '' then
      StatusLabel.Caption := Format('共 %d 个串口 · %s  (%s)',
        [aPorts.Count, FLastDiff, FormatDateTime('hh:nn:ss', Now)])
    else
      StatusLabel.Caption := Format('共 %d 个串口 · 初始读取 (%s)',
        [aPorts.Count, FormatDateTime('hh:nn:ss', Now)]);
  end;
end;

procedure TMainForm.RefreshClick(Sender: TObject);
begin
  if Sender = nil then ;
  RefreshPorts(True);
  UpdateLive;
end;

end.

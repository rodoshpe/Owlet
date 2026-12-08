program Step10;
{ Owlet tutorial, step 10: a timer

  A stopwatch: Start, Stop, Reset, in minutes, seconds and tenths.

  - TTimer calls OnTimer again and again, every Interval milliseconds,
    while Enabled is True. It belongs to a window and is freed with it.
    Its event method has the form  procedure Tick(Sender: TTimer);
  - A timer is not exact: ten ticks of 100 ms can take 1.02 seconds.
    So the time is not counted in ticks; each tick only asks the clock,
    GetTickCount (milliseconds since Windows started), and shows it.
  - A font of your own: CreateFont in SetupWindow (the control must
    exist to receive it), SetFont, and DeleteObject when the window is
    gone. Scale makes the size right for the screen.

  Try this:
  - Add a "Lap" button that adds the current time to a TListBox.
  - Count down instead: start from 3 minutes and beep at zero
    (MessageBeep(MB_ICONASTERISK)). }

{$mode objfpc}{$H-}
{$APPTYPE GUI}

uses
  Windows, Owlet;

type
  TMainWindow = class(TWindow)
    Display: TStatic;
    StartBtn, ResetBtn: TButton;
    Timer: TTimer;
    BigFont: HFONT;
    Running: Boolean;
    StartTick: DWORD;      { the clock when Start was pressed }
    Elapsed: DWORD;        { milliseconds counted before that }
    constructor Create;
    destructor Destroy; override;
    procedure SetupWindow; override;
    function CurrentTime: DWORD;
    procedure ShowTime;
    procedure Tick(Sender: TTimer);
    procedure StartClick(Sender: TObject);
    procedure ResetClick(Sender: TObject);
  end;

  TMyApp = class(TApplication)
    procedure InitMainWindow; override;
  end;

{ a number with two digits: 7 -> '07' }
function Two(N: Integer): ShortString;
begin
  Str(N, Result);
  if Length(Result) < 2 then
    Result := '0' + Result;
end;

constructor TMainWindow.Create;
begin
  inherited Create(nil, 'Owlet step 10: a timer');
  Attr.Style := WS_OVERLAPPED or WS_CAPTION or WS_SYSMENU or WS_MINIMIZEBOX;
  SetClientSize(300, 140);

  Display := TStatic.Create(Self, -1, '', 12, 8, 276, 76);
  { centered across and down }
  Display.Attr.Style := Display.Attr.Style or SS_CENTER or SS_CENTERIMAGE;

  StartBtn := TButton.Create(Self, 0, '&Start', 58, 96, 88, 30, True);
  ResetBtn := TButton.Create(Self, 0, '&Reset', 154, 96, 88, 30, False);
  StartBtn.OnClick := @StartClick;
  ResetBtn.OnClick := @ResetClick;

  Timer := TTimer.Create(Self, 100);   { every 100 ms = ten times a second }
  Timer.OnTimer := @Tick;
  Timer.Enabled := False;              { waits for Start }
end;

destructor TMainWindow.Destroy;
var
  F: HFONT;
begin
  F := BigFont;
  inherited Destroy;                   { the label is gone after this }
  if F <> 0 then
    DeleteObject(F);
end;

procedure TMainWindow.SetupWindow;
begin
  inherited SetupWindow;
  EnableKBHandler;
  BigFont := CreateFont(-Scale(48), 0, 0, 0, FW_BOLD, 0, 0, 0, DEFAULT_CHARSET,
    OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS, 5 { ClearType }, 0, 'Segoe UI');
  Display.SetFont(BigFont);
  ShowTime;
end;

function TMainWindow.CurrentTime: DWORD;
begin
  Result := Elapsed;
  if Running then
    Result := Result + (GetTickCount - StartTick);
end;

procedure TMainWindow.ShowTime;
var
  Ms: DWORD;
  S, T: ShortString;
begin
  Ms := CurrentTime;
  Str((Ms div 100) mod 10, T);         { tenths }
  S := Two(Ms div 60000) + ':' + Two((Ms div 1000) mod 60) + '.' + T + #0;
  Display.SetText(@S[1]);
end;

procedure TMainWindow.Tick(Sender: TTimer);
begin
  ShowTime;
end;

procedure TMainWindow.StartClick(Sender: TObject);
begin
  if Running then
  begin                                { Stop: keep the time so far }
    Elapsed := CurrentTime;
    Running := False;
    Timer.Enabled := False;
    StartBtn.SetText('&Start');
  end
  else
  begin
    StartTick := GetTickCount;
    Running := True;
    Timer.Enabled := True;
    StartBtn.SetText('&Stop');
  end;
  ShowTime;
end;

procedure TMainWindow.ResetClick(Sender: TObject);
begin
  Elapsed := 0;
  StartTick := GetTickCount;           { if running, it goes on from zero }
  ShowTime;
end;

procedure TMyApp.InitMainWindow;
begin
  MainWindow := TMainWindow.Create;
end;

var
  MyApp: TMyApp;
begin
  MyApp := TMyApp.Create('Step10');
  MyApp.Run;
  MyApp.Free;
end.

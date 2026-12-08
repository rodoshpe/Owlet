program Clock;
{ Owlet sample: a live clock and a stopwatch.
  Shows TTimer (two timers in one window), Paint with a large font,
  a TStatic with its own font, and buttons that change their text. }

{$mode objfpc}{$H-}
{$APPTYPE GUI}

uses
  Windows, Owlet;

const
  id_StartStop = 101;
  id_Reset     = 102;
  AppTitle     = 'Owlet Clock';

type
  TClockWindow = class(TWindow)
    Ticker, Stopwatch: TTimer;
    Display: TStatic;
    StartBtn: TButton;
    BigFont, MidFont: HFONT;
    ClockRect: TRect;
    StartTick, Elapsed: DWORD;            { milliseconds }
    constructor Create;
    destructor Destroy; override;
    procedure SetupWindow; override;
    procedure Paint(DC: HDC; var PS: TPaintStruct); override;
    procedure ClockTick(Sender: TTimer);
    procedure StopwatchTick(Sender: TTimer);
    procedure ShowElapsed;
    procedure IdStartStop(var Msg: TMessage); message id_First + id_StartStop;
    procedure IdReset(var Msg: TMessage);     message id_First + id_Reset;
    procedure DMGetDefID(var Msg: TMessage);  message DM_GETDEFID;
  end;

  TClockApp = class(TApplication)
    procedure InitMainWindow; override;
  end;

{ two digits with a leading zero }
function Two(N: Integer): ShortString;
begin
  Str(N, Result);
  if N < 10 then
    Result := '0' + Result;
end;

function MakeFont(Height, Weight: Integer): HFONT;
begin
  Result := CreateFont(-Height, 0, 0, 0, Weight, 0, 0, 0, DEFAULT_CHARSET,
    OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS, 5 { ClearType }, 0, 'Segoe UI');
end;

constructor TClockWindow.Create;
var
  R: TRect;
begin
  inherited Create(nil, AppTitle);
  Attr.Style := WS_OVERLAPPED or WS_CAPTION or WS_SYSMENU or WS_MINIMIZEBOX;
  SetClientSize(360, 220);             { inside size, scaled for DPI }

  { pixels for Paint and pixel font sizes are scaled for the screen DPI }
  ClockRect.Left := 0;
  ClockRect.Top := Scale(8);
  ClockRect.Right := Scale(360);
  ClockRect.Bottom := Scale(92);
  BigFont := MakeFont(Scale(56), FW_SEMIBOLD);
  MidFont := MakeFont(Scale(28), FW_NORMAL);

  Display := TStatic.Create(Self, -1, '00:00.0', 40, 100, 280, 40);
  Display.Attr.Style := Display.Attr.Style or SS_CENTER;
  StartBtn := TButton.Create(Self, id_StartStop, '&Start', 70, 164, 100, 30, True);
  TButton.Create(Self, id_Reset, '&Reset', 190, 164, 100, 30, False);

  { the clock ticks every second; the stopwatch every 0.1 s, when running }
  Ticker := TTimer.Create(Self, 1000);
  Ticker.OnTimer := @ClockTick;
  Stopwatch := TTimer.Create(Self, 100);
  Stopwatch.OnTimer := @StopwatchTick;
  Stopwatch.Enabled := False;
end;

destructor TClockWindow.Destroy;
var
  F1, F2: HFONT;
begin
  F1 := BigFont;
  F2 := MidFont;
  inherited Destroy;          { frees the timers and the controls }
  DeleteObject(F1);
  DeleteObject(F2);
end;

procedure TClockWindow.SetupWindow;
begin
  inherited SetupWindow;
  Display.SetFont(MidFont);
  EnableKBHandler;
end;

procedure TClockWindow.Paint(DC: HDC; var PS: TPaintStruct);
var
  ST: TSystemTime;
  S: ShortString;
  Old: HFONT;
  R: TRect;
begin
  GetLocalTime(@ST);
  S := Two(ST.wHour) + ':' + Two(ST.wMinute) + ':' + Two(ST.wSecond) + #0;
  R := ClockRect;
  SetBkMode(DC, TRANSPARENT);
  SetTextColor(DC, GetSysColor(COLOR_WINDOWTEXT));
  Old := SelectObject(DC, BigFont);
  DrawText(DC, @S[1], -1, @R, DT_CENTER or DT_VCENTER or DT_SINGLELINE);
  SelectObject(DC, Old);
end;

procedure TClockWindow.ClockTick(Sender: TTimer);
begin
  InvalidateRect(HWindow, @ClockRect, True);   { Paint draws the new time }
end;

procedure TClockWindow.ShowElapsed;
var
  Ms: DWORD;
  S: ShortString;
begin
  Ms := Elapsed;
  if Stopwatch.Enabled then
    Inc(Ms, GetTickCount - StartTick);
  S := Two(Ms div 60000) + ':' + Two((Ms div 1000) mod 60) + '.';
  S := S + Chr(Ord('0') + (Ms div 100) mod 10) + #0;
  Display.SetText(@S[1]);
end;

procedure TClockWindow.StopwatchTick(Sender: TTimer);
begin
  ShowElapsed;
end;

procedure TClockWindow.IdStartStop(var Msg: TMessage);
begin
  if HiWord(Msg.WParam) <> BN_CLICKED then
    Exit;
  if Stopwatch.Enabled then
  begin
    Inc(Elapsed, GetTickCount - StartTick);   { keep the time measured so far }
    Stopwatch.Enabled := False;
    StartBtn.SetText('&Start');
  end
  else
  begin
    StartTick := GetTickCount;
    Stopwatch.Enabled := True;
    StartBtn.SetText('&Stop');
  end;
  ShowElapsed;
end;

procedure TClockWindow.IdReset(var Msg: TMessage);
begin
  if HiWord(Msg.WParam) <> BN_CLICKED then
    Exit;
  Elapsed := 0;
  StartTick := GetTickCount;
  ShowElapsed;
end;

procedure TClockWindow.DMGetDefID(var Msg: TMessage);
begin
  Msg.Result := MakeLong(id_StartStop, DC_HASDEFID);   { Enter = Start/Stop }
end;

procedure TClockApp.InitMainWindow;
begin
  MainWindow := TClockWindow.Create;
end;

var
  ClockApp: TClockApp;
begin
  ClockApp := TClockApp.Create(AppTitle);
  ClockApp.Run;
  ClockApp.Free;
end.

program Mp3Play;
{ Owlet sample: a small MP3 player.
  Open an MP3 (button, drag & drop or command line), Play/Pause, Stop,
  watch the progress, drag the slider to seek, set the volume.
  Playback uses MCI (winmm.dll), built into every Windows: no codecs or
  libraries to ship. Shows TTimer, two TTrackBars, Unicode file names
  and a message sent by Windows (MM_MCINOTIFY) when the song ends. }

{$mode objfpc}{$H-}
{$APPTYPE GUI}

uses
  Windows, Owlet, OwletCtl,MMSystem;

const
  id_Open     = 101;
  id_Play     = 102;
  id_Stop     = 103;
  id_Progress = 104;
  id_Volume   = 105;
  AppTitle    = 'Owlet MP3 Player';

  MM_MCINOTIFY          = $03B9;   { sent when a "notify" command finishes }
  MCI_NOTIFY_SUCCESSFUL = 1;
  TB_THUMBTRACK         = 5;
  TB_ENDTRACK           = 8;

{ ---- imported directly (MMSystem / CommDlg / ShellAPI units are big) ---- }
type
  HDROP = THandle;
  TOFNW = record
    lStructSize: DWORD;
    hwndOwner: HWND;
    hInstance: HINST;
    lpstrFilter, lpstrCustomFilter: PWideChar;
    nMaxCustFilter, nFilterIndex: DWORD;
    lpstrFile: PWideChar;
    nMaxFile: DWORD;
    lpstrFileTitle: PWideChar;
    nMaxFileTitle: DWORD;
    lpstrInitialDir, lpstrTitle: PWideChar;
    Flags: DWORD;
    nFileOffset, nFileExtension: Word;
    lpstrDefExt: PWideChar;
    lCustData: LPARAM;
    lpfnHook: Pointer;
    lpTemplateName: PWideChar;
    pvReserved: Pointer;
    dwReserved, FlagsEx: DWORD;
  end;

//function mciSendStringW(Command, ReturnStr: PWideChar; ReturnLen: UINT;
  //Callback: HWND): DWORD; stdcall; external 'winmm.dll' name 'mciSendStringW';
function OwGetOpenFileName(var OFN: TOFNW): BOOL; stdcall;
  external 'comdlg32.dll' name 'GetOpenFileNameW';
//procedure DragAcceptFiles(Wnd: HWND; Accept: BOOL); stdcall;
 // external 'shell32.dll' name 'DragAcceptFiles';
//function DragQueryFileW(Drop: HDROP; FileIndex: UINT; FileName: PWideChar;
 // BufSize: UINT): UINT; stdcall; external 'shell32.dll' name 'DragQueryFileW';
//procedure DragFinish(Drop: HDROP); stdcall;
 // external 'shell32.dll' name 'DragFinish';
function OwCommandLineToArgv(CmdLine: PWideChar; var Count: Integer): PPWideChar;
  stdcall; external 'shell32.dll' name 'CommandLineToArgvW';
function OwGetCommandLine: PWideChar; stdcall;
external 'kernel32.dll' name 'GetCommandLineW';

type
  TPathBufW = array[0..MAX_PATH] of WideChar;

  TPlayerWindow = class(TWindow)
    FileLabel, TimeLabel: TStatic;
    Progress, Volume: TTrackBar;
    PlayBtn, StopBtn: TButton;
    Poll: TTimer;
    Loaded, Playing, Paused, Dragging: Boolean;
    LengthMs: Integer;
    constructor Create;
    procedure SetupWindow; override;
    function CanClose: Boolean; override;
    { MCI }
    function Mci(const Cmd: ShortString): Boolean;
    function MciNumber(const Cmd: ShortString): Integer;
    procedure OpenSong(Name: PWideChar);
    procedure CloseSong;
    procedure PlayPause;
    procedure StopSong;
    procedure SeekTo(Ms: Integer);
    procedure ApplyVolume;
    { display }
    procedure ShowTime(Ms: Integer);
    procedure UpdateButtons;
    procedure PollTick(Sender: TTimer);
    { messages }
    procedure IdOpen(var Msg: TMessage);     message id_First + id_Open;
    procedure IdPlay(var Msg: TMessage);     message id_First + id_Play;
    procedure IdStop(var Msg: TMessage);     message id_First + id_Stop;
    procedure IdProgress(var Msg: TMessage); message id_First + id_Progress;
    procedure IdVolume(var Msg: TMessage);   message id_First + id_Volume;
    procedure MMNotify(var Msg: TMessage);   message MM_MCINOTIFY;
    procedure WMDropFiles(var Msg: TMessage); message WM_DROPFILES;
  end;

  TPlayerApp = class(TApplication)
    procedure InitMainWindow; override;
  end;

{ ---- small helpers ---- }

function IntStr(N: Integer): ShortString;
begin
  Str(N, Result);
end;

{ m:ss }
function TimeStr(Ms: Integer): ShortString;
var
  Sec: Integer;
begin
  if Ms < 0 then Ms := 0;
  Sec := Ms div 1000;
  Result := IntStr(Sec mod 60);
  if Length(Result) < 2 then Result := '0' + Result;
  Result := IntStr(Sec div 60) + ':' + Result;
end;

{ append ASCII / UTF-16 text to a UTF-16 buffer of MaxLen characters }
procedure WCatA(Dest: PWideChar; const S: ShortString; MaxLen: Integer);
var
  I, N: Integer;
begin
  N := 0;
  while Dest[N] <> #0 do Inc(N);
  for I := 1 to Length(S) do
    if N < MaxLen - 1 then
    begin
      Dest[N] := WideChar(Ord(S[I]));
      Inc(N);
    end;
  Dest[N] := #0;
end;

procedure WCat(Dest, Src: PWideChar; MaxLen: Integer);
var
  N: Integer;
begin
  N := 0;
  while Dest[N] <> #0 do Inc(N);
  while (Src^ <> #0) and (N < MaxLen - 1) do
  begin
    Dest[N] := Src^;
    Inc(N);
    Inc(Src);
  end;
  Dest[N] := #0;
end;

{ ---- construction ---- }

constructor TPlayerWindow.Create;
var
  R: TRect;
begin
  inherited Create(nil, AppTitle);
  Attr.Style := WS_OVERLAPPED or WS_CAPTION or WS_SYSMENU or WS_MINIMIZEBOX;
  R.Left := 0;  R.Top := 0;  R.Right := 420;  R.Bottom := 160;
  AdjustWindowRectEx(@R, Attr.Style, False, 0);
  Attr.W := R.Right - R.Left;
  Attr.H := R.Bottom - R.Top;

  FileLabel := TStatic.Create(Self, -1, 'Open an MP3 file or drop one here',
    12, 12, 396, 20);
  FileLabel.Attr.Style := FileLabel.Attr.Style or SS_NOPREFIX or $4000 { SS_ENDELLIPSIS };
  Progress := TTrackBar.Create(Self, id_Progress, 6, 38, 408, 30, False);
  TimeLabel := TStatic.Create(Self, -1, '0:00 / 0:00', 12, 72, 200, 18);

  TButton.Create(Self, id_Open, '&Open...', 12, 112, 84, 30, False);
  PlayBtn := TButton.Create(Self, id_Play, '&Play', 104, 112, 84, 30, True);
  StopBtn := TButton.Create(Self, id_Stop, '&Stop', 196, 112, 84, 30, False);

  TStatic.Create(Self, -1, 'Volume', 300, 96, 108, 16);
  Volume := TTrackBar.Create(Self, id_Volume, 294, 114, 120, 28, False);
  Volume.SetRange(0, 1000);
  Volume.Position := 800;

  Poll := TTimer.Create(Self, 200);     { progress update, 5 times a second }
  Poll.OnTimer := @PollTick;
end;

procedure TPlayerWindow.SetupWindow;
var
  Args: PPWideChar;
  Count: Integer;
begin
  inherited SetupWindow;
  DragAcceptFiles(HWindow, True);
  EnableKBHandler;
  UpdateButtons;
  Count := 0;
  Args := OwCommandLineToArgv(OwGetCommandLine, Count);
  if Args <> nil then
  begin
    if Count > 1 then
      OpenSong(Args[1]);
    LocalFree(HLOCAL(Args));
  end;
end;

function TPlayerWindow.CanClose: Boolean;
begin
  CloseSong;
  Result := True;
end;

{ ---- MCI ---- }

{ send an ASCII command; completion messages come to this window }
function TPlayerWindow.Mci(const Cmd: ShortString): Boolean;
var
  W: array[0..255] of WideChar;
begin
  W[0] := #0;
  WCatA(W, Cmd, Length(W));
  Result := mciSendStringW(W, nil, 0, HWindow) = 0;
end;

{ a command that answers with a number, e.g. "status mp3 position" }
function TPlayerWindow.MciNumber(const Cmd: ShortString): Integer;
var
  W, Ret: array[0..127] of WideChar;
  I: Integer;
begin
  Result := 0;
  W[0] := #0;
  WCatA(W, Cmd, Length(W));
  Ret[0] := #0;
  if mciSendStringW(W, Ret, Length(Ret), 0) <> 0 then
    Exit;
  I := 0;
  while (Ret[I] >= '0') and (Ret[I] <= '9') do
  begin
    Result := Result * 10 + Ord(Ret[I]) - Ord('0');
    Inc(I);
  end;
end;

procedure TPlayerWindow.OpenSong(Name: PWideChar);
var
  Cmd: array[0..MAX_PATH + 64] of WideChar;
  P, Short: PWideChar;
begin
  CloseSong;
  Cmd[0] := #0;
  WCatA(Cmd, 'open "', Length(Cmd));
  WCat(Cmd, Name, Length(Cmd));
  WCatA(Cmd, '" type mpegvideo alias mp3', Length(Cmd));
  if mciSendStringW(Cmd, nil, 0, 0) <> 0 then
  begin
    MessageBox(HWindow, 'Cannot open this file.', AppTitle, MB_OK or MB_ICONERROR);
    Exit;
  end;
  Loaded := True;
  Mci('set mp3 time format milliseconds');
  LengthMs := MciNumber('status mp3 length');
  Progress.SetRange(0, LengthMs);
  Progress.SetPageSize(10000);          { Page Up/Down = 10 seconds }
  Progress.Position := 0;
  ApplyVolume;

  { show the file name without its folder }
  Short := Name;
  P := Name;
  while P^ <> #0 do
  begin
    if (P^ = '\') or (P^ = '/') then
      Short := P + 1;
    Inc(P);
  end;
  FileLabel.SetTextW(Short);

  ShowTime(0);
  PlayPause;                            { start playing right away }
end;

procedure TPlayerWindow.CloseSong;
begin
  if Loaded then
    Mci('close mp3');
  Loaded := False;
  Playing := False;
  Paused := False;
  LengthMs := 0;
  UpdateButtons;
end;

procedure TPlayerWindow.PlayPause;
begin
  if not Loaded then
    Exit;
  if Playing then
  begin
    Mci('pause mp3');
    Playing := False;
    Paused := True;
  end
  else if Paused then
  begin
    { after a seek the song is stopped, not paused: then play from there }
    Playing := Mci('resume mp3 notify') or Mci('play mp3 notify');
    Paused := not Playing;
  end
  else
    Playing := Mci('play mp3 notify');
  UpdateButtons;
end;

procedure TPlayerWindow.StopSong;
begin
  if not Loaded then
    Exit;
  Mci('stop mp3');
  Mci('seek mp3 to start');
  Playing := False;
  Paused := False;
  Progress.Position := 0;
  ShowTime(0);
  UpdateButtons;
end;

procedure TPlayerWindow.SeekTo(Ms: Integer);
begin
  if not Loaded then
    Exit;
  if Playing then
    Playing := Mci('play mp3 from ' + IntStr(Ms) + ' notify')
  else
  begin
    Mci('seek mp3 to ' + IntStr(Ms));
    Paused := Ms > 0;                   { Play continues from here }
  end;
  ShowTime(Ms);
  UpdateButtons;
end;

procedure TPlayerWindow.ApplyVolume;
begin
  if Loaded then
    Mci('setaudio mp3 volume to ' + IntStr(Volume.Position));
end;

{ ---- display ---- }

procedure TPlayerWindow.ShowTime(Ms: Integer);
var
  S: ShortString;
begin
  S := TimeStr(Ms) + ' / ' + TimeStr(LengthMs) + #0;
  TimeLabel.SetText(@S[1]);
end;

procedure TPlayerWindow.UpdateButtons;
begin
  if Playing then
    PlayBtn.SetText('&Pause')
  else
    PlayBtn.SetText('&Play');
  EnableWindow(PlayBtn.HWindow, Loaded);
  EnableWindow(StopBtn.HWindow, Loaded);
  EnableWindow(Progress.HWindow, Loaded);
end;

procedure TPlayerWindow.PollTick(Sender: TTimer);
var
  Pos: Integer;
begin
  if not Loaded or Dragging or not Playing then
    Exit;
  Pos := MciNumber('status mp3 position');
  Progress.Position := Pos;
  ShowTime(Pos);
end;

{ ---- messages ---- }

procedure TPlayerWindow.IdOpen(var Msg: TMessage);
var
  OFN: TOFNW;
  Name: TPathBufW;
  Filter: array[0..63] of WideChar;
  I: Integer;
const
  F: PChar = 'MP3 files'#0'*.mp3'#0'All files'#0'*.*'#0#0;
begin
  if HiWord(Msg.WParam) <> BN_CLICKED then
    Exit;
  I := 0;
  repeat                                { ASCII filter with #0 separators }
    Filter[I] := WideChar(Ord(F[I]));
    Inc(I);
  until (F[I - 1] = #0) and (F[I] = #0);
  Filter[I] := #0;

  Name[0] := #0;
  FillChar(OFN, SizeOf(OFN), 0);
  OFN.lStructSize := SizeOf(OFN);
  OFN.hwndOwner := HWindow;
  OFN.lpstrFilter := Filter;
  OFN.nFilterIndex := 1;
  OFN.lpstrFile := Name;
  OFN.nMaxFile := MAX_PATH;
  OFN.Flags := OFN_FILEMUSTEXIST or OFN_HIDEREADONLY;
  if OwGetOpenFileName(OFN) then
    OpenSong(Name);
end;

procedure TPlayerWindow.IdPlay(var Msg: TMessage);
begin
  if HiWord(Msg.WParam) = BN_CLICKED then
    PlayPause;
end;

procedure TPlayerWindow.IdStop(var Msg: TMessage);
begin
  if HiWord(Msg.WParam) = BN_CLICKED then
    StopSong;
end;

{ the progress slider: follow the drag, seek when it is let go }
procedure TPlayerWindow.IdProgress(var Msg: TMessage);
begin
  if LoWord(Msg.WParam) = TB_ENDTRACK then
  begin
    Dragging := False;
    SeekTo(Progress.Position);
  end
  else
  begin
    Dragging := True;
    ShowTime(Progress.Position);
  end;
end;

procedure TPlayerWindow.IdVolume(var Msg: TMessage);
begin
  ApplyVolume;
end;

{ Windows tells us the song has ended }
procedure TPlayerWindow.MMNotify(var Msg: TMessage);
begin
  if Msg.WParam = MCI_NOTIFY_SUCCESSFUL then
    StopSong;
end;

procedure TPlayerWindow.WMDropFiles(var Msg: TMessage);
var
  Name: TPathBufW;
begin
  if DragQueryFileW(HDROP(Msg.WParam), 0, Name, Length(Name)) > 0 then
    OpenSong(Name);
  DragFinish(HDROP(Msg.WParam));
end;

procedure TPlayerApp.InitMainWindow;
begin
  MainWindow := TPlayerWindow.Create;
end;

var
  PlayerApp: TPlayerApp;
begin
  PlayerApp := TPlayerApp.Create(AppTitle);
  PlayerApp.Run;
  PlayerApp.Free;
end.

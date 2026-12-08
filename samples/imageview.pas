program ImageView;
{ Owlet sample: a small picture viewer with TImage.

  - TImage shows JPG, PNG, GIF, BMP and TIFF files. Windows decodes them
    (GDI+), so the viewer adds only a few KB to the program.
  - The other pictures in the same folder are listed in Explorer's order
    (img2 before img10): Left / Right arrow (or Backspace / Space, or the
    mouse wheel) show the previous / next one, wrapping around at the
    ends; Home / End the first / last.
  - Fit to window (F) switches Stretch: the whole picture, made larger
    or smaller to fit, or its actual size.
  - Dark background (B) changes BkColor.
  - A file name on the command line opens at once, so pictures can be
    dropped on the .exe, or the viewer chosen in Explorer's "Open with".
  - File names are UTF-16 throughout, so any name works. }

{$mode objfpc}{$H-}
{$APPTYPE GUI}

uses
  Windows, Owlet, OwletCtl, OwletDlg;

const
  AppTitle = 'Owlet Image Viewer';

  cm_Open  = 101;
  cm_Exit  = 102;
  cm_Fit   = 201;
  cm_Dark  = 202;
  cm_Prev  = 301;
  cm_Next  = 302;
  cm_First = 303;
  cm_Last  = 304;

  MaxPath = 1024;

{ imported directly: the ShellAPI unit would add about 140 KB }
function StrCmpLogicalW(A, B: PWideChar): Integer; stdcall;
  external 'shlwapi.dll' name 'StrCmpLogicalW';        { Explorer's order }
function CommandLineToArgvW(Cmd: PWideChar; var Count: Integer): PPWideChar;
  stdcall; external 'shell32.dll' name 'CommandLineToArgvW';

type
  TPathW = array[0..MaxPath - 1] of WideChar;

  TViewWindow = class(TWindow)
    Image: TImage;
    Status: TStatusBar;
    OpenDlg: TOpenDialog;
    Path: TPathW;              { the picture shown }
    NameAt: Integer;           { where its name starts in Path }
    Files: array of PWideChar; { the pictures in its folder, sorted }
    Current: Integer;          { Path's place in Files }
    constructor Create;
    destructor Destroy; override;
    procedure SetupWindow; override;
    procedure Command(Sender: TObject; Cmd: Integer);
    procedure ImageClick(Sender: TObject);
    procedure WMMouseWheel(var Msg: TMessage); message WM_MOUSEWHEEL;
    procedure OpenFile;
    function OpenPath(Name: PWideChar): Boolean;
    procedure ScanFolder;
    procedure FreeFiles;
    procedure ShowAt(Start, Delta: Integer);
    procedure ShowInfo;
    procedure CheckItem(Cmd: Integer; Checked: Boolean);
  end;

  TViewApp = class(TApplication)
    procedure InitMainWindow; override;
    procedure InitInstance; override;
  end;

{ ---- small UTF-16 string helpers ---- }

function WLen(S: PWideChar): Integer;
begin
  Result := 0;
  while S[Result] <> #0 do
    Inc(Result);
end;

{ S appended to Dst[0..At-1]; returns the new length (cut to fit) }
function WPut(var Dst: TPathW; At: Integer; S: PWideChar): Integer;
begin
  while (S^ <> #0) and (At < MaxPath - 1) do
  begin
    Dst[At] := S^;
    Inc(At);
    Inc(S);
  end;
  Dst[At] := #0;
  Result := At;
end;

{ the same for a ShortString (ASCII text) }
function WPutS(var Dst: TPathW; At: Integer; const S: ShortString): Integer;
var
  I: Integer;
begin
  for I := 1 to Length(S) do
    if At < MaxPath - 1 then
    begin
      Dst[At] := WideChar(Ord(S[I]));
      Inc(At);
    end;
  Dst[At] := #0;
  Result := At;
end;

{ where the file name starts: after the last \ or / }
function NameStart(const P: TPathW): Integer;
var
  I: Integer;
begin
  Result := 0;
  I := 0;
  while P[I] <> #0 do
  begin
    if (P[I] = '\') or (P[I] = '/') then
      Result := I + 1;
    Inc(I);
  end;
end;

{ True for the extensions TImage reads }
function IsPicture(Name: PWideChar): Boolean;
var
  I, Dot: Integer;
  Ext: ShortString;
begin
  Result := False;
  Dot := -1;
  for I := 0 to WLen(Name) - 1 do
    if Name[I] = '.' then
      Dot := I;
  if Dot < 0 then
    Exit;
  Ext := '';
  I := Dot;
  while (Name[I] <> #0) and (Length(Ext) < 8) do
  begin
    if Ord(Name[I]) > 127 then
      Exit;
    if (Name[I] >= 'A') and (Name[I] <= 'Z') then
      Ext := Ext + Char(Ord(Name[I]) + 32)
    else
      Ext := Ext + Char(Ord(Name[I]));
    Inc(I);
  end;
  Result := Pos(' ' + Ext + ' ', ' .jpg .jpeg .png .gif .bmp .tif .tiff ') > 0;
end;

{ ---- the menu ---- }

function BuildMenu: HMENU;
var
  M: HMENU;
begin
  Result := CreateMenu;
  M := CreatePopupMenu;
  AppendMenu(M, MF_STRING, cm_Open, '&Open...'#9'Ctrl+O');
  AppendMenu(M, MF_SEPARATOR, 0, nil);
  AppendMenu(M, MF_STRING, cm_Exit, 'E&xit'#9'Alt+F4');
  AppendMenu(Result, MF_POPUP, UINT_PTR(M), '&File');
  M := CreatePopupMenu;
  AppendMenu(M, MF_STRING, cm_Prev,  '&Previous'#9'Left');
  AppendMenu(M, MF_STRING, cm_Next,  '&Next'#9'Right');
  AppendMenu(M, MF_SEPARATOR, 0, nil);
  AppendMenu(M, MF_STRING, cm_First, '&First'#9'Home');
  AppendMenu(M, MF_STRING, cm_Last,  '&Last'#9'End');
  AppendMenu(Result, MF_POPUP, UINT_PTR(M), '&Go');
  M := CreatePopupMenu;
  AppendMenu(M, MF_STRING or MF_CHECKED, cm_Fit, '&Fit to window'#9'F');
  AppendMenu(M, MF_STRING, cm_Dark, '&Dark background'#9'B');
  AppendMenu(Result, MF_POPUP, UINT_PTR(M), '&View');
end;

{ ---- the window ---- }

constructor TViewWindow.Create;
begin
  inherited Create(nil, AppTitle);
  Attr.Style := Attr.Style or WS_CLIPCHILDREN;
  Attr.Menu := BuildMenu;
  SetClientSize(640, 480);
  MinWidth := 240;
  MinHeight := 160;

  { the picture fills the window above the status bar, and follows it }
  Image := TImage.Create(Self, 0, 0, 640, 480 - 22);
  Image.Anchors := [akLeft, akTop, akRight, akBottom];
  Image.OnClick := @ImageClick;

  Status := TStatusBar.Create(Self, 0, 0, 480 - 22, 640, 22);
  Status.SetParts([-1, 200]);

  OpenDlg := TOpenDialog.Create(Self);
  OpenDlg.Filter := 'Pictures|*.jpg;*.jpeg;*.png;*.gif;*.bmp;*.tif;*.tiff|' +
    'All files|*.*';

  OnCommand := @Command;
end;

destructor TViewWindow.Destroy;
begin
  FreeFiles;
  OpenDlg.Free;
  inherited Destroy;
end;

procedure TViewWindow.SetupWindow;
var
  Args: PPWideChar;
  Count: Integer;
begin
  inherited SetupWindow;
  { the command line in UTF-16: Args[0] is the program, Args[1] a file }
  Count := 0;
  Args := CommandLineToArgvW(GetCommandLineW, Count);
  if (Args <> nil) and (Count > 1) then
  begin
    if not OpenPath(Args[1]) then
      Status.SetPartText(0, '  Cannot open this file as a picture');
  end
  else
    Status.SetPartText(0, '  Ctrl+O or a click opens a picture');
  if Args <> nil then
    LocalFree(HLOCAL(Args));
end;

procedure TViewWindow.FreeFiles;
var
  I: Integer;
begin
  for I := 0 to High(Files) do
    FreeMem(Files[I]);
  SetLength(Files, 0);
  Current := 0;
end;

{ the pictures in Path's folder into Files, in Explorer's order }
procedure TViewWindow.ScanFolder;
var
  Pattern: TPathW;
  Find: THandle;
  Data: TWin32FindDataW;
  N, I, J, Gap, Size: Integer;
  T: PWideChar;
begin
  FreeFiles;
  Move(Path, Pattern, NameAt * SizeOf(WideChar));
  WPutS(Pattern, NameAt, '*');
  Find := FindFirstFileW(@Pattern, Data);
  if Find = INVALID_HANDLE_VALUE then
    Exit;
  N := 0;
  repeat
    if (Data.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY = 0) and
       IsPicture(@Data.cFileName) then
    begin
      if N = Length(Files) then
        SetLength(Files, N * 2 + 16);
      Size := (WLen(@Data.cFileName) + 1) * SizeOf(WideChar);
      GetMem(Files[N], Size);
      Move(Data.cFileName, Files[N]^, Size);
      Inc(N);
    end;
  until not FindNextFileW(Find, Data);
  Windows.FindClose(Find);
  SetLength(Files, N);

  { Shell sort: short, and fast enough for folders of thousands }
  Gap := N div 2;
  while Gap > 0 do
  begin
    for I := Gap to N - 1 do
    begin
      T := Files[I];
      J := I;
      while (J >= Gap) and (StrCmpLogicalW(Files[J - Gap], T) > 0) do
      begin
        Files[J] := Files[J - Gap];
        Dec(J, Gap);
      end;
      Files[J] := T;
    end;
    Gap := Gap div 2;
  end;

  { where the shown picture is in the list }
  for I := 0 to N - 1 do
    if lstrcmpiW(Files[I], @Path[NameAt]) = 0 then
      Current := I;
end;

{ show a picture given by its full name, and list its folder }
function TViewWindow.OpenPath(Name: PWideChar): Boolean;
begin
  Result := Image.LoadFromFile(Name);
  if not Result then
    Exit;                      { the old picture and list stay }
  WPut(Path, 0, Name);
  NameAt := NameStart(Path);
  ScanFolder;
  ShowInfo;
end;

{ show Files[Start]; if it can't be read (deleted, damaged), the next one
  in the Delta direction, all the way round at most }
procedure TViewWindow.ShowAt(Start, Delta: Integer);
var
  N, I, Tries: Integer;
  Name: TPathW;
begin
  N := Length(Files);
  if N = 0 then
    Exit;
  I := ((Start mod N) + N) mod N;
  Move(Path, Name, NameAt * SizeOf(WideChar));
  for Tries := 1 to N do
  begin
    WPut(Name, NameAt, Files[I]);
    if Image.LoadFromFile(PWideChar(@Name)) then
    begin
      Move(Name, Path, SizeOf(Path));
      Current := I;
      ShowInfo;
      Exit;
    end;
    I := ((I + Delta) mod N + N) mod N;
  end;
end;

{ the name in the title and the status bar, the place and size beside it }
procedure TViewWindow.ShowInfo;
var
  Title: TPathW;
  L: Integer;
begin
  L := WPut(Title, 0, @Path[NameAt]);
  WPutS(Title, L, ' - ' + AppTitle);
  SetTextW(@Title);
  L := WPutS(Title, 0, '  ');
  WPut(Title, L, @Path[NameAt]);
  Status.SetPartTextW(0, @Title);
  Status.SetPartText(1, '  ' + IntToStr(Current + 1) + ' / ' +
    IntToStr(Length(Files)) + '     ' + IntToStr(Image.ImageWidth) + ' x ' +
    IntToStr(Image.ImageHeight));
end;

procedure TViewWindow.OpenFile;
begin
  if OpenDlg.Execute then
    if not OpenPath(OpenDlg.FileName) then
      ShowMessage(Self, 'This file is not a picture Windows can read.');
end;

procedure TViewWindow.CheckItem(Cmd: Integer; Checked: Boolean);
begin
  if Checked then
    CheckMenuItem(GetMenu(HWindow), Cmd, MF_BYCOMMAND or MF_CHECKED)
  else
    CheckMenuItem(GetMenu(HWindow), Cmd, MF_BYCOMMAND or MF_UNCHECKED);
end;

procedure TViewWindow.Command(Sender: TObject; Cmd: Integer);
begin
  case Cmd of
    cm_Open:  OpenFile;
    cm_Exit:  PostMessage(HWindow, WM_CLOSE, 0, 0);
    cm_Prev:  ShowAt(Current - 1, -1);
    cm_Next:  ShowAt(Current + 1, 1);
    cm_First: ShowAt(0, 1);
    cm_Last:  ShowAt(Length(Files) - 1, -1);
    cm_Fit:
      begin
        Image.Stretch := not Image.Stretch;
        CheckItem(cm_Fit, Image.Stretch);
      end;
    cm_Dark:
      begin
        if Image.BkColor = RGB(32, 32, 32) then
          Image.BkColor := GetSysColor(COLOR_BTNFACE)
        else
          Image.BkColor := RGB(32, 32, 32);
        CheckItem(cm_Dark, Image.BkColor = RGB(32, 32, 32));
      end;
  end;
end;

{ a click opens a picture while there is none }
procedure TViewWindow.ImageClick(Sender: TObject);
begin
  if Image.Empty then
    OpenFile;
end;

{ wheel up: previous picture, wheel down: next }
procedure TViewWindow.WMMouseWheel(var Msg: TMessage);
begin
  if SmallInt(HiWord(Msg.WParam)) > 0 then
    ShowAt(Current - 1, -1)
  else
    ShowAt(Current + 1, 1);
end;

procedure TViewApp.InitMainWindow;
begin
  MainWindow := TViewWindow.Create;
end;

procedure TViewApp.InitInstance;
const
  Keys: array[0..8] of TAccel = (
    (fVirt: FVIRTKEY or FCONTROL; key: Ord('O');   cmd: cm_Open),
    (fVirt: FVIRTKEY;             key: Ord('F');   cmd: cm_Fit),
    (fVirt: FVIRTKEY;             key: Ord('B');   cmd: cm_Dark),
    (fVirt: FVIRTKEY;             key: VK_LEFT;    cmd: cm_Prev),
    (fVirt: FVIRTKEY;             key: VK_RIGHT;   cmd: cm_Next),
    (fVirt: FVIRTKEY;             key: VK_BACK;    cmd: cm_Prev),
    (fVirt: FVIRTKEY;             key: VK_SPACE;   cmd: cm_Next),
    (fVirt: FVIRTKEY;             key: VK_HOME;    cmd: cm_First),
    (fVirt: FVIRTKEY;             key: VK_END;     cmd: cm_Last));
begin
  HAccTable := CreateAcceleratorTable(@Keys, Length(Keys));
  inherited InitInstance;
end;

var
  ViewApp: TViewApp;
begin
  ViewApp := TViewApp.Create('ImageView');
  ViewApp.Run;
  ViewApp.Free;
end.

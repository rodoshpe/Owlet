program FindFiles;
{ Owlet sample: a file search utility.
  Choose a folder, type name patterns (*.txt;*.pas), search, then open a
  result (double-click) or show it in Explorer.
  Windows API shown: FindFirstFileW / FindNextFileW (walking folders),
  SHBrowseForFolderW (folder picker), ShellExecuteW (open, Explorer),
  and App.ProcessMessages to keep the window responsive during a long
  search, so Stop works. Unicode names throughout. }

{$mode objfpc}{$H-}
{$APPTYPE GUI}

uses
  Windows, Owlet, OwletCtl;

const
  id_Folder  = 101;
  id_Browse  = 102;
  id_Names   = 103;
  id_Subdirs = 104;
  id_Search  = 105;
  id_Results = 106;
  id_Open    = 107;
  id_Show    = 108;
  AppTitle   = 'Owlet Find Files';
  MaxResults = 100000;

{ ---- imported directly ---- }
type
  TFindDataW = record
    dwFileAttributes: DWORD;
    ftCreationTime, ftLastAccessTime, ftLastWriteTime: TFileTime;
    nFileSizeHigh, nFileSizeLow: DWORD;
    dwReserved0, dwReserved1: DWORD;
    cFileName: array[0..MAX_PATH - 1] of WideChar;
    cAlternateFileName: array[0..13] of WideChar;
  end;

  TBrowseInfoW = record
    hwndOwner: HWND;
    pidlRoot: Pointer;
    pszDisplayName, lpszTitle: PWideChar;
    ulFlags: UINT;
    lpfn: Pointer;
    lParam: LPARAM;
    iImage: Integer;
  end;

function FindFirstFileW(Name: PWideChar; var FD: TFindDataW): THandle; stdcall;
  external 'kernel32.dll' name 'FindFirstFileW';
function FindNextFileW(H: THandle; var FD: TFindDataW): BOOL; stdcall;
  external 'kernel32.dll' name 'FindNextFileW';
function OwFindClose(H: THandle): BOOL; stdcall;
  external 'kernel32.dll' name 'FindClose';
function CharUpperBuffW(S: PWideChar; Len: DWORD): DWORD; stdcall;
  external 'user32.dll' name 'CharUpperBuffW';
function SHBrowseForFolderW(var BI: TBrowseInfoW): Pointer; stdcall;
  external 'shell32.dll' name 'SHBrowseForFolderW';
function SHGetPathFromIDListW(Pidl: Pointer; Path: PWideChar): BOOL; stdcall;
  external 'shell32.dll' name 'SHGetPathFromIDListW';
function ShellExecuteW(Wnd: HWND; Op, FileName, Params, Dir: PWideChar;
  Show: Integer): HINST; stdcall; external 'shell32.dll' name 'ShellExecuteW';
function CoInitialize(Reserved: Pointer): LongInt; stdcall;
  external 'ole32.dll' name 'CoInitialize';
procedure CoTaskMemFree(P: Pointer); stdcall;
  external 'ole32.dll' name 'CoTaskMemFree';

const
  BIF_RETURNONLYFSDIRS = $0001;
  BIF_NEWDIALOGSTYLE   = $0040;

type
  TPathBufW = array[0..MAX_PATH + 1] of WideChar;

  TFindWindow = class(TWindow)
    FolderEdit, NamesEdit: TEdit;
    SubdirBox: TCheckBox;
    SearchBtn: TButton;
    Results: TListBox;
    Status: TStatic;
    Patterns: array[0..255] of WideChar;
    Searching, StopRequested, CloseAfter: Boolean;
    Found, Folders: Integer;
    LastUpdate: DWORD;
    constructor Create;
    procedure SetupWindow; override;
    function CanClose: Boolean; override;
    { searching }
    function Matches(Name: PWideChar): Boolean;
    procedure Scan(Dir: PWideChar);
    procedure StartSearch;
    procedure ShowProgress(Dir: PWideChar; Force: Boolean);
    procedure ShowCount(const Prefix: ShortString);
    { results }
    function SelectedPath(Buf: PWideChar): Boolean;
    procedure OpenSelected;
    procedure ShowInFolder;
    procedure BrowseFolder;
    { messages }
    procedure IdBrowse(var Msg: TMessage);  message id_First + id_Browse;
    procedure IdSearch(var Msg: TMessage);  message id_First + id_Search;
    procedure IdResults(var Msg: TMessage); message id_First + id_Results;
    procedure IdOpen(var Msg: TMessage);    message id_First + id_Open;
    procedure IdShow(var Msg: TMessage);    message id_First + id_Show;
    procedure DMGetDefID(var Msg: TMessage); message DM_GETDEFID;
  end;

  TFindApp = class(TApplication)
    procedure InitMainWindow; override;
  end;

{ ---- small UTF-16 helpers ---- }

function IntStr(N: Integer): ShortString;
begin
  Str(N, Result);
end;

function WLen(S: PWideChar): Integer;
begin
  Result := 0;
  while S[Result] <> #0 do
    Inc(Result);
end;

procedure WCat(Dest, Src: PWideChar; MaxLen: Integer);
var
  N: Integer;
begin
  N := WLen(Dest);
  while (Src^ <> #0) and (N < MaxLen - 1) do
  begin
    Dest[N] := Src^;
    Inc(N);
    Inc(Src);
  end;
  Dest[N] := #0;
end;

procedure WCatA(Dest: PWideChar; const S: ShortString; MaxLen: Integer);
var
  I, N: Integer;
begin
  N := WLen(Dest);
  for I := 1 to Length(S) do
    if N < MaxLen - 1 then
    begin
      Dest[N] := WideChar(Ord(S[I]));
      Inc(N);
    end;
  Dest[N] := #0;
end;

function UpChar(C: WideChar): WideChar;
begin
  Result := C;
  CharUpperBuffW(@Result, 1);     { works for Greek and all other letters }
end;

{ does Name match one wildcard pattern (* and ?), ending at #0 or ';'? }
function MatchOne(P, S: PWideChar): Boolean;
var
  StarP, StarS: PWideChar;
begin
  StarP := nil;
  StarS := nil;
  while S^ <> #0 do
  begin
    if (P^ = '?') or ((P^ <> '*') and (P^ <> #0) and (P^ <> ';') and
       (UpChar(P^) = UpChar(S^))) then
    begin
      Inc(P);
      Inc(S);
    end
    else if P^ = '*' then
    begin
      StarP := P;              { remember the star; try matching nothing }
      Inc(P);
      StarS := S;
    end
    else if StarP <> nil then
    begin
      P := StarP + 1;          { let the star swallow one more character }
      Inc(StarS);
      S := StarS;
    end
    else
      Exit(False);
  end;
  while P^ = '*' do
    Inc(P);
  Result := (P^ = #0) or (P^ = ';');
end;

{ ---- construction ---- }

constructor TFindWindow.Create;
var
  R: TRect;
begin
  inherited Create(nil, AppTitle);
  Attr.Style := WS_OVERLAPPED or WS_CAPTION or WS_SYSMENU or WS_MINIMIZEBOX;
  R.Left := 0;  R.Top := 0;  R.Right := 560;  R.Bottom := 420;
  AdjustWindowRectEx(@R, Attr.Style, False, 0);
  Attr.W := R.Right - R.Left;
  Attr.H := R.Bottom - R.Top;

  TStatic.Create(Self, -1, 'Look &in:', 12, 14, 70, 18);
  FolderEdit := TEdit.Create(Self, id_Folder, 'C:\', 84, 10, 370, 24, False);
  TButton.Create(Self, id_Browse, '&Browse...', 462, 9, 86, 26, False);

  TStatic.Create(Self, -1, '&Names:', 12, 46, 70, 18);
  NamesEdit := TEdit.Create(Self, id_Names, '*.txt;*.pas', 84, 42, 200, 24, False);
  SubdirBox := TCheckBox.Create(Self, id_Subdirs, 'Include &subfolders',
    296, 44, 150, 20);
  SubdirBox.Checked := True;
  SearchBtn := TButton.Create(Self, id_Search, 'S&earch', 462, 41, 86, 26, True);

  Results := TListBox.Create(Self, id_Results, 12, 76, 536, 280, False);
  Results.Attr.Style := Results.Attr.Style or WS_HSCROLL;

  Status := TStatic.Create(Self, -1, 'Double-click a result to open it.',
    12, 392, 330, 18);
  Status.Attr.Style := Status.Attr.Style or SS_NOPREFIX or $8000 { SS_PATHELLIPSIS };
  TButton.Create(Self, id_Open, '&Open', 352, 386, 90, 26, False);
  TButton.Create(Self, id_Show, 'Show in &folder', 448, 386, 100, 26, False);
end;

procedure TFindWindow.SetupWindow;
begin
  inherited SetupWindow;
  CoInitialize(nil);              { the modern folder picker needs COM }
  SendMessage(Results.HWindow, LB_SETHORIZONTALEXTENT, 2000, 0);
  EnableKBHandler;
  SetFocus(NamesEdit.HWindow);
  NamesEdit.SelectAll;
end;

function TFindWindow.CanClose: Boolean;
begin
  Result := not Searching;
  if Searching then
  begin
    StopRequested := True;        { stop first, then close (see StartSearch) }
    CloseAfter := True;
  end;
end;

{ ---- searching ---- }

function TFindWindow.Matches(Name: PWideChar): Boolean;
var
  P: PWideChar;
begin
  P := Patterns;
  while P^ <> #0 do
  begin
    while P^ = ' ' do Inc(P);
    if MatchOne(P, Name) then
      Exit(True);
    while (P^ <> #0) and (P^ <> ';') do Inc(P);   { next pattern }
    if P^ = ';' then Inc(P);
  end;
  Result := False;
end;

procedure TFindWindow.ShowCount(const Prefix: ShortString);
var
  S: ShortString;
begin
  S := Prefix + IntStr(Found) + ' found in ' + IntStr(Folders) + ' folders' + #0;
  Status.SetText(@S[1]);
end;

{ show the folder being searched, at most 10 times a second, and let
  Windows handle clicks and repaints meanwhile }
procedure TFindWindow.ShowProgress(Dir: PWideChar; Force: Boolean);
var
  Buf: array[0..MAX_PATH + 40] of WideChar;
begin
  if not Force and (GetTickCount - LastUpdate < 100) then
    Exit;
  LastUpdate := GetTickCount;
  Buf[0] := #0;
  WCatA(Buf, IntStr(Found) + ' found - ', Length(Buf));
  WCat(Buf, Dir, Length(Buf));
  Status.SetTextW(Buf);
  App.ProcessMessages;
  if App.Terminated then
    StopRequested := True;
end;

procedure TFindWindow.Scan(Dir: PWideChar);
var
  Path: TPathBufW;
  FD: TFindDataW;
  H: THandle;
  Len: Integer;
begin
  if StopRequested then
    Exit;
  Inc(Folders);
  ShowProgress(Dir, False);

  { Path = Dir\*  (every entry; the patterns are checked by Matches) }
  Path[0] := #0;
  WCat(Path, Dir, Length(Path));
  Len := WLen(Path);
  if (Len > 0) and (Path[Len - 1] <> '\') then
    WCatA(Path, '\', Length(Path));
  Len := WLen(Path);                  { the folder part, ending in \ }
  WCatA(Path, '*', Length(Path));

  H := FindFirstFileW(Path, FD);
  if H = INVALID_HANDLE_VALUE then
    Exit;                             { no access, or not a folder }
  repeat
    if (FD.cFileName[0] = '.') and ((FD.cFileName[1] = #0) or
       ((FD.cFileName[1] = '.') and (FD.cFileName[2] = #0))) then
      Continue;                       { skip . and .. }
    Path[Len] := #0;                  { back to the folder part }
    WCat(Path, FD.cFileName, Length(Path));
    if FD.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY <> 0 then
    begin
      { skip junctions/links: they can loop back to a parent folder }
      if SubdirBox.Checked and
         (FD.dwFileAttributes and $400 { FILE_ATTRIBUTE_REPARSE_POINT } = 0) then
        Scan(Path);
    end
    else if Matches(FD.cFileName) and (Found < MaxResults) then
    begin
      Results.AddW(Path);
      Inc(Found);
    end;
  until StopRequested or not FindNextFileW(H, FD);
  OwFindClose(H);
end;

procedure TFindWindow.StartSearch;
var
  Dir: TPathBufW;
begin
  FolderEdit.GetTextW(Dir, Length(Dir));
  NamesEdit.GetTextW(Patterns, Length(Patterns));
  if Patterns[0] = #0 then
    WCatA(Patterns, '*', Length(Patterns));
  if (Patterns[0] = '*') and (Patterns[1] = '.') and (Patterns[2] = '*') and
     (Patterns[3] = #0) then
    Patterns[1] := #0;                { *.* also means names without a dot }

  Results.Clear;
  Found := 0;
  Folders := 0;
  StopRequested := False;
  Searching := True;
  SearchBtn.SetText('St&op');

  Scan(Dir);

  Searching := False;
  SearchBtn.SetText('S&earch');
  if StopRequested then
    ShowCount('Stopped: ')
  else
    ShowCount('Done: ');
  if CloseAfter then
    PostMessage(HWindow, WM_CLOSE, 0, 0);
end;

{ ---- results ---- }

function TFindWindow.SelectedPath(Buf: PWideChar): Boolean;
var
  I: Integer;
begin
  I := Results.ItemIndex;
  Result := (I >= 0) and (Results.GetItemW(I, Buf, MAX_PATH + 1) > 0);
end;

procedure TFindWindow.OpenSelected;
var
  Path: TPathBufW;
  Verb: array[0..7] of WideChar;
begin
  if not SelectedPath(Path) then
    Exit;
  Verb[0] := #0;
  WCatA(Verb, 'open', Length(Verb));
  if ShellExecuteW(HWindow, Verb, Path, nil, nil, SW_SHOWNORMAL) <= 32 then
    MessageBox(HWindow, 'No program is set to open this kind of file.',
      AppTitle, MB_OK or MB_ICONINFORMATION);
end;

procedure TFindWindow.ShowInFolder;
var
  Path: TPathBufW;
  Exe: array[0..15] of WideChar;
  Params: array[0..MAX_PATH + 16] of WideChar;
begin
  if not SelectedPath(Path) then
    Exit;
  Exe[0] := #0;
  WCatA(Exe, 'explorer.exe', Length(Exe));
  Params[0] := #0;
  WCatA(Params, '/select,"', Length(Params));
  WCat(Params, Path, Length(Params));
  WCatA(Params, '"', Length(Params));
  ShellExecuteW(HWindow, nil, Exe, Params, nil, SW_SHOWNORMAL);
end;

procedure TFindWindow.BrowseFolder;
var
  BI: TBrowseInfoW;
  Title: array[0..40] of WideChar;
  Name, Path: TPathBufW;
  Pidl: Pointer;
begin
  Title[0] := #0;
  WCatA(Title, 'Choose the folder to search', Length(Title));
  FillChar(BI, SizeOf(BI), 0);
  BI.hwndOwner := HWindow;
  BI.pszDisplayName := Name;
  BI.lpszTitle := Title;
  BI.ulFlags := BIF_RETURNONLYFSDIRS or BIF_NEWDIALOGSTYLE;
  Pidl := SHBrowseForFolderW(BI);
  if Pidl = nil then
    Exit;                             { cancelled }
  if SHGetPathFromIDListW(Pidl, Path) then
    FolderEdit.SetTextW(Path);
  CoTaskMemFree(Pidl);
end;

{ ---- messages ---- }

procedure TFindWindow.IdBrowse(var Msg: TMessage);
begin
  if HiWord(Msg.WParam) = BN_CLICKED then
    BrowseFolder;
end;

procedure TFindWindow.IdSearch(var Msg: TMessage);
begin
  if HiWord(Msg.WParam) <> BN_CLICKED then
    Exit;
  if Searching then
    StopRequested := True             { the button is "Stop" now }
  else
    StartSearch;
end;

procedure TFindWindow.IdResults(var Msg: TMessage);
begin
  if HiWord(Msg.WParam) = LBN_DBLCLK then
    OpenSelected;
end;

procedure TFindWindow.IdOpen(var Msg: TMessage);
begin
  if HiWord(Msg.WParam) = BN_CLICKED then
    OpenSelected;
end;

procedure TFindWindow.IdShow(var Msg: TMessage);
begin
  if HiWord(Msg.WParam) = BN_CLICKED then
    ShowInFolder;
end;

procedure TFindWindow.DMGetDefID(var Msg: TMessage);
begin
  Msg.Result := MakeLong(id_Search, DC_HASDEFID);   { Enter = Search }
end;

procedure TFindApp.InitMainWindow;
begin
  MainWindow := TFindWindow.Create;
end;

var
  FindApp: TFindApp;
begin
  FindApp := TFindApp.Create(AppTitle);
  FindApp.Run;
  FindApp.Free;
end.

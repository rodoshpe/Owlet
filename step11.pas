program Step11;
{ Owlet tutorial, step 11: files and dialogs

  A small text editor: File > New, Open, Save, Save As, with a question
  before changes would be lost.

  - OpenFileDialog and SaveFileDialog (OwletDlg) show the Windows file
    dialogs. The file name is a UTF-16 buffer (TFileNameW), so names in
    any language work. The filter lists "name|pattern" pairs, joined
    with '|'.
  - TStringList (OwletClasses) reads and writes a text file a line at a
    time: LoadFromFile, SaveToFile, and GetText / SetText for all lines
    as one text. GetText gives new memory: FreeMem it when done.
  - A whole file is longer than the 255 characters of the Text property,
    so the memo's text goes through PChar buffers here (GetText,
    SetText); Text is for short things.
  - The memo knows whether it was changed: IsModified, ClearModify.
  - AskYesNoCancel asks before changes are lost, both for New / Open
    and when the window closes (CanClose).
  - The files are read as plain ANSI text; NothingPad shows how to read
    and write UTF-8 and UTF-16.

  Try this:
  - Put the file name in the title bar (SetTextW).
  - Add File > Print using what NothingPad does. }

{$mode objfpc}{$H-}
{$APPTYPE GUI}

uses
  Windows, Owlet, OwletCtl, OwletDlg, OwletClasses;

const
  cm_New    = 101;
  cm_Open   = 102;
  cm_Save   = 103;
  cm_SaveAs = 104;
  cm_Exit   = 105;
  Filter: PChar = 'Text files (*.txt)|*.txt|All files|*.*';

type
  TMainWindow = class(TWindow)
    Memo: TMemo;
    FileName: TFileNameW;              { '' = not saved yet }
    constructor Create;
    procedure SetupWindow; override;
    function CanClose: Boolean; override;
    procedure Command(Sender: TObject; Cmd: Integer);
    function AskToSave: Boolean;
    procedure LoadFile(Name: PWideChar);
    function SaveTo(Name: PWideChar): Boolean;
    function SaveFile: Boolean;
    function SaveFileAs: Boolean;
  end;

  TMyApp = class(TApplication)
    procedure InitMainWindow; override;
    procedure InitInstance; override;
  end;

{ copy a UTF-16 text into a TFileNameW }
procedure CopyName(var Dest: TFileNameW; Src: PWideChar);
var
  I: Integer;
begin
  I := 0;
  while (Src[I] <> #0) and (I < High(Dest)) do
  begin
    Dest[I] := Src[I];
    Inc(I);
  end;
  Dest[I] := #0;
end;

function BuildMenu: HMENU;
var
  M: HMENU;
begin
  Result := CreateMenu;
  M := CreatePopupMenu;
  AppendMenu(M, MF_STRING, cm_New,    '&New'#9'Ctrl+N');
  AppendMenu(M, MF_STRING, cm_Open,   '&Open...'#9'Ctrl+O');
  AppendMenu(M, MF_STRING, cm_Save,   '&Save'#9'Ctrl+S');
  AppendMenu(M, MF_STRING, cm_SaveAs, 'Save &As...');
  AppendMenu(M, MF_SEPARATOR, 0, nil);
  AppendMenu(M, MF_STRING, cm_Exit,   'E&xit');
  AppendMenu(Result, MF_POPUP, UINT_PTR(M), '&File');
end;

constructor TMainWindow.Create;
begin
  inherited Create(nil, 'Owlet step 11: files');
  Attr.Style := Attr.Style or WS_CLIPCHILDREN;
  Attr.Menu := BuildMenu;
  SetClientSize(500, 340);
  MinWidth := 240;
  MinHeight := 120;
  Memo := TMemo.Create(Self, 0, '', 0, 0, 500, 340);   { fills the window }
  Memo.Anchors := [akLeft, akTop, akRight, akBottom];
  OnCommand := @Command;
end;

procedure TMainWindow.SetupWindow;
begin
  inherited SetupWindow;
  { an edit control holds 32 KB unless told otherwise; 0 = as much as it can }
  SendMessage(Memo.HWindow, EM_LIMITTEXT, 0, 0);
  SetFocus(Memo.HWindow);
end;

procedure TMainWindow.Command(Sender: TObject; Cmd: Integer);
var
  Name: TFileNameW;
begin
  case Cmd of
    cm_New:
      if AskToSave then
      begin
        Memo.SetText('');
        Memo.ClearModify;
        FileName[0] := #0;
      end;
    cm_Open:
      if AskToSave then
      begin
        Name[0] := #0;
        if OpenFileDialog(Self, Filter, Name) then
          LoadFile(Name);
      end;
    cm_Save:   SaveFile;
    cm_SaveAs: SaveFileAs;
    cm_Exit:   PostMessage(HWindow, WM_CLOSE, 0, 0);
  end;
  SetFocus(Memo.HWindow);
end;

{ True = go on (saved, or the changes may go); False = Cancel }
function TMainWindow.AskToSave: Boolean;
begin
  Result := True;
  if not Memo.IsModified then
    Exit;
  case AskYesNoCancel(Self, 'The text has changed. Save it?') of
    IDYES: Result := SaveFile;
    IDNO:  Result := True;
  else
    Result := False;                   { Cancel }
  end;
end;

function TMainWindow.CanClose: Boolean;
begin
  Result := AskToSave;
end;

procedure TMainWindow.LoadFile(Name: PWideChar);
var
  Lines: TStringList;
  All: PChar;
begin
  Lines := TStringList.Create;
  if Lines.LoadFromFile(Name) then
  begin
    All := Lines.GetText;             { all lines, joined with CR LF }
    Memo.SetText(All);
    FreeMem(All);
    Memo.ClearModify;
    CopyName(FileName, Name);
  end
  else
    ShowMessage(Self, 'The file could not be opened.');
  Lines.Free;
end;

function TMainWindow.SaveTo(Name: PWideChar): Boolean;
var
  Lines: TStringList;
  All: PChar;
  N: Integer;
begin
  N := Memo.GetTextLen;
  GetMem(All, N + 1);
  Memo.GetText(All, N + 1);
  Lines := TStringList.Create;
  Lines.SetText(All);                 { split into lines }
  Result := Lines.SaveToFile(Name);
  Lines.Free;
  FreeMem(All);
  if Result then
    Memo.ClearModify
  else
    ShowMessage(Self, 'The file could not be saved.');
end;

function TMainWindow.SaveFile: Boolean;
begin
  if FileName[0] = #0 then
    Result := SaveFileAs                { never saved: ask for a name }
  else
    Result := SaveTo(FileName);
end;

function TMainWindow.SaveFileAs: Boolean;
var
  Name: TFileNameW;
begin
  Name := FileName;                     { the dialog starts with the old name }
  Result := SaveFileDialog(Self, Filter, Name, 'txt') and SaveTo(Name);
  if Result then
    FileName := Name;
end;

procedure TMyApp.InitMainWindow;
begin
  MainWindow := TMainWindow.Create;
end;

procedure TMyApp.InitInstance;
const
  Keys: array[0..2] of TAccel = (
    (fVirt: FVIRTKEY or FCONTROL; key: Ord('N'); cmd: cm_New),
    (fVirt: FVIRTKEY or FCONTROL; key: Ord('O'); cmd: cm_Open),
    (fVirt: FVIRTKEY or FCONTROL; key: Ord('S'); cmd: cm_Save));
begin
  HAccTable := CreateAcceleratorTable(@Keys, Length(Keys));
  inherited InitInstance;
end;

var
  MyApp: TMyApp;
begin
  MyApp := TMyApp.Create('Step11');
  MyApp.Run;
  MyApp.Free;
end.

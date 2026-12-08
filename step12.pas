program Step12;
{ Owlet tutorial, step 12: a finished program

  The editor of step 11, made complete:
  - a toolbar (New, Open, Save | Cut, Copy, Paste), with tooltips;
  - a status bar with the number of lines and characters;
  - an Edit menu, and the same commands on a right-click popup menu;
  - settings kept between runs with TIniFile: the window size and the
    last file, which opens again at the next start.

  The commands come from four places (the menu bar, the shortcut keys,
  the toolbar and the popup menu) and still arrive in the one Command
  method: a toolbar button or a popup item only needs the command
  number of its menu item.

  - The toolbar's icons are symbols of the Windows icon font (AddGlyph):
    sharp at any screen scaling, and no image files. On Windows before
    10 the letter after the symbol code is shown instead.
  - The status bar has parts: SetParts gives their widths, and -1 is
    the part that takes the remaining room.
  - The popup menu is not freed by the window: Free it in Destroy.
  - TIniFile.CreateForApp uses step12.ini in %APPDATA%\step12 (or next
    to step12.exe, if a step12.ini is there: a portable copy).

  Try this:
  - Add Undo to the toolbar: AddGlyph(#$E7A7, 'U').
  - Remember the font size too, and add Bigger / Smaller commands. }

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
  cm_Undo   = 201;
  cm_Cut    = 202;
  cm_Copy   = 203;
  cm_Paste  = 204;
  cm_SelectAll = 205;
  Filter: PChar = 'Text files (*.txt)|*.txt|All files|*.*';

type
  TMainWindow = class(TWindow)
    Bar: TToolBar;
    Memo: TMemo;
    Status: TStatusBar;
    EditMenu: TPopupMenu;
    FileName: TFileNameW;
    constructor Create;
    destructor Destroy; override;
    procedure SetupWindow; override;
    function CanClose: Boolean; override;
    procedure Command(Sender: TObject; Cmd: Integer);
    procedure MemoChange(Sender: TObject);
    procedure UpdateStatus;
    function AskToSave: Boolean;
    function LoadFile(Name: PWideChar): Boolean;
    function SaveTo(Name: PWideChar): Boolean;
    function SaveFile: Boolean;
    function SaveFileAs: Boolean;
    procedure SaveSettings;
  end;

  TMyApp = class(TApplication)
    procedure InitMainWindow; override;
    procedure InitInstance; override;
  end;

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
  M := CreatePopupMenu;
  AppendMenu(M, MF_STRING, cm_Undo,      '&Undo'#9'Ctrl+Z');
  AppendMenu(M, MF_SEPARATOR, 0, nil);
  AppendMenu(M, MF_STRING, cm_Cut,       'Cu&t'#9'Ctrl+X');
  AppendMenu(M, MF_STRING, cm_Copy,      '&Copy'#9'Ctrl+C');
  AppendMenu(M, MF_STRING, cm_Paste,     '&Paste'#9'Ctrl+V');
  AppendMenu(M, MF_SEPARATOR, 0, nil);
  AppendMenu(M, MF_STRING, cm_SelectAll, 'Select &All'#9'Ctrl+A');
  AppendMenu(Result, MF_POPUP, UINT_PTR(M), '&Edit');
end;

constructor TMainWindow.Create;
var
  Ini: TIniFile;
  W, H: Integer;
begin
  inherited Create(nil, 'Owlet step 12: a finished program');
  Attr.Style := Attr.Style or WS_CLIPCHILDREN;
  Attr.Menu := BuildMenu;

  { the size from the last run (96-DPI pixels), and the last file }
  Ini := TIniFile.CreateForApp;
  W := Ini.ReadInteger('Window', 'Width', 520);
  H := Ini.ReadInteger('Window', 'Height', 380);
  Ini.ReadStringW('File', 'Last', nil, FileName, Length(FileName));
  Ini.Free;
  if W < 300 then W := 300;
  if H < 200 then H := 200;
  SetClientSize(W, H);
  MinWidth := 300;
  MinHeight := 200;

  { toolbar along the top: each button sends a menu command }
  Bar := TToolBar.Create(Self, 0, 0, 0, W, 30);
  with Bar do
  begin
    AddButton(cm_New,   AddGlyph(#$E8A5, 'N'), 'New (Ctrl+N)');
    AddButton(cm_Open,  AddGlyph(#$E8E5, 'O'), 'Open (Ctrl+O)');
    AddButton(cm_Save,  AddGlyph(#$E74E, 'S'), 'Save (Ctrl+S)');
    AddSeparator;
    AddButton(cm_Cut,   AddGlyph(#$E8C6, 'X'), 'Cut (Ctrl+X)');
    AddButton(cm_Copy,  AddGlyph(#$E8C8, 'C'), 'Copy (Ctrl+C)');
    AddButton(cm_Paste, AddGlyph(#$E77F, 'V'), 'Paste (Ctrl+V)');
  end;

  { the text between the toolbar and the status bar }
  Memo := TMemo.Create(Self, 0, '', 0, 32, W, H - 32 - 22);
  Memo.Anchors := [akLeft, akTop, akRight, akBottom];
  Memo.OnChange := @MemoChange;

  { status bar along the bottom: a wide part and a 140-pixel part }
  Status := TStatusBar.Create(Self, 0, 0, H - 22, W, 22);
  Status.SetParts([-1, 140]);

  { right-click menu for the text: the same commands as the Edit menu }
  EditMenu := TPopupMenu.Create;
  EditMenu.Add(cm_Undo, '&Undo');
  EditMenu.AddSeparator;
  EditMenu.Add(cm_Cut, 'Cu&t');
  EditMenu.Add(cm_Copy, '&Copy');
  EditMenu.Add(cm_Paste, '&Paste');
  EditMenu.AddSeparator;
  EditMenu.Add(cm_SelectAll, 'Select &All');
  Memo.PopupMenu := EditMenu;

  OnCommand := @Command;               { menu, keys, toolbar and popup }
end;

destructor TMainWindow.Destroy;
var
  M: TPopupMenu;
begin
  M := EditMenu;
  inherited Destroy;
  M.Free;                              { the window only pointed to it }
end;

procedure TMainWindow.SetupWindow;
begin
  inherited SetupWindow;
  SendMessage(Memo.HWindow, EM_LIMITTEXT, 0, 0);
  { the last file opens again, if it is still there }
  if (FileName[0] <> #0) and not LoadFile(FileName) then
    FileName[0] := #0;
  UpdateStatus;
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
        if OpenFileDialog(Self, Filter, Name) and not LoadFile(Name) then
          ShowMessage(Self, 'The file could not be opened.');
      end;
    cm_Save:      SaveFile;
    cm_SaveAs:    SaveFileAs;
    cm_Exit:      PostMessage(HWindow, WM_CLOSE, 0, 0);
    cm_Undo:      Memo.Undo;
    cm_Cut:       Memo.Cut;
    cm_Copy:      Memo.Copy;
    cm_Paste:     Memo.Paste;
    cm_SelectAll: Memo.SelectAll;
  end;
  UpdateStatus;
  SetFocus(Memo.HWindow);
end;

procedure TMainWindow.MemoChange(Sender: TObject);
begin
  UpdateStatus;
end;

procedure TMainWindow.UpdateStatus;
var
  S: ShortString;
begin
  Str(SendMessage(Memo.HWindow, EM_GETLINECOUNT, 0, 0), S);
  S := '  ' + S + ' lines' + #0;
  Status.SetPartText(0, @S[1]);
  Str(Memo.GetTextLen, S);
  S := S + ' characters' + #0;
  Status.SetPartText(1, @S[1]);
end;

function TMainWindow.AskToSave: Boolean;
begin
  Result := True;
  if not Memo.IsModified then
    Exit;
  case AskYesNoCancel(Self, 'The text has changed. Save it?') of
    IDYES: Result := SaveFile;
    IDNO:  Result := True;
  else
    Result := False;
  end;
end;

function TMainWindow.CanClose: Boolean;
begin
  Result := AskToSave;
  if Result then
    SaveSettings;                      { closing for sure: remember things }
end;

{ True if the file was read }
function TMainWindow.LoadFile(Name: PWideChar): Boolean;
var
  Lines: TStringList;
  Text: PChar;
begin
  Lines := TStringList.Create;
  Result := Lines.LoadFromFile(Name);
  if Result then
  begin
    Text := Lines.GetText;
    Memo.SetText(Text);
    FreeMem(Text);
    Memo.ClearModify;
    CopyName(FileName, Name);
  end;
  Lines.Free;
end;

function TMainWindow.SaveTo(Name: PWideChar): Boolean;
var
  Lines: TStringList;
  Text: PChar;
  N: Integer;
begin
  N := Memo.GetTextLen;
  GetMem(Text, N + 1);
  Memo.GetText(Text, N + 1);
  Lines := TStringList.Create;
  Lines.SetText(Text);
  Result := Lines.SaveToFile(Name);
  Lines.Free;
  FreeMem(Text);
  if Result then
    Memo.ClearModify
  else
    ShowMessage(Self, 'The file could not be saved.');
end;

function TMainWindow.SaveFile: Boolean;
begin
  if FileName[0] = #0 then
    Result := SaveFileAs
  else
    Result := SaveTo(FileName);
end;

function TMainWindow.SaveFileAs: Boolean;
var
  Name: TFileNameW;
begin
  Name := FileName;
  Result := SaveFileDialog(Self, Filter, Name, 'txt') and SaveTo(Name);
  if Result then
    FileName := Name;
end;

{ the window's inside size in 96-DPI pixels (not when it is maximized or
  minimized: then the normal size from before stays), and the file }
procedure TMainWindow.SaveSettings;
var
  Ini: TIniFile;
  R: TRect;
begin
  Ini := TIniFile.CreateForApp;
  if not IsZoomed(HWindow) and not IsIconic(HWindow) then
  begin
    GetClientRect(HWindow, @R);
    Ini.WriteInteger('Window', 'Width', Unscale(R.Right));
    Ini.WriteInteger('Window', 'Height', Unscale(R.Bottom));
  end;
  Ini.WriteStringW('File', 'Last', FileName);
  Ini.Free;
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
  MyApp := TMyApp.Create('Step12');
  MyApp.Run;
  MyApp.Free;
end.

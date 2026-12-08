program Notepad;
{ Owlet sample: a small Notepad-style text editor.
  Features: New/Open/Save/Save As, Undo/Cut/Copy/Paste/Delete/Select All,
  word wrap, font selection, drag & drop, file name on the command line,
  "save changes?" prompts, Unix (LF) files converted to CRLF on load. }

{$mode objfpc}{$H-}
{$APPTYPE GUI}

uses
  Windows, Owlet3,CommDlg;
  { If GetOpenFileName / ChooseFont are not found, add CommDlg to uses. }

const
  id_Editor    = 100;

  cm_New       = 101;
  cm_Open      = 102;
  cm_Save      = 103;
  cm_SaveAs    = 104;
  cm_Exit      = 105;
  cm_Undo      = 201;
  cm_Cut       = 202;
  cm_Copy      = 203;
  cm_Paste     = 204;
  cm_Delete    = 205;
  cm_SelectAll = 206;
  cm_WordWrap  = 301;
  cm_Font      = 302;
  cm_About     = 401;

  AppTitle = 'Owlet Notepad';
  Filter: PChar = 'Text Documents (*.txt)'#0'*.txt'#0'All Files (*.*)'#0'*.*'#0#0;

type
  TPathBuf = array[0..MAX_PATH] of Char;

  TNotepad = class(TWindow)
    Editor: TEdit;
    FileName: TPathBuf;
    EditMenu, FormatMenu: HMENU;
    EditFont: HFONT;
    WordWrap: Boolean;
    constructor Create;
    destructor Destroy; override;
    procedure SetupWindow; override;
    function CanClose: Boolean; override;
    { helpers }
    function BuildMenu: HMENU;
    procedure NewEditor;
    procedure SetupEditor;
    procedure ResizeEditor;
    function DisplayName: ShortString;
    procedure UpdateCaption;
    function ConfirmSave: Boolean;
    function FileDialog(Save: Boolean; Buf: PChar): Boolean;
    procedure LoadFile(Name: PChar);
    function SaveTo(Name: PChar): Boolean;
    function SaveFile: Boolean;
    function SaveFileAs: Boolean;
    { window messages }
    procedure WMSize(var Msg: TMessage); message WM_SIZE;
    procedure WMSetFocus(var Msg: TMessage); message WM_SETFOCUS;
    procedure WMInitMenuPopup(var Msg: TMessage); message WM_INITMENUPOPUP;
    procedure WMDropFiles(var Msg: TMessage); message WM_DROPFILES;
    { menu commands }
    procedure CmNew(var Msg: TMessage);       message cm_First + cm_New;
    procedure CmOpen(var Msg: TMessage);      message cm_First + cm_Open;
    procedure CmSave(var Msg: TMessage);      message cm_First + cm_Save;
    procedure CmSaveAs(var Msg: TMessage);    message cm_First + cm_SaveAs;
    procedure CmExit(var Msg: TMessage);      message cm_First + cm_Exit;
    procedure CmUndo(var Msg: TMessage);      message cm_First + cm_Undo;
    procedure CmCut(var Msg: TMessage);       message cm_First + cm_Cut;
    procedure CmCopy(var Msg: TMessage);      message cm_First + cm_Copy;
    procedure CmPaste(var Msg: TMessage);     message cm_First + cm_Paste;
    procedure CmDelete(var Msg: TMessage);    message cm_First + cm_Delete;
    procedure CmSelectAll(var Msg: TMessage); message cm_First + cm_SelectAll;
    procedure CmWordWrap(var Msg: TMessage);  message cm_First + cm_WordWrap;
    procedure CmFont(var Msg: TMessage);      message cm_First + cm_Font;
    procedure CmAbout(var Msg: TMessage);     message cm_First + cm_About;
  end;

  TNotepadApp = class(TApplication)
    procedure InitMainWindow; override;
    procedure InitInstance; override;
  end;

{ ---------------- construction ---------------- }

function TNotepad.BuildMenu: HMENU;
var
  FileMenu, HelpMenu: HMENU;
begin
  FileMenu := CreatePopupMenu;
  AppendMenu(FileMenu, MF_STRING, cm_New,    '&New'#9'Ctrl+N');
  AppendMenu(FileMenu, MF_STRING, cm_Open,   '&Open...'#9'Ctrl+O');
  AppendMenu(FileMenu, MF_STRING, cm_Save,   '&Save'#9'Ctrl+S');
  AppendMenu(FileMenu, MF_STRING, cm_SaveAs, 'Save &As...'#9'Ctrl+Shift+S');
  AppendMenu(FileMenu, MF_SEPARATOR, 0, nil);
  AppendMenu(FileMenu, MF_STRING, cm_Exit,   'E&xit');

  EditMenu := CreatePopupMenu;
  AppendMenu(EditMenu, MF_STRING, cm_Undo,   '&Undo'#9'Ctrl+Z');
  AppendMenu(EditMenu, MF_SEPARATOR, 0, nil);
  AppendMenu(EditMenu, MF_STRING, cm_Cut,    'Cu&t'#9'Ctrl+X');
  AppendMenu(EditMenu, MF_STRING, cm_Copy,   '&Copy'#9'Ctrl+C');
  AppendMenu(EditMenu, MF_STRING, cm_Paste,  '&Paste'#9'Ctrl+V');
  AppendMenu(EditMenu, MF_STRING, cm_Delete, 'De&lete'#9'Del');
  AppendMenu(EditMenu, MF_SEPARATOR, 0, nil);
  AppendMenu(EditMenu, MF_STRING, cm_SelectAll, 'Select &All'#9'Ctrl+A');

  FormatMenu := CreatePopupMenu;
  AppendMenu(FormatMenu, MF_STRING, cm_WordWrap, '&Word Wrap');
  AppendMenu(FormatMenu, MF_STRING, cm_Font,     '&Font...');

  HelpMenu := CreatePopupMenu;
  AppendMenu(HelpMenu, MF_STRING, cm_About, '&About');

  Result := CreateMenu;
  AppendMenu(Result, MF_POPUP, UINT_PTR(FileMenu),   '&File');
  AppendMenu(Result, MF_POPUP, UINT_PTR(EditMenu),   '&Edit');
  AppendMenu(Result, MF_POPUP, UINT_PTR(FormatMenu), 'F&ormat');
  AppendMenu(Result, MF_POPUP, UINT_PTR(HelpMenu),   '&Help');
end;

constructor TNotepad.Create;
var
  LF: TLogFont;
  DC: HDC;
begin
  inherited Create(nil, AppTitle);
  Attr.W := 720;
  Attr.H := 520;
  Attr.Menu := BuildMenu;

  { default font: Consolas 11 pt }
  FillChar(LF, SizeOf(LF), 0);
  DC := GetDC(0);
  LF.lfHeight := -MulDiv(11, GetDeviceCaps(DC, LOGPIXELSY), 72);
  ReleaseDC(0, DC);
  LF.lfCharSet := DEFAULT_CHARSET;
  lstrcpyn(LF.lfFaceName, 'Consolas', LF_FACESIZE);
  EditFont := CreateFontIndirect(@LF);

  NewEditor;    { creates the TEdit object; its window comes in SetupWindow }
end;

destructor TNotepad.Destroy;
var
  F: HFONT;
begin
  F := EditFont;
  inherited Destroy;
  if F <> 0 then
    DeleteObject(F);
end;

procedure TNotepad.SetupWindow;
var
  Arg: ShortString;
  Name: TPathBuf;
begin
  inherited SetupWindow;        { creates the editor window }
  SetupEditor;
  ResizeEditor;
  //DragAcceptFiles(HWindow, True);
  UpdateCaption;
  if ParamCount > 0 then
  begin
    Arg := ParamStr(1) + #0;
    lstrcpyn(Name, @Arg[1], SizeOf(Name));
    LoadFile(Name);
  end;
end;

{ (Re)creates the edit control. Word wrap can only be changed by
  recreating it, so the text and the modified flag are carried over. }
procedure TNotepad.NewEditor;
var
  Len: Integer;
  Buf: PChar;
  Modified: Boolean;
begin
  Buf := nil;
  Modified := False;
  if Editor <> nil then
  begin
    Len := Editor.GetTextLen;
    GetMem(Buf, Len + 1);
    Editor.GetText(Buf, Len + 1);
    Modified := Editor.IsModified;
    Editor.Free;
  end;

  Editor := TEdit.Create(Self, id_Editor, '', 0, 0, 0, 0, True);
  with Editor.Attr do
  begin
    ExStyle := 0;
    Style := Style and not WS_TABSTOP or ES_NOHIDESEL;
    if WordWrap then
      Style := Style and not ES_AUTOHSCROLL
    else
      Style := Style or WS_HSCROLL;
  end;

  if HWindow <> 0 then          { recreating while the window is open }
  begin
    Editor.CreateWnd;
    SetupEditor;
    ResizeEditor;
    if Buf <> nil then
      Editor.SetText(Buf);
    if Modified then
      SendMessage(Editor.HWindow, EM_SETMODIFY, 1, 0);
    SetFocus(Editor.HWindow);
  end;
  if Buf <> nil then
    FreeMem(Buf);
end;

procedure TNotepad.SetupEditor;
begin
  Editor.SetFont(EditFont);
  SendMessage(Editor.HWindow, EM_SETLIMITTEXT, 0, 0);   { no 32 KB limit }
end;

procedure TNotepad.ResizeEditor;
var
  R: TRect;
begin
  if (Editor <> nil) and (Editor.HWindow <> 0) then
  begin
    GetClientRect(HWindow, @R);
    MoveWindow(Editor.HWindow, 0, 0, R.Right, R.Bottom, True);
  end;
end;

{ ---------------- file name and caption ---------------- }

function TNotepad.DisplayName: ShortString;
var
  P, Q: PChar;
begin
  if FileName[0] = #0 then
    Exit('Untitled');
  P := FileName;
  Q := P;
  while P^ <> #0 do
  begin
    if (P^ = '\') or (P^ = '/') then
      Q := P + 1;
    Inc(P);
  end;
  Result := Q;
end;

procedure TNotepad.UpdateCaption;
var
  S: ShortString;
begin
  S := DisplayName + ' - ' + AppTitle + #0;
  SetText(@S[1]);
end;

{ True = go ahead (saved or discarded), False = cancel }
function TNotepad.ConfirmSave: Boolean;
var
  S: ShortString;
begin
  Result := True;
  if not Editor.IsModified then
    Exit;
  S := 'Do you want to save changes to ' + DisplayName + '?' + #0;
  case MessageBox(HWindow, @S[1], AppTitle, MB_YESNOCANCEL or MB_ICONQUESTION) of
    IDYES:    Result := SaveFile;
    IDCANCEL: Result := False;
  end;
end;

function TNotepad.FileDialog(Save: Boolean; Buf: PChar): Boolean;
var
  OFN: TOpenFileName;
begin
  FillChar(OFN, SizeOf(OFN), 0);
  OFN.lStructSize := SizeOf(OFN);
  OFN.hwndOwner := HWindow;
  OFN.lpstrFilter := Filter;
  OFN.nFilterIndex := 1;
  OFN.lpstrFile := Buf;
  OFN.nMaxFile := MAX_PATH;
  OFN.lpstrDefExt := 'txt';
  if Save then
  begin
    OFN.Flags := OFN_OVERWRITEPROMPT or OFN_PATHMUSTEXIST or OFN_HIDEREADONLY;
    Result := GetSaveFileName(@OFN);
  end
  else
  begin
    OFN.Flags := OFN_FILEMUSTEXIST or OFN_HIDEREADONLY;
    Result := GetOpenFileName(@OFN);
  end;
end;

{ ---------------- loading and saving ---------------- }

procedure TNotepad.LoadFile(Name: PChar);
var
  H: THandle;
  Size, Got: DWORD;
  Raw, Buf, D: PChar;
  I, N, Extra: Integer;
begin
  H := CreateFile(Name, GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING,
    FILE_ATTRIBUTE_NORMAL, 0);
  if H = INVALID_HANDLE_VALUE then
  begin
    MessageBox(HWindow, 'Cannot open the file.', AppTitle, MB_OK or MB_ICONERROR);
    Exit;
  end;
  Size := GetFileSize(H, nil);
  GetMem(Raw, Size + 1);
  Got := 0;
  ReadFile(H, Raw^, Size, Got, nil);
  CloseHandle(H);
  N := Integer(Got);
  Raw[N] := #0;

  { the edit control needs CRLF: convert lone LF (Unix files) }
  Extra := 0;
  for I := 0 to N - 1 do
    if (Raw[I] = #10) and ((I = 0) or (Raw[I - 1] <> #13)) then
      Inc(Extra);
  if Extra > 0 then
  begin
    GetMem(Buf, N + Extra + 1);
    D := Buf;
    for I := 0 to N - 1 do
    begin
      if (Raw[I] = #10) and ((I = 0) or (Raw[I - 1] <> #13)) then
      begin
        D^ := #13;
        Inc(D);
      end;
      D^ := Raw[I];
      Inc(D);
    end;
    D^ := #0;
    FreeMem(Raw);
    Raw := Buf;
  end;

  Editor.SetText(Raw);
  FreeMem(Raw);
  Editor.ClearModify;
  if Name <> PChar(@FileName[0]) then
    lstrcpyn(FileName, Name, SizeOf(FileName));
  UpdateCaption;
end;

function TNotepad.SaveTo(Name: PChar): Boolean;
var
  H: THandle;
  Len: Integer;
  Buf: PChar;
  Written: DWORD;
begin
  Len := Editor.GetTextLen;
  GetMem(Buf, Len + 1);
  Editor.GetText(Buf, Len + 1);
  H := CreateFile(Name, GENERIC_WRITE, 0, nil, CREATE_ALWAYS,
    FILE_ATTRIBUTE_NORMAL, 0);
  Result := H <> INVALID_HANDLE_VALUE;
  if Result then
  begin
    Written := 0;
    Result := WriteFile(H, Buf^, Len, Written, nil);
    Result := Result and (Written = DWORD(Len));
    CloseHandle(H);
  end;
  FreeMem(Buf);
  if Result then
    Editor.ClearModify
  else
    MessageBox(HWindow, 'Cannot save the file.', AppTitle, MB_OK or MB_ICONERROR);
end;

function TNotepad.SaveFile: Boolean;
begin
  if FileName[0] = #0 then
    Result := SaveFileAs
  else
    Result := SaveTo(FileName);
end;

function TNotepad.SaveFileAs: Boolean;
var
  Buf: TPathBuf;
begin
  lstrcpyn(Buf, FileName, SizeOf(Buf));
  Result := FileDialog(True, Buf) and SaveTo(Buf);
  if Result then
  begin
    lstrcpyn(FileName, Buf, SizeOf(FileName));
    UpdateCaption;
  end;
end;

function TNotepad.CanClose: Boolean;
begin
  Result := ConfirmSave;
end;

{ ---------------- window messages ---------------- }

procedure TNotepad.WMSize(var Msg: TMessage);
begin
  ResizeEditor;
end;

procedure TNotepad.WMSetFocus(var Msg: TMessage);
begin
  if (Editor <> nil) and (Editor.HWindow <> 0) then
    SetFocus(Editor.HWindow);
end;

procedure TNotepad.WMInitMenuPopup(var Msg: TMessage);

  procedure EnableIf(M: HMENU; Id: UINT; On: Boolean);
  begin
    if On then
      EnableMenuItem(M, Id, MF_BYCOMMAND or MF_ENABLED)
    else
      EnableMenuItem(M, Id, MF_BYCOMMAND or MF_GRAYED);
  end;

var
  M: HMENU;
  SelStart, SelEnd: Integer;
  HasSel: Boolean;
begin
  M := HMENU(Msg.WParam);
  if M = EditMenu then
  begin
    Editor.GetSelection(SelStart, SelEnd);
    HasSel := SelStart <> SelEnd;
    EnableIf(M, cm_Undo, Editor.CanUndo);
    EnableIf(M, cm_Cut, HasSel);
    EnableIf(M, cm_Copy, HasSel);
    EnableIf(M, cm_Delete, HasSel);
    EnableIf(M, cm_Paste, IsClipboardFormatAvailable(CF_TEXT));
  end
  else if M = FormatMenu then
  begin
    if WordWrap then
      CheckMenuItem(M, cm_WordWrap, MF_BYCOMMAND or MF_CHECKED)
    else
      CheckMenuItem(M, cm_WordWrap, MF_BYCOMMAND or MF_UNCHECKED);
  end;
end;

procedure TNotepad.WMDropFiles(var Msg: TMessage);
var
  Buf: TPathBuf;
begin
  if DragQueryFile(HDROP(Msg.WParam), 0, Buf, SizeOf(Buf)) > 0 then
    if ConfirmSave then
      LoadFile(Buf);
  DragFinish(HDROP(Msg.WParam));
end;

{ ---------------- menu commands ---------------- }

procedure TNotepad.CmNew(var Msg: TMessage);
begin
  if ConfirmSave then
  begin
    Editor.SetText('');
    Editor.ClearModify;
    FileName[0] := #0;
    UpdateCaption;
  end;
end;

procedure TNotepad.CmOpen(var Msg: TMessage);
var
  Buf: TPathBuf;
begin
  if ConfirmSave then
  begin
    Buf[0] := #0;
    if FileDialog(False, Buf) then
      LoadFile(Buf);
  end;
end;

procedure TNotepad.CmSave(var Msg: TMessage);
begin
  SaveFile;
end;

procedure TNotepad.CmSaveAs(var Msg: TMessage);
begin
  SaveFileAs;
end;

procedure TNotepad.CmExit(var Msg: TMessage);
begin
  PostMessage(HWindow, WM_CLOSE, 0, 0);
end;

procedure TNotepad.CmUndo(var Msg: TMessage);      begin Editor.Undo; end;
procedure TNotepad.CmCut(var Msg: TMessage);       begin Editor.Cut; end;
procedure TNotepad.CmCopy(var Msg: TMessage);      begin Editor.Copy; end;
procedure TNotepad.CmPaste(var Msg: TMessage);     begin Editor.Paste; end;
procedure TNotepad.CmDelete(var Msg: TMessage);    begin Editor.DeleteSelection; end;
procedure TNotepad.CmSelectAll(var Msg: TMessage); begin Editor.SelectAll; end;

procedure TNotepad.CmWordWrap(var Msg: TMessage);
begin
  WordWrap := not WordWrap;
  NewEditor;
end;

procedure TNotepad.CmFont(var Msg: TMessage);
var
  CF: TChooseFont;
  LF: TLogFont;
  F: HFONT;
begin
  GetObject(EditFont, SizeOf(LF), @LF);
  FillChar(CF, SizeOf(CF), 0);
  CF.lStructSize := SizeOf(CF);
  CF.hwndOwner := HWindow;
  CF.lpLogFont := @LF;
  CF.Flags := CF_SCREENFONTS or CF_INITTOLOGFONTSTRUCT;
  if ChooseFont(@CF) then
  begin
    F := CreateFontIndirect(@LF);
    if F <> 0 then
    begin
      Editor.SetFont(F);
      DeleteObject(EditFont);
      EditFont := F;
    end;
  end;
end;

procedure TNotepad.CmAbout(var Msg: TMessage);
begin
  MessageBox(HWindow, 'A small text editor built with Owlet and Free Pascal.',
    'About ' + AppTitle, MB_OK or MB_ICONINFORMATION);
end;

{ ---------------- application ---------------- }

procedure TNotepadApp.InitMainWindow;
begin
  MainWindow := TNotepad.Create;
end;

procedure TNotepadApp.InitInstance;
const
  Keys: array[0..5] of TAccel = (
    (fVirt: FVIRTKEY or FCONTROL;          key: Ord('N'); cmd: cm_New),
    (fVirt: FVIRTKEY or FCONTROL;          key: Ord('O'); cmd: cm_Open),
    (fVirt: FVIRTKEY or FCONTROL;          key: Ord('S'); cmd: cm_Save),
    (fVirt: FVIRTKEY or FCONTROL or FSHIFT; key: Ord('S'); cmd: cm_SaveAs),
    (fVirt: FVIRTKEY or FCONTROL;          key: Ord('A'); cmd: cm_SelectAll),
    (fVirt: FVIRTKEY;                       key: VK_F1;    cmd: cm_About));
begin
  HAccTable := CreateAcceleratorTable(@Keys, Length(Keys));
  inherited InitInstance;
end;

var
  NotepadApp: TNotepadApp;
begin
  NotepadApp := TNotepadApp.Create(AppTitle);
  NotepadApp.Run;
  NotepadApp.Free;
end.

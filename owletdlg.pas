{ OwletDlg - dialogs for Owlet programs.

  Common dialogs, one call each (Unicode file names and fonts):
    OpenFileDialog, SaveFileDialog, FolderDialog, ColorDialog, FontDialog
  Messages:
    ShowMessage, Confirm, AskYesNoCancel, InputBox
  TDialog: a modal window built in code, with ShowModal, OK/Cancel,
    Enter/Esc, Tab between controls and a CanOk check before closing.

  Filters use '|' like Delphi:  'Text files (*.txt)|*.txt|All files|*.*'
  Strings given as PChar use OwletCodePage, like the rest of Owlet.
  Only System, Windows and Owlet are used; the Windows functions are
  declared here directly. }

unit OwletDlg;

{$mode objfpc}{$H-}
{$SMARTLINK ON}

interface

uses
  Windows, Owlet;

const
  mrNone   = 0;
  mrOk     = IDOK;          { 1 }
  mrCancel = IDCANCEL;      { 2 }

type
  { a file or folder name buffer: big enough for any of these dialogs }
  TFileNameW = array[0..MAX_PATH] of WideChar;

  { LOGFONTW, for FontDialog and MakeFont }
  TLogFontW = record
    lfHeight, lfWidth, lfEscapement, lfOrientation, lfWeight: LongInt;
    lfItalic, lfUnderline, lfStrikeOut, lfCharSet, lfOutPrecision,
    lfClipPrecision, lfQuality, lfPitchAndFamily: Byte;
    lfFaceName: array[0..31] of WideChar;
  end;

{ ---- common dialogs: True = OK, False = cancelled ---- }

{ FileName: in = suggested name (or empty), out = the chosen file }
function OpenFileDialog(Owner: TWindow; Filter: PChar; FileName: PWideChar;
  Title: PChar = nil): Boolean;
{ asks before overwriting; DefExt ('txt') is added when the user types none }
function SaveFileDialog(Owner: TWindow; Filter: PChar; FileName: PWideChar;
  DefExt: PChar = nil; Title: PChar = nil): Boolean;
{ Path: out = the chosen folder }
function FolderDialog(Owner: TWindow; Path: PWideChar; Title: PChar = nil): Boolean;
{ Color: in = current color, out = the chosen one }
function ColorDialog(Owner: TWindow; var Color: COLORREF): Boolean;
{ Font: in = current font (or zeros), out = the chosen one }
function FontDialog(Owner: TWindow; var Font: TLogFontW): Boolean;
{ a font from FontDialog's result; delete it with DeleteObject }
function MakeFont(const Font: TLogFontW): HFONT;

{ ---- messages (the program name is the title) ---- }

procedure ShowMessage(Owner: TWindow; Text: PChar); overload;
procedure ShowMessage(Owner: TWindow; const Text: ShortString); overload;
function Confirm(Owner: TWindow; Text: PChar): Boolean; overload;          { Yes/No }
function Confirm(Owner: TWindow; const Text: ShortString): Boolean; overload;
function AskYesNoCancel(Owner: TWindow; Text: PChar): Integer; overload;   { IDYES, IDNO, IDCANCEL }
function AskYesNoCancel(Owner: TWindow; const Text: ShortString): Integer; overload;
{ one line of text; Value: in = initial text, out = what was typed }
function InputBox(Owner: TWindow; Title, Prompt: PChar; Value: PWideChar;
  MaxLen: Integer): Boolean; overload;
{ the same with a string: Value is the starting text and the answer }
function InputBox(Owner: TWindow; Title, Prompt: PChar;
  var Value: ShortString): Boolean; overload;

type
  { A modal dialog. Create it, add controls in your constructor (as with
    any window; positions in 96-DPI pixels), call ShowModal, read the
    results, Free it. Buttons with id IDOK / IDCANCEL close it; so do
    Enter, Esc and the X. Read your controls in CanOk: after ShowModal
    the window is gone (the objects stay until Free). }
  TDialog = class(TWindow)
  private
    FOwner: TWindow;
    FDone: Boolean;
    FResult: Integer;
    FWidth, FHeight: Integer;
    { (not named IdOk / IdCancel: Pascal ignores case, and those names
      would hide the constants IDOK and IDCANCEL inside this class) }
    procedure OkButton(var Msg: TMessage); message id_First + IDOK;
    procedure OkKey(var Msg: TMessage); message cm_First + IDOK;
    procedure CancelButton(var Msg: TMessage); message id_First + IDCANCEL;
    procedure CancelKey(var Msg: TMessage); message cm_First + IDCANCEL;
    procedure DMGetDefID(var Msg: TMessage); message DM_GETDEFID;
    procedure WMClose(var Msg: TMessage); message WM_CLOSE;
  public
    { W, H: the inside size, in 96-DPI pixels }
    constructor Create(AOwner: TWindow; ATitle: PChar; W, H: Integer);
    { shows the dialog and waits; returns mrOk or mrCancel (or the value
      given to EndDialog) }
    function ShowModal: Integer; virtual;
    { closes the dialog with this result }
    procedure EndDialog(AResult: Integer);
    { called before OK closes the dialog: check and keep the values here;
      return False to keep it open }
    function CanOk: Boolean; virtual;
    { OK (default) and Cancel buttons in the bottom-right corner }
    procedure AddOkCancel;
    property ModalResult: Integer read FResult;
    property ClientWidth: Integer read FWidth;
    property ClientHeight: Integer read FHeight;
  end;

  { ---- file dialogs as objects, in the Delphi way ----
    Set Filter (and Title, DefaultExt), call Execute, read FileName:
        if SaveDlg.Execute then Lines.SaveToFile(SaveDlg.FileName);
    FileName is UTF-16 (any language); FileNameStr gives it as a string
    for showing. The object remembers the last file, so the next Execute
    starts there; create it once and Free it when done. }
  TFileDialog = class
  private
    FOwner: TWindow;
    FFileName: TFileNameW;
    function GetFileName: PWideChar;
    procedure SetFileName(Value: PWideChar);
    function GetFileNameStr: ShortString;
  public
    Filter: ShortString;        { 'Text files|*.txt|All files|*.*' }
    Title: ShortString;         { '' = the Windows default }
    constructor Create(AOwner: TWindow);
    function Execute: Boolean; virtual; abstract;
    property FileName: PWideChar read GetFileName write SetFileName;
    property FileNameStr: ShortString read GetFileNameStr;
  end;

  TOpenDialog = class(TFileDialog)
    function Execute: Boolean; override;     { only existing files }
  end;

  TSaveDialog = class(TFileDialog)
    DefaultExt: ShortString;    { 'txt': added when the user types none }
    function Execute: Boolean; override;     { asks before overwriting }
  end;

implementation

{ ---- Windows functions, imported directly ---- }

{$PACKRECORDS C}
type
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

  TChooseColorW = record
    lStructSize: DWORD;
    hwndOwner: HWND;
    hInstance: HWND;
    rgbResult: COLORREF;
    lpCustColors: Pointer;
    Flags: DWORD;
    lCustData: LPARAM;
    lpfnHook: Pointer;
    lpTemplateName: PWideChar;
  end;

  TChooseFontW = record
    lStructSize: DWORD;
    hwndOwner: HWND;
    hDC: HDC;
    lpLogFont: Pointer;
    iPointSize: Integer;
    Flags: DWORD;
    rgbColors: COLORREF;
    lCustData: LPARAM;
    lpfnHook: Pointer;
    lpTemplateName: PWideChar;
    hInstance: HINST;
    lpszStyle: PWideChar;
    nFontType: Word;
    nSizeMin, nSizeMax: Integer;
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
{$PACKRECORDS DEFAULT}

function OwGetOpenFileName(var OFN: TOFNW): BOOL; stdcall;
  external 'comdlg32.dll' name 'GetOpenFileNameW';
function OwGetSaveFileName(var OFN: TOFNW): BOOL; stdcall;
  external 'comdlg32.dll' name 'GetSaveFileNameW';
function OwChooseColor(var CC: TChooseColorW): BOOL; stdcall;
  external 'comdlg32.dll' name 'ChooseColorW';
function OwChooseFont(var CF: TChooseFontW): BOOL; stdcall;
  external 'comdlg32.dll' name 'ChooseFontW';
function OwSHBrowseForFolder(var BI: TBrowseInfoW): Pointer; stdcall;
  external 'shell32.dll' name 'SHBrowseForFolderW';
function OwSHGetPathFromIDList(Pidl: Pointer; Path: PWideChar): BOOL; stdcall;
  external 'shell32.dll' name 'SHGetPathFromIDListW';
function OwCoInitialize(Reserved: Pointer): LongInt; stdcall;
  external 'ole32.dll' name 'CoInitialize';
procedure OwCoTaskMemFree(P: Pointer); stdcall;
  external 'ole32.dll' name 'CoTaskMemFree';
function OwMessageBox(Wnd: HWND; Text, Caption: PWideChar; Flags: UINT): Integer;
  stdcall; external 'user32.dll' name 'MessageBoxW';
function OwCreateFontIndirect(const LF: TLogFontW): HFONT; stdcall;
  external 'gdi32.dll' name 'CreateFontIndirectW';
function OwGetMessage(var M: TMsg; Wnd: HWND; First, Last: UINT): LongInt;
  stdcall; external 'user32.dll' name 'GetMessageW';
function OwDispatchMessage(const M: TMsg): LRESULT; stdcall;
  external 'user32.dll' name 'DispatchMessageW';
function OwIsDialogMessage(Dlg: HWND; var M: TMsg): BOOL; stdcall;
  external 'user32.dll' name 'IsDialogMessageW';

const
  OFN_HIDEREADONLY_    = $00000004;
  OFN_OVERWRITEPROMPT_ = $00000002;
  OFN_PATHMUSTEXIST_   = $00000800;
  OFN_FILEMUSTEXIST_   = $00001000;
  OFN_NOCHANGEDIR_     = $00000008;
  CC_RGBINIT_          = $00000001;
  CC_FULLOPEN_         = $00000002;
  CF_SCREENFONTS_      = $00000001;
  CF_INITTOLOGFONTSTRUCT_ = $00000040;
  BIF_RETURNONLYFSDIRS_ = $0001;
  BIF_NEWDIALOGSTYLE_  = $0040;
  WS_EX_CONTROLPARENT_ = $00010000;

var
  CustomColors: array[0..15] of COLORREF;   { remembered between ColorDialogs }
  ComReady: Boolean = False;

{ ---- helpers ---- }

function OwnerHandle(Owner: TWindow): HWND;
begin
  if Owner <> nil then
    Result := Owner.HWindow
  else if (App <> nil) and (App.MainWindow <> nil) then
    Result := App.MainWindow.HWindow
  else
    Result := 0;
end;

{ 'Text|*.txt|All|*.*' -> UTF-16 with #0 separators and a double #0 end;
  release with FreeMem }
function FilterAlloc(Filter: PChar): PWideChar;
var
  W: PWideChar;
  N, I: Integer;
begin
  if Filter = nil then
    Filter := 'All files|*.*';
  W := WideAlloc(Filter);
  N := 0;
  while W[N] <> #0 do Inc(N);
  GetMem(Result, (N + 2) * SizeOf(WideChar));
  for I := 0 to N - 1 do
    if W[I] = '|' then Result[I] := #0 else Result[I] := W[I];
  Result[N] := #0;
  Result[N + 1] := #0;
  FreeMem(W);
end;

procedure FreeW(W: PWideChar);
begin
  if W <> nil then
    FreeMem(W);
end;

function FileDialog(Owner: TWindow; Save: Boolean; Filter: PChar;
  FileName: PWideChar; DefExt, Title: PChar): Boolean;
var
  OFN: TOFNW;
  FilterW, ExtW, TitleW: PWideChar;
begin
  FilterW := FilterAlloc(Filter);
  ExtW := WideAlloc(DefExt);
  TitleW := WideAlloc(Title);
  FillChar(OFN, SizeOf(OFN), 0);
  OFN.lStructSize := SizeOf(OFN);
  OFN.hwndOwner := OwnerHandle(Owner);
  OFN.lpstrFilter := FilterW;
  OFN.nFilterIndex := 1;
  OFN.lpstrFile := FileName;
  OFN.nMaxFile := MAX_PATH;
  OFN.lpstrDefExt := ExtW;
  OFN.lpstrTitle := TitleW;
  if Save then
  begin
    OFN.Flags := OFN_OVERWRITEPROMPT_ or OFN_PATHMUSTEXIST_ or
      OFN_HIDEREADONLY_ or OFN_NOCHANGEDIR_;
    Result := OwGetSaveFileName(OFN);
  end
  else
  begin
    OFN.Flags := OFN_FILEMUSTEXIST_ or OFN_HIDEREADONLY_ or OFN_NOCHANGEDIR_;
    Result := OwGetOpenFileName(OFN);
  end;
  FreeMem(FilterW);
  FreeW(ExtW);
  FreeW(TitleW);
end;

{ ---- common dialogs ---- }

function OpenFileDialog(Owner: TWindow; Filter: PChar; FileName: PWideChar;
  Title: PChar): Boolean;
begin
  Result := FileDialog(Owner, False, Filter, FileName, nil, Title);
end;

function SaveFileDialog(Owner: TWindow; Filter: PChar; FileName: PWideChar;
  DefExt: PChar; Title: PChar): Boolean;
begin
  Result := FileDialog(Owner, True, Filter, FileName, DefExt, Title);
end;

function FolderDialog(Owner: TWindow; Path: PWideChar; Title: PChar): Boolean;
var
  BI: TBrowseInfoW;
  Name: TFileNameW;
  TitleW: PWideChar;
  Pidl: Pointer;
begin
  if not ComReady then
  begin
    OwCoInitialize(nil);             { the modern folder picker needs COM }
    ComReady := True;
  end;
  TitleW := WideAlloc(Title);
  FillChar(BI, SizeOf(BI), 0);
  BI.hwndOwner := OwnerHandle(Owner);
  BI.pszDisplayName := Name;
  BI.lpszTitle := TitleW;
  BI.ulFlags := BIF_RETURNONLYFSDIRS_ or BIF_NEWDIALOGSTYLE_;
  Pidl := OwSHBrowseForFolder(BI);
  Result := False;
  if Pidl <> nil then
  begin
    Result := OwSHGetPathFromIDList(Pidl, Path);
    OwCoTaskMemFree(Pidl);
  end;
  FreeW(TitleW);
end;

function ColorDialog(Owner: TWindow; var Color: COLORREF): Boolean;
var
  CC: TChooseColorW;
begin
  FillChar(CC, SizeOf(CC), 0);
  CC.lStructSize := SizeOf(CC);
  CC.hwndOwner := OwnerHandle(Owner);
  CC.rgbResult := Color;
  CC.lpCustColors := @CustomColors;
  CC.Flags := CC_RGBINIT_ or CC_FULLOPEN_;
  Result := OwChooseColor(CC);
  if Result then
    Color := CC.rgbResult;
end;

function FontDialog(Owner: TWindow; var Font: TLogFontW): Boolean;
var
  CF: TChooseFontW;
begin
  FillChar(CF, SizeOf(CF), 0);
  CF.lStructSize := SizeOf(CF);
  CF.hwndOwner := OwnerHandle(Owner);
  CF.lpLogFont := @Font;
  CF.Flags := CF_SCREENFONTS_;
  if Font.lfFaceName[0] <> #0 then
    CF.Flags := CF.Flags or CF_INITTOLOGFONTSTRUCT_;
  Result := OwChooseFont(CF);
end;

function MakeFont(const Font: TLogFontW): HFONT;
begin
  Result := OwCreateFontIndirect(Font);
end;

{ ---- messages ---- }

function Box(Owner: TWindow; Text: PChar; Flags: UINT): Integer;
var
  TextW, TitleW: PWideChar;
begin
  TextW := WideAlloc(Text);
  if App <> nil then TitleW := WideAlloc(App.Name) else TitleW := nil;
  Result := OwMessageBox(OwnerHandle(Owner), TextW, TitleW, Flags);
  FreeW(TextW);
  FreeW(TitleW);
end;

{ a ShortString as a PChar, for the functions below }
procedure StrToBuf(const S: ShortString; var Buf: array of Char);
begin
  if Length(S) > 0 then
    Move(S[1], Buf[0], Length(S));
  Buf[Length(S)] := #0;
end;

procedure ShowMessage(Owner: TWindow; const Text: ShortString);
var
  Buf: array[0..255] of Char;
begin
  StrToBuf(Text, Buf);
  ShowMessage(Owner, PChar(@Buf[0]));
end;

function Confirm(Owner: TWindow; const Text: ShortString): Boolean;
var
  Buf: array[0..255] of Char;
begin
  StrToBuf(Text, Buf);
  Result := Confirm(Owner, PChar(@Buf[0]));
end;

function AskYesNoCancel(Owner: TWindow; const Text: ShortString): Integer;
var
  Buf: array[0..255] of Char;
begin
  StrToBuf(Text, Buf);
  Result := AskYesNoCancel(Owner, PChar(@Buf[0]));
end;

procedure ShowMessage(Owner: TWindow; Text: PChar);
begin
  Box(Owner, Text, MB_OK or MB_ICONINFORMATION);
end;

function Confirm(Owner: TWindow; Text: PChar): Boolean;
begin
  Result := Box(Owner, Text, MB_YESNO or MB_ICONQUESTION) = IDYES;
end;

function AskYesNoCancel(Owner: TWindow; Text: PChar): Integer;
begin
  Result := Box(Owner, Text, MB_YESNOCANCEL or MB_ICONQUESTION);
end;

{ ---- TDialog ---- }

constructor TDialog.Create(AOwner: TWindow; ATitle: PChar; W, H: Integer);
begin
  inherited Create(nil, ATitle);     { top-level: not a child of the owner }
  FOwner := AOwner;
  FWidth := W;
  FHeight := H;
  Attr.Style := WS_POPUP or WS_CAPTION or WS_SYSMENU;
  Attr.ExStyle := WS_EX_DLGMODALFRAME or WS_EX_CONTROLPARENT_;
  SetClientSize(W, H);
  FResult := mrNone;
end;

procedure TDialog.AddOkCancel;
var
  B: TButton;
begin
  B := TButton.Create(Self, IDOK, 'OK', FWidth - 176, FHeight - 38, 80, 26, True);
  B.Anchors := [akRight, akBottom];
  B := TButton.Create(Self, IDCANCEL, 'Cancel', FWidth - 88, FHeight - 38, 80, 26, False);
  B.Anchors := [akRight, akBottom];
end;

function TDialog.CanOk: Boolean;
begin
  Result := True;
end;

procedure TDialog.EndDialog(AResult: Integer);
begin
  FResult := AResult;
  FDone := True;
end;

function TDialog.ShowModal: Integer;
var
  M: TMsg;
  Own: HWND;
  R, Area: TRect;
  X, Y: Integer;
  First: HWND;
begin
  Own := OwnerHandle(FOwner);
  OwnerWnd := Own;
  FDone := False;
  FResult := mrCancel;
  if (HWindow = 0) and not CreateWnd then
    Exit(mrCancel);

  { centre over the owner, or over the screen's work area }
  GetWindowRect(HWindow, @R);
  if Own <> 0 then
    GetWindowRect(Own, @Area)
  else
    SystemParametersInfo(SPI_GETWORKAREA, 0, @Area, 0);
  X := Area.Left + (Area.Right - Area.Left - (R.Right - R.Left)) div 2;
  Y := Area.Top + (Area.Bottom - Area.Top - (R.Bottom - R.Top)) div 2;
  SetWindowPos(HWindow, 0, X, Y, 0, 0, SWP_NOSIZE or SWP_NOZORDER);

  { modal: the owner takes no input while the dialog is open }
  if Own <> 0 then
    EnableWindow(Own, False);
  ShowWindow(HWindow, SW_SHOW);
  if GetFocus = 0 then
  begin
    First := GetNextDlgTabItem(HWindow, 0, False);
    if First <> 0 then SetFocus(First);
  end;

  { the dialog's own message loop: Tab, Enter and Esc via IsDialogMessage }
  while not FDone do
  begin
    if OwGetMessage(M, 0, 0, 0) <= 0 then
    begin
      PostQuitMessage(M.wParam);     { quitting: leave it for the main loop }
      Break;
    end;
    if not OwIsDialogMessage(HWindow, M) then
    begin
      TranslateMessage(M);
      OwDispatchMessage(M);
    end;
  end;

  { owner first, so it gets the focus back when the dialog disappears }
  if Own <> 0 then
    EnableWindow(Own, True);
  DestroyWindow(HWindow);
  Result := FResult;
end;

procedure TDialog.OkButton(var Msg: TMessage);
begin
  if (HiWord(Msg.WParam) = BN_CLICKED) and CanOk then
    EndDialog(mrOk);
end;

procedure TDialog.OkKey(var Msg: TMessage);
begin
  if CanOk then
    EndDialog(mrOk);
end;

procedure TDialog.CancelButton(var Msg: TMessage);
begin
  if HiWord(Msg.WParam) = BN_CLICKED then
    EndDialog(mrCancel);
end;

procedure TDialog.CancelKey(var Msg: TMessage);
begin
  EndDialog(mrCancel);               { Esc with no Cancel button }
end;

procedure TDialog.DMGetDefID(var Msg: TMessage);
begin
  Msg.Result := MakeLong(IDOK, DC_HASDEFID);   { Enter = OK }
end;

procedure TDialog.WMClose(var Msg: TMessage);
begin
  EndDialog(mrCancel);               { the X button }
end;

{ ---- InputBox: a TDialog with a label and an edit ---- }

type
  TInputDialog = class(TDialog)
    Edit: TEdit;
    Value: PWideChar;
    MaxLen: Integer;
    procedure SetupWindow; override;
    function CanOk: Boolean; override;
  end;

procedure TInputDialog.SetupWindow;
begin
  inherited SetupWindow;
  Edit.SetTextW(Value);
  Edit.SelectAll;
  SetFocus(Edit.HWindow);
end;

function TInputDialog.CanOk: Boolean;
begin
  Edit.GetTextW(Value, MaxLen);      { keep it: the window goes away next }
  Result := True;
end;

function InputBox(Owner: TWindow; Title, Prompt: PChar;
  var Value: ShortString): Boolean;
var
  W: array[0..255] of WideChar;
  A: PWideChar;
  Buf: array[0..255] of Char;
  I: Integer;
begin
  { string -> UTF-16 for the dialog }
  if Length(Value) > 0 then
    Move(Value[1], Buf[0], Length(Value));
  Buf[Length(Value)] := #0;
  A := WideAlloc(@Buf[0]);
  I := 0;
  while (A[I] <> #0) and (I < High(W)) do
  begin
    W[I] := A[I];
    Inc(I);
  end;
  W[I] := #0;
  FreeMem(A);
  Result := InputBox(Owner, Title, Prompt, @W[0], Length(W));
  if Result then
  begin
    WideToBuf(@W[0], @Buf[0], SizeOf(Buf));
    Value := PChar(@Buf[0]);
  end;
end;

function InputBox(Owner: TWindow; Title, Prompt: PChar; Value: PWideChar;
  MaxLen: Integer): Boolean;
var
  D: TInputDialog;
begin
  D := TInputDialog.Create(Owner, Title, 340, 108);
  D.Value := Value;
  D.MaxLen := MaxLen;
  TStatic.Create(D, -1, Prompt, 12, 12, 316, 18);
  D.Edit := TEdit.Create(D, 100, '', 12, 34, 316, 24, False);
  D.AddOkCancel;
  Result := D.ShowModal = mrOk;
  D.Free;
end;

{ ---- TFileDialog ---- }

constructor TFileDialog.Create(AOwner: TWindow);
begin
  inherited Create;
  FOwner := AOwner;
  FFileName[0] := #0;
end;

function TFileDialog.GetFileName: PWideChar;
begin
  Result := @FFileName[0];
end;

procedure TFileDialog.SetFileName(Value: PWideChar);
var
  I: Integer;
begin
  I := 0;
  if Value <> nil then
    while (Value[I] <> #0) and (I < High(FFileName)) do
    begin
      FFileName[I] := Value[I];
      Inc(I);
    end;
  FFileName[I] := #0;
end;

function TFileDialog.GetFileNameStr: ShortString;
var
  Buf: array[0..255] of Char;
begin
  WideToBuf(@FFileName[0], @Buf[0], SizeOf(Buf));
  Result := PChar(@Buf[0]);
end;

function TOpenDialog.Execute: Boolean;
var
  F, T: array[0..255] of Char;
  TitleP: PChar;
begin
  StrToBuf(Filter, F);
  StrToBuf(Title, T);
  TitleP := nil;
  if Title <> '' then TitleP := @T[0];
  Result := OpenFileDialog(FOwner, @F[0], @FFileName[0], TitleP);
end;

function TSaveDialog.Execute: Boolean;
var
  F, T, D: array[0..255] of Char;
  TitleP, ExtP: PChar;
begin
  StrToBuf(Filter, F);
  StrToBuf(Title, T);
  StrToBuf(DefaultExt, D);
  TitleP := nil;
  if Title <> '' then TitleP := @T[0];
  ExtP := nil;
  if DefaultExt <> '' then ExtP := @D[0];
  Result := SaveFileDialog(FOwner, @F[0], @FFileName[0], ExtP, TitleP);
end;

end.

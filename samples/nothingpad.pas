program NothingPad;
{ NothingPad - Sarikas Savvas 2023, rebuilt on Owlet for Free Pascal.

  Changes from the OWL / Virtual Pascal version:
  - Pascal syntax colors (keywords, comments, strings, numbers,
    directives) in every theme, on for .pas/.pp/.dpr/.lpr/.inc files and
    switchable in View. The editor is a RichEdit; coloring covers the
    lines on screen, isn't undone by Ctrl+Z and doesn't mark the file
    as changed. Ctrl+V pastes plain text.
  - Unicode: any language can be typed, pasted, searched and saved.
    Files are read as UTF-8, UTF-8 with BOM, UTF-16 or ANSI (detected
    automatically) and saved back in the same encoding; the Encoding
    menu changes it. New files are UTF-8. Unicode file names work.
  - Menus and shortcuts are built in code (no edit.RES needed);
    the shortcuts are the original ACCELERATORS_1 table.
  - Saving writes the whole text: long lines are no longer cut.
  - Save As can create new files (OFN_OVERWRITEPROMPT, not FILEMUSTEXIST).
  - CanClose always returns a value; Yes saves and closes, Cancel stays.
  - Themes return a brush from WM_CTLCOLOREDIT, so the 200-empty-lines
    trick is gone and the whole edit area takes the theme color.
  - Fonts are deleted when replaced (no GDI leak).
  - No fixed-size buffers for file text; Unix (LF) files load correctly.
  - Word wrap really is on (the old style line kept ES_AUTOHSCROLL).
  - Line:column is the caret position, updated on keys and clicks.
  - Find/Find Next search the whole text (no 100-char line or
    1000-result limits) and select the match.
  - Fit chooses the size at which the longest line fits the width.
  - Drag & drop works (the window accepted files but had no handler).
  - Version information and an icon (nothingpad.res, made by
    owletinfo.py): the exe shows its name, version and copyright in
    Properties, and antivirus heuristics treat it as a normal program.
  - The top buttons are a toolbar with icons and tooltips; it sends the
    same commands as the menu. Syntax colors is a toggle button.
  - A status bar shows Ln, Col (and the selection), the number of lines
    and characters, the encoding, INS/OVR and CAPS.
  - Line numbers replace the column of ^ marks: they follow scrolling,
    wrapped lines get one number, and the caret's line is darker.
  - Search uses the Windows Find and Replace dialogs (Ctrl+F, Ctrl+H):
    match case, whole word, up/down, Replace All in one undo step;
    F3 / Shift+F3 find the next / previous match.
  - Several files at once, one tab each (Ctrl+N new, Ctrl+W close,
    Ctrl+Tab next, middle click on a tab closes it). Opening a file
    that is already open shows its tab; the Window menu lists them all;
    closing asks about every changed file. Several dropped files or
    command-line names open in tabs.
  - Undo, Redo, Cut, Copy and Paste on the toolbar and in the Edit menu;
    Go to line (Ctrl+G); File > Print (Ctrl+P), black on white with the
    syntax colors, 1-inch margins and page numbers.
  - Settings are kept in nothingpad.ini (TIniFile): window place and
    size, font, theme and the Find options. The file is in
    %APPDATA%\nothingpad, or beside nothingpad.exe if one is there
    (a portable copy: create an empty nothingpad.ini next to the .exe).
  - Right-click menus (TPopupMenu): the text has Undo, Cut, Copy, Paste,
    Find...; a tab has Close, Close other tabs, Save. }

{$mode objfpc}{$H-}
{$APPTYPE GUI}
{$R nothingpad.res}

uses
  Windows, Owlet, OwletCtl, OwletDlg, OwletClasses, PasHighlight;

const
  AppName = 'NothingPad';
  FileColor = $00B86700;    { toolbar symbols: RGB(0, 103, 184), blue }
  CodeColor = $00981788;    { RGB(136, 23, 152), purple }
  REGULAR_FONT_SIZE = 17;

  { control ids (same as the original) }
  id_Edit1 = 501;  id_ToolBar = 530;  id_Status = 531;  id_Tabs = 532;
  MaxDocs = 64;                 { open files at most }

  { menu commands (same as the original, plus Exit, About and Encoding) }
  cm_NewFile = 602;  cm_OpenFile = 603;  cm_SaveFile = 604;
  cm_SaveFileAs = 781;  cm_DeleteLine = 700;
  cm_Smaller = 615;  cm_Bigger = 616;  cm_Regular = 617;  cm_Fit = 618;
  cm_Bold = 619;  cm_InitFind = 621;  cm_Replace = 622;  cm_FindPrev = 722;
  cm_FindNext = 821;  cm_SelectAll = 822;  cm_PageUp = 823;
  cm_PageDown = 824;  cm_TurboPascal = 900;  cm_EditCom = 901;
  cm_Mellow = 902;  cm_ChooseFont = 903;
  cm_Default = 905;  cm_Exit = 906;  cm_AboutBox = 907;
  cm_EncAnsi = 910;  cm_EncUtf8 = 911;  cm_EncUtf8Bom = 912;  cm_EncUtf16 = 913;
  cm_Highlight = 920;
  cm_CloseFile = 605;  cm_NextTab = 950;  cm_PrevTab = 951;
  cm_Undo = 630;  cm_Redo = 631;  cm_Cut = 632;  cm_Copy = 633;  cm_Paste = 634;
  cm_GoTo = 635;  cm_Print = 636;  cm_Delete = 637;  cm_CloseOthers = 606;
  cm_Window0 = 960;             { Window menu: 960 + document number }

  { message from the editor to the main window }
  um_CaretMoved = WM_APP + 1;

  Filters: PChar =
    'All files'#0'*.*'#0 +
    'Text files'#0'*.TXT;*.BAT;*.LOG'#0 +
    'HTML files'#0'*.HTM;*.HTML;*.ASP;*.PHP;*.ASPX'#0 +
    'Source code'#0'*.PAS;*.C;*.JAVA;*.PY'#0#0;

  VK_OEM_4 = $DB;   { [ key on US-style layouts }
  VK_OEM_6 = $DD;   { ] key }

type
  TTextEncoding = (encAnsi, encUtf8, encUtf8Bom, encUtf16);

const
  EncodingNames: array[TTextEncoding] of PChar =
    ('ANSI', 'UTF-8', 'UTF-8 BOM', 'UTF-16');

{ ---- Unicode file dialogs, drag & drop and command line, imported
       directly (the CommDlg / ShellAPI units are big) ---- }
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

{$PACKRECORDS C}
  TFindReplaceW = record
    lStructSize: DWORD;
    hwndOwner: HWND;
    hInstance: HINST;
    Flags: DWORD;
    lpstrFindWhat, lpstrReplaceWith: PWideChar;
    wFindWhatLen, wReplaceWithLen: Word;
    lCustData: LPARAM;
    lpfnHook: Pointer;
    lpTemplateName: PWideChar;
  end;
{$PACKRECORDS DEFAULT}

const
  FR_DOWN       = $00000001;
  FR_WHOLEWORD  = $00000002;
  FR_MATCHCASE  = $00000004;
  FR_FINDNEXT   = $00000008;
  FR_REPLACE    = $00000010;
  FR_REPLACEALL = $00000020;
  FR_DIALOGTERM = $00000040;

function OwFindText(var FR: TFindReplaceW): HWND; stdcall;
  external 'comdlg32.dll' name 'FindTextW';
function OwReplaceText(var FR: TFindReplaceW): HWND; stdcall;
  external 'comdlg32.dll' name 'ReplaceTextW';
function OwCharLowerBuff(S: PWideChar; Len: DWORD): DWORD; stdcall;
  external 'user32.dll' name 'CharLowerBuffW';
function OwIsCharAlphaNumeric(C: WideChar): BOOL; stdcall;
  external 'user32.dll' name 'IsCharAlphaNumericW';
function OwMessageBoxW(Wnd: HWND; Text, Caption: PWideChar; Flags: UINT): Integer;
  stdcall; external 'user32.dll' name 'MessageBoxW';
function OwLstrCmpi(A, B: PWideChar): Integer; stdcall;
  external 'kernel32.dll' name 'lstrcmpiW';

{ ---- printing: the Print dialog and a document for the printer ---- }
type
  { PRINTDLG is packed to 1 byte on 32-bit Windows (commdlg.h) }
{$ifdef CPU64}{$PACKRECORDS C}{$else}{$PACKRECORDS 1}{$endif}
  TOwPrintDlgW = record
    lStructSize: DWORD;
    hwndOwner: HWND;
    hDevMode, hDevNames: THandle;
    DC: HDC;
    Flags: DWORD;
    nFromPage, nToPage, nMinPage, nMaxPage, nCopies: Word;
    hInstance: HINST;
    lCustData: LPARAM;
    lpfnPrintHook, lpfnSetupHook: Pointer;
    lpPrintTemplateName, lpSetupTemplateName: PWideChar;
    hPrintTemplate, hSetupTemplate: THandle;
  end;
{$PACKRECORDS C}
  TOwDocInfoW = record
    cbSize: Integer;
    lpszDocName, lpszOutput, lpszDatatype: PWideChar;
    fwType: DWORD;
  end;
  TOwFormatRange = record        { EM_FORMATRANGE }
    DC, DCTarget: HDC;
    rc, rcPage: TRect;           { in twips }
    cpMin, cpMax: LongInt;
  end;
{$PACKRECORDS DEFAULT}

const
  PD_SELECTION    = $00000001;
  PD_NOSELECTION  = $00000004;
  PD_NOPAGENUMS   = $00000008;
  PD_RETURNDC     = $00000100;
  PD_USEDEVMODECOPIESANDCOLLATE = $00040000;
  CAPS_LOGPIXELSX = 88;
  CAPS_LOGPIXELSY = 90;
  CAPS_PHYSWIDTH  = 110;
  CAPS_PHYSHEIGHT = 111;
  CAPS_PHYSOFFX   = 112;
  CAPS_PHYSOFFY   = 113;

{ ---- the window's place, saved between runs ---- }
type
  TOwWindowPlacement = record
    length, flags, showCmd: UINT;
    ptMinPosition, ptMaxPosition: TPoint;
    rcNormalPosition: TRect;
  end;

function OwGetWindowPlacement(Wnd: HWND; var WP: TOwWindowPlacement): BOOL;
  stdcall; external 'user32.dll' name 'GetWindowPlacement';
function OwSetWindowPlacement(Wnd: HWND; var WP: TOwWindowPlacement): BOOL;
  stdcall; external 'user32.dll' name 'SetWindowPlacement';
function OwMonitorFromRect(var R: TRect; Flags: DWORD): THandle;
  stdcall; external 'user32.dll' name 'MonitorFromRect';
function OwGetCursorPos(var P: TPoint): BOOL;
  stdcall; external 'user32.dll' name 'GetCursorPos';
function OwScreenToClient(Wnd: HWND; var P: TPoint): BOOL;
  stdcall; external 'user32.dll' name 'ScreenToClient';

function OwPrintDlg(var PD: TOwPrintDlgW): BOOL; stdcall;
  external 'comdlg32.dll' name 'PrintDlgW';
function OwStartDoc(DC: HDC; Info: Pointer): Integer; stdcall;
  external 'gdi32.dll' name 'StartDocW';

function OwGetOpenFileName(var OFN: TOFNW): BOOL; stdcall;
  external 'comdlg32.dll' name 'GetOpenFileNameW';
function OwGetSaveFileName(var OFN: TOFNW): BOOL; stdcall;
  external 'comdlg32.dll' name 'GetSaveFileNameW';
procedure DragAcceptFiles(Wnd: HWND; Accept: BOOL); stdcall;
  external 'shell32.dll' name 'DragAcceptFiles';
function DragQueryFileW(Drop: HDROP; FileIndex: UINT; FileName: PWideChar;
  BufSize: UINT): UINT; stdcall;
  external 'shell32.dll' name 'DragQueryFileW';
procedure DragFinish(Drop: HDROP); stdcall;
  external 'shell32.dll' name 'DragFinish';
function OwCommandLineToArgv(CmdLine: PWideChar; var Count: Integer): PPWideChar;
  stdcall; external 'shell32.dll' name 'CommandLineToArgvW';
function OwGetCommandLine: PWideChar; stdcall;
  external 'kernel32.dll' name 'GetCommandLineW';
function OwCreateFile(Name: PWideChar; Access, Share: DWORD; Security: Pointer;
  Disposition, Attributes: DWORD; Template: THandle): THandle; stdcall;
  external 'kernel32.dll' name 'CreateFileW';

{ ---- RichEdit messages and records (instead of the RichEdit unit) ---- }
const
  EM_CANPASTE        = WM_USER + 50;
  EM_EXGETSEL        = WM_USER + 52;
  EM_FORMATRANGE     = WM_USER + 57;
  EM_REDO            = WM_USER + 84;
  EM_CANREDO         = WM_USER + 85;
  EM_EXLIMITTEXT     = WM_USER + 53;
  EM_EXSETSEL        = WM_USER + 55;
  EM_GETEVENTMASK    = WM_USER + 59;
  EM_GETOLEINTERFACE = WM_USER + 60;
  EM_PASTESPECIAL    = WM_USER + 64;
  EM_SETBKGNDCOLOR   = WM_USER + 67;
  EM_SETCHARFORMAT   = WM_USER + 68;
  EM_SETEVENTMASK    = WM_USER + 69;
  EM_GETTEXTEX       = WM_USER + 94;
  EM_GETTEXTLENGTHEX = WM_USER + 95;
  EM_STREAMIN        = WM_USER + 73;
  EM_SETTEXTEX       = WM_USER + 97;
  EM_GETSCROLLPOS    = WM_USER + 221;
  EM_SETSCROLLPOS    = WM_USER + 222;
  ENM_CHANGE   = $00000001;
  SCF_DEFAULT  = $0000;
  SCF_SELECTION = $0001;
  SCF_ALL      = $0004;
  CFM_BOLD     = $00000001;
  CFM_ITALIC   = $00000002;
  CFM_CHARSET  = $08000000;
  CFM_FACE     = $20000000;
  CFM_COLOR    = $40000000;
  CFM_SIZE     = $80000000;
  CFE_BOLD     = $0001;
  CFE_ITALIC   = $0002;
  GT_DEFAULT   = 0;
  GT_USECRLF   = 1;
  GTL_PRECISE  = 2;
  GTL_NUMCHARS = 8;
  CP_UNICODE   = 1200;          { UTF-16 for the ...EX messages }
  CF_UNICODETEXT = 13;
  SF_RTF        = $0002;
  SFF_SELECTION = $8000;
  tomSuspend   = -9999995;
  tomResume    = -9999994;

{$PACKRECORDS C}
type
  TCharFormatW = record
    cbSize: UINT;
    dwMask, dwEffects: DWORD;
    yHeight, yOffset: LongInt;
    crTextColor: COLORREF;
    bCharSet, bPitchAndFamily: Byte;
    szFaceName: array[0..31] of WideChar;
  end;
  TCharRange = record
    cpMin, cpMax: LongInt;
  end;
  TGetTextEx = record
    cb, flags: DWORD;
    codepage: UINT;
    lpDefaultChar: PChar;
    lpUsedDefChar: Pointer;
  end;
  TGetTextLengthEx = record
    flags: DWORD;
    codepage: UINT;
  end;
  TSetTextEx = record
    flags: DWORD;
    codepage: UINT;
  end;
  TEditStream = record
    dwCookie: PtrUInt;
    dwError: DWORD;
    pfnCallback: Pointer;
  end;
{$PACKRECORDS DEFAULT}

  { the RichEdit text object model: only Freeze/Unfreeze and Undo are used,
    the other methods are listed to keep the order of the interface }
  ITextDocument = interface(IDispatch)
    ['{8CC497C0-A1DF-11CE-8098-00AA0047BE5D}']
    function GetName(Name: Pointer): HResult; stdcall;
    function GetSelection(Sel: Pointer): HResult; stdcall;
    function GetStoryCount(Count: Pointer): HResult; stdcall;
    function GetStoryRanges(Stories: Pointer): HResult; stdcall;
    function GetSaved(Value: Pointer): HResult; stdcall;
    function SetSaved(Value: LongInt): HResult; stdcall;
    function GetDefaultTabStop(Value: Pointer): HResult; stdcall;
    function SetDefaultTabStop(Value: Single): HResult; stdcall;
    function New: HResult; stdcall;
    function Open(FileName: Pointer; Flags, CodePage: LongInt): HResult; stdcall;
    function Save(FileName: Pointer; Flags, CodePage: LongInt): HResult; stdcall;
    function Freeze(Count: PLongInt): HResult; stdcall;
    function Unfreeze(Count: PLongInt): HResult; stdcall;
    function BeginEditCollection: HResult; stdcall;
    function EndEditCollection: HResult; stdcall;
    function Undo(Count: LongInt; Prop: PLongInt): HResult; stdcall;
    function Redo(Count: LongInt; Prop: PLongInt): HResult; stdcall;
    function Range(cp1, cp2: LongInt; Rng: Pointer): HResult; stdcall;
    function RangeFromPoint(X, Y: LongInt; Rng: Pointer): HResult; stdcall;
  end;

const
  IID_ITextDocument: TGUID = '{8CC497C0-A1DF-11CE-8098-00AA0047BE5D}';
  { only RichEdit 8 (Windows 8 and later) has ITextDocument2, and only it
    understands Undo(tomSuspend); older versions read it as an undo count }
  IID_ITextDocument2: TGUID = '{C241F5E0-7206-11D8-A2C7-00A0D1D6C6B3}';

type
  { colors of one theme }
  TSyntaxColors = record
    Text, Keyword, Comment, Str, Number, Directive: COLORREF;   { $00BBGGRR }
  end;

const
  DefaultColors: TSyntaxColors = (Text: $000000; Keyword: $A00000;
    Comment: $008000; Str: $1515A3; Number: $588609; Directive: $800080);
  TurboColors: TSyntaxColors = (Text: $50FFFF; Keyword: $FFFFFF;
    Comment: $AAAAAA; Str: $FFFF55; Number: $55FF55; Directive: $55AAFF);
  EditComColors: TSyntaxColors = (Text: $DA3700; Keyword: $600000;
    Comment: $006400; Str: $000080; Number: $800080; Directive: $600060);
  MellowColors: TSyntaxColors = (Text: $C8C8FF; Keyword: $96E6FF;
    Comment: $A0BEA0; Str: $FFD296; Number: $FFB4D2; Directive: $64AAFF);

type
  TPathBufW = array[0..MAX_PATH] of WideChar;

  TTok = record
    Start, Len: Integer;
    Kind: TTokenKind;
  end;

  { ---- the main edit control: a RichEdit, so text can have colors ---- }
  TEditor = class(TRichEdit)
    { the document in this editor }
    FileName: TPathBufW;          { '' = Untitled }
    Encoding: TTextEncoding;
    ShownModified: Boolean;       { the tab shows "*" }
    FontSize: Integer;
    IsBold, Highlight, Busy: Boolean;
    WholeText: Boolean;           { Rehighlight colors all of it, not the screen }
    Overwrite: Boolean;           { the Insert key switched to overtype }
    Colors: TSyntaxColors;
    FDoc: ITextDocument;
    SavedSel: TCharRange;
    SavedScroll: TPoint;
    SavedMod: Boolean;
    SavedMask: LRESULT;
    SavedTopLine: Integer;
    FaceW: array[0..31] of WideChar;   { current font, also used in the RTF }
    HalfPoints: Integer;
    Toks: ^TTok;                  { tokens of the block being colored }
    TokCount, TokCap: Integer;
    Rtf: PChar;                   { the RTF being built }
    RtfLen, RtfCap: Integer;
    constructor Create(AParent: TWindow; AId: Integer; X, Y, W, H: Integer);
    destructor Destroy; override;
    procedure SetupWindow; override;
    { text: RichEdit counts a line break as one character (CR) }
    function TextLength: Integer;
    function GetAllText(CRLF: Boolean; out Len: Integer): PWideChar;  { FreeMem it }
    procedure SetAllText(W: PWideChar);
    procedure PastePlain;
    { look }
    procedure ApplyFont;
    procedure Bigger;
    procedure Smaller;
    procedure Regular;
    procedure MakeBold;
    procedure ChooseFont;              { the Windows font dialog }
    function FaceRtf: ShortString;
    procedure Fit;
    procedure SetColors(Bk: COLORREF; const C: TSyntaxColors);
    { syntax highlighting }
    function BaseEffects: DWORD;
    procedure BeginFormat;
    procedure EndFormat;
    procedure FormatRange(S, E: Integer; Color: COLORREF; Effects: DWORD);
    procedure EmitToken(Start, Len: Integer; Kind: TTokenKind);
    procedure RtfAdd(const S: ShortString);
    procedure BuildRtf(Text: PWideChar; BStart, BEnd: Integer);
    procedure Rehighlight;
    procedure RehighlightAll;
    procedure SetHighlight(Value: Boolean);
    { editing }
    procedure DeleteCurrentLine;
    procedure CaretMoved;
    procedure WMKeyDown(var Msg: TMessage); message WM_KEYDOWN;
    procedure WMKeyUp(var Msg: TMessage); message WM_KEYUP;
    procedure WMLButtonUp(var Msg: TMessage); message WM_LBUTTONUP;
    procedure WMPaint(var Msg: TMessage); message WM_PAINT;
    procedure WMDestroy(var Msg: TMessage); message WM_DESTROY;
  public
    OnPainted: TNotifyEvent;      { after each repaint: the gutter follows }
  end;

  TMyWindow = class;

  { ---- line numbers left of the editor; the main window paints them ---- }
  TGutter = class(TWindow)
    Main: TMyWindow;
    constructor Create(AParent: TMyWindow; X, Y, W, H: Integer);
    procedure Paint(DC: HDC; var PS: TPaintStruct); override;
    procedure WMEraseBkgnd(var Msg: TMessage); message WM_ERASEBKGND;
  end;

  { ---- the main window ---- }
  TMyWindow = class(TWindow)
    Edit1: TEditor;
    Gutter: TGutter;
    Bar: TToolBar;
    Status: TStatusBar;
    { Find / Replace: the dialog reads and writes these while it is open }
    FR: TFindReplaceW;
    FindWhat, ReplaceWith: array[0..511] of WideChar;
    FindWnd: HWND;                { the open Find or Replace dialog, or 0 }
    FindIsReplace: Boolean;
    FindFlags: DWORD;             { FR_DOWN, FR_MATCHCASE, FR_WHOLEWORD }
    FindMsg: UINT;                { the dialog's registered message }
    StatText: PWideChar;          { copy of the text for the status counts }
    StatLen, StatLines, StatChars: Integer;
    StatValid: Boolean;           { False: the text changed, count again }
    CapsOn: Boolean;              { Caps Lock as last shown }
    Tabs: TTabControl;
    Docs: array[0..MaxDocs - 1] of TEditor;   { one per tab; Edit1 is the shown one }
    DocCount: Integer;
    CurColors: TSyntaxColors;     { the theme, for new documents }
    ThemeIndex: Integer;          { 0 default, 1 Turbo Pascal, 2 EditCom, 3 Mellow }
    EditMenu, TabMenu: TPopupMenu; { right-click menus of the text and the tabs }
    HavePlacement: Boolean;       { a window place from the last run }
    NormalRect: TRect;
    EncMenu, ViewMenu, WinMenu: HMENU;
    BkColor, FgColor: COLORREF;
    HLTimer: TTimer;
    Dirty: Boolean;               { text changed since the last coloring }
    LastTop: Integer;             { first visible line at the last check }
    ScrollPending: Boolean;       { scrolled; color when scrolling stops }
    constructor Create;
    destructor Destroy; override;
    procedure SetupWindow; override;
    function CanClose: Boolean; override;
    procedure DefaultHandler(var Message); override;
    { helpers }
    function BuildMenu: HMENU;
    procedure SetTheme(Bk: COLORREF; const Syn: TSyntaxColors);
    procedure ApplyTheme(Index: Integer);
    procedure LoadSettings;
    procedure SaveSettings;
    procedure RestorePlacement;
    procedure HighlightTick(Sender: TTimer);
    procedure SetEncoding(E: TTextEncoding);
    procedure UpdateCaption;
    procedure UpdateSaveButton;
    procedure UpdateStatus;
    procedure EnsureStats;
    procedure PaintGutter(DC: HDC);
    procedure EditorPainted(Sender: TObject);
    procedure SyncHighlightButton;
    procedure UpdateEditButtons;
    procedure GoToLine;
    procedure PrintDoc;
    procedure FocusEditor;
    function ConfirmSave: Boolean;
    function FileDialog(Save: Boolean; Buf: PWideChar): Boolean;
    function LoadFile(Name: PWideChar): Boolean;
    { documents and tabs }
    function NewDoc: TEditor;
    procedure ActivateDoc(I: Integer);
    function CloseDoc(I: Integer): Boolean;
    function CurrentDoc: Integer;
    function FindDoc(Name: PWideChar): Integer;
    procedure UpdateTabTitle(I: Integer);
    procedure HideOtherDocs;
    procedure OpenPath(Name: PWideChar);
    procedure TabChanged(Sender: TObject);
    procedure TabMiddleClick(Sender: TObject; Index: Integer);
    procedure EditMenuPopup(Sender: TObject);
    procedure TabMenuPopup(Sender: TObject);
    function SaveTo(Name: PWideChar): Boolean;
    function SaveFile: Boolean;
    function SaveFileAs: Boolean;
    procedure NewFile;
    procedure OpenFile;
    { search }
    procedure OpenFindDialog(Replace: Boolean);
    function PrepareSearch(out Text: PWideChar; out Len: Integer;
      Pat: PWideChar; out PatLen: Integer): Boolean;
    function FindNext(Down: Boolean): Boolean;
    procedure ReplaceOne;
    procedure ReplaceAll;
    procedure NotFound;
    procedure FindReplaceMsg(var Msg: TMessage);
    { messages }
    procedure WMSetFocus(var Msg: TMessage); message WM_SETFOCUS;
    procedure WMSize(var Msg: TMessage); message WM_SIZE;
    procedure WMDropFiles(var Msg: TMessage); message WM_DROPFILES;
    procedure WMInitMenuPopup(var Msg: TMessage); message WM_INITMENUPOPUP;
    procedure UMCaretMoved(var Msg: TMessage); message um_CaretMoved;
    { editor notifications }
    procedure IdEdit1(var Msg: TMessage); message id_First + id_Edit1;
    { menu }
    procedure CmNew(var Msg: TMessage);        message cm_First + cm_NewFile;
    procedure CmOpen(var Msg: TMessage);       message cm_First + cm_OpenFile;
    procedure CmSave(var Msg: TMessage);       message cm_First + cm_SaveFile;
    procedure CmSaveAs(var Msg: TMessage);     message cm_First + cm_SaveFileAs;
    procedure CmExit(var Msg: TMessage);       message cm_First + cm_Exit;
    procedure CmCloseFile(var Msg: TMessage);  message cm_First + cm_CloseFile;
    procedure CmPrint(var Msg: TMessage);      message cm_First + cm_Print;
    procedure CmUndo(var Msg: TMessage);       message cm_First + cm_Undo;
    procedure CmRedo(var Msg: TMessage);       message cm_First + cm_Redo;
    procedure CmCut(var Msg: TMessage);        message cm_First + cm_Cut;
    procedure CmCopy(var Msg: TMessage);       message cm_First + cm_Copy;
    procedure CmPaste(var Msg: TMessage);      message cm_First + cm_Paste;
    procedure CmGoTo(var Msg: TMessage);       message cm_First + cm_GoTo;
    procedure CmDelete(var Msg: TMessage);     message cm_First + cm_Delete;
    procedure CmCloseOthers(var Msg: TMessage); message cm_First + cm_CloseOthers;
    procedure CmNextTab(var Msg: TMessage);    message cm_First + cm_NextTab;
    procedure CmPrevTab(var Msg: TMessage);    message cm_First + cm_PrevTab;
    procedure CmSelectAll(var Msg: TMessage);  message cm_First + cm_SelectAll;
    procedure CmDeleteLine(var Msg: TMessage); message cm_First + cm_DeleteLine;
    procedure CmPageUp(var Msg: TMessage);     message cm_First + cm_PageUp;
    procedure CmPageDown(var Msg: TMessage);   message cm_First + cm_PageDown;
    procedure CmInitFind(var Msg: TMessage);   message cm_First + cm_InitFind;
    procedure CmFindNext(var Msg: TMessage);   message cm_First + cm_FindNext;
    procedure CmFindPrev(var Msg: TMessage);   message cm_First + cm_FindPrev;
    procedure CmReplace(var Msg: TMessage);    message cm_First + cm_Replace;
    procedure CmBigger(var Msg: TMessage);     message cm_First + cm_Bigger;
    procedure CmSmaller(var Msg: TMessage);    message cm_First + cm_Smaller;
    procedure CmRegular(var Msg: TMessage);    message cm_First + cm_Regular;
    procedure CmFit(var Msg: TMessage);        message cm_First + cm_Fit;
    procedure CmBold(var Msg: TMessage);       message cm_First + cm_Bold;
    procedure CmChooseFont(var Msg: TMessage); message cm_First + cm_ChooseFont;
    procedure CmDefaultTheme(var Msg: TMessage); message cm_First + cm_Default;
    procedure CmTurboTheme(var Msg: TMessage); message cm_First + cm_TurboPascal;
    procedure CmEditTheme(var Msg: TMessage);  message cm_First + cm_EditCom;
    procedure CmMellowTheme(var Msg: TMessage); message cm_First + cm_Mellow;
    procedure CmEncAnsi(var Msg: TMessage);    message cm_First + cm_EncAnsi;
    procedure CmEncUtf8(var Msg: TMessage);    message cm_First + cm_EncUtf8;
    procedure CmEncUtf8Bom(var Msg: TMessage); message cm_First + cm_EncUtf8Bom;
    procedure CmEncUtf16(var Msg: TMessage);   message cm_First + cm_EncUtf16;
    procedure CmHighlight(var Msg: TMessage);  message cm_First + cm_Highlight;
    procedure CmAbout(var Msg: TMessage);      message cm_First + cm_AboutBox;
  end;

  TMyApp = class(TApplication)
    procedure InitMainWindow; override;
    procedure InitInstance; override;
  end;

{ ---------------- helpers ---------------- }

function IntStr(N: Integer): ShortString;
begin
  Str(N, Result);
end;

{ small UTF-16 string helpers (no SysUtils) }

function WLen(S: PWideChar): Integer;
begin
  Result := 0;
  while S[Result] <> #0 do
    Inc(Result);
end;

{ append Src to Dest; MaxLen is the size of Dest in characters }
procedure WCat(Dest, Src: PWideChar; MaxLen: Integer);
var
  I: Integer;
begin
  I := WLen(Dest);
  while (Src^ <> #0) and (I < MaxLen - 1) do
  begin
    Dest[I] := Src^;
    Inc(I);
    Inc(Src);
  end;
  Dest[I] := #0;
end;

{ append ASCII text }
procedure WCatA(Dest: PWideChar; Src: PChar; MaxLen: Integer);
var
  I: Integer;
begin
  I := WLen(Dest);
  while (Src^ <> #0) and (I < MaxLen - 1) do
  begin
    Dest[I] := WideChar(Ord(Src^));
    Inc(I);
    Inc(Src);
  end;
  Dest[I] := #0;
end;

{ True if the bytes are valid UTF-8 (plain ASCII counts as UTF-8) }
function IsUtf8(P: PChar; N: Integer): Boolean;
var
  I, K, More: Integer;
  B: Byte;
begin
  Result := False;
  I := 0;
  while I < N do
  begin
    B := Byte(P[I]);
    if B < $80 then More := 0
    else if B and $E0 = $C0 then More := 1
    else if B and $F0 = $E0 then More := 2
    else if B and $F8 = $F0 then More := 3
    else Exit;
    if I + More >= N then
      if More > 0 then Exit;
    for K := 1 to More do
      if Byte(P[I + K]) and $C0 <> $80 then
        Exit;
    Inc(I, More + 1);
  end;
  Result := True;
end;

{ ---------------- TEditor ---------------- }

constructor TEditor.Create(AParent: TWindow; AId: Integer; X, Y, W, H: Integer);
begin
  inherited Create(AParent, AId, '', X, Y, W, H);
  { word wrap: no horizontal scrolling; keep the selection visible }
  Attr.Style := (Attr.Style and not DWORD(ES_AUTOHSCROLL)) or ES_NOHIDESEL;
  FontSize := REGULAR_FONT_SIZE;
  Encoding := encUtf8;              { new files are UTF-8 }
  FaceW[0] := 'C'; FaceW[1] := 'o'; FaceW[2] := 'n'; FaceW[3] := 's';
  FaceW[4] := 'o'; FaceW[5] := 'l'; FaceW[6] := 'a'; FaceW[7] := 's';
  FaceW[8] := #0;                                   { Consolas }
  Colors := DefaultColors;
end;

destructor TEditor.Destroy;
begin
  if Toks <> nil then FreeMem(Toks);
  if Rtf <> nil then FreeMem(Rtf);
  inherited Destroy;
end;

procedure TEditor.SetupWindow;
var
  Unk, Doc2: IUnknown;
begin
  inherited SetupWindow;
  SendMessage(HWindow, EM_SETEVENTMASK, 0, ENM_CHANGE);      { send EN_CHANGE }
  SendMessage(HWindow, EM_EXLIMITTEXT, 0, $7FFFFFF0);         { no size limit }
  { the text object model lets coloring skip the undo list and the screen,
    but only RichEdit 8 and later can suspend undo safely }
  Unk := nil;
  SendMessage(HWindow, EM_GETOLEINTERFACE, 0, LPARAM(@Unk));
  if (Unk <> nil) and (Unk.QueryInterface(IID_ITextDocument2, Doc2) = S_OK) then
    Unk.QueryInterface(IID_ITextDocument, FDoc);
  ApplyFont;
end;

procedure TEditor.WMDestroy(var Msg: TMessage);
begin
  FDoc := nil;                    { release it while the control still exists }
  DefaultHandler(Msg);
end;

{ ---- text ---- }

function TEditor.TextLength: Integer;
var
  GTL: TGetTextLengthEx;
begin
  GTL.flags := GTL_PRECISE or GTL_NUMCHARS;
  GTL.codepage := CP_UNICODE;
  Result := SendMessageW(HWindow, EM_GETTEXTLENGTHEX, WPARAM(@GTL), 0);
end;

{ CRLF = False: line breaks as one CR, so positions match the selection
  (for search and coloring); True: CR LF, for saving }
function TEditor.GetAllText(CRLF: Boolean; out Len: Integer): PWideChar;
var
  GT: TGetTextEx;
  N: Integer;
begin
  N := TextLength;
  if CRLF then
    N := N * 2;                   { room for an LF after every CR }
  GetMem(Result, (N + 1) * SizeOf(WideChar));
  FillChar(GT, SizeOf(GT), 0);
  GT.cb := (N + 1) * SizeOf(WideChar);
  if CRLF then GT.flags := GT_USECRLF else GT.flags := GT_DEFAULT;
  GT.codepage := CP_UNICODE;
  Len := SendMessageW(HWindow, EM_GETTEXTEX, WPARAM(@GT), LPARAM(Result));
  if Len < 0 then Len := 0;
  Result[Len] := #0;
end;

procedure TEditor.SetAllText(W: PWideChar);
var
  ST: TSetTextEx;
begin
  ST.flags := 0;                  { replace everything, clear undo }
  ST.codepage := CP_UNICODE;      { UTF-16 text is never read as RTF }
  SendMessageW(HWindow, EM_SETTEXTEX, WPARAM(@ST), LPARAM(W));
end;

{ paste text only, without the fonts and colors of the source }
procedure TEditor.PastePlain;
begin
  SendMessage(HWindow, EM_PASTESPECIAL, CF_UNICODETEXT, 0);
end;

{ ---- look ---- }

procedure TEditor.ApplyFont;
var
  CF: TCharFormatW;
  I: Integer;
begin
  if HWindow = 0 then
    Exit;
  { FontSize is a cell height in 96-DPI pixels, as in the original; the
    letters are about 4/5 of it. RichEdit sizes are in points, which it
    scales to the screen itself. Whole half-points, so the RTF coloring
    (\fs) gives exactly the same size. }
  HalfPoints := (FontSize * 576 + 240) div 480;     { = FontSize * 6/5, rounded }
  if HalfPoints < 4 then HalfPoints := 4;
  FillChar(CF, SizeOf(CF), 0);
  CF.cbSize := SizeOf(CF);
  CF.dwMask := CFM_FACE or CFM_SIZE or CFM_CHARSET or CFM_BOLD;
  CF.dwEffects := BaseEffects;
  CF.yHeight := HalfPoints * 10;
  CF.bCharSet := DEFAULT_CHARSET;
  for I := 0 to High(FaceW) do
    CF.szFaceName[I] := FaceW[I];
  BeginFormat;
  SendMessageW(HWindow, EM_SETCHARFORMAT, SCF_ALL, LPARAM(@CF));
  SendMessageW(HWindow, EM_SETCHARFORMAT, SCF_DEFAULT, LPARAM(@CF));
  EndFormat;
  Rehighlight;
end;

procedure TEditor.Bigger;
begin
  if FontSize < 96 then Inc(FontSize);
  ApplyFont;
end;

procedure TEditor.Smaller;
begin
  if FontSize > 6 then Dec(FontSize);
  ApplyFont;
end;

procedure TEditor.Regular;
begin
  FontSize := REGULAR_FONT_SIZE;
  ApplyFont;
end;

procedure TEditor.MakeBold;
begin
  IsBold := not IsBold;
  ApplyFont;
end;

{ View > Font: start from the current font; keep face, size and bold }
procedure TEditor.ChooseFont;
var
  LF: TLogFontW;
begin
  FillChar(LF, SizeOf(LF), 0);
  LF.lfHeight := -MulDiv(HalfPoints, ScreenDpi, 144);   { half-points -> pixels }
  if IsBold then LF.lfWeight := FW_BOLD else LF.lfWeight := FW_NORMAL;
  LF.lfCharSet := DEFAULT_CHARSET;
  System.Move(FaceW, LF.lfFaceName, SizeOf(FaceW));
  if not FontDialog(Parent, LF) then
    Exit;
  System.Move(LF.lfFaceName, FaceW, SizeOf(FaceW));
  IsBold := LF.lfWeight >= FW_SEMIBOLD;
  { pixels on this screen -> half-points -> FontSize (96-DPI cell height),
    so the B R - + F buttons keep working from here }
  HalfPoints := MulDiv(Abs(LF.lfHeight), 144, ScreenDpi);
  FontSize := (HalfPoints * 480 + 288) div 576;     { = HalfPoints * 5/6, rounded }
  if FontSize < 6 then FontSize := 6;
  ApplyFont;
end;

{ the font name for the RTF font table: other characters by number }
function TEditor.FaceRtf: ShortString;
var
  I: Integer;
  C: Word;
  N: ShortString;
begin
  Result := '';
  I := 0;
  while (I <= High(FaceW)) and (FaceW[I] <> #0) do
  begin
    C := Ord(FaceW[I]);
    if (C >= 32) and (C < 127) and not (Chr(C) in ['\', '{', '}', ';']) then
      Result := Result + Chr(C)
    else
    begin
      Str(SmallInt(C), N);
      Result := Result + '\u' + N + '?';
    end;
    Inc(I);
  end;
end;

{ choose the font size at which the longest line fits the width }
procedure TEditor.Fit;
var
  Len, I, Cur, MaxLen: Integer;
  Text: PWideChar;
  R: TRect;
begin
  Text := GetAllText(False, Len);
  MaxLen := 0;
  Cur := 0;
  for I := 0 to Len - 1 do
    if (Text[I] = #13) or (Text[I] = #10) then
      Cur := 0
    else
    begin
      Inc(Cur);
      if Cur > MaxLen then MaxLen := Cur;
    end;
  FreeMem(Text);

  if MaxLen = 0 then
    FontSize := REGULAR_FONT_SIZE
  else
  begin
    GetClientRect(HWindow, @R);
    { a character is roughly 0.55 x the font height wide }
    FontSize := (Unscale(R.Right) - 8) * 100 div (MaxLen * 55);  { 96-DPI px }
    if FontSize < 8 then FontSize := 8;
    if FontSize > 48 then FontSize := 48;
  end;
  ApplyFont;
end;

{ background and normal text color of a theme, then the syntax colors }
procedure TEditor.SetColors(Bk: COLORREF; const C: TSyntaxColors);
var
  CF: TCharFormatW;
begin
  Colors := C;
  SendMessage(HWindow, EM_SETBKGNDCOLOR, 0, LPARAM(Bk));
  FillChar(CF, SizeOf(CF), 0);
  CF.cbSize := SizeOf(CF);
  CF.dwMask := CFM_COLOR or CFM_BOLD or CFM_ITALIC;
  CF.dwEffects := BaseEffects;
  CF.crTextColor := C.Text;
  BeginFormat;
  SendMessageW(HWindow, EM_SETCHARFORMAT, SCF_ALL, LPARAM(@CF));
  SendMessageW(HWindow, EM_SETCHARFORMAT, SCF_DEFAULT, LPARAM(@CF));
  EndFormat;
  Rehighlight;
end;

{ ---- syntax highlighting ---- }

function TEditor.BaseEffects: DWORD;
begin
  if IsBold then Result := CFE_BOLD else Result := 0;
end;

{ Coloring works by selecting text and setting its format. These two
  hide that: the selection, scroll position and "modified" flag are put
  back, the screen is frozen, and nothing goes into the undo list. }
procedure TEditor.BeginFormat;
begin
  Busy := True;
  { no notifications while coloring: a color change must never look like
    a text change, or coloring would trigger itself again and again }
  SavedMask := SendMessage(HWindow, EM_GETEVENTMASK, 0, 0);
  SendMessage(HWindow, EM_SETEVENTMASK, 0, 0);
  SavedMod := IsModified;
  SendMessage(HWindow, EM_EXGETSEL, 0, LPARAM(@SavedSel));
  SendMessage(HWindow, EM_GETSCROLLPOS, 0, LPARAM(@SavedScroll));
  SavedTopLine := SendMessage(HWindow, EM_GETFIRSTVISIBLELINE, 0, 0);
  if FDoc <> nil then
    FDoc.Undo(tomSuspend, nil);
  { no drawing until EndFormat. (Not TOM's Freeze: it postpones RichEdit's
    "scroll to the caret" until Unfreeze, which then shows as a flicker.) }
  SendMessage(HWindow, WM_SETREDRAW, 0, 0);
end;

procedure TEditor.EndFormat;
var
  Top: Integer;
begin
  { selection and view back where the user had them, before anything is
    drawn: the screen only ever shows the final state }
  SendMessage(HWindow, EM_EXSETSEL, 0, LPARAM(@SavedSel));
  SendMessage(HWindow, EM_SETSCROLLPOS, 0, LPARAM(@SavedScroll));
  { EM_SETSCROLLPOS holds only 16-bit values: in long files check the
    first visible line too, and correct it by lines }
  Top := SendMessage(HWindow, EM_GETFIRSTVISIBLELINE, 0, 0);
  if Top <> SavedTopLine then
    SendMessage(HWindow, EM_LINESCROLL, 0, SavedTopLine - Top);
  if FDoc <> nil then
    FDoc.Undo(tomResume, nil);
  SendMessage(HWindow, WM_SETREDRAW, 1, 0);
  InvalidateRect(HWindow, nil, False);
  if not SavedMod then
    ClearModify;
  SendMessage(HWindow, EM_SETEVENTMASK, 0, SavedMask);
  Busy := False;
end;

procedure TEditor.FormatRange(S, E: Integer; Color: COLORREF; Effects: DWORD);
var
  R: TCharRange;
  CF: TCharFormatW;
begin
  R.cpMin := S;
  R.cpMax := E;
  SendMessage(HWindow, EM_EXSETSEL, 0, LPARAM(@R));
  FillChar(CF, SizeOf(CF), 0);
  CF.cbSize := SizeOf(CF);
  CF.dwMask := CFM_COLOR or CFM_BOLD or CFM_ITALIC;
  CF.dwEffects := Effects;
  CF.crTextColor := Color;
  SendMessageW(HWindow, EM_SETCHARFORMAT, SCF_SELECTION, LPARAM(@CF));
end;

{ called by ScanPascal for each token in the block: just collect them }
procedure TEditor.EmitToken(Start, Len: Integer; Kind: TTokenKind);
begin
  if TokCount = TokCap then
  begin
    TokCap := TokCap * 2 + 256;
    ReallocMem(Toks, TokCap * SizeOf(TTok));
  end;
  Toks[TokCount].Start := Start;
  Toks[TokCount].Len := Len;
  Toks[TokCount].Kind := Kind;
  Inc(TokCount);
end;

procedure TEditor.RtfAdd(const S: ShortString);
begin
  if RtfLen + Length(S) > RtfCap then
  begin
    RtfCap := (RtfCap + Length(S)) * 2 + 4096;
    ReallocMem(Rtf, RtfCap);
  end;
  System.Move(S[1], Rtf[RtfLen], Length(S));
  Inc(RtfLen, Length(S));
end;


function RtfColor(C: COLORREF): ShortString;
begin
  Result := '\red' + IntStr(C and $FF) + '\green' + IntStr((C shr 8) and $FF) +
    '\blue' + IntStr((C shr 16) and $FF) + ';';
end;

{ The block's text again, as RTF with colors: same characters, so the
  caret and the text don't change. One EM_STREAMIN then colors the whole
  block with a single layout pass. }
procedure TEditor.BuildRtf(Text: PWideChar; BStart, BEnd: Integer);
var
  P, T, Style, Last: Integer;
  C: Word;
  S: ShortString;
begin
  RtfLen := 0;
  RtfAdd('{\rtf1\ansi\deff0\uc1{\fonttbl{\f0\fnil\fcharset0 ' + FaceRtf + ';}}');
  RtfAdd('{\colortbl ;' + RtfColor(Colors.Text) + RtfColor(Colors.Keyword) +
    RtfColor(Colors.Comment) + RtfColor(Colors.Str));
  RtfAdd(RtfColor(Colors.Number) + RtfColor(Colors.Directive) + '}');
  RtfAdd('\f0\fs' + IntStr(HalfPoints) + ' ');
  T := 0;
  Last := -1;
  for P := BStart to BEnd - 1 do
  begin
    { which token covers P: tokens come in text order }
    while (T < TokCount) and (P >= Toks[T].Start + Toks[T].Len) do
      Inc(T);
    if (T < TokCount) and (P >= Toks[T].Start) then
      Style := Ord(Toks[T].Kind) + 2          { colors 2..6 }
    else
      Style := 1;                            { plain text }
    if Style <> Last then
    begin
      S := '\cf' + IntStr(Style);
      if (Style = Ord(tkKeyword) + 2) or IsBold then S := S + '\b' else S := S + '\b0';
      if Style = Ord(tkComment) + 2 then S := S + '\i ' else S := S + '\i0 ';
      RtfAdd(S);
      Last := Style;
    end;
    C := Ord(Text[P]);
    case C of
      13: RtfAdd('\par ');
      9:  RtfAdd('\tab ');
      Ord('\'), Ord('{'), Ord('}'): RtfAdd('\' + Chr(C));
      32..91, 93..122, 124, 126: RtfAdd(Chr(C));
    else
      RtfAdd('\u' + IntStr(SmallInt(C)) + '?');  { anything else, by number }
    end;
  end;
  RtfAdd('}');
end;

type
  TRtfSource = record
    Data: PChar;
    Len, Pos: Integer;
  end;
  PRtfSource = ^TRtfSource;

{ RichEdit asks for the RTF in pieces through this function }
function RtfReader(Cookie: PtrUInt; Buf: PByte; Cb: LongInt;
  var Pcb: LongInt): DWORD; stdcall;
var
  Src: PRtfSource;
  N: Integer;
begin
  Src := PRtfSource(Cookie);
  N := Src^.Len - Src^.Pos;
  if N > Cb then N := Cb;
  if N > 0 then
    System.Move(Src^.Data[Src^.Pos], Buf^, N);
  Inc(Src^.Pos, N);
  Pcb := N;
  Result := 0;
end;

{ color the lines on screen: whole paragraphs, from the text as it is now }
procedure TEditor.Rehighlight;
var
  Text: PWideChar;
  Len, First, VisStart, VisEnd, BStart, BEnd: Integer;
  R: TCharRange;
  Src: TRtfSource;
  ES: TEditStream;
begin
  if (HWindow = 0) or not Highlight or Busy then
    Exit;
  BeginFormat;
  Text := GetAllText(False, Len);
  First := SendMessage(HWindow, EM_GETFIRSTVISIBLELINE, 0, 0);
  VisStart := SendMessage(HWindow, EM_LINEINDEX, First, 0);
  VisEnd := SendMessage(HWindow, EM_LINEINDEX, First + 80, 0);
  if VisStart < 0 then VisStart := 0;
  if (VisEnd < 0) or (VisEnd > Len) then VisEnd := Len;
  if WholeText then
  begin
    VisStart := 0;
    VisEnd := Len;
  end;
  { widen to whole paragraphs; the block ends before a CR }
  BStart := VisStart;
  while (BStart > 0) and (Text[BStart - 1] <> #13) do Dec(BStart);
  BEnd := VisEnd;
  while (BEnd < Len) and (Text[BEnd] <> #13) do Inc(BEnd);

  if BEnd > BStart then
  begin
    TokCount := 0;
    ScanPascal(Text, Len, BStart, BEnd, @EmitToken);
    BuildRtf(Text, BStart, BEnd);
    R.cpMin := BStart;
    R.cpMax := BEnd;
    SendMessage(HWindow, EM_EXSETSEL, 0, LPARAM(@R));
    Src.Data := Rtf;
    Src.Len := RtfLen;
    Src.Pos := 0;
    ES.dwCookie := PtrUInt(@Src);
    ES.dwError := 0;
    ES.pfnCallback := @RtfReader;
    SendMessage(HWindow, EM_STREAMIN, SF_RTF or SFF_SELECTION, LPARAM(@ES));
  end;
  FreeMem(Text);
  EndFormat;
end;

{ the syntax colors on all of the text, e.g. before printing }
procedure TEditor.RehighlightAll;
begin
  WholeText := True;
  Rehighlight;
  WholeText := False;
end;

procedure TEditor.SetHighlight(Value: Boolean);
begin
  if Value = Highlight then
    Exit;
  Highlight := Value;
  if Value then
    Rehighlight
  else
  begin
    BeginFormat;                  { back to plain text everywhere }
    FormatRange(0, -1, Colors.Text, BaseEffects);
    EndFormat;
  end;
end;

{ ---- editing ---- }

procedure TEditor.DeleteCurrentLine;
var
  S, E, Line, StartPos, NextPos: Integer;
begin
  GetSelection(S, E);
  Line := SendMessage(HWindow, EM_LINEFROMCHAR, S, 0);
  StartPos := SendMessage(HWindow, EM_LINEINDEX, Line, 0);
  NextPos := SendMessage(HWindow, EM_LINEINDEX, Line + 1, 0);
  if NextPos < 0 then
    NextPos := TextLength;
  SetSelection(StartPos, NextPos);
  SendMessage(HWindow, EM_REPLACESEL, 1, LPARAM(PChar('')));
  CaretMoved;
end;

procedure TEditor.CaretMoved;
begin
  if Parent <> nil then
    SendMessage(Parent.HWindow, um_CaretMoved, 0, 0);
end;

{ Ctrl+V and Shift+Insert paste plain text }
procedure TEditor.WMKeyDown(var Msg: TMessage);
begin
  if ((Msg.WParam = Ord('V')) and (GetKeyState(VK_CONTROL) < 0)) or
     ((Msg.WParam = VK_INSERT) and (GetKeyState(VK_SHIFT) < 0)) then
    PastePlain
  else
  begin
    { plain Insert switches insert / overtype in the RichEdit }
    if (Msg.WParam = VK_INSERT) and (GetKeyState(VK_CONTROL) >= 0) and
       (GetKeyState(VK_MENU) >= 0) then
      Overwrite := not Overwrite;
    DefaultHandler(Msg);
  end;
end;

procedure TEditor.WMKeyUp(var Msg: TMessage);
begin
  DefaultHandler(Msg);
  CaretMoved;
end;

procedure TEditor.WMPaint(var Msg: TMessage);
begin
  DefaultHandler(Msg);
  if Assigned(OnPainted) then
    OnPainted(Self);
end;

procedure TEditor.WMLButtonUp(var Msg: TMessage);
begin
  DefaultHandler(Msg);
  CaretMoved;
end;

{ ---------------- documents ---------------- }

{ the name shown for a document: the file name without its folder }
procedure DocName(E: TEditor; Buf: PWideChar; Size: Integer);
var
  I, Start: Integer;
begin
  Buf[0] := #0;
  if E.FileName[0] = #0 then
  begin
    WCatA(Buf, 'Untitled', Size);
    Exit;
  end;
  Start := 0;
  I := 0;
  while E.FileName[I] <> #0 do
  begin
    if (E.FileName[I] = '\') or (E.FileName[I] = '/') then
      Start := I + 1;
    Inc(I);
  end;
  WCat(Buf, @E.FileName[Start], Size);
end;

{ a message box with Unicode text and the program's name as title }
function AppMessage(Owner: HWND; Text: PWideChar; Flags: UINT): Integer;
var
  Caption: array[0..31] of WideChar;
begin
  Caption[0] := #0;
  WCatA(Caption, AppName, Length(Caption));
  Result := OwMessageBoxW(Owner, Text, Caption, Flags);
end;

{ ---------------- TMyWindow: construction ---------------- }

function TMyWindow.BuildMenu: HMENU;
var
  M: HMENU;
begin
  Result := CreateMenu;

  M := CreatePopupMenu;
  AppendMenu(M, MF_STRING, cm_NewFile,    '&New'#9'Ctrl+N');
  AppendMenu(M, MF_STRING, cm_OpenFile,   '&Open...'#9'Ctrl+O / F2');
  AppendMenu(M, MF_STRING, cm_SaveFile,   '&Save'#9'Ctrl+S');
  AppendMenu(M, MF_STRING, cm_SaveFileAs, 'Save &As...');
  AppendMenu(M, MF_STRING, cm_CloseFile,  '&Close'#9'Ctrl+W');
  AppendMenu(M, MF_SEPARATOR, 0, nil);
  AppendMenu(M, MF_STRING, cm_Print,      '&Print...'#9'Ctrl+P');
  AppendMenu(M, MF_SEPARATOR, 0, nil);
  AppendMenu(M, MF_STRING, cm_Exit,       'E&xit');
  AppendMenu(Result, MF_POPUP, UINT_PTR(M), 'F&ile');   { Alt+F is Fit }

  M := CreatePopupMenu;
  AppendMenu(M, MF_STRING, cm_Undo,       '&Undo'#9'Ctrl+Z');
  AppendMenu(M, MF_STRING, cm_Redo,       '&Redo'#9'Ctrl+Y');
  AppendMenu(M, MF_SEPARATOR, 0, nil);
  AppendMenu(M, MF_STRING, cm_Cut,        'Cu&t'#9'Ctrl+X');
  AppendMenu(M, MF_STRING, cm_Copy,       '&Copy'#9'Ctrl+C');
  AppendMenu(M, MF_STRING, cm_Paste,      '&Paste'#9'Ctrl+V');
  AppendMenu(M, MF_STRING, cm_Delete,     'De&lete'#9'Del');
  AppendMenu(M, MF_SEPARATOR, 0, nil);
  AppendMenu(M, MF_STRING, cm_SelectAll,  'Select &All'#9'Ctrl+A');
  AppendMenu(M, MF_STRING, cm_DeleteLine, '&Delete Line');
  AppendMenu(M, MF_SEPARATOR, 0, nil);
  AppendMenu(M, MF_STRING, cm_PageUp,     'Page &Up'#9'Ctrl+Up');
  AppendMenu(M, MF_STRING, cm_PageDown,   'Page Do&wn'#9'Ctrl+Down');
  AppendMenu(Result, MF_POPUP, UINT_PTR(M), '&Edit');

  M := CreatePopupMenu;
  AppendMenu(M, MF_STRING, cm_InitFind,   '&Find...'#9'Ctrl+F');
  AppendMenu(M, MF_STRING, cm_FindNext,   'Find &Next'#9'F3');
  AppendMenu(M, MF_STRING, cm_FindPrev,   'Find &Previous'#9'Shift+F3');
  AppendMenu(M, MF_SEPARATOR, 0, nil);
  AppendMenu(M, MF_STRING, cm_Replace,    '&Replace...'#9'Ctrl+H');
  AppendMenu(M, MF_SEPARATOR, 0, nil);
  AppendMenu(M, MF_STRING, cm_GoTo,       '&Go to line...'#9'Ctrl+G');
  AppendMenu(Result, MF_POPUP, UINT_PTR(M), '&Search');

  M := CreatePopupMenu;
  AppendMenu(M, MF_STRING, cm_Bigger,     '&Bigger'#9'Alt+]');
  AppendMenu(M, MF_STRING, cm_Smaller,    '&Smaller'#9'Alt+[');
  AppendMenu(M, MF_STRING, cm_Regular,    '&Regular size'#9'Alt+R');
  AppendMenu(M, MF_STRING, cm_Fit,        '&Fit to width'#9'Alt+F');
  AppendMenu(M, MF_STRING, cm_Bold,       'B&old'#9'Ctrl+B');
  AppendMenu(M, MF_SEPARATOR, 0, nil);
  AppendMenu(M, MF_STRING, cm_ChooseFont,   'F&ont...');
  AppendMenu(M, MF_SEPARATOR, 0, nil);
  AppendMenu(M, MF_STRING, cm_Highlight,    '&Pascal syntax colors');
  ViewMenu := M;
  AppendMenu(Result, MF_POPUP, UINT_PTR(M), '&View');

  M := CreatePopupMenu;
  AppendMenu(M, MF_STRING, cm_Default,     '&Default');
  AppendMenu(M, MF_STRING, cm_TurboPascal, '&Turbo Pascal');
  AppendMenu(M, MF_STRING, cm_EditCom,     '&EditCom');
  AppendMenu(M, MF_STRING, cm_Mellow,      '&Mellow');
  AppendMenu(Result, MF_POPUP, UINT_PTR(M), '&Themes');

  EncMenu := CreatePopupMenu;
  AppendMenu(EncMenu, MF_STRING, cm_EncAnsi,    '&ANSI (Windows code page)');
  AppendMenu(EncMenu, MF_STRING, cm_EncUtf8,    'UTF-&8');
  AppendMenu(EncMenu, MF_STRING, cm_EncUtf8Bom, 'UTF-8 with &BOM');
  AppendMenu(EncMenu, MF_STRING, cm_EncUtf16,   'UTF-&16');
  AppendMenu(Result, MF_POPUP, UINT_PTR(EncMenu), 'E&ncoding');

  WinMenu := CreatePopupMenu;     { the open files are added when it opens }
  AppendMenu(WinMenu, MF_STRING, cm_NextTab, '&Next tab'#9'Ctrl+Tab');
  AppendMenu(WinMenu, MF_STRING, cm_PrevTab, '&Previous tab'#9'Ctrl+Shift+Tab');
  AppendMenu(WinMenu, MF_SEPARATOR, 0, nil);
  AppendMenu(Result, MF_POPUP, UINT_PTR(WinMenu), '&Window');

  M := CreatePopupMenu;
  AppendMenu(M, MF_STRING, cm_AboutBox, '&About');
  AppendMenu(Result, MF_POPUP, UINT_PTR(M), '&Help');
end;

constructor TMyWindow.Create;
begin
  inherited Create(nil, AppName);
  { resizable; WS_CLIPCHILDREN avoids flicker while resizing }
  Attr.Style := WS_OVERLAPPEDWINDOW or WS_CLIPCHILDREN;
  Attr.Menu := BuildMenu;
  { size the window so the client area is 652 x 567 on any Windows theme;
    that is also the smallest size it can be dragged to }
  SetClientSize(652, 567);
  MinWidth := 652;
  MinHeight := 567;
  Attr.X := 20;
  Attr.Y := 20;
  FindFlags := FR_DOWN;

  { toolbar: its buttons send the same commands as the menu items }
  Bar := TToolBar.Create(Self, id_ToolBar, 0, 0, 652, 30);
  with Bar do
  begin
    AddButton(cm_NewFile,    AddColorGlyph(#$E8A5, 'N', FileColor), 'New (Ctrl+N)');
    AddButton(cm_OpenFile,   AddColorGlyph(#$E8E5, 'O', FileColor), 'Open (Ctrl+O)');
    AddButton(cm_SaveFile,   AddColorGlyph(#$E74E, 'S', FileColor), 'Save (Ctrl+S)');
    AddButton(cm_SaveFileAs, AddColorGlyph(#$E792, 'S+', FileColor), 'Save As');
    AddButton(cm_Print,      AddColorGlyph(#$E749, 'P', FileColor), 'Print (Ctrl+P)');
    AddSeparator;
    AddButton(cm_Undo,       AddGlyph(#$E7A7, 'U'),  'Undo (Ctrl+Z)');
    AddButton(cm_Redo,       AddGlyph(#$E7A6, 'R'),  'Redo (Ctrl+Y)');
    AddSeparator;
    AddButton(cm_Cut,        AddGlyph(#$E8C6, 'X'),  'Cut (Ctrl+X)');
    AddButton(cm_Copy,       AddGlyph(#$E8C8, 'C'),  'Copy (Ctrl+C)');
    AddButton(cm_Paste,      AddGlyph(#$E77F, 'V'),  'Paste (Ctrl+V)');
    AddSeparator;
    AddButton(cm_Bold,       AddGlyph(#$E8DD, 'B'),  'Bold (Ctrl+B)');
    AddButton(cm_Regular,    AddGlyph(#$E8E9, 'R'),  'Regular size (Alt+R)');
    AddButton(cm_Smaller,    AddGlyph(#$E8E7, '-'),  'Smaller (Alt+[)');
    AddButton(cm_Bigger,     AddGlyph(#$E8E8, '+'),  'Bigger (Alt+])');
    AddButton(cm_Fit,        AddGlyph(#$E9A6, 'F'),  'Fit the longest line (Alt+F)');
    AddButton(cm_ChooseFont, AddGlyph(#$E8D2, 'Aa'), 'Font...');
    AddSeparator;
    AddCheck(cm_Highlight,   AddColorGlyph(#$E943, '{}', CodeColor), 'Pascal syntax colors');
    AddButton(cm_InitFind,   AddGlyph(#$E721, '?'),  'Find (Ctrl+F)');
    AddSeparator;
    AddButton(cm_AboutBox,   AddColorGlyph(#$E946, 'i', FileColor), 'About');
  end;

  { status bar: caret, line and character counts, encoding, keys }
  Status := TStatusBar.Create(Self, id_Status, 0, 545, 652, 22);
  Status.SetParts([-1, 110, 140, 90, 45, 60]);

  { right-click menus; their items send the same commands as the menu bar }
  EditMenu := TPopupMenu.Create;
  with EditMenu do
  begin
    Add(cm_Undo,      '&Undo'#9'Ctrl+Z');
    Add(cm_Redo,      '&Redo'#9'Ctrl+Y');
    AddSeparator;
    Add(cm_Cut,       'Cu&t'#9'Ctrl+X');
    Add(cm_Copy,      '&Copy'#9'Ctrl+C');
    Add(cm_Paste,     '&Paste'#9'Ctrl+V');
    Add(cm_Delete,    'De&lete'#9'Del');
    AddSeparator;
    Add(cm_SelectAll, 'Select &All'#9'Ctrl+A');
    AddSeparator;
    Add(cm_InitFind,  '&Find...'#9'Ctrl+F');
    Add(cm_GoTo,      '&Go to line...'#9'Ctrl+G');
    OnPopup := @EditMenuPopup;
  end;
  TabMenu := TPopupMenu.Create;
  with TabMenu do
  begin
    Add(cm_CloseFile,   '&Close'#9'Ctrl+W');
    Add(cm_CloseOthers, 'Close &other tabs');
    AddSeparator;
    Add(cm_SaveFile,    '&Save'#9'Ctrl+S');
    Add(cm_SaveFileAs,  'Save &As...');
    SetDefault(cm_CloseFile);
    OnPopup := @TabMenuPopup;
  end;

  { one tab per open file }
  Tabs := TTabControl.Create(Self, id_Tabs, 0, 32, 652, 25);
  Tabs.PopupMenu := TabMenu;
  Tabs.OnChange := @TabChanged;
  Tabs.OnMiddleClick := @TabMiddleClick;
  Tabs.AddTab('Untitled');

  { line numbers, and the first document's editor; more editors are made
    by NewDoc at the same place, and only the current one is shown }
  Gutter := TGutter.Create(Self, 0, 58, 36, 487);
  Gutter.Anchors := [akLeft, akTop, akBottom];
  Edit1 := TEditor.Create(Self, id_Edit1, 36, 58, 614, 487);   { down to the status bar }
  Edit1.Anchors := [akLeft, akTop, akRight, akBottom];
  Edit1.OnPainted := @EditorPainted;
  Edit1.PopupMenu := EditMenu;
  Docs[0] := Edit1;
  DocCount := 1;
  LoadSettings;                      { font, theme, window place }

  { recolor shortly after typing or scrolling }
  LastTop := -1;
  HLTimer := TTimer.Create(Self, 150);
  HLTimer.OnTimer := @HighlightTick;
end;

destructor TMyWindow.Destroy;
var
  M1, M2: TPopupMenu;
begin
  M1 := EditMenu;                    { the windows only point to them }
  M2 := TabMenu;
  inherited Destroy;
  M1.Free;
  M2.Free;
  if StatText <> nil then
    FreeMem(StatText);
end;

procedure TMyWindow.SetupWindow;
var
  Args: PPWideChar;
  Count, I: Integer;
begin
  inherited SetupWindow;            { creates all the controls }
  RestorePlacement;
  FindMsg := RegisterWindowMessage('commdlg_FindReplace');
  ApplyTheme(ThemeIndex);
  DragAcceptFiles(HWindow, True);
  UpdateCaption;
  UpdateSaveButton;
  { file names on the command line (also "Open with..."), one tab each }
  Count := 0;
  Args := OwCommandLineToArgv(OwGetCommandLine, Count);
  if Args <> nil then
  begin
    for I := 1 to Count - 1 do
      OpenPath(Args[I]);
    LocalFree(HLOCAL(Args));
  end;
  FocusEditor;
  UpdateStatus;
end;

{ ---------------- TMyWindow: documents and tabs ---------------- }

function TMyWindow.CurrentDoc: Integer;
begin
  Result := DocCount - 1;
  while (Result >= 0) and (Docs[Result] <> Edit1) do
    Dec(Result);
end;

function TMyWindow.FindDoc(Name: PWideChar): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to DocCount - 1 do
    if (Docs[I].FileName[0] <> #0) and
       (OwLstrCmpi(@Docs[I].FileName[0], Name) = 0) then
      Result := I;
end;

{ "name" or "name *" when it has unsaved changes }
procedure TMyWindow.UpdateTabTitle(I: Integer);
var
  Buf: array[0..MAX_PATH + 8] of WideChar;
begin
  if (I < 0) or (I >= DocCount) then
    Exit;
  DocName(Docs[I], Buf, Length(Buf));
  Docs[I].ShownModified := Docs[I].IsModified;
  if Docs[I].ShownModified then
    WCatA(Buf, ' *', Length(Buf));
  Tabs.SetTabTextW(I, Buf);
end;

{ a RichEdit can show itself again after a redraw pause: keep only the
  current document visible }
procedure TMyWindow.HideOtherDocs;
var
  I: Integer;
begin
  for I := 0 to DocCount - 1 do
    if (Docs[I] <> Edit1) and IsWindowVisible(Docs[I].HWindow) then
      Docs[I].Show(SW_HIDE);
end;

{ a new, hidden editor with the current font and theme, at the place of
  the current one, and its tab }
function TMyWindow.NewDoc: TEditor;
var
  R: TRect;
begin
  Result := nil;
  if DocCount > High(Docs) then
  begin
    MessageBox(HWindow, 'Too many open files.', AppName, MB_OK or MB_ICONWARNING);
    Exit;
  end;
  Result := TEditor.Create(Self, id_Edit1, 0, 0, 0, 0);
  Result.Attr.Style := Result.Attr.Style and not DWORD(WS_VISIBLE);
  Result.Anchors := [akLeft, akTop, akRight, akBottom];
  Result.FontSize := Edit1.FontSize;
  Result.IsBold := Edit1.IsBold;
  Result.FaceW := Edit1.FaceW;
  Result.OnPainted := @EditorPainted;
  Result.PopupMenu := EditMenu;
  if not Result.CreateWnd then
  begin
    Result.Free;
    Result := nil;
    Exit;
  end;
  GetWindowRect(Edit1.HWindow, @R);           { screen -> our client area }
  MapWindowPoints(0, HWindow, @R, 2);
  Result.SetBounds(R.Left, R.Top, R.Right - R.Left, R.Bottom - R.Top);
  Result.SetColors(BkColor, CurColors);
  Docs[DocCount] := Result;
  Inc(DocCount);
  Tabs.AddTab('Untitled');
  HideOtherDocs;
end;

{ show document I: its editor, tab, caption, status and toolbar state }
procedure TMyWindow.ActivateDoc(I: Integer);
begin
  if (I < 0) or (I >= DocCount) then
    Exit;
  if Docs[I] <> Edit1 then
  begin
    Docs[I].Show(SW_SHOW);                  { first show, then hide: no flash }
    Edit1.Show(SW_HIDE);
    Edit1 := Docs[I];
  end;
  Tabs.TabIndex := I;
  StatValid := False;
  Dirty := True;                             { recolor what is on screen }
  LastTop := -1;
  ScrollPending := False;
  SyncHighlightButton;
  UpdateCaption;
  UpdateSaveButton;
  if Gutter.HWindow <> 0 then
    InvalidateRect(Gutter.HWindow, nil, False);
  FocusEditor;
end;

{ close document I, asking to save it first if it changed; the last
  document is not closed but emptied, as in a new program }
function TMyWindow.CloseDoc(I: Integer): Boolean;
var
  E: TEditor;
  J, Next: Integer;
begin
  Result := False;
  if (I < 0) or (I >= DocCount) then
    Exit;
  E := Docs[I];
  if E.IsModified then
  begin
    ActivateDoc(I);
    if not ConfirmSave then
      Exit;
  end;
  Result := True;
  if DocCount = 1 then
  begin
    E.SetText('');
    E.ClearModify;
    E.FileName[0] := #0;
    E.Encoding := encUtf8;
    E.SetHighlight(False);
    ActivateDoc(0);
    Exit;
  end;
  for J := I to DocCount - 2 do
    Docs[J] := Docs[J + 1];
  Dec(DocCount);
  Tabs.DeleteTab(I);
  if E = Edit1 then
  begin                                      { show a neighbour instead }
    Next := I;
    if Next >= DocCount then
      Next := DocCount - 1;
    ActivateDoc(Next);
  end
  else
    Tabs.TabIndex := CurrentDoc;
  E.Free;
end;

{ open a file in a tab: its own tab if it is open already, the current
  tab if that is an empty Untitled one, else a new tab }
procedure TMyWindow.OpenPath(Name: PWideChar);
var
  I: Integer;
begin
  I := FindDoc(Name);
  if I >= 0 then
  begin
    ActivateDoc(I);
    Exit;
  end;
  if (Edit1.FileName[0] = #0) and not Edit1.IsModified and
     (Edit1.TextLength = 0) then
    LoadFile(Name)
  else if NewDoc <> nil then
  begin
    ActivateDoc(DocCount - 1);
    if not LoadFile(Name) then
      CloseDoc(DocCount - 1);
  end;
end;

procedure TMyWindow.TabChanged(Sender: TObject);
begin
  ActivateDoc(Tabs.TabIndex);
end;

procedure TMyWindow.TabMiddleClick(Sender: TObject; Index: Integer);
begin
  CloseDoc(Index);
end;

{ just before the text's menu opens: only what can be done is enabled }
procedure TMyWindow.EditMenuPopup(Sender: TObject);
var
  S, E: Integer;
begin
  Edit1.GetSelection(S, E);
  EditMenu.Enable(cm_Cut, E > S);
  EditMenu.Enable(cm_Copy, E > S);
  EditMenu.Enable(cm_Delete, E > S);
  EditMenu.Enable(cm_Undo, SendMessage(Edit1.HWindow, EM_CANUNDO, 0, 0) <> 0);
  EditMenu.Enable(cm_Redo, SendMessage(Edit1.HWindow, EM_CANREDO, 0, 0) <> 0);
  EditMenu.Enable(cm_Paste, SendMessage(Edit1.HWindow, EM_CANPASTE, 0, 0) <> 0);
end;

{ a right click on a tab first makes that tab the current one, so the
  menu's commands act on it }
procedure TMyWindow.TabMenuPopup(Sender: TObject);
var
  P: TPoint;
  I: Integer;
begin
  OwGetCursorPos(P);
  OwScreenToClient(Tabs.HWindow, P);
  I := Tabs.TabAt(P.X, P.Y);
  if (I >= 0) and (Docs[I] <> Edit1) then
    ActivateDoc(I);
  TabMenu.Enable(cm_CloseOthers, DocCount > 1);
  TabMenu.Enable(cm_SaveFile, Edit1.IsModified or (Edit1.FileName[0] = #0));
end;

{ close every tab but the current one (asking about changed files);
  Cancel stops }
procedure TMyWindow.CmCloseOthers(var Msg: TMessage);
var
  Keep: TEditor;
  I: Integer;
begin
  Keep := Edit1;
  I := DocCount - 1;
  while I >= 0 do
  begin
    if (I < DocCount) and (Docs[I] <> Keep) then
      if not CloseDoc(I) then
        Break;
    Dec(I);
  end;
  for I := 0 to DocCount - 1 do
    if Docs[I] = Keep then
      ActivateDoc(I);
end;

{ ---------------- TMyWindow: look ---------------- }

procedure TMyWindow.SetTheme(Bk: COLORREF; const Syn: TSyntaxColors);
var
  I: Integer;
begin
  BkColor := Bk;
  FgColor := Syn.Text;
  CurColors := Syn;
  for I := 0 to DocCount - 1 do
    Docs[I].SetColors(Bk, Syn);          { the RichEdit colors itself }
  HideOtherDocs;
  if Gutter.HWindow <> 0 then
    InvalidateRect(Gutter.HWindow, nil, False);
end;

{ recolor when the text changed or the view scrolled }
procedure TMyWindow.HighlightTick(Sender: TTimer);
var
  Top: Integer;
begin
  if (GetKeyState(VK_CAPITAL) and 1 <> 0) <> CapsOn then
    UpdateStatus;
  if not Edit1.Highlight or (GetCapture = Edit1.HWindow) then
    Exit;                                { not while selecting with the mouse }
  Top := SendMessage(Edit1.HWindow, EM_GETFIRSTVISIBLELINE, 0, 0);
  if Top <> LastTop then
  begin                                  { still scrolling: wait }
    LastTop := Top;
    ScrollPending := True;
    Exit;
  end;
  if Dirty or ScrollPending then
  begin
    Dirty := False;
    ScrollPending := False;
    Edit1.Rehighlight;
  end;
end;

{ caption: "NothingPad - C:\path\file.txt  [UTF-8]" }
procedure TMyWindow.UpdateCaption;
const
  Size = MAX_PATH + 48;
var
  Buf: array[0..Size - 1] of WideChar;
begin
  Buf[0] := #0;
  WCatA(Buf, AppName + ' - ', Size);
  if Edit1.FileName[0] = #0 then
    WCatA(Buf, 'Untitled', Size)
  else
    WCat(Buf, Edit1.FileName, Size);
  WCatA(Buf, '  [', Size);
  WCatA(Buf, EncodingNames[Edit1.Encoding], Size);
  WCatA(Buf, ']', Size);
  SetTextW(Buf);
  StatValid := False;
  UpdateStatus;
  UpdateTabTitle(CurrentDoc);
end;

procedure TMyWindow.UpdateSaveButton;
begin
  Bar.Enable(cm_SaveFile, Edit1.IsModified);
  if Edit1.IsModified <> Edit1.ShownModified then
    UpdateTabTitle(CurrentDoc);        { "*" on or off }
end;

{ status bar: Ln, Col of the caret; lines and characters of the text
  (counted again only after a change); encoding; INS/OVR; CAPS }
procedure TMyWindow.UpdateStatus;

  function IsLowSurrogate(C: WideChar): Boolean;  { 2nd half of one character }
  begin
    Result := (C >= #$DC00) and (C <= #$DFFF);
  end;

var
  S, E, I, Line, LineStart, Col: Integer;
  T: ShortString;
begin
  if (Status = nil) or (Status.HWindow = 0) then
    Exit;
  EnsureStats;

  Edit1.GetSelection(S, E);
  if E > StatLen then E := StatLen;
  Line := 1;
  LineStart := 0;
  for I := 0 to E - 1 do
    if StatText[I] = #13 then
    begin
      Inc(Line);
      LineStart := I + 1;
    end;
  Col := 1;
  for I := LineStart to E - 1 do
    if not IsLowSurrogate(StatText[I]) then
      Inc(Col);

  T := '  Ln ' + IntStr(Line) + ', Col ' + IntStr(Col);
  if E > S then
    T := T + '   (' + IntStr(E - S) + ' selected)';
  T := T + #0;
  Status.SetPartText(0, @T[1]);
  T := IntStr(StatLines) + ' lines'#0;
  Status.SetPartText(1, @T[1]);
  T := IntStr(StatChars) + ' characters'#0;
  Status.SetPartText(2, @T[1]);
  Status.SetPartText(3, EncodingNames[Edit1.Encoding]);
  if Edit1.Overwrite then
    Status.SetPartText(4, 'OVR')
  else
    Status.SetPartText(4, 'INS');
  CapsOn := GetKeyState(VK_CAPITAL) and 1 <> 0;
  if CapsOn then
    Status.SetPartText(5, 'CAPS')
  else
    Status.SetPartText(5, '');
  if Gutter.HWindow <> 0 then
    InvalidateRect(Gutter.HWindow, nil, False);   { the caret's line number }
  UpdateEditButtons;
end;

{ a copy of the text with the line and character counts, taken again
  only after a change }
procedure TMyWindow.EnsureStats;
var
  I: Integer;
begin
  if StatValid then
    Exit;
  if StatText <> nil then
    FreeMem(StatText);
  StatText := Edit1.GetAllText(False, StatLen);   { line ends are one #13 }
  StatLines := 1;
  StatChars := 0;
  for I := 0 to StatLen - 1 do
    if StatText[I] = #13 then
      Inc(StatLines)
    else if (StatText[I] < #$DC00) or (StatText[I] > #$DFFF) then
      Inc(StatChars);                      { not the 2nd half of a pair }
  StatValid := True;
end;

{ a mix of two colors, Percent of A }
function Blend(A, B: COLORREF; Percent: Integer): COLORREF;
begin
  Result := RGB(
    ((A and $FF) * Percent + (B and $FF) * (100 - Percent)) div 100,
    (((A shr 8) and $FF) * Percent + ((B shr 8) and $FF) * (100 - Percent)) div 100,
    (((A shr 16) and $FF) * Percent + ((B shr 16) and $FF) * (100 - Percent)) div 100);
end;

{ Number each text line at the height of its first row on screen; rows
  of a wrapped line get no number. Drawn off screen, then copied in one
  go, so it doesn't flicker while scrolling. }
procedure TMyWindow.PaintGutter(DC: HDC);
const
  MaxRows = 500;
var
  R, NR: TRect;
  Mem: HDC;
  Bmp, OldBmp: HBITMAP;
  Brush: HBRUSH;
  F, OldF: HFONT;
  Pt, Pt2: TPoint;
  First, Row, Idx, NextIdx, I, Line, CaretLine, LineH, H, S, E, Stop: Integer;
  Bk, NumColor: COLORREF;
  T: ShortString;
begin
  GetClientRect(Gutter.HWindow, @R);
  if (R.Right <= 0) or (R.Bottom <= 0) then
    Exit;
  Mem := CreateCompatibleDC(DC);
  Bmp := CreateCompatibleBitmap(DC, R.Right, R.Bottom);
  OldBmp := SelectObject(Mem, Bmp);
  Bk := Blend(BkColor, FgColor, 93);
  NumColor := Blend(BkColor, FgColor, 50);
  Brush := CreateSolidBrush(Bk);
  FillRect(Mem, R, Brush);
  DeleteObject(Brush);
  NR := R;                                 { a thin line next to the text }
  NR.Left := R.Right - 1;
  Brush := CreateSolidBrush(Blend(BkColor, FgColor, 80));
  FillRect(Mem, NR, Brush);
  DeleteObject(Brush);

  if Edit1.HWindow <> 0 then
  begin
    EnsureStats;
    First := SendMessage(Edit1.HWindow, EM_GETFIRSTVISIBLELINE, 0, 0);
    Idx := SendMessage(Edit1.HWindow, EM_LINEINDEX, First, 0);
    { the height of one row: from the editor, or its font size }
    LineH := 0;
    NextIdx := SendMessage(Edit1.HWindow, EM_LINEINDEX, First + 1, 0);
    if (Idx >= 0) and (NextIdx > Idx) then
    begin
      SendMessage(Edit1.HWindow, EM_POSFROMCHAR, WPARAM(@Pt), Idx);
      SendMessage(Edit1.HWindow, EM_POSFROMCHAR, WPARAM(@Pt2), NextIdx);
      LineH := Pt2.Y - Pt.Y;
    end;
    if LineH <= 0 then
      LineH := Scale(Edit1.FontSize);
    H := LineH * 7 div 10;                  { digits a bit smaller than the text }
    if H > Scale(15) then H := Scale(15);
    if H < 6 then H := 6;
    F := CreateFont(-H, 0, 0, 0, FW_NORMAL, 0, 0, 0, DEFAULT_CHARSET,
      OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS, 5 { ClearType }, 0, 'Segoe UI');
    OldF := SelectObject(Mem, F);
    SetBkMode(Mem, TRANSPARENT);

    { the caret's line, and the line of the first row on screen }
    Edit1.GetSelection(S, E);
    Stop := E;
    if Idx > Stop then Stop := Idx;
    if Stop > StatLen then Stop := StatLen;
    Line := 1;
    CaretLine := 1;
    for I := 0 to Stop - 1 do
      if StatText[I] = #13 then
      begin
        if I < Idx then Inc(Line);
        if I < E then Inc(CaretLine);
      end;

    Row := First;
    while (Idx >= 0) and (Row - First < MaxRows) do
    begin
      SendMessage(Edit1.HWindow, EM_POSFROMCHAR, WPARAM(@Pt), Idx);
      MapWindowPoints(Edit1.HWindow, Gutter.HWindow, @Pt, 1);
      if Pt.Y >= R.Bottom then
        Break;
      if (Idx = 0) or ((Idx <= StatLen) and (StatText[Idx - 1] = #13)) then
      begin                                { first row of a line: number it }
        if Line = CaretLine then
          SetTextColor(Mem, FgColor)
        else
          SetTextColor(Mem, NumColor);
        T := IntStr(Line) + #0;
        NR.Left := 0;
        NR.Top := Pt.Y;
        NR.Right := R.Right - Scale(6);
        NR.Bottom := Pt.Y + LineH;
        DrawText(Mem, @T[1], -1, @NR, DT_RIGHT or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX);
      end;
      NextIdx := SendMessage(Edit1.HWindow, EM_LINEINDEX, Row + 1, 0);
      if NextIdx <= Idx then
        Break;
      I := Idx;
      while (I < NextIdx) and (I < StatLen) do
      begin
        if StatText[I] = #13 then Inc(Line);
        Inc(I);
      end;
      Idx := NextIdx;
      Inc(Row);
    end;
    SelectObject(Mem, OldF);
    DeleteObject(F);
  end;

  BitBlt(DC, 0, 0, R.Right, R.Bottom, Mem, 0, 0, SRCCOPY);
  SelectObject(Mem, OldBmp);
  DeleteObject(Bmp);
  DeleteDC(Mem);
end;

{ the editor repainted (typed, scrolled, resized, new font): renumber now }
procedure TMyWindow.EditorPainted(Sender: TObject);
begin
  if (Sender = Edit1) and (Gutter.HWindow <> 0) then
  begin
    InvalidateRect(Gutter.HWindow, nil, False);
    UpdateWindow(Gutter.HWindow);
  end;
end;

{ ---------------- TGutter ---------------- }

constructor TGutter.Create(AParent: TMyWindow; X, Y, W, H: Integer);
begin
  inherited Create(AParent, nil);
  Main := AParent;
  Attr.X := X;
  Attr.Y := Y;
  Attr.W := W;
  Attr.H := H;
end;

procedure TGutter.Paint(DC: HDC; var PS: TPaintStruct);
begin
  Main.PaintGutter(DC);
end;

{ PaintGutter covers everything: no background erase, no flicker }
procedure TGutter.WMEraseBkgnd(var Msg: TMessage);
begin
  Msg.Result := 1;
end;

{ the toolbar button shows whether syntax colors are on }
procedure TMyWindow.SyncHighlightButton;
begin
  Bar.Check(cm_Highlight, Edit1.Highlight);
end;

procedure TMyWindow.FocusEditor;
begin
  SetFocus(Edit1.HWindow);
end;

{ Owlet moves the anchored controls itself; a new size also re-wraps the
  text, so the lines on screen are recolored }
procedure TMyWindow.WMSize(var Msg: TMessage);
begin
  Dirty := True;
  DefaultHandler(Msg);
end;

procedure TMyWindow.WMSetFocus(var Msg: TMessage);
begin
  if Edit1.HWindow <> 0 then
    FocusEditor;
end;

procedure TMyWindow.UMCaretMoved(var Msg: TMessage);
begin
  UpdateStatus;
end;

procedure TMyWindow.IdEdit1(var Msg: TMessage);
begin
  { changes made by the coloring itself don't count }
  if (HiWord(Msg.WParam) = EN_CHANGE) and not Edit1.Busy then
  begin
    Dirty := True;
    StatValid := False;
    if Gutter.HWindow <> 0 then
      InvalidateRect(Gutter.HWindow, nil, False);
    UpdateSaveButton;
    UpdateEditButtons;
  end;
end;

procedure TMyWindow.WMInitMenuPopup(var Msg: TMessage);
var
  I: Integer;
  Buf: array[0..MAX_PATH + 16] of WideChar;
  Name: array[0..MAX_PATH + 4] of WideChar;
  N: ShortString;
begin
  if HMENU(Msg.WParam) = WinMenu then
  begin                                { the open files, numbered }
    while GetMenuItemCount(WinMenu) > 3 do
      DeleteMenu(WinMenu, 3, MF_BYPOSITION);
    for I := 0 to DocCount - 1 do
    begin
      Buf[0] := #0;
      if I < 9 then
        WCatA(Buf, '&', Length(Buf));
      N := IntStr(I + 1) + ' '#0;
      WCatA(Buf, @N[1], Length(Buf));
      DocName(Docs[I], Name, Length(Name));
      WCat(Buf, Name, Length(Buf));
      AppendMenuW(WinMenu, MF_STRING, cm_Window0 + I, Buf);
      if Docs[I] = Edit1 then
        CheckMenuItem(WinMenu, cm_Window0 + I, MF_BYCOMMAND or MF_CHECKED);
    end;
  end
  else if HMENU(Msg.WParam) = EncMenu then
    CheckMenuRadioItem(EncMenu, cm_EncAnsi, cm_EncUtf16,
      cm_EncAnsi + Ord(Edit1.Encoding), MF_BYCOMMAND)
  else if HMENU(Msg.WParam) = ViewMenu then
  begin
    if Edit1.Highlight then
      CheckMenuItem(ViewMenu, cm_Highlight, MF_BYCOMMAND or MF_CHECKED)
    else
      CheckMenuItem(ViewMenu, cm_Highlight, MF_BYCOMMAND or MF_UNCHECKED);
  end;
end;

{ changing the encoding counts as a change, so Save is enabled }
procedure TMyWindow.SetEncoding(E: TTextEncoding);
begin
  if E = Edit1.Encoding then
    Exit;
  Edit1.Encoding := E;
  SendMessage(Edit1.HWindow, EM_SETMODIFY, 1, 0);
  UpdateSaveButton;
  UpdateCaption;
end;

{ ---------------- TMyWindow: files ---------------- }

{ True = go ahead (saved or discarded), False = cancel }
function TMyWindow.ConfirmSave: Boolean;
var
  Name: array[0..MAX_PATH + 4] of WideChar;
  Buf: array[0..MAX_PATH + 64] of WideChar;
begin
  Result := True;
  if not Edit1.IsModified then
    Exit;
  DocName(Edit1, Name, Length(Name));
  Buf[0] := #0;
  WCatA(Buf, 'Save the changes to "', Length(Buf));
  WCat(Buf, Name, Length(Buf));
  WCatA(Buf, '"?', Length(Buf));
  case AppMessage(HWindow, Buf, MB_YESNOCANCEL or MB_ICONQUESTION) of
    IDYES:    Result := SaveFile;
    IDCANCEL: Result := False;
  end;
end;

function TMyWindow.FileDialog(Save: Boolean; Buf: PWideChar): Boolean;
var
  OFN: TOFNW;
  FilterW: array[0..255] of WideChar;
  TitleW: array[0..31] of WideChar;
  I: Integer;
begin
  { the filter list has #0 separators: copy it character by character }
  I := 0;
  repeat
    FilterW[I] := WideChar(Ord(Filters[I]));
    Inc(I);
  until ((Filters[I - 1] = #0) and (Filters[I] = #0)) or (I >= High(FilterW));
  FilterW[I] := #0;

  TitleW[0] := #0;
  if Save then
    WCatA(TitleW, 'Save file as', 32)
  else
    WCatA(TitleW, 'Open a file', 32);

  FillChar(OFN, SizeOf(OFN), 0);
  OFN.lStructSize := SizeOf(OFN);
  OFN.hwndOwner := HWindow;
  OFN.lpstrFilter := FilterW;
  OFN.nFilterIndex := 1;
  OFN.lpstrFile := Buf;
  OFN.nMaxFile := MAX_PATH;
  OFN.lpstrTitle := TitleW;
  if Save then
  begin
    OFN.Flags := OFN_OVERWRITEPROMPT or OFN_PATHMUSTEXIST or
      OFN_HIDEREADONLY or OFN_NOCHANGEDIR;
    Result := OwGetSaveFileName(OFN);
  end
  else
  begin
    OFN.Flags := OFN_FILEMUSTEXIST or OFN_HIDEREADONLY or OFN_NOCHANGEDIR;
    Result := OwGetOpenFileName(OFN);
  end;
end;

function TMyWindow.LoadFile(Name: PWideChar): Boolean;
var
  H: THandle;
  Size, Got: DWORD;
  Raw, Src: PChar;
  W, Buf, D: PWideChar;
  N, SrcLen, Len, I, Extra: Integer;
  CP: UINT;
  Enc: TTextEncoding;
begin
  Result := False;
  H := OwCreateFile(Name, GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING,
    FILE_ATTRIBUTE_NORMAL, 0);
  if H = INVALID_HANDLE_VALUE then
  begin
    MessageBox(HWindow, 'Cannot open the file.', AppName, MB_OK or MB_ICONERROR);
    Exit;
  end;
  Size := GetFileSize(H, nil);
  GetMem(Raw, Size + 2);
  Got := 0;
  ReadFile(H, Raw^, Size, Got, nil);
  CloseHandle(H);
  N := Integer(Got);
  Raw[N] := #0;
  Raw[N + 1] := #0;

  { decode to UTF-16 }
  if (N >= 2) and (Byte(Raw[0]) = $FF) and (Byte(Raw[1]) = $FE) or
     (N >= 2) and (Byte(Raw[0]) = $FE) and (Byte(Raw[1]) = $FF) then
  begin
    Enc := encUtf16;
    Len := (N - 2) div 2;
    GetMem(W, (Len + 1) * SizeOf(WideChar));
    Move(Raw[2], W^, Len * SizeOf(WideChar));
    if Byte(Raw[0]) = $FE then            { big-endian: swap the bytes }
      for I := 0 to Len - 1 do
        W[I] := WideChar(Swap(Word(W[I])));
    W[Len] := #0;
  end
  else
  begin
    Src := Raw;
    SrcLen := N;
    if (N >= 3) and (Byte(Raw[0]) = $EF) and (Byte(Raw[1]) = $BB) and
       (Byte(Raw[2]) = $BF) then
    begin
      Enc := encUtf8Bom;
      Inc(Src, 3);
      Dec(SrcLen, 3);
      CP := CP_UTF8;
    end
    else if IsUtf8(Src, SrcLen) then
    begin
      Enc := encUtf8;
      CP := CP_UTF8;
    end
    else
    begin
      Enc := encAnsi;                      { e.g. Greek Windows-1253 }
      CP := CP_ACP;
    end;
    Len := 0;
    if SrcLen > 0 then
      Len := MultiByteToWideChar(CP, 0, Src, SrcLen, nil, 0);
    GetMem(W, (Len + 1) * SizeOf(WideChar));
    if Len > 0 then
      MultiByteToWideChar(CP, 0, Src, SrcLen, W, Len);
    W[Len] := #0;
  end;
  FreeMem(Raw);

  { the edit control needs CRLF: convert lone LF (Unix files) }
  Extra := 0;
  for I := 0 to Len - 1 do
    if (W[I] = #10) and ((I = 0) or (W[I - 1] <> #13)) then
      Inc(Extra);
  if Extra > 0 then
  begin
    GetMem(Buf, (Len + Extra + 1) * SizeOf(WideChar));
    D := Buf;
    for I := 0 to Len - 1 do
    begin
      if (W[I] = #10) and ((I = 0) or (W[I - 1] <> #13)) then
      begin
        D^ := #13;
        Inc(D);
      end;
      D^ := W[I];
      Inc(D);
    end;
    D^ := #0;
    FreeMem(W);
    W := Buf;
  end;

  Edit1.SetAllText(W);
  FreeMem(W);
  Edit1.ClearModify;
  Edit1.Encoding := Enc;
  { Pascal files get syntax colors; others plain text }
  Edit1.SetHighlight(IsPascalFileName(Name));
  SyncHighlightButton;
  Dirty := True;
  if Name <> PWideChar(@Edit1.FileName[0]) then
  begin
    Edit1.FileName[0] := #0;
    WCat(Edit1.FileName, Name, Length(Edit1.FileName));
  end;
  UpdateCaption;
  UpdateSaveButton;
  UpdateStatus;
  Result := True;
end;

function TMyWindow.SaveTo(Name: PWideChar): Boolean;
var
  H: THandle;
  Len, N, Pre: Integer;
  W: PWideChar;
  Bytes: PChar;
  UsedDef: BOOL;
  Written: DWORD;
begin
  Result := False;
  W := Edit1.GetAllText(True, Len);       { with CR LF line breaks }

  { encode }
  case Edit1.Encoding of
    encUtf16:
      begin
        N := 2 + Len * SizeOf(WideChar);
        GetMem(Bytes, N);
        Bytes[0] := #$FF;
        Bytes[1] := #$FE;
        Move(W^, Bytes[2], Len * SizeOf(WideChar));
      end;
    encAnsi:
      begin
        UsedDef := False;
        N := 0;
        if Len > 0 then
          N := WideCharToMultiByte(CP_ACP, 0, W, Len, nil, 0, nil, @UsedDef);
        if UsedDef and (MessageBox(HWindow,
             'Some characters cannot be saved as ANSI and will become "?".'#13#10 +
             'Save anyway? (Choose Encoding > UTF-8 to keep them.)',
             AppName, MB_YESNO or MB_ICONWARNING) <> IDYES) then
        begin
          FreeMem(W);
          Exit;
        end;
        GetMem(Bytes, N + 1);
        if N > 0 then
          WideCharToMultiByte(CP_ACP, 0, W, Len, Bytes, N, nil, nil);
      end;
  else { encUtf8, encUtf8Bom }
    if Edit1.Encoding = encUtf8Bom then Pre := 3 else Pre := 0;
    N := 0;
    if Len > 0 then
      N := WideCharToMultiByte(CP_UTF8, 0, W, Len, nil, 0, nil, nil);
    GetMem(Bytes, Pre + N + 1);
    if Pre > 0 then
    begin
      Bytes[0] := #$EF;
      Bytes[1] := #$BB;
      Bytes[2] := #$BF;
    end;
    if N > 0 then
      WideCharToMultiByte(CP_UTF8, 0, W, Len, Bytes + Pre, N, nil, nil);
    Inc(N, Pre);
  end;
  FreeMem(W);

  { write }
  H := OwCreateFile(Name, GENERIC_WRITE, 0, nil, CREATE_ALWAYS,
    FILE_ATTRIBUTE_NORMAL, 0);
  if H <> INVALID_HANDLE_VALUE then
  begin
    Written := 0;
    Result := WriteFile(H, Bytes^, N, Written, nil);
    Result := Result and (Written = DWORD(N));
    CloseHandle(H);
  end;
  FreeMem(Bytes);

  if Result then
  begin
    Edit1.ClearModify;
    UpdateSaveButton;
  end
  else
    MessageBox(HWindow, 'Cannot save the file.', AppName, MB_OK or MB_ICONERROR);
end;

function TMyWindow.SaveFile: Boolean;
begin
  if Edit1.FileName[0] = #0 then
    Result := SaveFileAs
  else
    Result := SaveTo(Edit1.FileName);
end;

function TMyWindow.SaveFileAs: Boolean;
var
  Buf: TPathBufW;
begin
  Buf[0] := #0;
  WCat(Buf, Edit1.FileName, Length(Buf));
  Result := FileDialog(True, Buf) and SaveTo(Buf);
  if Result then
  begin
    Edit1.FileName[0] := #0;
    WCat(Edit1.FileName, Buf, Length(Edit1.FileName));
    UpdateCaption;
    if IsPascalFileName(Edit1.FileName) then   { saved as .pas: turn colors on }
    begin
      Edit1.SetHighlight(True);
      SyncHighlightButton;
      Dirty := True;
    end;
  end;
end;

{ New: an empty Untitled document in a new tab }
procedure TMyWindow.NewFile;
begin
  if NewDoc <> nil then
    ActivateDoc(DocCount - 1);
end;

procedure TMyWindow.OpenFile;
var
  Buf: TPathBufW;
begin
  Buf[0] := #0;
  if FileDialog(False, Buf) then
    OpenPath(Buf);
  FocusEditor;
end;

{ closing the program: ask about every changed file, showing each }
function TMyWindow.CanClose: Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := DocCount - 1 downto 0 do
    if Docs[I].IsModified then
    begin
      ActivateDoc(I);
      if not ConfirmSave then
        Exit;
    end;
  SaveSettings;
  Result := True;
end;

{ every dropped file opens in a tab }
procedure TMyWindow.WMDropFiles(var Msg: TMessage);
var
  Buf: TPathBufW;
  I, N: Integer;
begin
  N := DragQueryFileW(HDROP(Msg.WParam), $FFFFFFFF, nil, 0);
  for I := 0 to N - 1 do
    if DragQueryFileW(HDROP(Msg.WParam), I, Buf, Length(Buf)) > 0 then
      OpenPath(Buf);
  DragFinish(HDROP(Msg.WParam));
end;

{ ---------------- TMyWindow: search ---------------- }

{ The Find and Replace dialogs stay open beside the text. They report
  through a registered message, so it arrives here, not at a message
  method. }
procedure TMyWindow.DefaultHandler(var Message);
begin
  if (FindMsg <> 0) and (TMessage(Message).Msg = FindMsg) then
    FindReplaceMsg(TMessage(Message))
  else if (TMessage(Message).Msg >= cm_First + cm_Window0) and
          (TMessage(Message).Msg < cm_First + cm_Window0 + MaxDocs) then
    ActivateDoc(Integer(TMessage(Message).Msg) - cm_First - cm_Window0)
  else
    inherited DefaultHandler(Message);
end;

procedure TMyWindow.OpenFindDialog(Replace: Boolean);
var
  S, E, I: Integer;
  Text: PWideChar;
  Len: Integer;
begin
  if FindWnd <> 0 then
  begin
    if FindIsReplace = Replace then
    begin
      SetFocus(FindWnd);
      Exit;
    end;
    DestroyWindow(FindWnd);           { Find open, Replace wanted, or back }
    FindWnd := 0;
  end;
  { a short selection on one line becomes the text to find }
  Edit1.GetSelection(S, E);
  if (E > S) and (E - S < High(FindWhat)) then
  begin
    Text := Edit1.GetAllText(False, Len);
    I := S;
    while (I < E) and (I < Len) and (Text[I] <> #13) do
      Inc(I);
    if I = E then
    begin
      Move(Text[S], FindWhat[0], (E - S) * SizeOf(WideChar));
      FindWhat[E - S] := #0;
    end;
    FreeMem(Text);
  end;
  FillChar(FR, SizeOf(FR), 0);
  FR.lStructSize := SizeOf(FR);
  FR.hwndOwner := HWindow;
  FR.Flags := FindFlags;
  FR.lpstrFindWhat := @FindWhat[0];
  FR.wFindWhatLen := Length(FindWhat);
  FR.lpstrReplaceWith := @ReplaceWith[0];
  FR.wReplaceWithLen := Length(ReplaceWith);
  if Replace then
    FindWnd := OwReplaceText(FR)
  else
    FindWnd := OwFindText(FR);
  FindIsReplace := Replace;
  App.ModelessWnd := FindWnd;         { Tab, Enter and Esc work in it }
end;

procedure TMyWindow.FindReplaceMsg(var Msg: TMessage);
begin
  FindFlags := FR.Flags and (FR_DOWN or FR_MATCHCASE or FR_WHOLEWORD);
  if FR.Flags and FR_DIALOGTERM <> 0 then
  begin                               { the dialog is closing }
    FindWnd := 0;
    App.ModelessWnd := 0;
    Exit;
  end;
  if FR.Flags and FR_FINDNEXT <> 0 then
    { the Replace dialog has no Up/Down: it always searches down }
    FindNext(FindIsReplace or (FR.Flags and FR_DOWN <> 0))
  else if FR.Flags and FR_REPLACE <> 0 then
    ReplaceOne
  else if FR.Flags and FR_REPLACEALL <> 0 then
    ReplaceAll;
end;

{ the text and the pattern, both in lower case unless Match case is on }
function TMyWindow.PrepareSearch(out Text: PWideChar; out Len: Integer;
  Pat: PWideChar; out PatLen: Integer): Boolean;
begin
  Text := nil;
  Len := 0;
  PatLen := WLen(FindWhat);
  Result := PatLen > 0;
  if not Result then
    Exit;
  Move(FindWhat[0], Pat^, (PatLen + 1) * SizeOf(WideChar));
  Text := Edit1.GetAllText(False, Len);   { positions match the selection }
  if FindFlags and FR_MATCHCASE = 0 then
  begin
    OwCharLowerBuff(Text, Len);
    OwCharLowerBuff(Pat, PatLen);
  end;
end;

{ does the pattern stand at P (and, for Whole word, alone)? }
function MatchAt(Text: PWideChar; Len, P: Integer; Pat: PWideChar;
  PatLen: Integer; Whole: Boolean): Boolean;
var
  I: Integer;
begin
  Result := False;
  if (P < 0) or (P + PatLen > Len) then
    Exit;
  for I := 0 to PatLen - 1 do
    if Text[P + I] <> Pat[I] then
      Exit;
  if Whole then
  begin
    if (P > 0) and (OwIsCharAlphaNumeric(Text[P - 1]) or (Text[P - 1] = '_')) then
      Exit;
    if (P + PatLen < Len) and
       (OwIsCharAlphaNumeric(Text[P + PatLen]) or (Text[P + PatLen] = '_')) then
      Exit;
  end;
  Result := True;
end;

procedure TMyWindow.NotFound;
var
  Msg: array[0..600] of WideChar;
  Owner: HWND;
begin
  Msg[0] := #0;
  WCatA(Msg, 'Cannot find "', Length(Msg));
  WCat(Msg, FindWhat, Length(Msg));
  WCatA(Msg, '"', Length(Msg));
  Owner := FindWnd;
  if Owner = 0 then Owner := HWindow;
  AppMessage(Owner, Msg, MB_OK or MB_ICONINFORMATION);
end;

{ select the next match after the selection (Down) or before it }
function TMyWindow.FindNext(Down: Boolean): Boolean;
var
  Pat: array[0..511] of WideChar;
  Text: PWideChar;
  Len, PatLen, S, E, P: Integer;
  Whole: Boolean;
begin
  Result := False;
  if not PrepareSearch(Text, Len, @Pat[0], PatLen) then
  begin
    OpenFindDialog(False);              { nothing to find yet: ask }
    Exit;
  end;
  Whole := FindFlags and FR_WHOLEWORD <> 0;
  Edit1.GetSelection(S, E);
  if Down then
  begin
    P := E;
    while (P + PatLen <= Len) and not Result do
      if MatchAt(Text, Len, P, @Pat[0], PatLen, Whole) then
        Result := True
      else
        Inc(P);
  end
  else
  begin
    P := S - 1;
    if P > Len - PatLen then P := Len - PatLen;
    while (P >= 0) and not Result do
      if MatchAt(Text, Len, P, @Pat[0], PatLen, Whole) then
        Result := True
      else
        Dec(P);
  end;
  FreeMem(Text);
  if Result then
  begin
    Edit1.SetSelection(P, P + PatLen);
    SendMessage(Edit1.HWindow, EM_SCROLLCARET, 0, 0);
    UpdateStatus;
  end
  else
    NotFound;
end;

{ Replace: if the selection is a match, replace it; then find the next }
procedure TMyWindow.ReplaceOne;
var
  Pat: array[0..511] of WideChar;
  Text: PWideChar;
  Len, PatLen, S, E: Integer;
  IsMatch: Boolean;
begin
  if not PrepareSearch(Text, Len, @Pat[0], PatLen) then
    Exit;
  Edit1.GetSelection(S, E);
  IsMatch := (E - S = PatLen) and
    MatchAt(Text, Len, S, @Pat[0], PatLen, FindFlags and FR_WHOLEWORD <> 0);
  FreeMem(Text);
  if IsMatch then
    SendMessageW(Edit1.HWindow, EM_REPLACESEL, 1, LPARAM(@ReplaceWith[0]));
  FindNext(True);
end;

{ Replace All: find every match first, then replace from the last one
  back, so the positions found stay right. One undo step where the
  RichEdit allows it, and no drawing until the end. }
procedure TMyWindow.ReplaceAll;
var
  Pat: array[0..511] of WideChar;
  Text: PWideChar;
  Pos: PInteger;
  Len, PatLen, P, Count, I: Integer;
  Whole: Boolean;
  T: ShortString;
begin
  if not PrepareSearch(Text, Len, @Pat[0], PatLen) then
    Exit;
  Whole := FindFlags and FR_WHOLEWORD <> 0;
  GetMem(Pos, (Len div PatLen + 1) * SizeOf(Integer));
  Count := 0;
  P := 0;
  while P + PatLen <= Len do
    if MatchAt(Text, Len, P, @Pat[0], PatLen, Whole) then
    begin
      Pos[Count] := P;
      Inc(Count);
      Inc(P, PatLen);
    end
    else
      Inc(P);
  FreeMem(Text);

  if Count = 0 then
    NotFound
  else
  begin
    if Edit1.FDoc <> nil then
      Edit1.FDoc.BeginEditCollection;
    SendMessage(Edit1.HWindow, WM_SETREDRAW, 0, 0);
    for I := Count - 1 downto 0 do
    begin
      Edit1.SetSelection(Pos[I], Pos[I] + PatLen);
      SendMessageW(Edit1.HWindow, EM_REPLACESEL, 1, LPARAM(@ReplaceWith[0]));
    end;
    SendMessage(Edit1.HWindow, WM_SETREDRAW, 1, 0);
    InvalidateRect(Edit1.HWindow, nil, True);
    if Edit1.FDoc <> nil then
      Edit1.FDoc.EndEditCollection;
    UpdateStatus;
    T := '  Replaced ' + IntStr(Count) + #0;   { until the caret moves }
    Status.SetPartText(0, @T[1]);
  end;
  FreeMem(Pos);
end;

{ ---------------- TMyWindow: menu ---------------- }

procedure TMyWindow.CmNew(var Msg: TMessage);    begin NewFile; end;
procedure TMyWindow.CmOpen(var Msg: TMessage);   begin OpenFile; end;
procedure TMyWindow.CmSave(var Msg: TMessage);   begin SaveFile; end;
procedure TMyWindow.CmSaveAs(var Msg: TMessage); begin SaveFileAs; end;

procedure TMyWindow.CmCloseFile(var Msg: TMessage);
begin
  CloseDoc(CurrentDoc);
end;

procedure TMyWindow.CmNextTab(var Msg: TMessage);
begin
  if DocCount > 1 then
    ActivateDoc((CurrentDoc + 1) mod DocCount);
end;

procedure TMyWindow.CmPrevTab(var Msg: TMessage);
begin
  if DocCount > 1 then
    ActivateDoc((CurrentDoc + DocCount - 1) mod DocCount);
end;

{ ---------------- TMyWindow: edit, go to, print ---------------- }

{ the toolbar's Undo, Redo, Cut and Copy only when they can do something }
procedure TMyWindow.UpdateEditButtons;
var
  S, E: Integer;
begin
  Edit1.GetSelection(S, E);
  Bar.Enable(cm_Cut, E > S);
  Bar.Enable(cm_Copy, E > S);
  Bar.Enable(cm_Undo, SendMessage(Edit1.HWindow, EM_CANUNDO, 0, 0) <> 0);
  Bar.Enable(cm_Redo, SendMessage(Edit1.HWindow, EM_CANREDO, 0, 0) <> 0);
end;

procedure TMyWindow.CmUndo(var Msg: TMessage);
begin
  Edit1.Undo;
  FocusEditor;
  UpdateStatus;
end;

procedure TMyWindow.CmRedo(var Msg: TMessage);
begin
  SendMessage(Edit1.HWindow, EM_REDO, 0, 0);
  FocusEditor;
  UpdateStatus;
end;

procedure TMyWindow.CmCut(var Msg: TMessage);
begin
  Edit1.Cut;
  FocusEditor;
  UpdateStatus;
end;

procedure TMyWindow.CmCopy(var Msg: TMessage);
begin
  Edit1.Copy;
  FocusEditor;
end;

procedure TMyWindow.CmPaste(var Msg: TMessage);
begin
  Edit1.PastePlain;
  FocusEditor;
  UpdateStatus;
end;

procedure TMyWindow.CmGoTo(var Msg: TMessage);  begin GoToLine; end;

procedure TMyWindow.CmDelete(var Msg: TMessage);
begin
  Edit1.DeleteSelection;
  FocusEditor;
  UpdateStatus;
end;
procedure TMyWindow.CmPrint(var Msg: TMessage); begin PrintDoc; end;

{ Go to line: asks for a line number (the caret's line to start with)
  and puts the caret at the start of that line }
procedure TMyWindow.GoToLine;
var
  V: array[0..15] of WideChar;
  S, Prompt: ShortString;
  SelS, SelE, N, Code, I, Line, Pos: Integer;
begin
  EnsureStats;
  Edit1.GetSelection(SelS, SelE);
  Line := 1;
  for I := 0 to SelE - 1 do
    if (I < StatLen) and (StatText[I] = #13) then
      Inc(Line);
  S := IntStr(Line);
  for I := 1 to Length(S) do
    V[I - 1] := WideChar(Ord(S[I]));
  V[Length(S)] := #0;
  Prompt := 'Line number (1 - ' + IntStr(StatLines) + '):'#0;
  if not InputBox(Self, 'Go to line', @Prompt[1], V, Length(V)) then
    Exit;
  S := '';
  I := 0;
  while (I < High(V)) and (V[I] <> #0) do
  begin
    if (V[I] >= '0') and (V[I] <= '9') then
      S := S + Chr(Ord(V[I]));
    Inc(I);
  end;
  Val(S, N, Code);
  if (Code <> 0) or (N < 1) then
  begin
    MessageBeep(MB_ICONWARNING);
    Exit;
  end;
  if N > StatLines then
    N := StatLines;
  Pos := 0;
  Line := 1;
  I := 0;
  while (Line < N) and (I < StatLen) do
  begin
    if StatText[I] = #13 then
    begin
      Inc(Line);
      Pos := I + 1;
    end;
    Inc(I);
  end;
  Edit1.SetSelection(Pos, Pos);
  SendMessage(Edit1.HWindow, EM_SCROLLCARET, 0, 0);
  FocusEditor;
  UpdateStatus;
end;

{ Print: the Windows Print dialog, then the RichEdit lays out page after
  page itself (EM_FORMATRANGE). Black on white with the default syntax
  colors on all the text, 1-inch margins, the page number at the bottom.
  "Selection" in the dialog prints only the selected text. }
procedure TMyWindow.PrintDoc;
var
  PD: TOwPrintDlgW;
  DI: TOwDocInfoW;
  Range: TOwFormatRange;
  DC: HDC;
  F, OldF: HFONT;
  R: TRect;
  T: ShortString;
  Name: array[0..MAX_PATH + 4] of WideChar;
  SelS, SelE, First, Last, Next, Prev, Page, Saved: Integer;
  DpiX, DpiY, PW, PH, OffX, OffY: Integer;
  Recolor, Ok: Boolean;
begin
  Edit1.GetSelection(SelS, SelE);
  FillChar(PD, SizeOf(PD), 0);
  PD.lStructSize := SizeOf(PD);
  PD.hwndOwner := HWindow;
  PD.Flags := PD_RETURNDC or PD_NOPAGENUMS or PD_USEDEVMODECOPIESANDCOLLATE;
  if SelE <= SelS then
    PD.Flags := PD.Flags or PD_NOSELECTION;
  PD.nCopies := 1;
  Ok := OwPrintDlg(PD);
  if PD.hDevMode <> 0 then GlobalFree(PD.hDevMode);
  if PD.hDevNames <> 0 then GlobalFree(PD.hDevNames);
  if not Ok or (PD.DC = 0) then
    Exit;
  DC := PD.DC;
  First := 0;
  Last := Edit1.TextLength;
  if PD.Flags and PD_SELECTION <> 0 then
  begin
    First := SelS;
    Last := SelE;
  end;

  { the page in twips (1/1440 inch), from the printer's paper size;
    coordinates start at the printable corner, so the margins are
    measured from the paper's edge minus the unprintable part }
  DpiX := GetDeviceCaps(DC, CAPS_LOGPIXELSX);
  DpiY := GetDeviceCaps(DC, CAPS_LOGPIXELSY);
  PW := GetDeviceCaps(DC, CAPS_PHYSWIDTH);
  PH := GetDeviceCaps(DC, CAPS_PHYSHEIGHT);
  OffX := GetDeviceCaps(DC, CAPS_PHYSOFFX);
  OffY := GetDeviceCaps(DC, CAPS_PHYSOFFY);
  FillChar(Range, SizeOf(Range), 0);
  Range.DC := DC;
  Range.DCTarget := DC;
  Range.rcPage.Right := MulDiv(PW, 1440, DpiX);
  Range.rcPage.Bottom := MulDiv(PH, 1440, DpiY);
  Range.rc.Left := 1440 - MulDiv(OffX, 1440, DpiX);
  Range.rc.Top := 1440 - MulDiv(OffY, 1440, DpiY);
  Range.rc.Right := MulDiv(PW - OffX, 1440, DpiX) - 1440;
  Range.rc.Bottom := MulDiv(PH - OffY, 1440, DpiY) - 1440;

  { paper is white: a dark theme prints with the default colors }
  Recolor := (BkColor <> RGB(255, 255, 255)) or (CurColors.Text <> DefaultColors.Text);
  if Recolor then
    Edit1.SetColors(RGB(255, 255, 255), DefaultColors);
  if Edit1.Highlight then
    Edit1.RehighlightAll;                     { not only the lines on screen }

  DocName(Edit1, Name, Length(Name));
  FillChar(DI, SizeOf(DI), 0);
  DI.cbSize := SizeOf(DI);
  DI.lpszDocName := Name;
  F := CreateFont(-MulDiv(9, DpiY, 72), 0, 0, 0, FW_NORMAL, 0, 0, 0,
    DEFAULT_CHARSET, OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS, 5, 0, 'Segoe UI');
  SetCursor(LoadCursor(0, IDC_WAIT));
  Ok := OwStartDoc(DC, @DI) > 0;
  Page := 0;
  Next := First;
  while Ok and (Next < Last) do
  begin
    Ok := StartPage(DC) > 0;
    if not Ok then
      Break;
    Range.cpMin := Next;
    Range.cpMax := Last;
    Prev := Next;
    Saved := SaveDC(DC);                      { the RichEdit may change the mapping }
    Next := SendMessage(Edit1.HWindow, EM_FORMATRANGE, 1, LPARAM(@Range));
    RestoreDC(DC, Saved);
    Inc(Page);
    OldF := SelectObject(DC, F);              { page number, in the bottom margin }
    SetBkMode(DC, TRANSPARENT);
    SetTextColor(DC, RGB(0, 0, 0));
    R.Left := -OffX;
    R.Right := PW - OffX;
    R.Top := PH - OffY - DpiY * 3 div 4;
    R.Bottom := R.Top + DpiY div 4;
    T := IntStr(Page) + #0;
    DrawText(DC, @T[1], -1, @R, DT_CENTER or DT_SINGLELINE or DT_NOPREFIX);
    SelectObject(DC, OldF);
    Ok := EndPage(DC) > 0;
    if Next <= Prev then
      Break;                                  { nothing fitted: stop }
  end;
  SendMessage(Edit1.HWindow, EM_FORMATRANGE, 0, 0);   { free its print data }
  if Ok then
    EndDoc(DC)
  else
    AbortDoc(DC);
  DeleteObject(F);
  DeleteDC(DC);
  SetCursor(LoadCursor(0, IDC_ARROW));
  if Recolor then
    Edit1.SetColors(BkColor, CurColors);
  if not Ok then
    MessageBox(HWindow, 'Printing failed.', AppName, MB_OK or MB_ICONERROR);
end;

procedure TMyWindow.CmExit(var Msg: TMessage);
begin
  PostMessage(HWindow, WM_CLOSE, 0, 0);
end;

procedure TMyWindow.CmSelectAll(var Msg: TMessage);
begin
  Edit1.SelectAll;
  FocusEditor;
end;

procedure TMyWindow.CmDeleteLine(var Msg: TMessage);
begin
  Edit1.DeleteCurrentLine;
  FocusEditor;
end;

procedure TMyWindow.CmPageUp(var Msg: TMessage);
begin
  SendMessage(Edit1.HWindow, EM_SCROLL, SB_PAGEUP, 0);
end;

procedure TMyWindow.CmPageDown(var Msg: TMessage);
begin
  SendMessage(Edit1.HWindow, EM_SCROLL, SB_PAGEDOWN, 0);
end;

procedure TMyWindow.CmInitFind(var Msg: TMessage); begin OpenFindDialog(False); end;
procedure TMyWindow.CmReplace(var Msg: TMessage);  begin OpenFindDialog(True); end;
procedure TMyWindow.CmFindNext(var Msg: TMessage); begin FindNext(True); end;
procedure TMyWindow.CmFindPrev(var Msg: TMessage); begin FindNext(False); end;

procedure TMyWindow.CmBigger(var Msg: TMessage);  begin Edit1.Bigger; end;
procedure TMyWindow.CmSmaller(var Msg: TMessage); begin Edit1.Smaller; end;
procedure TMyWindow.CmRegular(var Msg: TMessage); begin Edit1.Regular; end;
procedure TMyWindow.CmFit(var Msg: TMessage);     begin Edit1.Fit; end;
procedure TMyWindow.CmBold(var Msg: TMessage);    begin Edit1.MakeBold; end;
procedure TMyWindow.CmChooseFont(var Msg: TMessage);
begin
  Edit1.ChooseFont;
  FocusEditor;
end;

procedure TMyWindow.CmDefaultTheme(var Msg: TMessage); begin ApplyTheme(0); end;
procedure TMyWindow.CmTurboTheme(var Msg: TMessage);   begin ApplyTheme(1); end;
procedure TMyWindow.CmEditTheme(var Msg: TMessage);    begin ApplyTheme(2); end;
procedure TMyWindow.CmMellowTheme(var Msg: TMessage);  begin ApplyTheme(3); end;

procedure TMyWindow.ApplyTheme(Index: Integer);
begin
  ThemeIndex := Index;
  case Index of
    1: SetTheme(RGB(0, 0, 175), TurboColors);
    2: SetTheme(RGB(168, 168, 168), EditComColors);
    3: SetTheme(RGB(107, 107, 97), MellowColors);
  else
    ThemeIndex := 0;
    SetTheme(RGB(255, 255, 255), DefaultColors);
  end;
end;

{ ---------------- TMyWindow: settings (nothingpad.ini) ---------------- }

{ in the constructor: the first editor takes the font before its window
  exists; the window place is put back in SetupWindow }
procedure TMyWindow.LoadSettings;
var
  Ini: TIniFile;
  Face: array[0..31] of WideChar;
begin
  Ini := TIniFile.CreateForApp;
  if Ini.ReadStringW('Font', 'Face', nil, @Face[0], Length(Face)) > 0 then
    System.Move(Face, Edit1.FaceW, SizeOf(Face));
  Edit1.FontSize := Ini.ReadInteger('Font', 'Size', REGULAR_FONT_SIZE);
  if (Edit1.FontSize < 6) or (Edit1.FontSize > 96) then
    Edit1.FontSize := REGULAR_FONT_SIZE;
  Edit1.IsBold := Ini.ReadBool('Font', 'Bold', False);
  ThemeIndex := Ini.ReadInteger('View', 'Theme', 0);
  if Ini.ReadBool('Find', 'MatchCase', False) then
    FindFlags := FindFlags or FR_MATCHCASE;
  if Ini.ReadBool('Find', 'WholeWord', False) then
    FindFlags := FindFlags or FR_WHOLEWORD;
  if Ini.ValueExists('Window', 'Right') then
  begin
    NormalRect.Left := Ini.ReadInteger('Window', 'Left', 0);
    NormalRect.Top := Ini.ReadInteger('Window', 'Top', 0);
    NormalRect.Right := Ini.ReadInteger('Window', 'Right', 0);
    NormalRect.Bottom := Ini.ReadInteger('Window', 'Bottom', 0);
    HavePlacement := (NormalRect.Right - NormalRect.Left > 100) and
                     (NormalRect.Bottom - NormalRect.Top > 100);
    if HavePlacement and Ini.ReadBool('Window', 'Maximized', False) then
      App.CmdShow := SW_SHOWMAXIMIZED;
  end;
  Ini.Free;
end;

{ the window's normal place and size from the last run, while it is
  still hidden; only if that place is on a screen that is there now }
procedure TMyWindow.RestorePlacement;
const
  MONITOR_DEFAULTTONULL = 0;
var
  WP: TOwWindowPlacement;
begin
  if not HavePlacement or (OwMonitorFromRect(NormalRect, MONITOR_DEFAULTTONULL) = 0) then
    Exit;
  FillChar(WP, SizeOf(WP), 0);
  WP.length := SizeOf(WP);
  OwGetWindowPlacement(HWindow, WP);
  WP.flags := 0;
  WP.showCmd := SW_HIDE;               { App shows it, maximized if it was }
  WP.rcNormalPosition := NormalRect;
  OwSetWindowPlacement(HWindow, WP);
end;

procedure TMyWindow.SaveSettings;
const
  WPF_RESTORETOMAXIMIZED = 2;
var
  Ini: TIniFile;
  WP: TOwWindowPlacement;
begin
  Ini := TIniFile.CreateForApp;
  FillChar(WP, SizeOf(WP), 0);
  WP.length := SizeOf(WP);
  if OwGetWindowPlacement(HWindow, WP) then
  begin
    Ini.WriteInteger('Window', 'Left', WP.rcNormalPosition.Left);
    Ini.WriteInteger('Window', 'Top', WP.rcNormalPosition.Top);
    Ini.WriteInteger('Window', 'Right', WP.rcNormalPosition.Right);
    Ini.WriteInteger('Window', 'Bottom', WP.rcNormalPosition.Bottom);
    Ini.WriteBool('Window', 'Maximized', (WP.showCmd = SW_SHOWMAXIMIZED) or
      ((WP.showCmd = SW_SHOWMINIMIZED) and (WP.flags and WPF_RESTORETOMAXIMIZED <> 0)));
  end;
  Ini.WriteStringW('Font', 'Face', @Edit1.FaceW[0]);
  Ini.WriteInteger('Font', 'Size', Edit1.FontSize);
  Ini.WriteBool('Font', 'Bold', Edit1.IsBold);
  Ini.WriteInteger('View', 'Theme', ThemeIndex);
  Ini.WriteBool('Find', 'MatchCase', FindFlags and FR_MATCHCASE <> 0);
  Ini.WriteBool('Find', 'WholeWord', FindFlags and FR_WHOLEWORD <> 0);
  Ini.Free;
end;

procedure TMyWindow.CmEncAnsi(var Msg: TMessage);    begin SetEncoding(encAnsi); end;
procedure TMyWindow.CmEncUtf8(var Msg: TMessage);    begin SetEncoding(encUtf8); end;
procedure TMyWindow.CmEncUtf8Bom(var Msg: TMessage); begin SetEncoding(encUtf8Bom); end;
procedure TMyWindow.CmEncUtf16(var Msg: TMessage);   begin SetEncoding(encUtf16); end;

procedure TMyWindow.CmHighlight(var Msg: TMessage);
begin
  Edit1.SetHighlight(not Edit1.Highlight);
  SyncHighlightButton;
  Dirty := True;
end;

procedure TMyWindow.CmAbout(var Msg: TMessage);
begin
  MessageBox(HWindow, 'A text editor built with Owlet, an OWL-style library ' +
    'for Free Pascal.', 'NothingPad - Sarikas Savvas 2023', MB_OK);
end;

{ ---------------- application ---------------- }

procedure TMyApp.InitMainWindow;
begin
  MainWindow := TMyWindow.Create;
end;

procedure TMyApp.InitInstance;
const
  { the original ACCELERATORS_1 table from edit.RES; F3 is now Find Next
    (was Find First), plus Shift+F3 and Ctrl+H }
  Keys: array[0..22] of TAccel = (
    (fVirt: FVIRTKEY;            key: VK_F2;       cmd: cm_OpenFile),
    (fVirt: FVIRTKEY;            key: VK_F3;       cmd: cm_FindNext),
    (fVirt: FVIRTKEY or FSHIFT;  key: VK_F3;       cmd: cm_FindPrev),
    (fVirt: FVIRTKEY;            key: VK_F4;       cmd: cm_FindNext),
    (fVirt: FVIRTKEY or FCONTROL; key: Ord('H');   cmd: cm_Replace),
    (fVirt: FVIRTKEY or FCONTROL; key: Ord('W');   cmd: cm_CloseFile),
    (fVirt: FVIRTKEY or FCONTROL; key: Ord('G');   cmd: cm_GoTo),
    (fVirt: FVIRTKEY or FCONTROL; key: Ord('P');   cmd: cm_Print),
    (fVirt: FVIRTKEY or FCONTROL; key: VK_F4;      cmd: cm_CloseFile),
    (fVirt: FVIRTKEY or FCONTROL; key: VK_TAB;     cmd: cm_NextTab),
    (fVirt: FVIRTKEY or FCONTROL or FSHIFT; key: VK_TAB; cmd: cm_PrevTab),
    (fVirt: FVIRTKEY or FCONTROL; key: VK_UP;      cmd: cm_PageUp),
    (fVirt: FVIRTKEY or FCONTROL; key: VK_DOWN;    cmd: cm_PageDown),
    (fVirt: FVIRTKEY or FCONTROL; key: Ord('A');   cmd: cm_SelectAll),
    (fVirt: FVIRTKEY or FCONTROL; key: Ord('O');   cmd: cm_OpenFile),
    (fVirt: FVIRTKEY or FCONTROL; key: Ord('N');   cmd: cm_NewFile),
    (fVirt: FVIRTKEY or FCONTROL; key: Ord('B');   cmd: cm_Bold),
    (fVirt: FVIRTKEY or FCONTROL; key: Ord('S');   cmd: cm_SaveFile),
    (fVirt: FVIRTKEY or FALT;     key: Ord('F');   cmd: cm_Fit),
    (fVirt: FVIRTKEY or FALT;     key: Ord('R');   cmd: cm_Regular),
    (fVirt: FVIRTKEY or FALT;     key: VK_OEM_4;   cmd: cm_Smaller),  { [ }
    (fVirt: FVIRTKEY or FALT;     key: VK_OEM_6;   cmd: cm_Bigger),   { ] }
    (fVirt: FVIRTKEY or FCONTROL; key: Ord('F');   cmd: cm_InitFind));
begin
  HAccTable := CreateAcceleratorTable(@Keys, Length(Keys));
  inherited InitInstance;
end;

var
  MyApp: TMyApp;
begin
  MyApp := TMyApp.Create(AppName);
  MyApp.Run;
  MyApp.Free;
end.

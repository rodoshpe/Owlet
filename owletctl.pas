{ OwletCtl - more controls for Owlet.
  Standard: TCheckBox, TRadioButton, TGroupBox, TIconButton, TMemo,
            TListBox, TComboBox, TScrollBar, TPanel
  Common:   TTrackBar (slider), TRichEdit, TToolBar, TStatusBar, TTabControl
  Picture:  TImage (JPG, PNG, GIF, BMP, TIFF through GDI+, loaded on demand)
  Only System, Windows and Owlet are used; anything else is imported
  directly, to keep executables small. Unused classes are not linked. }

unit OwletCtl;

{$mode objfpc}{$H-}
{$SMARTLINK ON}

interface

uses
  Windows, Owlet, OwletClasses;   { TStringList for TMemo.Lines }

type
  { ---- button family ---- }

  TCheckBox = class(TControl)
  private
    FChecked: Boolean;
    function GetCheck: Boolean;
    procedure SetCheck(Value: Boolean);
  protected
    function WndClassName: PChar; override;
  public
    constructor Create(AParent: TWindow; AId: Integer; ATitle: PChar;
      X, Y, W, H: Integer);
    procedure SetupWindow; override;
    procedure ParentNotify(var Msg: TMessage); override;   { OnClick }
    property Checked: Boolean read GetCheck write SetCheck;
  end;

  { FirstInGroup starts a new group; arrow keys move within a group }
  TRadioButton = class(TCheckBox)
  public
    constructor Create(AParent: TWindow; AId: Integer; ATitle: PChar;
      X, Y, W, H: Integer; FirstInGroup: Boolean);
  end;

  TGroupBox = class(TControl)
  protected
    function WndClassName: PChar; override;
  public
    constructor Create(AParent: TWindow; AId: Integer; ATitle: PChar;
      X, Y, W, H: Integer);
  end;

  TIconButton = class(TButton)
  private
    FIcon: HICON;
  public
    constructor Create(AParent: TWindow; AId: Integer; AIcon: HICON;
      X, Y, W, H: Integer);
    procedure SetupWindow; override;
    procedure SetIcon(AIcon: HICON);
  end;

  { ---- text ---- }

  { A multi-line text box. Lines gives its text as a TStringList, one
    item per line:
        for I := 0 to Memo.Lines.Count - 1 do List.Add(Memo.Lines[I]);
    The list is a copy that the memo keeps up to date: it is read again
    only after the text changed, so using it in a loop costs nothing.
    Changing the list (sorting it, say) doesn't change the memo; put
    lines back with SetLines. The memo owns the list: don't Free it. }
  TMemo = class(TEdit)
  private
    FLines: TStringList;
    FLinesStale: Boolean;              { the text changed since the copy }
    FLinesLen: Integer;                { its length when copied }
    function GetLines: TStringList;
    procedure WMSetText(var Msg: TMessage); message WM_SETTEXT;
  public
    constructor Create(AParent: TWindow; AId: Integer; AText: PChar;
      X, Y, W, H: Integer);
    destructor Destroy; override;
    procedure ParentNotify(var Msg: TMessage); override;
    procedure SetLines(L: TStringList);  { the memo's text = these lines }
    property Lines: TStringList read GetLines;
  end;

  TRichEdit = class(TEdit)
  protected
    function WndClassName: PChar; override;
  public
    constructor Create(AParent: TWindow; AId: Integer; AText: PChar;
      X, Y, W, H: Integer);
  end;

  { ---- lists (call the item methods after the window exists,
         e.g. in the parent's SetupWindow after inherited) ---- }

  TListBox = class(TControl)
  private
    function GetCount: Integer;
    function GetItemIndex: Integer;
    procedure SetItemIndex(Value: Integer);
  protected
    function WndClassName: PChar; override;
  public
    constructor Create(AParent: TWindow; AId: Integer;
      X, Y, W, H: Integer; Sorted: Boolean);
    procedure ParentNotify(var Msg: TMessage); override;   { OnChange, OnDblClick }
    function Add(S: PChar): Integer; overload;
    function Add(const S: ShortString): Integer; overload;
    function AddW(S: PWideChar): Integer;
    procedure Delete(Index: Integer);
    procedure Clear;
    function GetItem(Index: Integer; Buf: PChar; MaxLen: Integer): Integer;
    function GetItemW(Index: Integer; Buf: PWideChar; MaxLen: Integer): Integer;
    function GetItemStr(Index: Integer): ShortString;
    property Count: Integer read GetCount;
    property Items[Index: Integer]: ShortString read GetItemStr;   { List.Items[I] }
    property ItemIndex: Integer read GetItemIndex write SetItemIndex;
  end;

  TComboKind = (ckDropDownList, ckDropDown, ckSimple);

  { H is the height including the drop-down list }
  TComboBox = class(TControl)
  private
    function GetCount: Integer;
    function GetItemIndex: Integer;
    procedure SetItemIndex(Value: Integer);
  protected
    function WndClassName: PChar; override;
  public
    constructor Create(AParent: TWindow; AId: Integer;
      X, Y, W, H: Integer; Kind: TComboKind);
    procedure ParentNotify(var Msg: TMessage); override;   { OnChange }
    function Add(S: PChar): Integer; overload;
    function Add(const S: ShortString): Integer; overload;
    function AddW(S: PWideChar): Integer;
    procedure Delete(Index: Integer);
    procedure Clear;
    function GetItem(Index: Integer; Buf: PChar; MaxLen: Integer): Integer;
    function GetItemW(Index: Integer; Buf: PWideChar; MaxLen: Integer): Integer;
    function GetItemStr(Index: Integer): ShortString;
    property Count: Integer read GetCount;
    property Items[Index: Integer]: ShortString read GetItemStr;   { List.Items[I] }
    property ItemIndex: Integer read GetItemIndex write SetItemIndex;
  end;

  { ---- ranges ---- }

  { Moves its own thumb, then OnChange; the parent gets id_First + id }
  TScrollBar = class(TControl)
  private
    FMin, FMax, FPos: Integer;
    function GetPosition: Integer;
    procedure SetPosition(Value: Integer);
  protected
    function WndClassName: PChar; override;
  public
    LineSize, PageSize: Integer;
    constructor Create(AParent: TWindow; AId: Integer;
      X, Y, W, H: Integer; Horizontal: Boolean);
    procedure SetupWindow; override;
    procedure SetRange(AMin, AMax: Integer);
    procedure ParentNotify(var Msg: TMessage); override;
    property Position: Integer read GetPosition write SetPosition;
  end;

  { Slider: OnChange and id_First + id on every movement }
  TTrackBar = class(TControl)
  private
    FMin, FMax, FPos, FTicFreq: Integer;
    function GetPosition: Integer;
    procedure SetPosition(Value: Integer);
  protected
    function WndClassName: PChar; override;
  public
    constructor Create(AParent: TWindow; AId: Integer;
      X, Y, W, H: Integer; Vertical: Boolean);
    procedure SetupWindow; override;
    procedure SetRange(AMin, AMax: Integer);
    procedure SetTicFreq(Freq: Integer);   { call before the window exists }
    procedure SetPageSize(Size: Integer);
    procedure ParentNotify(var Msg: TMessage); override;   { OnChange }
    property Position: Integer read GetPosition write SetPosition;
  end;

  { ---- bars ---- }

  { TCommandEvent (Sender, Cmd) is declared in Owlet }

  TToolButton = record
    Cmd, Image: Integer;
    Style, State: Byte;
    Hint: PWideChar;
  end;

  { A row of flat icon buttons with tooltips. Each button sends a command
    like a menu item: the parent's  message cm_First + Cmd  handler runs,
    so a button and a menu item can share one handler. Or set
    OnButtonClick to handle all buttons in one method (then the cm_
    handlers are not called).
    Place it like any control, e.g. at 0, 0, ClientWidth, 30 with
    Anchors [akLeft, akTop, akRight]; the buttons fill its height.
    Icons: AddGlyph draws a symbol of the Windows icon font (Segoe Fluent
    Icons / Segoe MDL2 Assets, Windows 10 and later) at the screen's DPI,
    so it costs no resources; elsewhere it draws the Fallback text.
    AddIcon / AddResIcon add ordinary (colored) icons. }
  TToolBar = class(TControl)
  private
    FButtons: array[0..63] of TToolButton;
    FCount: Integer;
    FImages: THandle;               { image list }
    function ImagePixels: Integer;
    function NeedImages: Boolean;
    function IndexOf(Cmd: Integer): Integer;
    procedure SendButton(I: Integer);
    procedure SizeButtons;
    procedure AddItem(Cmd, Image: Integer; Hint: PChar; Style, State: Byte);
  protected
    function WndClassName: PChar; override;
  public
    ImageSize: Integer;             { icon size in 96-DPI pixels, default 16 }
    GlyphColor: COLORREF;           { color of AddGlyph symbols, default text color }
    OnButtonClick: TCommandEvent;
    constructor Create(AParent: TWindow; AId: Integer; X, Y, W, H: Integer);
    destructor Destroy; override;
    procedure SetupWindow; override;
    function CommandSource: Boolean; override;
    procedure ParentNotify(var Msg: TMessage); override;
    { images: each returns the index to pass to AddButton, -1 on failure }
    function AddGlyph(Glyph: WideChar; Fallback: PChar): Integer;
    function AddColorGlyph(Glyph: WideChar; Fallback: PChar; Color: COLORREF): Integer;
    function AddIcon(Icon: HICON): Integer;      { you keep and free the icon }
    function AddResIcon(ResId: Integer): Integer; { icon from the program's .res }
    { buttons, left to right; Hint is the tooltip }
    procedure AddButton(Cmd, Image: Integer; Hint: PChar);
    procedure AddCheck(Cmd, Image: Integer; Hint: PChar);  { stays pressed }
    procedure AddSeparator;
    procedure Enable(Cmd: Integer; Value: Boolean);
    procedure Check(Cmd: Integer; Value: Boolean);
    function IsChecked(Cmd: Integer): Boolean;
  end;

  { A bar of text parts, usually at the bottom of a window: create it at
    0, ClientHeight - 22, ClientWidth, 22 with Anchors [akLeft, akRight,
    akBottom]. SetParts gives the part widths in 96-DPI pixels, left to
    right; a width of -1 takes the room the others leave, so the parts
    after it stay at the right edge. }
  TStatusBar = class(TControl)
  private
    FParts: array[0..15] of Integer;
    FPartCount: Integer;
    procedure ApplyParts;
    procedure WMSize(var Msg: TMessage); message WM_SIZE;
  protected
    function WndClassName: PChar; override;
  public
    constructor Create(AParent: TWindow; AId: Integer; X, Y, W, H: Integer);
    procedure SetupWindow; override;
    procedure SetParts(const Widths: array of Integer);
    procedure SetPartText(Part: Integer; S: PChar); overload;   { OwletCodePage }
    procedure SetPartText(Part: Integer; const S: ShortString); overload;
    procedure SetPartTextW(Part: Integer; S: PWideChar);
  end;

  { ---- tabs ---- }

  TTabEvent = procedure(Sender: TObject; Index: Integer) of object;

  { A row of tabs, e.g. one per open document. It shows only the tabs:
    put the pages (or one editor per tab) below it yourself and show the
    one that belongs to TabIndex. Make it about 25 pixels high for one
    row. OnChange fires when the user picks another tab (not when
    TabIndex is set in code); with message methods, the parent's
    message id_First + Id  handler receives the WM_NOTIFY instead.
    OnMiddleClick fires on a middle click on a tab (often: close it).
    Tabs added before the window exists appear when it is created. }
  TTabControl = class(TControl)
  private
    FPending: array[0..31] of PWideChar;
    FPendingCount: Integer;
    procedure WMMButtonUp(var Msg: TMessage); message WM_MBUTTONUP;
  protected
    function WndClassName: PChar; override;
  public
    OnMiddleClick: TTabEvent;
    constructor Create(AParent: TWindow; AId: Integer; X, Y, W, H: Integer);
    destructor Destroy; override;
    procedure SetupWindow; override;
    procedure Notify(var Msg: TMessage); override;
    function AddTab(Caption: PChar): Integer; overload;   { OwletCodePage }
    function AddTab(const Caption: ShortString): Integer; overload;
    function AddTabW(Caption: PWideChar): Integer;
    procedure DeleteTab(Index: Integer);
    procedure SetTabText(Index: Integer; Caption: PChar); overload;
    procedure SetTabText(Index: Integer; const Caption: ShortString); overload;
    procedure SetTabTextW(Index: Integer; Caption: PWideChar);
    function Count: Integer;
    function GetTabIndex: Integer;
    procedure SetTabIndex(Index: Integer);
    function TabAt(X, Y: Integer): Integer;   { client pixels; -1 = none }
    property TabIndex: Integer read GetTabIndex write SetTabIndex;
  end;

  { ---- container ---- }

  { An Owlet child window with a border. Controls created with the panel
    as parent send their notifications to the panel object. }
  TPanel = class(TWindow)
  public
    constructor Create(AParent: TWindow; X, Y, W, H: Integer);
  end;

  { ---- picture ---- }

  { Shows a JPG, PNG, GIF, BMP or TIFF picture, decoded by Windows' own
    GDI+ (gdiplus.dll, loaded only when a picture is first loaded, so
    programs without TImage don't depend on it). The picture is read once
    and the file closed; photos are turned upright by their EXIF tag.
      Img := TImage.Create(Self, 10, 10, 400, 300);
      Img.LoadFromFile('photo.jpg');      (or OpenDlg.FileName)
    Stretch: fit the picture to the control, keeping its proportions
    (default); off = actual size, cut off if it is bigger.
    Center: in the middle (default); off = top-left corner.
    BkColor: the color around the picture and behind transparent parts. }
  TImage = class(TWindow)
  private
    FBitmap, FCache: HBITMAP;
    FImgW, FImgH, FCacheW, FCacheH: Integer;
    FStretch, FCenter: Boolean;
    FBkColor: COLORREF;
    procedure FreeCache;
    procedure PictureRect(var R: TRect);
    procedure SetStretch(Value: Boolean);
    procedure SetCenter(Value: Boolean);
    procedure SetBkColor(Value: COLORREF);
    procedure WMEraseBkgnd(var Msg: TMessage); message WM_ERASEBKGND;
    procedure WMSize(var Msg: TMessage); message WM_SIZE;
    procedure WMLButtonUp(var Msg: TMessage); message WM_LBUTTONUP;
  public
    OnClick: TNotifyEvent;
    constructor Create(AParent: TWindow; X, Y, W, H: Integer);
    destructor Destroy; override;
    { False if the file can't be read as a picture; the old one stays }
    function LoadFromFile(FileName: PWideChar): Boolean; overload;
    function LoadFromFile(FileName: PChar): Boolean; overload;   { OwletCodePage }
    function LoadFromFile(const FileName: ShortString): Boolean; overload;
    procedure Clear;                       { no picture }
    function Empty: Boolean;
    procedure Paint(DC: HDC; var PS: TPaintStruct); override;
    property Stretch: Boolean read FStretch write SetStretch;
    property Center: Boolean read FCenter write SetCenter;
    property BkColor: COLORREF read FBkColor write SetBkColor;
    property ImageWidth: Integer read FImgW;    { picture pixels; 0 = none }
    property ImageHeight: Integer read FImgH;
  end;

implementation

{ ---- direct imports (instead of the CommCtrl / RichEdit units) ---- }

type
  TInitCommonControlsEx = record
    dwSize, dwICC: DWORD;
  end;

function InitCommonControlsEx(var ICC: TInitCommonControlsEx): BOOL; stdcall;
  external 'comctl32.dll' name 'InitCommonControlsEx';

type
  TOwBitmapInfo = record          { BITMAPINFOHEADER + one color }
    biSize: DWORD;
    biWidth, biHeight: LongInt;
    biPlanes, biBitCount: Word;
    biCompression, biSizeImage: DWORD;
    biXPelsPerMeter, biYPelsPerMeter: LongInt;
    biClrUsed, biClrImportant: DWORD;
    bmiColor: DWORD;
  end;

  TOwIconInfo = record
    fIcon: BOOL;
    xHotspot, yHotspot: DWORD;
    hbmMask, hbmColor: HBITMAP;
  end;

  TOwTBButton = record            { TBBUTTON }
    iBitmap, idCommand: LongInt;
    fsState, fsStyle: Byte;
    bReserved: array[0..{$ifdef CPU64}5{$else}1{$endif}] of Byte;
    dwData: PtrUInt;
    iString: PtrInt;
  end;

function OwImageListCreate(CX, CY: Integer; Flags: UINT; Initial, Grow: Integer): THandle;
  stdcall; external 'comctl32.dll' name 'ImageList_Create';
function OwImageListReplaceIcon(List: THandle; Index: Integer; Icon: HICON): Integer;
  stdcall; external 'comctl32.dll' name 'ImageList_ReplaceIcon';
function OwImageListDestroy(List: THandle): BOOL;
  stdcall; external 'comctl32.dll' name 'ImageList_Destroy';
function OwCreateDIBSection(DC: HDC; Info: Pointer; Usage: UINT; Bits: PPointer;
  Section: THandle; Offset: DWORD): HBITMAP;
  stdcall; external 'gdi32.dll' name 'CreateDIBSection';
function OwCreateBitmap(W, H: Integer; Planes, Bits: UINT; Data: Pointer): HBITMAP;
  stdcall; external 'gdi32.dll' name 'CreateBitmap';
function OwCreateFontW(Height, Width, Escapement, Orientation, Weight: Integer;
  Italic, Underline, StrikeOut, CharSet, OutPrecision, ClipPrecision,
  Quality, PitchAndFamily: DWORD; Face: PWideChar): HFONT;
  stdcall; external 'gdi32.dll' name 'CreateFontW';
function OwGetTextFaceW(DC: HDC; Count: Integer; Face: PWideChar): Integer;
  stdcall; external 'gdi32.dll' name 'GetTextFaceW';
function OwGdiFlush: BOOL; stdcall; external 'gdi32.dll' name 'GdiFlush';
function OwDrawTextW(DC: HDC; Text: PWideChar; Count: Integer; R: PRect;
  Format: UINT): Integer; stdcall; external 'user32.dll' name 'DrawTextW';
function OwCreateIconIndirect(Info: Pointer): HICON;
  stdcall; external 'user32.dll' name 'CreateIconIndirect';
function OwDestroyIcon(Icon: HICON): BOOL;
  stdcall; external 'user32.dll' name 'DestroyIcon';
function OwLoadImageW(Inst: HINST; Name: PWideChar; ImgType: UINT;
  CX, CY: Integer; Flags: UINT): THandle;
  stdcall; external 'user32.dll' name 'LoadImageW';

type
  TOwTCItemW = record
    mask: UINT;
    dwState, dwStateMask: DWORD;
    pszText: PWideChar;
    cchTextMax: Integer;
    iImage: Integer;
    lParam: LPARAM;
  end;

  TOwTCHitTest = record
    pt: TPoint;
    flags: UINT;
  end;

  POwNMHdr = ^TOwNMHdr;
  TOwNMHdr = record
    hwndFrom: HWND;
    idFrom: PtrUInt;
    code: LongInt;
  end;

const
  ICC_BAR_CLASSES = $00000004;
  ICC_TAB_CLASSES = $00000008;

  TCIF_TEXT         = $0001;
  TCS_FOCUSNEVER    = $8000;
  TCM_GETITEMCOUNT  = $1304;
  TCM_DELETEITEM    = $1308;
  TCM_GETCURSEL     = $130B;
  TCM_SETCURSEL     = $130C;
  TCM_HITTEST       = $130D;
  TCM_SETITEMW      = $133D;
  TCM_INSERTITEMW   = $133E;
  TCN_SELCHANGE     = -551;

  GRAY_QUALITY = 4;           { ANTIALIASED_QUALITY: gray, not ClearType }

  ILC_MASK    = $0001;
  ILC_COLOR32 = $0020;

  CCS_NORESIZE      = $0004;
  CCS_NOPARENTALIGN = $0008;
  CCS_NODIVIDER     = $0040;

  TBSTYLE_TOOLTIPS = $0100;
  TBSTYLE_FLAT     = $0800;
  TBSTYLE_LIST     = $1000;
  TBSTYLE_EX_MIXEDBUTTONS = $0008;
  TBSTYLE_EX_DOUBLEBUFFER = $0080;
  BTNS_BUTTON = $00;
  BTNS_SEP    = $01;
  BTNS_CHECK  = $02;
  TBSTATE_CHECKED = $01;
  TBSTATE_ENABLED = $04;

  TB_ENABLEBUTTON     = WM_USER + 1;
  TB_CHECKBUTTON      = WM_USER + 2;
  TB_ISBUTTONCHECKED  = WM_USER + 10;
  TB_BUTTONSTRUCTSIZE = WM_USER + 30;
  TB_SETBUTTONSIZE    = WM_USER + 31;
  TB_SETIMAGELIST     = WM_USER + 48;
  TB_ADDBUTTONSW      = WM_USER + 68;
  TB_ADDSTRINGW       = WM_USER + 77;
  TB_SETEXTENDEDSTYLE = WM_USER + 84;

  SBARS_SIZEGRIP = $0100;
  SB_SETPARTS    = WM_USER + 4;
  SB_SETTEXTW    = WM_USER + 11;

  TBS_AUTOTICKS   = $0001;
  TBS_VERT        = $0002;
  TBS_HORZ        = $0000;
  TBS_NOTICKS     = $0010;

  TBM_GETPOS      = WM_USER;
  TBM_SETPOS      = WM_USER + 5;
  TBM_SETRANGEMIN = WM_USER + 7;
  TBM_SETRANGEMAX = WM_USER + 8;
  TBM_SETTICFREQ  = WM_USER + 20;
  TBM_SETPAGESIZE = WM_USER + 21;

var
  BarsReady: Boolean = False;
  RichClass: PChar = nil;

procedure InitBars;
var
  ICC: TInitCommonControlsEx;
begin
  if BarsReady then
    Exit;
  ICC.dwSize := SizeOf(ICC);
  ICC.dwICC := ICC_BAR_CLASSES;
  InitCommonControlsEx(ICC);
  BarsReady := True;
end;

procedure InitRich;
begin
  if RichClass <> nil then
    Exit;
  if LoadLibrary('msftedit.dll') <> 0 then
    RichClass := 'RICHEDIT50W'
  else
  begin
    LoadLibrary('riched20.dll');
    RichClass := 'RichEdit20W';
  end;
end;

{ ---- TCheckBox ---- }

constructor TCheckBox.Create(AParent: TWindow; AId: Integer; ATitle: PChar;
  X, Y, W, H: Integer);
begin
  inherited Create(AParent, AId, ATitle, X, Y, W, H);
  Attr.Style := Attr.Style or WS_TABSTOP or BS_AUTOCHECKBOX;
end;

function TCheckBox.WndClassName: PChar;
begin
  Result := 'BUTTON';
end;

procedure TCheckBox.SetupWindow;
begin
  inherited SetupWindow;
  if FChecked then
    SendMessage(HWindow, BM_SETCHECK, BST_CHECKED, 0);
end;

procedure TCheckBox.ParentNotify(var Msg: TMessage);
begin
  if HiWord(Msg.WParam) = BN_CLICKED then
    DoClick;
end;

function TCheckBox.GetCheck: Boolean;
begin
  if HWindow <> 0 then
    FChecked := SendMessage(HWindow, BM_GETCHECK, 0, 0) = BST_CHECKED;
  Result := FChecked;
end;

procedure TCheckBox.SetCheck(Value: Boolean);
begin
  FChecked := Value;
  if HWindow <> 0 then
    SendMessage(HWindow, BM_SETCHECK, Ord(Value), 0);
end;

{ ---- TRadioButton ---- }

constructor TRadioButton.Create(AParent: TWindow; AId: Integer; ATitle: PChar;
  X, Y, W, H: Integer; FirstInGroup: Boolean);
begin
  inherited Create(AParent, AId, ATitle, X, Y, W, H);
  Attr.Style := (Attr.Style and not DWORD($F)) or BS_AUTORADIOBUTTON;
  if not FirstInGroup then
    Attr.Style := Attr.Style and not (WS_GROUP or WS_TABSTOP);
end;

{ ---- TGroupBox ---- }

constructor TGroupBox.Create(AParent: TWindow; AId: Integer; ATitle: PChar;
  X, Y, W, H: Integer);
begin
  inherited Create(AParent, AId, ATitle, X, Y, W, H);
  Attr.Style := Attr.Style or BS_GROUPBOX;
end;

function TGroupBox.WndClassName: PChar;
begin
  Result := 'BUTTON';
end;

{ ---- TIconButton ---- }

constructor TIconButton.Create(AParent: TWindow; AId: Integer; AIcon: HICON;
  X, Y, W, H: Integer);
begin
  inherited Create(AParent, AId, nil, X, Y, W, H, False);
  Attr.Style := Attr.Style or BS_ICON;
  FIcon := AIcon;
end;

procedure TIconButton.SetupWindow;
begin
  inherited SetupWindow;
  if FIcon <> 0 then
    SetIcon(FIcon);
end;

procedure TIconButton.SetIcon(AIcon: HICON);
begin
  FIcon := AIcon;
  if HWindow <> 0 then
    SendMessage(HWindow, BM_SETIMAGE, IMAGE_ICON, LPARAM(AIcon));
end;

{ ---- TMemo / TRichEdit ---- }

constructor TMemo.Create(AParent: TWindow; AId: Integer; AText: PChar;
  X, Y, W, H: Integer);
begin
  inherited Create(AParent, AId, AText, X, Y, W, H, True);
end;

destructor TMemo.Destroy;
begin
  FLines.Free;
  inherited Destroy;
end;

{ typing, pasting, undo: the copy is out of date }
procedure TMemo.ParentNotify(var Msg: TMessage);
begin
  if (Msg.Msg = WM_COMMAND) and (HiWord(Msg.WParam) = EN_CHANGE) then
    FLinesStale := True;
  inherited ParentNotify(Msg);
end;

{ text set by the program: a multi-line edit sends no EN_CHANGE for it }
procedure TMemo.WMSetText(var Msg: TMessage);
begin
  FLinesStale := True;
  DefaultHandler(Msg);
end;

function TMemo.GetLines: TStringList;
var
  P: PChar;
  N: Integer;
begin
  if FLines = nil then
  begin
    FLines := TStringList.Create;
    FLinesStale := True;
  end;
  N := GetTextLen;
  if FLinesStale or (N <> FLinesLen) then
  begin
    GetMem(P, N + 1);
    GetText(P, N + 1);
    FLines.Sorted := False;          { the lines in the memo's order }
    FLines.SetText(P);
    FreeMem(P);
    FLinesLen := N;
    FLinesStale := False;
  end;
  Result := FLines;
end;

procedure TMemo.SetLines(L: TStringList);
var
  P: PChar;
begin
  if (L = nil) or (L.Count = 0) then
    SetText('')
  else
  begin
    P := L.GetText;
    SetText(P);
    FreeMem(P);
  end;
end;

constructor TRichEdit.Create(AParent: TWindow; AId: Integer; AText: PChar;
  X, Y, W, H: Integer);
begin
  InitRich;
  inherited Create(AParent, AId, AText, X, Y, W, H, True);
end;

function TRichEdit.WndClassName: PChar;
begin
  Result := RichClass;
end;

{ ---- TListBox ---- }

constructor TListBox.Create(AParent: TWindow; AId: Integer;
  X, Y, W, H: Integer; Sorted: Boolean);
begin
  inherited Create(AParent, AId, nil, X, Y, W, H);
  Attr.ExStyle := WS_EX_CLIENTEDGE;
  Attr.Style := Attr.Style or WS_TABSTOP or WS_VSCROLL or LBS_NOTIFY or
    LBS_NOINTEGRALHEIGHT;
  if Sorted then
    Attr.Style := Attr.Style or LBS_SORT;
end;

procedure TListBox.ParentNotify(var Msg: TMessage);
begin
  case HiWord(Msg.WParam) of
    LBN_SELCHANGE: DoChange;
    LBN_DBLCLK:    DoDblClick;
  end;
end;

function TListBox.WndClassName: PChar;
begin
  Result := 'LISTBOX';
end;

{ list strings go through the Unicode API, converted with OwletCodePage }
function SendStrW(Wnd: HWND; Msg: UINT; S: PChar): Integer;
var
  W: PWideChar;
begin
  W := WideAlloc(S);
  Result := SendMessageW(Wnd, Msg, 0, LPARAM(W));
  if W <> nil then
    FreeMem(W);
end;

function GetStrW(Wnd: HWND; LenMsg, TextMsg: UINT; Index: Integer;
  Buf: PChar; MaxLen: Integer): Integer;
var
  N: Integer;
  W: PWideChar;
begin
  Result := -1;
  N := SendMessageW(Wnd, LenMsg, Index, 0);
  if N < 0 then
    Exit;
  GetMem(W, (N + 1) * SizeOf(WideChar));
  if SendMessageW(Wnd, TextMsg, Index, LPARAM(W)) >= 0 then
    Result := WideToBuf(W, Buf, MaxLen);
  FreeMem(W);
end;

function GetStrWW(Wnd: HWND; LenMsg, TextMsg: UINT; Index: Integer;
  Buf: PWideChar; MaxLen: Integer): Integer;
var
  N: Integer;
begin
  N := SendMessageW(Wnd, LenMsg, Index, 0);
  if (N < 0) or (N >= MaxLen) then
    Exit(-1);
  Result := SendMessageW(Wnd, TextMsg, Index, LPARAM(Buf));
end;

function TListBox.Add(const S: ShortString): Integer;
var
  Buf: array[0..255] of Char;
begin
  if Length(S) > 0 then
    Move(S[1], Buf[0], Length(S));
  Buf[Length(S)] := #0;
  Result := Add(PChar(@Buf[0]));
end;

function TListBox.GetItemStr(Index: Integer): ShortString;
var
  Buf: array[0..255] of Char;
begin
  Buf[0] := #0;
  GetItem(Index, @Buf[0], SizeOf(Buf));
  Result := PChar(@Buf[0]);
end;

function TListBox.Add(S: PChar): Integer;
begin
  Result := SendStrW(HWindow, LB_ADDSTRING, S);
end;

function TListBox.AddW(S: PWideChar): Integer;
begin
  Result := SendMessageW(HWindow, LB_ADDSTRING, 0, LPARAM(S));
end;

function TListBox.GetItemW(Index: Integer; Buf: PWideChar; MaxLen: Integer): Integer;
begin
  Result := GetStrWW(HWindow, LB_GETTEXTLEN, LB_GETTEXT, Index, Buf, MaxLen);
end;

procedure TListBox.Delete(Index: Integer);
begin
  SendMessage(HWindow, LB_DELETESTRING, Index, 0);
end;

procedure TListBox.Clear;
begin
  SendMessage(HWindow, LB_RESETCONTENT, 0, 0);
end;

function TListBox.GetItem(Index: Integer; Buf: PChar; MaxLen: Integer): Integer;
begin
  Result := GetStrW(HWindow, LB_GETTEXTLEN, LB_GETTEXT, Index, Buf, MaxLen);
end;

function TListBox.GetCount: Integer;
begin
  Result := SendMessage(HWindow, LB_GETCOUNT, 0, 0);
end;

function TListBox.GetItemIndex: Integer;
begin
  Result := SendMessage(HWindow, LB_GETCURSEL, 0, 0);
end;

procedure TListBox.SetItemIndex(Value: Integer);
begin
  SendMessage(HWindow, LB_SETCURSEL, Value, 0);
end;

{ ---- TComboBox ---- }

constructor TComboBox.Create(AParent: TWindow; AId: Integer;
  X, Y, W, H: Integer; Kind: TComboKind);
begin
  inherited Create(AParent, AId, nil, X, Y, W, H);
  Attr.Style := Attr.Style or WS_TABSTOP or WS_VSCROLL or CBS_AUTOHSCROLL;
  case Kind of
    ckDropDownList: Attr.Style := Attr.Style or CBS_DROPDOWNLIST;
    ckDropDown:     Attr.Style := Attr.Style or CBS_DROPDOWN;
    ckSimple:       Attr.Style := Attr.Style or CBS_SIMPLE;
  end;
end;

procedure TComboBox.ParentNotify(var Msg: TMessage);
begin
  case HiWord(Msg.WParam) of
    CBN_SELCHANGE, CBN_EDITCHANGE: DoChange;
  end;
end;

function TComboBox.WndClassName: PChar;
begin
  Result := 'COMBOBOX';
end;

function TComboBox.Add(const S: ShortString): Integer;
var
  Buf: array[0..255] of Char;
begin
  if Length(S) > 0 then
    Move(S[1], Buf[0], Length(S));
  Buf[Length(S)] := #0;
  Result := Add(PChar(@Buf[0]));
end;

function TComboBox.GetItemStr(Index: Integer): ShortString;
var
  Buf: array[0..255] of Char;
begin
  Buf[0] := #0;
  GetItem(Index, @Buf[0], SizeOf(Buf));
  Result := PChar(@Buf[0]);
end;

function TComboBox.Add(S: PChar): Integer;
begin
  Result := SendStrW(HWindow, CB_ADDSTRING, S);
end;

function TComboBox.AddW(S: PWideChar): Integer;
begin
  Result := SendMessageW(HWindow, CB_ADDSTRING, 0, LPARAM(S));
end;

function TComboBox.GetItemW(Index: Integer; Buf: PWideChar; MaxLen: Integer): Integer;
begin
  Result := GetStrWW(HWindow, CB_GETLBTEXTLEN, CB_GETLBTEXT, Index, Buf, MaxLen);
end;

procedure TComboBox.Delete(Index: Integer);
begin
  SendMessage(HWindow, CB_DELETESTRING, Index, 0);
end;

procedure TComboBox.Clear;
begin
  SendMessage(HWindow, CB_RESETCONTENT, 0, 0);
end;

function TComboBox.GetItem(Index: Integer; Buf: PChar; MaxLen: Integer): Integer;
begin
  Result := GetStrW(HWindow, CB_GETLBTEXTLEN, CB_GETLBTEXT, Index, Buf, MaxLen);
end;

function TComboBox.GetCount: Integer;
begin
  Result := SendMessage(HWindow, CB_GETCOUNT, 0, 0);
end;

function TComboBox.GetItemIndex: Integer;
begin
  Result := SendMessage(HWindow, CB_GETCURSEL, 0, 0);
end;

procedure TComboBox.SetItemIndex(Value: Integer);
begin
  SendMessage(HWindow, CB_SETCURSEL, Value, 0);
end;

{ ---- TScrollBar ---- }

constructor TScrollBar.Create(AParent: TWindow; AId: Integer;
  X, Y, W, H: Integer; Horizontal: Boolean);
begin
  inherited Create(AParent, AId, nil, X, Y, W, H);
  Attr.Style := Attr.Style or WS_TABSTOP;
  if Horizontal then
    Attr.Style := Attr.Style or SBS_HORZ
  else
    Attr.Style := Attr.Style or SBS_VERT;
  FMax := 100;
  LineSize := 1;
  PageSize := 10;
end;

function TScrollBar.WndClassName: PChar;
begin
  Result := 'SCROLLBAR';
end;

procedure TScrollBar.SetupWindow;
begin
  inherited SetupWindow;
  SetScrollRange(HWindow, SB_CTL, FMin, FMax, False);
  SetScrollPos(HWindow, SB_CTL, FPos, True);
end;

procedure TScrollBar.SetRange(AMin, AMax: Integer);
begin
  FMin := AMin;
  FMax := AMax;
  if HWindow <> 0 then
    SetScrollRange(HWindow, SB_CTL, FMin, FMax, True);
  SetPosition(FPos);
end;

function TScrollBar.GetPosition: Integer;
begin
  if HWindow <> 0 then
    FPos := GetScrollPos(HWindow, SB_CTL);
  Result := FPos;
end;

procedure TScrollBar.SetPosition(Value: Integer);
begin
  if Value < FMin then Value := FMin;
  if Value > FMax then Value := FMax;
  FPos := Value;
  if HWindow <> 0 then
    SetScrollPos(HWindow, SB_CTL, FPos, True);
end;

procedure TScrollBar.ParentNotify(var Msg: TMessage);
var
  P: Integer;
begin
  P := GetPosition;
  case LoWord(Msg.WParam) of
    SB_LINEUP:        Dec(P, LineSize);
    SB_LINEDOWN:      Inc(P, LineSize);
    SB_PAGEUP:        Dec(P, PageSize);
    SB_PAGEDOWN:      Inc(P, PageSize);
    SB_THUMBTRACK,
    SB_THUMBPOSITION: P := SmallInt(HiWord(Msg.WParam));
    SB_TOP:           P := FMin;
    SB_BOTTOM:        P := FMax;
  end;
  if P <> FPos then
  begin
    SetPosition(P);
    DoChange;
  end;
end;

{ ---- TTrackBar ---- }

constructor TTrackBar.Create(AParent: TWindow; AId: Integer;
  X, Y, W, H: Integer; Vertical: Boolean);
begin
  InitBars;
  inherited Create(AParent, AId, nil, X, Y, W, H);
  Attr.Style := Attr.Style or WS_TABSTOP or TBS_NOTICKS;
  if Vertical then
    Attr.Style := Attr.Style or TBS_VERT
  else
    Attr.Style := Attr.Style or TBS_HORZ;
  FMax := 100;
end;

procedure TTrackBar.ParentNotify(var Msg: TMessage);
const
  TB_ENDTRACK = 8;      { the end of a drag: the position is already reported }
begin
  if LoWord(Msg.WParam) <> TB_ENDTRACK then
    DoChange;
end;

function TTrackBar.WndClassName: PChar;
begin
  Result := 'msctls_trackbar32';
end;

procedure TTrackBar.SetupWindow;
begin
  inherited SetupWindow;
  SendMessage(HWindow, TBM_SETRANGEMIN, 0, FMin);
  SendMessage(HWindow, TBM_SETRANGEMAX, 0, FMax);
  if FTicFreq > 0 then
    SendMessage(HWindow, TBM_SETTICFREQ, FTicFreq, 0);
  SendMessage(HWindow, TBM_SETPOS, 1, FPos);
end;

procedure TTrackBar.SetRange(AMin, AMax: Integer);
begin
  FMin := AMin;
  FMax := AMax;
  if HWindow <> 0 then
  begin
    SendMessage(HWindow, TBM_SETRANGEMIN, 0, FMin);
    SendMessage(HWindow, TBM_SETRANGEMAX, 1, FMax);
  end;
end;

procedure TTrackBar.SetTicFreq(Freq: Integer);
begin
  FTicFreq := Freq;
  if Freq > 0 then
    Attr.Style := (Attr.Style and not DWORD(TBS_NOTICKS)) or TBS_AUTOTICKS;
  if HWindow <> 0 then
    SendMessage(HWindow, TBM_SETTICFREQ, Freq, 0);
end;

procedure TTrackBar.SetPageSize(Size: Integer);
begin
  if HWindow <> 0 then
    SendMessage(HWindow, TBM_SETPAGESIZE, 0, Size);
end;

function TTrackBar.GetPosition: Integer;
begin
  if HWindow <> 0 then
    FPos := SendMessage(HWindow, TBM_GETPOS, 0, 0);
  Result := FPos;
end;

procedure TTrackBar.SetPosition(Value: Integer);
begin
  FPos := Value;
  if HWindow <> 0 then
    SendMessage(HWindow, TBM_SETPOS, 1, Value);
end;

{ ---- symbols from the Windows icon font ---- }

var
  GlyphChecked: Boolean = False;
  GlyphFace: PWideChar = nil;      { nil: no icon font on this Windows }

function SameFace(A, B: PWideChar): Boolean;
begin
  while (A^ <> #0) and (A^ = B^) do
  begin
    Inc(A);
    Inc(B);
  end;
  Result := A^ = B^;
end;

{ Segoe Fluent Icons (Windows 11) or Segoe MDL2 Assets (Windows 10) }
function FindGlyphFace: PWideChar;
const
  Faces: array[0..1] of PChar = ('Segoe Fluent Icons', 'Segoe MDL2 Assets');
var
  DC: HDC;
  F, Old: HFONT;
  I: Integer;
  Face: PWideChar;
  Got: array[0..63] of WideChar;
begin
  if not GlyphChecked then
  begin
    GlyphChecked := True;
    DC := CreateCompatibleDC(0);
    for I := 0 to High(Faces) do
      if GlyphFace = nil then
      begin
        Face := WideAlloc(Faces[I]);
        F := OwCreateFontW(-16, 0, 0, 0, FW_NORMAL, 0, 0, 0, DEFAULT_CHARSET,
          OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS, DEFAULT_QUALITY,
          DEFAULT_PITCH, Face);
        Old := SelectObject(DC, F);
        Got[0] := #0;
        OwGetTextFaceW(DC, 64, @Got[0]);
        SelectObject(DC, Old);
        DeleteObject(F);
        if SameFace(Face, @Got[0]) then
          GlyphFace := Face          { kept for the program's life }
        else
          FreeMem(Face);
      end;
    DeleteDC(DC);
  end;
  Result := GlyphFace;
end;

{ An S x S icon of one symbol (or of the fallback text) in Color:
  the text is drawn white on black with gray antialiasing, and the gray
  level becomes the alpha of a solid-color 32-bit icon }
function MakeGlyphIcon(S: Integer; Glyph: WideChar; Fallback: PChar;
  Color: COLORREF): HICON;
var
  BI: TOwBitmapInfo;
  II: TOwIconInfo;
  DC: HDC;
  Bmp, Mask, OldBmp: HBITMAP;
  F, OldFont: HFONT;
  Bits: Pointer;
  P: PDWord;
  MaskBits: Pointer;
  Face, Text: PWideChar;
  OneChar: array[0..1] of WideChar;
  R: TRect;
  I, A, Size: Integer;
  RGBValue: DWORD;
begin
  Result := 0;
  FillChar(BI, SizeOf(BI), 0);
  BI.biSize := 40;
  BI.biWidth := S;
  BI.biHeight := -S;                  { top-down }
  BI.biPlanes := 1;
  BI.biBitCount := 32;
  DC := CreateCompatibleDC(0);
  Bits := nil;
  Bmp := OwCreateDIBSection(DC, @BI, DIB_RGB_COLORS, @Bits, 0, 0);
  if (Bmp = 0) or (Bits = nil) then
  begin
    DeleteDC(DC);
    Exit;
  end;
  FillChar(Bits^, S * S * 4, 0);
  OldBmp := SelectObject(DC, Bmp);

  Face := FindGlyphFace;
  Text := nil;
  if Face <> nil then
  begin
    OneChar[0] := Glyph;
    OneChar[1] := #0;
    F := OwCreateFontW(-S, 0, 0, 0, FW_NORMAL, 0, 0, 0, DEFAULT_CHARSET,
      OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS, GRAY_QUALITY,
      DEFAULT_PITCH, Face);
  end
  else
  begin                               { no icon font: short bold text }
    if Fallback = nil then Fallback := '?';
    Text := WideAlloc(Fallback);
    Face := WideAlloc('Segoe UI');
    if (Fallback[0] <> #0) and (Fallback[1] <> #0) then Size := S * 3 div 5 else Size := S * 4 div 5;
    F := OwCreateFontW(-Size, 0, 0, 0, FW_BOLD, 0, 0, 0, DEFAULT_CHARSET,
      OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS, GRAY_QUALITY,
      DEFAULT_PITCH, Face);
    FreeMem(Face);
  end;
  OldFont := SelectObject(DC, F);
  SetTextColor(DC, RGB(255, 255, 255));
  SetBkMode(DC, TRANSPARENT);
  R.Left := 0;  R.Top := 0;  R.Right := S;  R.Bottom := S;
  if Text <> nil then
  begin
    OwDrawTextW(DC, Text, -1, @R, DT_CENTER or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX);
    FreeMem(Text);
  end
  else
    OwDrawTextW(DC, @OneChar[0], 1, @R, DT_CENTER or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX);
  OwGdiFlush;
  SelectObject(DC, OldFont);
  DeleteObject(F);
  SelectObject(DC, OldBmp);
  DeleteDC(DC);

  { gray -> alpha; icons use straight (not premultiplied) alpha }
  RGBValue := ((Color and $FF) shl 16) or (Color and $FF00) or ((Color shr 16) and $FF);
  P := Bits;
  for I := 1 to S * S do
  begin
    A := P^ and $FF;
    if (P^ shr 8) and $FF > A then A := (P^ shr 8) and $FF;
    if (P^ shr 16) and $FF > A then A := (P^ shr 16) and $FF;
    if A = 0 then
      P^ := 0
    else
      P^ := (DWORD(A) shl 24) or RGBValue;
    Inc(P);
  end;

  { an all-zero mask: the alpha channel decides what shows }
  Size := ((S + 15) div 16) * 2 * S;
  GetMem(MaskBits, Size);
  FillChar(MaskBits^, Size, 0);
  Mask := OwCreateBitmap(S, S, 1, 1, MaskBits);
  FreeMem(MaskBits);
  II.fIcon := True;
  II.xHotspot := 0;
  II.yHotspot := 0;
  II.hbmMask := Mask;
  II.hbmColor := Bmp;
  Result := OwCreateIconIndirect(@II);
  DeleteObject(Mask);
  DeleteObject(Bmp);
end;

{ ---- TToolBar ---- }

constructor TToolBar.Create(AParent: TWindow; AId: Integer; X, Y, W, H: Integer);
begin
  InitBars;
  inherited Create(AParent, AId, nil, X, Y, W, H);
  Attr.Style := (Attr.Style and not DWORD(WS_GROUP)) or TBSTYLE_FLAT or
    TBSTYLE_LIST or TBSTYLE_TOOLTIPS or CCS_NORESIZE or CCS_NOPARENTALIGN or
    CCS_NODIVIDER;
  Anchors := [akLeft, akTop, akRight];
  ImageSize := 16;
  GlyphColor := GetSysColor(COLOR_BTNTEXT);
end;

destructor TToolBar.Destroy;
var
  I: Integer;
begin
  for I := 0 to FCount - 1 do
    if FButtons[I].Hint <> nil then
      FreeMem(FButtons[I].Hint);
  inherited Destroy;
  if FImages <> 0 then
    OwImageListDestroy(FImages);
end;

function TToolBar.WndClassName: PChar;
begin
  Result := 'ToolbarWindow32';
end;

function TToolBar.CommandSource: Boolean;
begin
  Result := True;
end;

procedure TToolBar.ParentNotify(var Msg: TMessage);
begin
  if Assigned(OnButtonClick) then
  begin
    OnButtonClick(Self, LoWord(Msg.WParam));
    Msg.Result := 1;               { handled: no cm_ message }
  end;
end;

function TToolBar.ImagePixels: Integer;
begin
  Result := Scale(ImageSize);
end;

function TToolBar.NeedImages: Boolean;
begin
  if FImages = 0 then
  begin
    FImages := OwImageListCreate(ImagePixels, ImagePixels,
      ILC_COLOR32 or ILC_MASK, 16, 8);
    if (FImages <> 0) and (HWindow <> 0) then
      SendMessage(HWindow, TB_SETIMAGELIST, 0, LPARAM(FImages));
  end;
  Result := FImages <> 0;
end;

function TToolBar.AddColorGlyph(Glyph: WideChar; Fallback: PChar;
  Color: COLORREF): Integer;
var
  Icon: HICON;
begin
  Result := -1;
  if not NeedImages then
    Exit;
  Icon := MakeGlyphIcon(ImagePixels, Glyph, Fallback, Color);
  if Icon <> 0 then
  begin
    Result := OwImageListReplaceIcon(FImages, -1, Icon);
    OwDestroyIcon(Icon);
  end;
end;

function TToolBar.AddGlyph(Glyph: WideChar; Fallback: PChar): Integer;
begin
  Result := AddColorGlyph(Glyph, Fallback, GlyphColor);
end;

function TToolBar.AddIcon(Icon: HICON): Integer;
begin
  Result := -1;
  if (Icon <> 0) and NeedImages then
    Result := OwImageListReplaceIcon(FImages, -1, Icon);
end;

function TToolBar.AddResIcon(ResId: Integer): Integer;
const
  IMAGE_ICON_ = 1;
var
  Icon: HICON;
begin
  Icon := OwLoadImageW(HInstance, PWideChar(PtrUInt(ResId)), IMAGE_ICON_,
    ImagePixels, ImagePixels, 0);
  Result := AddIcon(Icon);
  if Icon <> 0 then
    OwDestroyIcon(Icon);
end;

function TToolBar.IndexOf(Cmd: Integer): Integer;
begin
  Result := FCount - 1;
  while (Result >= 0) and
        ((FButtons[Result].Cmd <> Cmd) or (FButtons[Result].Style = BTNS_SEP)) do
    Dec(Result);
end;

{ give button I to the toolbar control }
procedure TToolBar.SendButton(I: Integer);
var
  B: TOwTBButton;
  Buf: PWideChar;
  N: Integer;
begin
  FillChar(B, SizeOf(B), 0);
  B.iBitmap := FButtons[I].Image;
  B.idCommand := FButtons[I].Cmd;
  B.fsState := FButtons[I].State;
  B.fsStyle := FButtons[I].Style;
  B.iString := -1;
  if FButtons[I].Hint <> nil then
  begin                              { TB_ADDSTRING wants a double #0 }
    N := 0;
    while FButtons[I].Hint[N] <> #0 do Inc(N);
    GetMem(Buf, (N + 2) * SizeOf(WideChar));
    Move(FButtons[I].Hint^, Buf^, N * SizeOf(WideChar));
    Buf[N] := #0;
    Buf[N + 1] := #0;
    B.iString := SendMessage(HWindow, TB_ADDSTRINGW, 0, LPARAM(Buf));
    FreeMem(Buf);
  end;
  SendMessage(HWindow, TB_ADDBUTTONSW, 1, LPARAM(@B));
end;

{ square buttons as tall as the bar allows }
procedure TToolBar.SizeButtons;
var
  R: TRect;
  H: Integer;
begin
  GetClientRect(HWindow, @R);
  H := R.Bottom - Scale(4);
  if H < ImagePixels + 6 then H := ImagePixels + 6;
  SendMessage(HWindow, TB_SETBUTTONSIZE, 0, MakeLong(H + Scale(2), H));
end;

procedure TToolBar.SetupWindow;
var
  I: Integer;
begin
  inherited SetupWindow;
  SendMessage(HWindow, TB_BUTTONSTRUCTSIZE, SizeOf(TOwTBButton), 0);
  SendMessage(HWindow, TB_SETEXTENDEDSTYLE, 0,
    TBSTYLE_EX_MIXEDBUTTONS or TBSTYLE_EX_DOUBLEBUFFER);
  if NeedImages then
    SendMessage(HWindow, TB_SETIMAGELIST, 0, LPARAM(FImages));
  for I := 0 to FCount - 1 do
    SendButton(I);
  SizeButtons;
end;

procedure TToolBar.AddItem(Cmd, Image: Integer; Hint: PChar; Style, State: Byte);
begin
  if FCount > High(FButtons) then
    Exit;
  FButtons[FCount].Cmd := Cmd;
  FButtons[FCount].Image := Image;
  FButtons[FCount].Style := Style;
  FButtons[FCount].State := State;
  if Hint <> nil then
    FButtons[FCount].Hint := WideAlloc(Hint)
  else
    FButtons[FCount].Hint := nil;
  Inc(FCount);
  if HWindow <> 0 then
  begin
    SendButton(FCount - 1);
    SizeButtons;
  end;
end;

procedure TToolBar.AddButton(Cmd, Image: Integer; Hint: PChar);
begin
  AddItem(Cmd, Image, Hint, BTNS_BUTTON, TBSTATE_ENABLED);
end;

procedure TToolBar.AddCheck(Cmd, Image: Integer; Hint: PChar);
begin
  AddItem(Cmd, Image, Hint, BTNS_CHECK, TBSTATE_ENABLED);
end;

procedure TToolBar.AddSeparator;
begin
  AddItem(0, Scale(8), nil, BTNS_SEP, 0);   { Image = separator width }
end;

procedure TToolBar.Enable(Cmd: Integer; Value: Boolean);
var
  I: Integer;
begin
  I := IndexOf(Cmd);
  if I < 0 then
    Exit;
  if Value then
    FButtons[I].State := FButtons[I].State or TBSTATE_ENABLED
  else
    FButtons[I].State := FButtons[I].State and not TBSTATE_ENABLED;
  if HWindow <> 0 then
    SendMessage(HWindow, TB_ENABLEBUTTON, Cmd, MakeLong(Ord(Value), 0));
end;

procedure TToolBar.Check(Cmd: Integer; Value: Boolean);
var
  I: Integer;
begin
  I := IndexOf(Cmd);
  if I < 0 then
    Exit;
  if Value then
    FButtons[I].State := FButtons[I].State or TBSTATE_CHECKED
  else
    FButtons[I].State := FButtons[I].State and not TBSTATE_CHECKED;
  if HWindow <> 0 then
    SendMessage(HWindow, TB_CHECKBUTTON, Cmd, MakeLong(Ord(Value), 0));
end;

function TToolBar.IsChecked(Cmd: Integer): Boolean;
var
  I: Integer;
begin
  if HWindow <> 0 then
    Result := SendMessage(HWindow, TB_ISBUTTONCHECKED, Cmd, 0) <> 0
  else
  begin
    I := IndexOf(Cmd);
    Result := (I >= 0) and (FButtons[I].State and TBSTATE_CHECKED <> 0);
  end;
end;

{ ---- TStatusBar ---- }

constructor TStatusBar.Create(AParent: TWindow; AId: Integer; X, Y, W, H: Integer);
begin
  InitBars;
  inherited Create(AParent, AId, nil, X, Y, W, H);
  Attr.Style := (Attr.Style and not DWORD(WS_GROUP)) or SBARS_SIZEGRIP or
    CCS_NORESIZE or CCS_NOPARENTALIGN or CCS_NODIVIDER;
  Anchors := [akLeft, akRight, akBottom];
end;

function TStatusBar.WndClassName: PChar;
begin
  Result := 'msctls_statusbar32';
end;

procedure TStatusBar.SetupWindow;
begin
  inherited SetupWindow;
  ApplyParts;
end;

procedure TStatusBar.SetParts(const Widths: array of Integer);
var
  I: Integer;
begin
  FPartCount := 0;
  for I := 0 to High(Widths) do
    if FPartCount <= High(FParts) then
    begin
      FParts[FPartCount] := Widths[I];
      Inc(FPartCount);
    end;
  ApplyParts;
end;

{ the control wants right edges in pixels; the last one reaches the end }
procedure TStatusBar.ApplyParts;
var
  Edges: array[0..15] of LongInt;
  R: TRect;
  I, Fixed, Fill, X: Integer;
begin
  if (HWindow = 0) or (FPartCount = 0) then
    Exit;
  GetClientRect(HWindow, @R);
  Fixed := 0;
  for I := 0 to FPartCount - 1 do
    if FParts[I] > 0 then
      Inc(Fixed, Scale(FParts[I]));
  Fill := R.Right - Fixed;
  if Fill < 0 then Fill := 0;
  X := 0;
  for I := 0 to FPartCount - 1 do
  begin
    if FParts[I] > 0 then
      Inc(X, Scale(FParts[I]))
    else
    begin
      Inc(X, Fill);
      Fill := 0;                     { only the first -1 part stretches }
    end;
    Edges[I] := X;
  end;
  Edges[FPartCount - 1] := -1;
  SendMessage(HWindow, SB_SETPARTS, FPartCount, LPARAM(@Edges[0]));
end;

procedure TStatusBar.WMSize(var Msg: TMessage);
begin
  DefaultHandler(Msg);
  ApplyParts;
end;

procedure TStatusBar.SetPartTextW(Part: Integer; S: PWideChar);
begin
  if HWindow <> 0 then
    SendMessageW(HWindow, SB_SETTEXTW, Part, LPARAM(S));
end;

procedure TStatusBar.SetPartText(Part: Integer; const S: ShortString);
var
  Buf: array[0..255] of Char;
begin
  if Length(S) > 0 then
    Move(S[1], Buf[0], Length(S));
  Buf[Length(S)] := #0;
  SetPartText(Part, PChar(@Buf[0]));
end;

procedure TStatusBar.SetPartText(Part: Integer; S: PChar);
var
  W: PWideChar;
begin
  if S = nil then S := '';
  W := WideAlloc(S);
  SetPartTextW(Part, W);
  if W <> nil then
    FreeMem(W);
end;

{ ---- TTabControl ---- }

procedure InitTabs;
var
  ICC: TInitCommonControlsEx;
begin
  ICC.dwSize := SizeOf(ICC);
  ICC.dwICC := ICC_TAB_CLASSES;
  InitCommonControlsEx(ICC);
end;

constructor TTabControl.Create(AParent: TWindow; AId: Integer; X, Y, W, H: Integer);
begin
  InitTabs;
  inherited Create(AParent, AId, nil, X, Y, W, H);
  { clicking a tab leaves the keyboard focus where it is }
  Attr.Style := (Attr.Style and not DWORD(WS_GROUP)) or TCS_FOCUSNEVER or
    WS_CLIPSIBLINGS;
  Anchors := [akLeft, akTop, akRight];
end;

destructor TTabControl.Destroy;
var
  I: Integer;
begin
  for I := 0 to FPendingCount - 1 do
    FreeMem(FPending[I]);
  inherited Destroy;
end;

function TTabControl.WndClassName: PChar;
begin
  Result := 'SysTabControl32';
end;

procedure TTabControl.SetupWindow;
var
  I: Integer;
begin
  inherited SetupWindow;
  for I := 0 to FPendingCount - 1 do
  begin
    AddTabW(FPending[I]);
    FreeMem(FPending[I]);
  end;
  FPendingCount := 0;
end;

procedure TTabControl.Notify(var Msg: TMessage);
var
  Cmd: TMessage;
begin
  Msg.Result := 0;
  if POwNMHdr(Msg.LParam)^.code = TCN_SELCHANGE then
  begin
    DoChange;
    if Parent <> nil then
    begin                             { for message methods }
      Cmd := Msg;
      Cmd.Msg := id_First + Cardinal(Attr.Id and $FFFF);
      Parent.Dispatch(Cmd);
    end;
  end;
end;

procedure TTabControl.WMMButtonUp(var Msg: TMessage);
var
  I: Integer;
begin
  DefaultHandler(Msg);
  I := TabAt(SmallInt(LoWord(Msg.LParam)), SmallInt(HiWord(Msg.LParam)));
  if (I >= 0) and Assigned(OnMiddleClick) then
    OnMiddleClick(Self, I);
end;

function TTabControl.AddTabW(Caption: PWideChar): Integer;
var
  Item: TOwTCItemW;
  N: Integer;
begin
  Result := -1;
  if HWindow = 0 then
  begin                               { not created yet: keep a copy }
    if FPendingCount > High(FPending) then
      Exit;
    N := 0;
    while Caption[N] <> #0 do Inc(N);
    GetMem(FPending[FPendingCount], (N + 1) * SizeOf(WideChar));
    Move(Caption^, FPending[FPendingCount]^, (N + 1) * SizeOf(WideChar));
    Result := FPendingCount;
    Inc(FPendingCount);
    Exit;
  end;
  FillChar(Item, SizeOf(Item), 0);
  Item.mask := TCIF_TEXT;
  Item.pszText := Caption;
  Result := SendMessageW(HWindow, TCM_INSERTITEMW, Count, LPARAM(@Item));
end;

function TTabControl.AddTab(const Caption: ShortString): Integer;
var
  Buf: array[0..255] of Char;
begin
  if Length(Caption) > 0 then
    Move(Caption[1], Buf[0], Length(Caption));
  Buf[Length(Caption)] := #0;
  Result := AddTab(PChar(@Buf[0]));
end;

function TTabControl.AddTab(Caption: PChar): Integer;
var
  W: PWideChar;
begin
  if Caption = nil then Caption := '';
  W := WideAlloc(Caption);
  Result := AddTabW(W);
  FreeMem(W);
end;

procedure TTabControl.DeleteTab(Index: Integer);
begin
  if HWindow <> 0 then
    SendMessage(HWindow, TCM_DELETEITEM, Index, 0);
end;

procedure TTabControl.SetTabTextW(Index: Integer; Caption: PWideChar);
var
  Item: TOwTCItemW;
begin
  if HWindow = 0 then
    Exit;
  FillChar(Item, SizeOf(Item), 0);
  Item.mask := TCIF_TEXT;
  Item.pszText := Caption;
  SendMessageW(HWindow, TCM_SETITEMW, Index, LPARAM(@Item));
end;

procedure TTabControl.SetTabText(Index: Integer; const Caption: ShortString);
var
  Buf: array[0..255] of Char;
begin
  if Length(Caption) > 0 then
    Move(Caption[1], Buf[0], Length(Caption));
  Buf[Length(Caption)] := #0;
  SetTabText(Index, PChar(@Buf[0]));
end;

procedure TTabControl.SetTabText(Index: Integer; Caption: PChar);
var
  W: PWideChar;
begin
  if Caption = nil then Caption := '';
  W := WideAlloc(Caption);
  SetTabTextW(Index, W);
  FreeMem(W);
end;

function TTabControl.Count: Integer;
begin
  if HWindow = 0 then
    Result := FPendingCount
  else
    Result := SendMessage(HWindow, TCM_GETITEMCOUNT, 0, 0);
end;

function TTabControl.GetTabIndex: Integer;
begin
  if HWindow = 0 then
    Result := -1
  else
    Result := SendMessage(HWindow, TCM_GETCURSEL, 0, 0);
end;

procedure TTabControl.SetTabIndex(Index: Integer);
begin
  if HWindow <> 0 then
    SendMessage(HWindow, TCM_SETCURSEL, Index, 0);
end;

function TTabControl.TabAt(X, Y: Integer): Integer;
var
  HT: TOwTCHitTest;
begin
  Result := -1;
  if HWindow = 0 then
    Exit;
  HT.pt.X := X;
  HT.pt.Y := Y;
  HT.flags := 0;
  Result := SendMessage(HWindow, TCM_HITTEST, 0, LPARAM(@HT));
end;

{ ---- TPanel ---- }

constructor TPanel.Create(AParent: TWindow; X, Y, W, H: Integer);
begin
  inherited Create(AParent, nil);
  Attr.ExStyle := WS_EX_STATICEDGE;
  Attr.Style := Attr.Style or WS_CLIPCHILDREN;
  Attr.X := X;
  Attr.Y := Y;
  Attr.W := W;
  Attr.H := H;
end;

{ ---- TImage: GDI+ flat API, loaded on first use ---- }

type
  TGdipStartupInput = record
    GdiplusVersion: Cardinal;
    DebugEventCallback: Pointer;
    SuppressBackgroundThread, SuppressExternalCodecs: BOOL;
  end;
  TGdipPropertyItem = record
    Id, Length: Cardinal;
    ItemType: Word;
    Value: Pointer;
  end;
  PGdipPropertyItem = ^TGdipPropertyItem;

var
  GdipToken: PtrUInt = 0;
  GdipTried: Boolean = False;
  GdiplusStartup: function(var Token: PtrUInt; const Input: TGdipStartupInput;
    Output: Pointer): Integer; stdcall = nil;
  GdiplusShutdown: procedure(Token: PtrUInt); stdcall = nil;
  GdipCreateBitmapFromFile: function(Name: PWideChar;
    var Bitmap: Pointer): Integer; stdcall = nil;
  GdipCreateHBITMAPFromBitmap: function(Bitmap: Pointer; var Bmp: HBITMAP;
    Background: DWORD): Integer; stdcall = nil;
  GdipDisposeImage: function(Image: Pointer): Integer; stdcall = nil;
  GdipGetImageWidth: function(Image: Pointer; var W: Cardinal): Integer; stdcall = nil;
  GdipGetImageHeight: function(Image: Pointer; var H: Cardinal): Integer; stdcall = nil;
  GdipGetPropertyItemSize: function(Image: Pointer; PropId: Cardinal;
    var Size: Cardinal): Integer; stdcall = nil;
  GdipGetPropertyItem: function(Image: Pointer; PropId, Size: Cardinal;
    Buffer: Pointer): Integer; stdcall = nil;
  GdipImageRotateFlip: function(Image: Pointer; How: Integer): Integer; stdcall = nil;

{ True once GDI+ is loaded and started }
function GdipReady: Boolean;
var
  Lib: HMODULE;
  Input: TGdipStartupInput;
begin
  Result := GdipToken <> 0;
  if Result or GdipTried then
    Exit;
  GdipTried := True;
  Lib := LoadLibrary('gdiplus.dll');
  if Lib = 0 then
    Exit;
  Pointer(GdiplusStartup) := GetProcAddress(Lib, 'GdiplusStartup');
  Pointer(GdiplusShutdown) := GetProcAddress(Lib, 'GdiplusShutdown');
  Pointer(GdipCreateBitmapFromFile) := GetProcAddress(Lib, 'GdipCreateBitmapFromFile');
  Pointer(GdipCreateHBITMAPFromBitmap) := GetProcAddress(Lib, 'GdipCreateHBITMAPFromBitmap');
  Pointer(GdipDisposeImage) := GetProcAddress(Lib, 'GdipDisposeImage');
  Pointer(GdipGetImageWidth) := GetProcAddress(Lib, 'GdipGetImageWidth');
  Pointer(GdipGetImageHeight) := GetProcAddress(Lib, 'GdipGetImageHeight');
  Pointer(GdipGetPropertyItemSize) := GetProcAddress(Lib, 'GdipGetPropertyItemSize');
  Pointer(GdipGetPropertyItem) := GetProcAddress(Lib, 'GdipGetPropertyItem');
  Pointer(GdipImageRotateFlip) := GetProcAddress(Lib, 'GdipImageRotateFlip');
  if (Pointer(GdiplusStartup) = nil) or (Pointer(GdipCreateBitmapFromFile) = nil) or
     (Pointer(GdipCreateHBITMAPFromBitmap) = nil) or (Pointer(GdipDisposeImage) = nil) or
     (Pointer(GdipGetImageWidth) = nil) or (Pointer(GdipGetImageHeight) = nil) then
    Exit;
  FillChar(Input, SizeOf(Input), 0);
  Input.GdiplusVersion := 1;
  if GdiplusStartup(GdipToken, Input, nil) <> 0 then
    GdipToken := 0;
  Result := GdipToken <> 0;
end;

{ turn a photo upright by its EXIF orientation tag (1..8) }
procedure GdipUpright(Img: Pointer);
const
  PropertyTagOrientation = $0112;
  { orientation -> GDI+ RotateFlipType }
  Turn: array[1..8] of Integer = (0, 4, 2, 6, 5, 1, 7, 3);
var
  Size: Cardinal;
  Item: PGdipPropertyItem;
  O: Integer;
begin
  if (Pointer(GdipGetPropertyItemSize) = nil) or (Pointer(GdipGetPropertyItem) = nil) or
     (Pointer(GdipImageRotateFlip) = nil) then
    Exit;
  Size := 0;
  if (GdipGetPropertyItemSize(Img, PropertyTagOrientation, Size) <> 0) or
     (Size < SizeOf(TGdipPropertyItem) + 2) then
    Exit;
  GetMem(Item, Size);
  if (GdipGetPropertyItem(Img, PropertyTagOrientation, Size, Item) = 0) and
     (Item^.Value <> nil) then
  begin
    O := PWord(Item^.Value)^;
    if (O >= 2) and (O <= 8) then
      GdipImageRotateFlip(Img, Turn[O]);
  end;
  FreeMem(Item);
end;

{ ---- TImage ---- }

constructor TImage.Create(AParent: TWindow; X, Y, W, H: Integer);
begin
  inherited Create(AParent, nil);
  Attr.Style := Attr.Style or WS_CLIPCHILDREN;
  Attr.X := X;
  Attr.Y := Y;
  Attr.W := W;
  Attr.H := H;
  FStretch := True;
  FCenter := True;
  FBkColor := GetSysColor(COLOR_BTNFACE);
end;

destructor TImage.Destroy;
begin
  Clear;
  inherited Destroy;
end;

procedure TImage.FreeCache;
begin
  if FCache <> 0 then
    DeleteObject(FCache);
  FCache := 0;
  FCacheW := 0;
  FCacheH := 0;
end;

procedure TImage.Clear;
begin
  FreeCache;
  if FBitmap <> 0 then
    DeleteObject(FBitmap);
  FBitmap := 0;
  FImgW := 0;
  FImgH := 0;
  Invalidate;
end;

function TImage.Empty: Boolean;
begin
  Result := FBitmap = 0;
end;

function TImage.LoadFromFile(FileName: PWideChar): Boolean;
var
  Img: Pointer;
  Bmp: HBITMAP;
  W, H: Cardinal;
  Back: DWORD;
begin
  Result := False;
  if (FileName = nil) or (FileName^ = #0) or not GdipReady then
    Exit;
  Img := nil;
  if (GdipCreateBitmapFromFile(FileName, Img) <> 0) or (Img = nil) then
    Exit;
  GdipUpright(Img);
  W := 0;
  H := 0;
  GdipGetImageWidth(Img, W);
  GdipGetImageHeight(Img, H);
  { transparent parts (PNG, GIF) are filled with BkColor: ARGB, opaque }
  Back := $FF000000 or (DWORD(GetRValue(FBkColor)) shl 16) or
    (DWORD(GetGValue(FBkColor)) shl 8) or GetBValue(FBkColor);
  Bmp := 0;
  if (W > 0) and (H > 0) and
     (GdipCreateHBITMAPFromBitmap(Img, Bmp, Back) = 0) and (Bmp <> 0) then
  begin
    Clear;
    FBitmap := Bmp;
    FImgW := W;
    FImgH := H;
    Result := True;
  end;
  GdipDisposeImage(Img);      { closes the file }
  Invalidate;
end;

function TImage.LoadFromFile(FileName: PChar): Boolean;
var
  W: PWideChar;
begin
  W := WideAlloc(FileName);
  Result := LoadFromFile(W);
  FreeMem(W);
end;

function TImage.LoadFromFile(const FileName: ShortString): Boolean;
var
  Buf: array[0..255] of Char;
begin
  Move(FileName[1], Buf, Length(FileName));
  Buf[Length(FileName)] := #0;
  Result := LoadFromFile(PChar(@Buf));
end;

{ where the picture goes in the client area }
procedure TImage.PictureRect(var R: TRect);
var
  CW, CH, W, H: Integer;
begin
  GetClientRect(HWindow, @R);
  CW := R.Right;
  CH := R.Bottom;
  W := FImgW;
  H := FImgH;
  if FStretch and (CW > 0) and (CH > 0) then
  begin
    { the largest size that fits, proportions kept }
    if Int64(CW) * FImgH <= Int64(CH) * FImgW then
    begin
      W := CW;
      H := (Int64(FImgH) * CW + FImgW div 2) div FImgW;
    end
    else
    begin
      H := CH;
      W := (Int64(FImgW) * CH + FImgH div 2) div FImgH;
    end;
    if W < 1 then W := 1;
    if H < 1 then H := 1;
  end;
  if FCenter then
  begin
    R.Left := (CW - W) div 2;
    R.Top := (CH - H) div 2;
  end
  else
  begin
    R.Left := 0;
    R.Top := 0;
  end;
  R.Right := R.Left + W;
  R.Bottom := R.Top + H;
end;

procedure TImage.Paint(DC: HDC; var PS: TPaintStruct);
var
  R, Client: TRect;
  W, H: Integer;
  Src, Dst: HDC;
  OldSrc, OldDst: HGDIOBJ;
  Brush: HBRUSH;
begin
  GetClientRect(HWindow, @Client);
  Brush := CreateSolidBrush(FBkColor);
  if FBitmap = 0 then
  begin
    FillRect(DC, Client, Brush);
    DeleteObject(Brush);
    Exit;
  end;
  PictureRect(R);
  W := R.Right - R.Left;
  H := R.Bottom - R.Top;
  Src := CreateCompatibleDC(DC);
  OldSrc := SelectObject(Src, FBitmap);
  if (W <> FImgW) or (H <> FImgH) then
  begin
    { scale once, smoothly, and keep the copy until the size changes }
    if (FCache = 0) or (FCacheW <> W) or (FCacheH <> H) then
    begin
      FreeCache;
      FCache := CreateCompatibleBitmap(DC, W, H);
      if FCache <> 0 then
      begin
        Dst := CreateCompatibleDC(DC);
        OldDst := SelectObject(Dst, FCache);
        SetStretchBltMode(Dst, HALFTONE);
        SetBrushOrgEx(Dst, 0, 0, nil);
        StretchBlt(Dst, 0, 0, W, H, Src, 0, 0, FImgW, FImgH, SRCCOPY);
        SelectObject(Dst, OldDst);
        DeleteDC(Dst);
        FCacheW := W;
        FCacheH := H;
      end;
    end;
    if FCache <> 0 then
      SelectObject(Src, FCache)
    else
    begin
      SetStretchBltMode(DC, COLORONCOLOR);   { out of memory: plain }
      StretchBlt(DC, R.Left, R.Top, W, H, Src, 0, 0, FImgW, FImgH, SRCCOPY);
    end;
  end;
  if (FCache <> 0) or ((W = FImgW) and (H = FImgH)) then
    BitBlt(DC, R.Left, R.Top, W, H, Src, 0, 0, SRCCOPY);
  SelectObject(Src, OldSrc);
  DeleteDC(Src);
  { the background around the picture only, so nothing flickers }
  SaveDC(DC);
  ExcludeClipRect(DC, R.Left, R.Top, R.Right, R.Bottom);
  FillRect(DC, Client, Brush);
  RestoreDC(DC, -1);
  DeleteObject(Brush);
end;

procedure TImage.SetStretch(Value: Boolean);
begin
  FStretch := Value;
  Invalidate;
end;

procedure TImage.SetCenter(Value: Boolean);
begin
  FCenter := Value;
  Invalidate;
end;

procedure TImage.SetBkColor(Value: COLORREF);
begin
  FBkColor := Value;
  Invalidate;
end;

procedure TImage.WMEraseBkgnd(var Msg: TMessage);
begin
  Msg.Result := 1;      { Paint fills everything }
end;

procedure TImage.WMSize(var Msg: TMessage);
begin
  DefaultHandler(Msg);
  Invalidate;
end;

procedure TImage.WMLButtonUp(var Msg: TMessage);
begin
  DefaultHandler(Msg);
  if Assigned(OnClick) then
    OnClick(Self);
end;

finalization
  if (GdipToken <> 0) and (Pointer(GdiplusShutdown) <> nil) then
    GdiplusShutdown(GdipToken);
end.

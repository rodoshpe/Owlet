{ Owlet - a tiny OWL-style object framework for Free Pascal / Win32+Win64.
  Clean-room design: no Borland source is used.

  Message routing (all through TObject.Dispatch and "message" methods):
    procedure WMSize(var Msg: TMessage); message WM_SIZE;         window messages
    procedure CmOpen(var Msg: TMessage); message cm_First + 101;  menu / accelerator
    procedure IdOk(var Msg: TMessage);   message id_First + 1;    child notification
  Unhandled messages go to DefWindowProc (or the control's original
  window procedure). Call "inherited;" in a handler to get default
  processing as well.

  Unicode: all windows and controls are Unicode (the Windows "W" API),
  and the message loop is Unicode, so typing and pasting any language
  works. PChar strings given to Owlet (titles, SetText, GetText...) are
  converted with OwletCodePage: CP_ACP (default, the Windows ANSI code
  page) or CP_UTF8 if your source files are UTF-8. The ...W methods
  take UTF-16 (PWideChar) text directly.

  Visual styles: owletstyle.res (a manifest for Common Controls 6) is
  linked into every program, so controls have the modern Windows look,
  and controls use the system's message font (Segoe UI).

  High DPI: the manifest declares the program DPI-aware, and all
  positions and sizes (Attr, SetClientSize, MinWidth) are in 96-DPI
  pixels that Owlet scales to the screen. Use Scale(N) for pixels in
  your own Paint code and for fonts sized in pixels. A program that
  has its own manifest defines OWLET_NO_MANIFEST (-dOWLET_NO_MANIFEST). }

unit Owlet;

{$mode objfpc}{$H-}
{$SMARTLINK ON}

{$IFNDEF OWLET_NO_MANIFEST}
  {$R owletstyle.res}
{$ENDIF}

interface

uses
  Windows;

const
  cm_First = $00010000;   { WM_COMMAND from a menu or accelerator }
  id_First = $00020000;   { WM_COMMAND from a child control (code in HiWord(WParam)) }

  OwletClassName: PChar = 'OwletWindow';

type
  TMessage = record
    Msg: Cardinal;
    WParam: WPARAM;
    LParam: LPARAM;
    Result: LRESULT;
  end;

  TWindowAttr = record
    Title: PChar;
    Style, ExStyle: DWORD;
    X, Y, W, H: Integer;
    Menu: HMENU;          { top-level windows }
    Id: PtrInt;           { child windows }
  end;

  { which edges of its parent a child window keeps its distance to }
  TAnchorKind = (akLeft, akTop, akRight, akBottom);
  TAnchors = set of TAnchorKind;

  TTimer = class;
  TTimerEvent = procedure(Sender: TTimer) of object;

  { a method called when something happens to a control, e.g.
    procedure SaveClick(Sender: TObject);  assigned with  Btn.OnClick := @SaveClick; }
  TNotifyEvent = procedure(Sender: TObject) of object;
  { a command (menu item, toolbar button) chosen: Cmd is its number }
  TCommandEvent = procedure(Sender: TObject; Cmd: Integer) of object;

  TPopupMenu = class;

  TWindow = class
  private
    FParent: TWindow;
    FFirstChild, FNextSibling: TWindow;
    FFirstTimer: TTimer;
    FDefProc: Pointer;    { original WndProc of a subclassed control, or nil }
    FUnhandled: Boolean;
    FDesign: TRect;       { position at creation, for anchors }
    FParentW, FParentH: Integer;   { parent's client size at creation }
    FClientW, FClientH: Integer;   { SetClientSize, in 96-DPI pixels }
    FTitleCopy: PChar;    { text set before the window exists }
    FUpdateCount: Integer;         { BeginUpdate calls not yet ended }
    FUpdatePaused: Boolean;        { drawing really was switched off }
    procedure ArrangeChildren;
    procedure AddChild(C: TWindow);
    procedure RemoveChild(C: TWindow);
    procedure Subclass;
    procedure StartTimers;
    procedure OwTimer(var Msg: TMessage); message WM_TIMER;
    procedure RouteToId(var Msg: TMessage; Id: Integer);
    procedure OwCommand(var Msg: TMessage); message WM_COMMAND;
    procedure OwHScroll(var Msg: TMessage); message WM_HSCROLL;
    procedure OwVScroll(var Msg: TMessage); message WM_VSCROLL;
    procedure OwPaint(var Msg: TMessage); message WM_PAINT;
    procedure OwClose(var Msg: TMessage); message WM_CLOSE;
    procedure OwDestroy(var Msg: TMessage); message WM_DESTROY;
    procedure OwNCDestroy(var Msg: TMessage); message WM_NCDESTROY;
    procedure OwNotify(var Msg: TMessage); message WM_NOTIFY;
    procedure OwContextMenu(var Msg: TMessage); message WM_CONTEXTMENU;
  protected
    function WndClassName: PChar; virtual;
  public
    HWindow: HWND;
    Attr: TWindowAttr;
    { Anchors: the parent edges this window follows when the parent is
      resized. [akLeft, akTop] (default) = stays put; with akRight or
      akBottom it moves; with both opposite edges it stretches. }
    Anchors: TAnchors;
    { smallest client area the user can drag a top-level window to,
      in 96-DPI pixels like Attr; 0 = no limit }
    MinWidth, MinHeight: Integer;
    { for a top-level window: the window that owns it (stays below it,
      is minimized with it), e.g. the main window of a dialog; 0 = none }
    OwnerWnd: HWND;
    constructor Create(AParent: TWindow; ATitle: PChar);
    { size a top-level window by its inside (client area), in 96-DPI
      pixels; the frame, title bar and menu are added at creation }
    procedure SetClientSize(W, H: Integer);
    destructor Destroy; override;
    function CreateWnd: Boolean; virtual;
    procedure SetupWindow; virtual;           { creates the child windows }
    function CanClose: Boolean; virtual;
    procedure Paint(DC: HDC; var PS: TPaintStruct); virtual;
    procedure DefaultHandler(var Message); override;
    { Called on a control before its parent's id_First + id handler,
      for WM_COMMAND and WM_HSCROLL/WM_VSCROLL notifications it sends. }
    procedure ParentNotify(var Msg: TMessage); virtual;
    { True for controls whose WM_COMMAND carries a command, not their own
      id (toolbars): the parent dispatches it as cm_First + command, like
      a menu item, after ParentNotify. ParentNotify sets Msg.Result to 1
      when an event handled it already. }
    function CommandSource: Boolean; virtual;
    { WM_NOTIFY from this control (common controls such as tabs report
      that way), sent to its parent; Msg.LParam points to the NMHDR.
      Set Msg.Result when the notification wants an answer. }
    procedure Notify(var Msg: TMessage); virtual;
    { move a child, in screen pixels, and make that its new anchor
      position: for children created while the program runs }
    procedure SetBounds(X, Y, W, H: Integer);
    procedure Show(Cmd: Integer);
    { text in OwletCodePage }
    procedure SetText(S: PChar);
    function GetText(Buf: PChar; MaxLen: Integer): Integer;
    function GetTextLen: Integer;             { bytes, without the #0 }
    { text in UTF-16 }
    procedure SetTextW(S: PWideChar);
    function GetTextW(Buf: PWideChar; MaxLen: Integer): Integer;
    function GetTextLenW: Integer;            { characters, without the #0 }
    { text as a string (up to 255 characters): the easy way for captions,
      labels, short entries:  Lbl.Text := 'Total: ' + IntToStr(N);
      longer text (a memo's) needs GetText / SetText }
    function GetTextStr: ShortString;
    procedure SetTextStr(const S: ShortString);
    property Text: ShortString read GetTextStr write SetTextStr;
    procedure SetFont(Font: HFONT);
    { drawing: BeginUpdate ... EndUpdate around many changes (filling a
      list, say) draws once at the end instead of after each; calls can
      nest. Invalidate redraws soon, Redraw at once, children included. }
    procedure BeginUpdate;
    procedure EndUpdate;
    procedure Invalidate;
    procedure Redraw;
    procedure EnableKBHandler;               { Tab / arrow keys between controls }
    property Parent: TWindow read FParent;
  public
    { shown on a right click or the menu key (Shift+F10); a window or
      control without one passes the click on to its parent }
    PopupMenu: TPopupMenu;
    { every command from the menu bar, shortcut keys, toolbar buttons and
      popup menus, as one event (Cmd = the item's number); when it is
      set, the  message cm_First + ...  methods are not called }
    OnCommand: TCommandEvent;
  end;

  { Calls OnTimer (or an overridden Timer) every Interval milliseconds.
    Belongs to a window: it runs while that window exists and is freed
    with it. Create it in the window's constructor or later. }
  TTimer = class
  private
    FOwner: TWindow;
    FNext: TTimer;
    FId: UINT_PTR;
    FInterval: Cardinal;
    FEnabled, FRunning: Boolean;
    procedure SetEnabled(Value: Boolean);
    procedure SetInterval(Value: Cardinal);
    procedure Start;
    procedure Stop;
  public
    OnTimer: TTimerEvent;
    constructor Create(AOwner: TWindow; AInterval: Cardinal);
    destructor Destroy; override;
    procedure Timer; virtual;     { calls OnTimer }
    property Enabled: Boolean read FEnabled write SetEnabled;
    property Interval: Cardinal read FInterval write SetInterval;
    property Owner: TWindow read FOwner;
    property Id: UINT_PTR read FId;
  end;

  { Controls can report what happens in two ways, use either or both:
    - events:   Btn.OnClick := @SaveClick;   (procedure SaveClick(Sender: TObject))
    - messages: procedure IdSave(var Msg: TMessage); message id_First + id_Save;
    With events only, the id can simply be 0. }
  TControl = class(TWindow)
  protected
    procedure DoClick;
    procedure DoChange;
    procedure DoDblClick;
  public
    OnClick: TNotifyEvent;       { buttons, check boxes, radio buttons }
    OnChange: TNotifyEvent;      { edits, lists, combo boxes, sliders, scroll bars }
    OnDblClick: TNotifyEvent;    { list boxes }
    constructor Create(AParent: TWindow; AId: Integer; ATitle: PChar;
      X, Y, W, H: Integer);
    procedure SetupWindow; override;
  end;

  TButton = class(TControl)
  protected
    function WndClassName: PChar; override;
  public
    constructor Create(AParent: TWindow; AId: Integer; ATitle: PChar;
      X, Y, W, H: Integer; IsDefault: Boolean);
    procedure ParentNotify(var Msg: TMessage); override;
  end;

  TStatic = class(TControl)
  protected
    function WndClassName: PChar; override;
  end;

  TEdit = class(TControl)
  protected
    function WndClassName: PChar; override;
  public
    constructor Create(AParent: TWindow; AId: Integer; AText: PChar;
      X, Y, W, H: Integer; Multiline: Boolean);
    procedure ParentNotify(var Msg: TMessage); override;
    procedure SetSelection(StartPos, EndPos: Integer);
    procedure GetSelection(var StartPos, EndPos: Integer);
    procedure SelectAll;
    function IsModified: Boolean;
    procedure ClearModify;
    function CanUndo: Boolean;
    procedure Undo;
    procedure Cut;
    procedure Copy;
    procedure Paste;
    procedure DeleteSelection;
  end;

  TApplication = class
  public
    Name: PChar;
    MainWindow: TWindow;
    HAccTable: HACCEL;
    KBHandlerWnd: HWND;
    { an open modeless dialog (e.g. Find): gets Tab, Enter and Esc; set it
      when the dialog opens and back to 0 when it closes }
    ModelessWnd: HWND;
    { how the main window is first shown: SW_SHOWDEFAULT (as the program
      was started), or e.g. SW_SHOWMAXIMIZED; set it in InitMainWindow }
    CmdShow: Integer;
    Status: Integer;
    Terminated: Boolean;          { set when the program is quitting }
    constructor Create(AName: PChar);
    { handle waiting messages, then return: call it now and then in a
      long loop so the window stays responsive (redraws, buttons work) }
    procedure ProcessMessages;
    destructor Destroy; override;
    procedure InitMainWindow; virtual;
    procedure InitInstance; virtual;
    procedure Run; virtual;
    procedure MessageLoop; virtual;
    function ProcessAppMsg(var M: TMsg): Boolean; virtual;
  end;

  { A right-click (context) menu. Items are commands, like the main
    menu's: choosing one runs the window's  message cm_First + Cmd
    handler, so a popup item and a menu item can share one handler; or
    set OnCommand to handle them in one method instead. OnPopup runs just
    before it opens, to enable, disable or check items. Give it to a
    window or control as its PopupMenu, or open it yourself with Popup.
    Free it when done (the windows don't own it). }
  TPopupMenu = class
  private
    FMenu: HMENU;
    FOwned: Boolean;                  { False once it is another menu's submenu }
  public
    OnPopup: TNotifyEvent;
    OnCommand: TCommandEvent;
    constructor Create;
    destructor Destroy; override;
    procedure Add(Cmd: Integer; Caption: PChar);      { '&Copy'#9'Ctrl+C' }
    procedure AddW(Cmd: Integer; Caption: PWideChar);
    procedure AddSeparator;
    procedure AddSubmenu(Caption: PChar; Sub: TPopupMenu);   { this menu owns Sub's items }
    procedure Enable(Cmd: Integer; Value: Boolean);
    procedure Check(Cmd: Integer; Value: Boolean);
    procedure SetDefault(Cmd: Integer);                { shown in bold }
    { open at a screen point for Owner's window; returns the chosen
      command (0 = none), which has been carried out already }
    function Popup(Owner: TWindow; X, Y: Integer): Integer;
    function PopupAtCursor(Owner: TWindow): Integer;
    property Handle: HMENU read FMenu;
  end;

var
  App: TApplication = nil;
  OwletCodePage: UINT = CP_ACP;   { set to CP_UTF8 for UTF-8 source files }
  OwletFont: HFONT = 0;           { the system message font, used by controls }
  { High DPI: positions and sizes in Attr are in 96-DPI pixels (100%) and
    Owlet scales them to the screen. ScreenDpi is 96 at 100%, 120 at 125%,
    144 at 150%, 192 at 200%. Set OwletScaling := False before creating
    windows to turn this off. }
  ScreenDpi: Integer = 96;
  OwletScaling: Boolean = True;

{ 96-DPI pixels -> screen pixels, for Paint code and pixel font sizes }
function Scale(N: Integer): Integer;
{ screen pixels -> 96-DPI pixels }
function Unscale(N: Integer): Integer;

{ ---- numbers and strings, without SysUtils ---- }
function IntToStr(N: Int64): ShortString;
{ the number in S (spaces around it allowed): True and Value if S is one }
function TryStrToInt(const S: ShortString; var Value: Integer): Boolean;
{ the number in S, or Default if it isn't one }
function StrToIntDef(const S: ShortString; Default: Integer): Integer;
{ X with a fixed number of decimals: FloatToStr(2.5, 2) = '2.50' }
function FloatToStr(X: Double; Decimals: Integer): ShortString;
{ a comma works as the decimal point too: '2,5' = 2.5 }
function TryStrToFloat(const S: ShortString; var Value: Double): Boolean;
function StrToFloatDef(const S: ShortString; Default: Double): Double;
function Trim(const S: ShortString): ShortString;     { without spaces around }

{ PChar (OwletCodePage) -> new UTF-16 string; release it with FreeMem }
function WideAlloc(S: PChar): PWideChar;
{ UTF-16 -> Buf in OwletCodePage (cut to MaxLen-1); returns the length }
function WideToBuf(W: PWideChar; Buf: PChar; MaxLen: Integer): Integer;

implementation

{ ---- Unicode API, imported directly ---- }

type
  TWndClassW = record
    style: UINT;
    lpfnWndProc: Pointer;
    cbClsExtra, cbWndExtra: Integer;
    hInstance: HINST;
    hIcon: HICON;
    hCursor: HCURSOR;
    hbrBackground: HBRUSH;
    lpszMenuName, lpszClassName: PWideChar;
  end;

const
  user32 = 'user32.dll';
  kernel32 = 'kernel32.dll';

function OwRegisterClass(const WC: TWndClassW): ATOM; stdcall;
  external user32 name 'RegisterClassW';
function OwCreateWindowEx(ExStyle: DWORD; ClassName, WindowName: PWideChar;
  Style: DWORD; X, Y, W, H: Integer; Parent: HWND; Menu: HMENU;
  Inst: HINST; Param: Pointer): HWND; stdcall;
  external user32 name 'CreateWindowExW';
function OwDefWindowProc(Wnd: HWND; Msg: UINT; wP: WPARAM; lP: LPARAM): LRESULT;
  stdcall; external user32 name 'DefWindowProcW';
function OwCallWindowProc(Proc: Pointer; Wnd: HWND; Msg: UINT; wP: WPARAM;
  lP: LPARAM): LRESULT; stdcall; external user32 name 'CallWindowProcW';
function OwSetWindowText(Wnd: HWND; S: PWideChar): BOOL; stdcall;
  external user32 name 'SetWindowTextW';
function OwGetWindowText(Wnd: HWND; Buf: PWideChar; MaxLen: Integer): Integer;
  stdcall; external user32 name 'GetWindowTextW';
function OwGetWindowTextLength(Wnd: HWND): Integer; stdcall;
  external user32 name 'GetWindowTextLengthW';
function OwGetMessage(var M: TMsg; Wnd: HWND; First, Last: UINT): LongInt;
  stdcall; external user32 name 'GetMessageW';
function OwDispatchMessage(const M: TMsg): LRESULT; stdcall;
  external user32 name 'DispatchMessageW';
function OwPeekMessage(var M: TMsg; Wnd: HWND; First, Last, Remove: UINT): BOOL;
  stdcall; external user32 name 'PeekMessageW';
function OwIsDialogMessage(Dlg: HWND; var M: TMsg): BOOL; stdcall;
  external user32 name 'IsDialogMessageW';
function OwTranslateAccelerator(Wnd: HWND; Acc: HACCEL; var M: TMsg): Integer;
  stdcall; external user32 name 'TranslateAcceleratorW';
function OwGetAncestor(Wnd: HWND; Flags: UINT): HWND;
  stdcall; external user32 name 'GetAncestor';
function OwGetCaretPos(var P: TPoint): BOOL;
  stdcall; external user32 name 'GetCaretPos';
function OwClientToScreen(Wnd: HWND; var P: TPoint): BOOL;
  stdcall; external user32 name 'ClientToScreen';
function OwGetCursorPos(var P: TPoint): BOOL;
  stdcall; external user32 name 'GetCursorPos';
{$IFDEF CPU64}
function OwSetWindowLongPtr(Wnd: HWND; Index: Integer; Value: PtrInt): PtrInt;
  stdcall; external user32 name 'SetWindowLongPtrW';
function OwGetWindowLongPtr(Wnd: HWND; Index: Integer): PtrInt;
  stdcall; external user32 name 'GetWindowLongPtrW';
{$ELSE}
function OwSetWindowLongPtr(Wnd: HWND; Index: Integer; Value: PtrInt): PtrInt;
  stdcall; external user32 name 'SetWindowLongW';
function OwGetWindowLongPtr(Wnd: HWND; Index: Integer): PtrInt;
  stdcall; external user32 name 'GetWindowLongW';
{$ENDIF}
function OwMultiByteToWideChar(CodePage: UINT; Flags: DWORD; Src: PChar;
  SrcLen: Integer; Dest: PWideChar; DestLen: Integer): Integer; stdcall;
  external kernel32 name 'MultiByteToWideChar';
function OwWideCharToMultiByte(CodePage: UINT; Flags: DWORD; Src: PWideChar;
  SrcLen: Integer; Dest: PChar; DestLen: Integer; DefChar: PChar;
  UsedDef: Pointer): Integer; stdcall;
  external kernel32 name 'WideCharToMultiByte';

type
  TInitCommonControlsEx = record
    dwSize, dwICC: DWORD;
  end;

function OwInitCommonControlsEx(var ICC: TInitCommonControlsEx): BOOL; stdcall;
  external 'comctl32.dll' name 'InitCommonControlsEx';

{ ---- DPI ---- }

function Scale(N: Integer): Integer;
begin
  if OwletScaling then
    Result := MulDiv(N, ScreenDpi, 96)
  else
    Result := N;
end;

function Unscale(N: Integer): Integer;
begin
  if OwletScaling then
    Result := MulDiv(N, 96, ScreenDpi)
  else
    Result := N;
end;

{ ---- numbers and strings ---- }

function IntToStr(N: Int64): ShortString;
begin
  Str(N, Result);
end;

function Trim(const S: ShortString): ShortString;
var
  A, B: Integer;
begin
  A := 1;
  B := Length(S);
  while (A <= B) and (S[A] <= ' ') do Inc(A);
  while (B >= A) and (S[B] <= ' ') do Dec(B);
  Result := Copy(S, A, B - A + 1);
end;

function TryStrToInt(const S: ShortString; var Value: Integer): Boolean;
var
  T: ShortString;
  V, Code: Integer;
begin
  T := Trim(S);
  Val(T, V, Code);
  Result := (T <> '') and (Code = 0);
  if Result then
    Value := V;
end;

function StrToIntDef(const S: ShortString; Default: Integer): Integer;
begin
  Result := Default;
  TryStrToInt(S, Result);
end;

function FloatToStr(X: Double; Decimals: Integer): ShortString;
begin
  if Decimals < 0 then Decimals := 0;
  Str(X:0:Decimals, Result);
end;

function TryStrToFloat(const S: ShortString; var Value: Double): Boolean;
var
  T: ShortString;
  V: Double;
  I, Code: Integer;
begin
  T := Trim(S);
  for I := 1 to Length(T) do
    if T[I] = ',' then
      T[I] := '.';
  Val(T, V, Code);
  Result := (T <> '') and (Code = 0);
  if Result then
    Value := V;
end;

function StrToFloatDef(const S: ShortString; Default: Double): Double;
begin
  Result := Default;
  TryStrToFloat(S, Result);
end;

{ outer window size for a client area of W x H (96-DPI pixels) }
function OuterSize(Style, ExStyle: DWORD; HasMenu: Boolean;
  W, H: Integer): TPoint;
var
  R: TRect;
begin
  R.Left := 0;
  R.Top := 0;
  R.Right := Scale(W);
  R.Bottom := Scale(H);
  AdjustWindowRectEx(@R, Style, HasMenu, ExStyle);
  Result.X := R.Right - R.Left;
  Result.Y := R.Bottom - R.Top;
end;

{ ---- conversions ---- }

function WideAlloc(S: PChar): PWideChar;
var
  N: Integer;
begin
  if S = nil then
    Exit(nil);
  N := OwMultiByteToWideChar(OwletCodePage, 0, S, -1, nil, 0);  { incl. #0 }
  if N < 1 then
    N := 1;
  GetMem(Result, N * SizeOf(WideChar));
  if OwMultiByteToWideChar(OwletCodePage, 0, S, -1, Result, N) = 0 then
    Result[0] := #0;
  Result[N - 1] := #0;
end;

function WideToBuf(W: PWideChar; Buf: PChar; MaxLen: Integer): Integer;
var
  N: Integer;
  Tmp: PChar;
begin
  Result := 0;
  if MaxLen < 1 then
    Exit;
  Buf[0] := #0;
  if W = nil then
    Exit;
  N := OwWideCharToMultiByte(OwletCodePage, 0, W, -1, nil, 0, nil, nil);
  if N < 1 then
    Exit;
  GetMem(Tmp, N);
  OwWideCharToMultiByte(OwletCodePage, 0, W, -1, Tmp, N, nil, nil);
  lstrcpyn(Buf, Tmp, MaxLen);
  FreeMem(Tmp);
  Result := lstrlen(Buf);
end;

{ ---- window procedure shared by Owlet windows and subclassed controls ---- }

function OwletWndProc(Wnd: HWND; Msg: UINT; wP: WPARAM; lP: LPARAM): LRESULT; stdcall;
var
  W: TWindow;
  M: TMessage;
  Min: TPoint;
begin
  W := TWindow(Pointer(OwGetWindowLongPtr(Wnd, GWLP_USERDATA)));
  if W = nil then
  begin
    if Msg <> WM_NCCREATE then
      Exit(OwDefWindowProc(Wnd, Msg, wP, lP));
    W := TWindow(PCreateStruct(lP)^.lpCreateParams);
    W.HWindow := Wnd;
    OwSetWindowLongPtr(Wnd, GWLP_USERDATA, PtrInt(Pointer(W)));
  end;
  M.Msg := Msg;
  M.WParam := wP;
  M.LParam := lP;
  M.Result := 0;
  W.Dispatch(M);
  Result := M.Result;
  { built-in behaviour, whatever the window's own handlers do }
  case Msg of
    WM_SIZE:
      if (wP <> SIZE_MINIMIZED) and (W.FFirstChild <> nil) then
        W.ArrangeChildren;
    WM_GETMINMAXINFO:
      if (W.MinWidth > 0) or (W.MinHeight > 0) then
      begin
        Min := OuterSize(W.Attr.Style, W.Attr.ExStyle, W.Attr.Menu <> 0,
          W.MinWidth, W.MinHeight);
        if W.MinWidth > 0 then PMinMaxInfo(lP)^.ptMinTrackSize.X := Min.X;
        if W.MinHeight > 0 then PMinMaxInfo(lP)^.ptMinTrackSize.Y := Min.Y;
      end;
  end;
end;

{ ---- TWindow ---- }

constructor TWindow.Create(AParent: TWindow; ATitle: PChar);
begin
  inherited Create;
  FParent := AParent;
  Attr.Title := ATitle;
  Anchors := [akLeft, akTop];
  if AParent = nil then
  begin
    Attr.Style := WS_OVERLAPPEDWINDOW;
    Attr.X := CW_USEDEFAULT;
    Attr.Y := CW_USEDEFAULT;
    Attr.W := CW_USEDEFAULT;
    Attr.H := CW_USEDEFAULT;
  end
  else
  begin
    Attr.Style := WS_CHILD or WS_VISIBLE;
    AParent.AddChild(Self);
  end;
end;

procedure TWindow.SetClientSize(W, H: Integer);
begin
  FClientW := W;
  FClientH := H;
end;

destructor TWindow.Destroy;
var
  C, N: TWindow;
begin
  while FFirstTimer <> nil do
    FFirstTimer.Free;              { each timer unlinks itself }
  C := FFirstChild;
  while C <> nil do
  begin
    N := C.FNextSibling;
    C.FParent := nil;
    C.Free;
    C := N;
  end;
  FFirstChild := nil;
  if HWindow <> 0 then
    DestroyWindow(HWindow);
  if FParent <> nil then
    FParent.RemoveChild(Self);
  if FTitleCopy <> nil then
    FreeMem(FTitleCopy);
  inherited Destroy;
end;

procedure TWindow.AddChild(C: TWindow);
var
  P: TWindow;
begin
  if FFirstChild = nil then
    FFirstChild := C
  else
  begin
    P := FFirstChild;
    while P.FNextSibling <> nil do
      P := P.FNextSibling;
    P.FNextSibling := C;
  end;
end;

procedure TWindow.RemoveChild(C: TWindow);
var
  P: TWindow;
begin
  if FFirstChild = C then
    FFirstChild := C.FNextSibling
  else
  begin
    P := FFirstChild;
    while (P <> nil) and (P.FNextSibling <> C) do
      P := P.FNextSibling;
    if P <> nil then
      P.FNextSibling := C.FNextSibling;
  end;
  C.FNextSibling := nil;
end;

function TWindow.WndClassName: PChar;
begin
  Result := OwletClassName;
end;

function TWindow.CreateWnd: Boolean;
var
  PWnd, Wnd: HWND;
  MenuOrId: HMENU;
  ClassW, TitleW: PWideChar;
  R: TRect;
  X, Y, W, H: Integer;
  Outer: TPoint;
begin
  if FParent <> nil then PWnd := FParent.HWindow else PWnd := OwnerWnd;
  if Attr.Style and WS_CHILD <> 0 then
    MenuOrId := HMENU(Attr.Id)
  else
    MenuOrId := Attr.Menu;

  { Attr is in 96-DPI pixels: scale to the screen }
  X := Attr.X;  Y := Attr.Y;  W := Attr.W;  H := Attr.H;
  if X <> CW_USEDEFAULT then X := Scale(X);
  if Y <> CW_USEDEFAULT then Y := Scale(Y);
  if (FParent = nil) and (FClientW > 0) then
  begin                              { SetClientSize: add frame and menu }
    Outer := OuterSize(Attr.Style, Attr.ExStyle, Attr.Menu <> 0,
      FClientW, FClientH);
    W := Outer.X;
    H := Outer.Y;
  end
  else
  begin
    if W <> CW_USEDEFAULT then W := Scale(W);
    if H <> CW_USEDEFAULT then H := Scale(H);
  end;

  ClassW := WideAlloc(WndClassName);
  TitleW := WideAlloc(Attr.Title);
  Wnd := OwCreateWindowEx(Attr.ExStyle, ClassW, TitleW, Attr.Style,
    X, Y, W, H, PWnd, MenuOrId, HInstance, Pointer(Self));
  FreeMem(ClassW);
  if TitleW <> nil then
    FreeMem(TitleW);
  Result := Wnd <> 0;
  if not Result then
    Exit;
  { Owlet-class windows are already bound in WM_NCCREATE;
    standard controls (BUTTON, EDIT, ...) are bound here by subclassing. }
  if OwGetWindowLongPtr(Wnd, GWLP_USERDATA) = 0 then
  begin
    HWindow := Wnd;
    Subclass;
  end;
  { remember where this child was placed, and in how big a parent,
    so anchors can keep its distances when the parent is resized }
  if FParent <> nil then
  begin
    GetClientRect(PWnd, @R);
    FParentW := R.Right;
    FParentH := R.Bottom;
    FDesign.Left := X;               { in screen pixels, like the parent }
    FDesign.Top := Y;
    FDesign.Right := X + W;
    FDesign.Bottom := Y + H;
  end;
  StartTimers;                     { timers created before the window existed }
  SetupWindow;
end;

{ move and stretch the children by their anchors (on WM_SIZE) }
procedure TWindow.ArrangeChildren;
var
  R: TRect;
  C: TWindow;
  DW, DH, X, Y, W, H, N: Integer;
  Pos: THandle;
begin
  GetClientRect(HWindow, @R);
  N := 0;
  C := FFirstChild;
  while C <> nil do
  begin
    if (C.HWindow <> 0) and (C.Anchors <> [akLeft, akTop]) then Inc(N);
    C := C.FNextSibling;
  end;
  if N = 0 then
    Exit;
  Pos := BeginDeferWindowPos(N);   { move them all at once: no flicker }
  C := FFirstChild;
  while C <> nil do
  begin
    if (C.HWindow <> 0) and (C.Anchors <> [akLeft, akTop]) and (Pos <> 0) then
    begin
      DW := R.Right - C.FParentW;
      DH := R.Bottom - C.FParentH;
      X := C.FDesign.Left;
      Y := C.FDesign.Top;
      W := C.FDesign.Right - C.FDesign.Left;
      H := C.FDesign.Bottom - C.FDesign.Top;
      if akRight in C.Anchors then
      begin
        if akLeft in C.Anchors then Inc(W, DW) else Inc(X, DW);
      end
      else if not (akLeft in C.Anchors) then
        Inc(X, DW div 2);              { neither edge: keep centred }
      if akBottom in C.Anchors then
      begin
        if akTop in C.Anchors then Inc(H, DH) else Inc(Y, DH);
      end
      else if not (akTop in C.Anchors) then
        Inc(Y, DH div 2);
      if W < 0 then W := 0;
      if H < 0 then H := 0;
      Pos := DeferWindowPos(Pos, C.HWindow, 0, X, Y, W, H,
        SWP_NOZORDER or SWP_NOACTIVATE);
    end;
    C := C.FNextSibling;
  end;
  if Pos <> 0 then
    EndDeferWindowPos(Pos);
end;

procedure TWindow.StartTimers;
var
  T: TTimer;
begin
  T := FFirstTimer;
  while T <> nil do
  begin
    T.Start;
    T := T.FNext;
  end;
end;

procedure TWindow.OwTimer(var Msg: TMessage);
var
  T: TTimer;
begin
  T := FFirstTimer;
  while (T <> nil) and (T.FId <> UINT_PTR(Msg.WParam)) do
    T := T.FNext;
  if T <> nil then
    T.Timer
  else
    DefaultHandler(Msg);
end;

procedure TWindow.Subclass;
begin
  OwSetWindowLongPtr(HWindow, GWLP_USERDATA, PtrInt(Pointer(Self)));
  FDefProc := Pointer(OwSetWindowLongPtr(HWindow, GWLP_WNDPROC,
    PtrInt(@OwletWndProc)));
end;

procedure TWindow.SetupWindow;
var
  C: TWindow;
begin
  C := FFirstChild;
  while C <> nil do
  begin
    C.CreateWnd;
    C := C.FNextSibling;
  end;
end;

function TWindow.CanClose: Boolean;
begin
  Result := True;
end;

procedure TWindow.Paint(DC: HDC; var PS: TPaintStruct);
begin
end;

procedure TWindow.DefaultHandler(var Message);
begin
  with TMessage(Message) do
    if Msg >= cm_First then
      FUnhandled := True
    else if FDefProc <> nil then
      TMessage(Message).Result :=
        OwCallWindowProc(FDefProc, HWindow, Msg, WParam, LParam)
    else
      TMessage(Message).Result := OwDefWindowProc(HWindow, Msg, WParam, LParam);
end;

{ The Owlet object of a window, or nil if the window isn't one of ours.
  Common Controls 6 may chain its own window procedure in front of ours
  (toolbars do, for their tooltips), so a control whose procedure isn't
  ours is also looked up among its parent's Owlet children. }
function OwletObject(Wnd: HWND): TWindow;
var
  P: TWindow;
begin
  Result := nil;
  if Wnd = 0 then
    Exit;
  if OwGetWindowLongPtr(Wnd, GWLP_WNDPROC) = PtrInt(@OwletWndProc) then
    Result := TWindow(Pointer(OwGetWindowLongPtr(Wnd, GWLP_USERDATA)))
  else
  begin
    P := OwletObject(GetParent(Wnd));
    if P <> nil then
    begin
      Result := P.FFirstChild;
      while (Result <> nil) and (Result.HWindow <> Wnd) do
        Result := Result.FNextSibling;
    end;
  end;
end;

procedure TWindow.ParentNotify(var Msg: TMessage);
begin
end;

function TWindow.CommandSource: Boolean;
begin
  Result := False;
end;

procedure TWindow.Notify(var Msg: TMessage);
begin
  Msg.Result := 0;
end;

type
  POwNMHdr = ^TOwNMHdr;
  TOwNMHdr = record
    hwndFrom: HWND;
    idFrom: PtrUInt;
    code: LongInt;
  end;

{ right click or menu key: this window's popup menu, if it has one;
  otherwise the usual handling, which hands the message to the parent }
procedure TWindow.OwContextMenu(var Msg: TMessage);
var
  X, Y: Integer;
  P: TPoint;
  R: TRect;
begin
  if PopupMenu = nil then
  begin
    DefaultHandler(Msg);
    Exit;
  end;
  if DWORD(Msg.LParam) = $FFFFFFFF then
  begin                                { from the keyboard: at the caret, or
                                         near the window's top-left corner }
    if (GetFocus = HWindow) and OwGetCaretPos(P) then
      Inc(P.Y, Scale(16))
    else
    begin
      P.X := Scale(8);
      P.Y := Scale(8);
    end;
    OwClientToScreen(HWindow, P);
    GetWindowRect(HWindow, @R);        { keep it on the window }
    if P.Y > R.Bottom then P.Y := R.Bottom;
    if P.X > R.Right then P.X := R.Right;
    X := P.X;
    Y := P.Y;
  end
  else
  begin
    X := SmallInt(LoWord(Msg.LParam));  { negative on screens left of the main one }
    Y := SmallInt(HiWord(Msg.LParam));
  end;
  PopupMenu.Popup(Self, X, Y);
  Msg.Result := 0;
end;

procedure TWindow.OwNotify(var Msg: TMessage);
var
  C: TWindow;
begin
  C := nil;
  if Msg.LParam <> 0 then
    C := OwletObject(POwNMHdr(Msg.LParam)^.hwndFrom);
  if (C <> nil) and (C.FParent = Self) then
    C.Notify(Msg)
  else
    DefaultHandler(Msg);
end;

procedure TWindow.SetBounds(X, Y, W, H: Integer);
var
  R: TRect;
begin
  if HWindow <> 0 then
    SetWindowPos(HWindow, 0, X, Y, W, H, SWP_NOZORDER or SWP_NOACTIVATE);
  if (FParent <> nil) and (FParent.HWindow <> 0) then
  begin
    GetClientRect(FParent.HWindow, @R);
    FParentW := R.Right;
    FParentH := R.Bottom;
  end;
  FDesign.Left := X;
  FDesign.Top := Y;
  FDesign.Right := X + W;
  FDesign.Bottom := Y + H;
end;

procedure TWindow.RouteToId(var Msg: TMessage; Id: Integer);
var
  Cmd: TMessage;
  C: TWindow;
begin
  C := OwletObject(HWND(Msg.LParam));
  if C <> nil then
    C.ParentNotify(Msg);
  Cmd := Msg;
  Cmd.Msg := id_First + Cardinal(Id and $FFFF);
  FUnhandled := False;
  Dispatch(Cmd);
  if FUnhandled then
    DefaultHandler(Msg)
  else
    Msg.Result := Cmd.Result;
end;

procedure TWindow.OwCommand(var Msg: TMessage);
var
  Cmd: TMessage;
  C: TWindow;
begin
  if Msg.LParam <> 0 then
  begin
    C := OwletObject(HWND(Msg.LParam));
    if (C = nil) or not C.CommandSource then
    begin
      RouteToId(Msg, LoWord(Msg.WParam));
      Exit;
    end;
    Msg.Result := 0;
    C.ParentNotify(Msg);             { a toolbar's OnButtonClick }
    if Msg.Result <> 0 then
    begin
      Msg.Result := 0;
      Exit;
    end;
  end;
  if Assigned(OnCommand) then
  begin
    OnCommand(Self, LoWord(Msg.WParam));
    Msg.Result := 0;
    Exit;
  end;
  Cmd := Msg;
  Cmd.Msg := cm_First + LoWord(Msg.WParam);
  FUnhandled := False;
  Dispatch(Cmd);
  if FUnhandled then
    DefaultHandler(Msg)
  else
    Msg.Result := Cmd.Result;
end;

procedure TWindow.OwHScroll(var Msg: TMessage);
begin
  if Msg.LParam <> 0 then          { from a scroll bar or trackbar control }
    RouteToId(Msg, GetDlgCtrlID(HWND(Msg.LParam)))
  else
    DefaultHandler(Msg);           { the window's own scroll bar }
end;

procedure TWindow.OwVScroll(var Msg: TMessage);
begin
  if Msg.LParam <> 0 then
    RouteToId(Msg, GetDlgCtrlID(HWND(Msg.LParam)))
  else
    DefaultHandler(Msg);
end;

procedure TWindow.OwPaint(var Msg: TMessage);
var
  PS: TPaintStruct;
  DC: HDC;
begin
  if FDefProc <> nil then
  begin
    DefaultHandler(Msg);
    Exit;
  end;
  DC := BeginPaint(HWindow, @PS);
  Paint(DC, PS);
  EndPaint(HWindow, @PS);
end;

procedure TWindow.OwClose(var Msg: TMessage);
begin
  if FDefProc <> nil then
    DefaultHandler(Msg)
  else if CanClose then
    DestroyWindow(HWindow);
end;

procedure TWindow.OwDestroy(var Msg: TMessage);
begin
  if (App <> nil) and (App.MainWindow = Self) then
    PostQuitMessage(0);
  DefaultHandler(Msg);
end;

procedure TWindow.OwNCDestroy(var Msg: TMessage);
var
  T: TTimer;
begin
  DefaultHandler(Msg);
  T := FFirstTimer;                { Windows has removed the window's timers }
  while T <> nil do
  begin
    T.FRunning := False;
    T := T.FNext;
  end;
  if FDefProc <> nil then
    OwSetWindowLongPtr(HWindow, GWLP_WNDPROC, PtrInt(FDefProc));
  OwSetWindowLongPtr(HWindow, GWLP_USERDATA, 0);
  if (App <> nil) and (App.KBHandlerWnd = HWindow) then
    App.KBHandlerWnd := 0;
  FDefProc := nil;
  HWindow := 0;
end;

procedure TWindow.Show(Cmd: Integer);
begin
  ShowWindow(HWindow, Cmd);
end;

procedure TWindow.SetText(S: PChar);
var
  W: PWideChar;
  N: Integer;
begin
  if HWindow = 0 then
  begin                      { not created yet: it is created with this text }
    if FTitleCopy <> nil then
      FreeMem(FTitleCopy);
    FTitleCopy := nil;
    if S <> nil then
    begin
      N := 0;
      while S[N] <> #0 do Inc(N);
      GetMem(FTitleCopy, N + 1);
      Move(S^, FTitleCopy^, N + 1);
    end;
    Attr.Title := FTitleCopy;
    Exit;
  end;
  W := WideAlloc(S);
  OwSetWindowText(HWindow, W);
  if W <> nil then
    FreeMem(W);
end;

function TWindow.GetText(Buf: PChar; MaxLen: Integer): Integer;
var
  N: Integer;
  W: PWideChar;
begin
  if HWindow = 0 then
  begin                      { not created yet: the text it will get }
    Result := 0;
    if MaxLen <= 0 then
      Exit;
    if Attr.Title <> nil then
      while (Attr.Title[Result] <> #0) and (Result < MaxLen - 1) do
      begin
        Buf[Result] := Attr.Title[Result];
        Inc(Result);
      end;
    Buf[Result] := #0;
    Exit;
  end;
  N := OwGetWindowTextLength(HWindow) + 1;
  GetMem(W, N * SizeOf(WideChar));
  OwGetWindowText(HWindow, W, N);
  Result := WideToBuf(W, Buf, MaxLen);
  FreeMem(W);
end;

function TWindow.GetTextLen: Integer;
var
  N: Integer;
  W: PWideChar;
begin
  N := OwGetWindowTextLength(HWindow);
  if N = 0 then
    Exit(0);
  GetMem(W, (N + 1) * SizeOf(WideChar));
  OwGetWindowText(HWindow, W, N + 1);
  Result := OwWideCharToMultiByte(OwletCodePage, 0, W, -1, nil, 0, nil, nil) - 1;
  if Result < 0 then
    Result := 0;
  FreeMem(W);
end;

function TWindow.GetTextStr: ShortString;
var
  Buf: array[0..255] of Char;
begin
  Buf[0] := #0;
  GetText(Buf, SizeOf(Buf));
  Result := PChar(Buf);
end;

procedure TWindow.SetTextStr(const S: ShortString);
var
  Buf: array[0..255] of Char;
begin
  if Length(S) > 0 then
    Move(S[1], Buf[0], Length(S));
  Buf[Length(S)] := #0;
  SetText(Buf);
end;

procedure TWindow.BeginUpdate;
begin
  Inc(FUpdateCount);
  { a hidden window draws nothing anyway, and switching drawing back on
    would make it visible: pause only a visible one }
  if (FUpdateCount = 1) and (HWindow <> 0) and IsWindowVisible(HWindow) then
  begin
    SendMessage(HWindow, WM_SETREDRAW, 0, 0);
    FUpdatePaused := True;
  end;
end;

procedure TWindow.EndUpdate;
begin
  if FUpdateCount = 0 then
    Exit;
  Dec(FUpdateCount);
  if (FUpdateCount = 0) and FUpdatePaused then
  begin
    FUpdatePaused := False;
    if HWindow <> 0 then
    begin
      SendMessage(HWindow, WM_SETREDRAW, 1, 0);
      Redraw;
    end;
  end;
end;

procedure TWindow.Invalidate;
begin
  if HWindow <> 0 then
    InvalidateRect(HWindow, nil, True);
end;

procedure TWindow.Redraw;
begin
  if HWindow <> 0 then
    RedrawWindow(HWindow, nil, 0, RDW_ERASE or RDW_FRAME or RDW_INVALIDATE or
      RDW_ALLCHILDREN or RDW_UPDATENOW);
end;

procedure TWindow.SetTextW(S: PWideChar);
begin
  OwSetWindowText(HWindow, S);
end;

function TWindow.GetTextW(Buf: PWideChar; MaxLen: Integer): Integer;
begin
  Result := OwGetWindowText(HWindow, Buf, MaxLen);
end;

function TWindow.GetTextLenW: Integer;
begin
  Result := OwGetWindowTextLength(HWindow);
end;

procedure TWindow.SetFont(Font: HFONT);
begin
  SendMessage(HWindow, WM_SETFONT, WPARAM(Font), 1);
end;

procedure TWindow.EnableKBHandler;
begin
  if App <> nil then
    App.KBHandlerWnd := HWindow;
end;

{ ---- TTimer ---- }

var
  NextTimerId: UINT_PTR = $4000;

constructor TTimer.Create(AOwner: TWindow; AInterval: Cardinal);
begin
  inherited Create;
  FOwner := AOwner;
  FInterval := AInterval;
  FId := NextTimerId;
  Inc(NextTimerId);
  FNext := AOwner.FFirstTimer;
  AOwner.FFirstTimer := Self;
  FEnabled := True;
  Start;                           { only if the window already exists }
end;

destructor TTimer.Destroy;
var
  P: TTimer;
begin
  Stop;
  if FOwner.FFirstTimer = Self then
    FOwner.FFirstTimer := FNext
  else
  begin
    P := FOwner.FFirstTimer;
    while (P <> nil) and (P.FNext <> Self) do
      P := P.FNext;
    if P <> nil then
      P.FNext := FNext;
  end;
  inherited Destroy;
end;

procedure TTimer.Start;
begin
  if FEnabled and (FInterval > 0) and (FOwner.HWindow <> 0) then
  begin
    SetTimer(FOwner.HWindow, FId, FInterval, nil);   { restarts if running }
    FRunning := True;
  end;
end;

procedure TTimer.Stop;
begin
  if FRunning and (FOwner.HWindow <> 0) then
    KillTimer(FOwner.HWindow, FId);
  FRunning := False;
end;

procedure TTimer.SetEnabled(Value: Boolean);
begin
  FEnabled := Value;
  if Value then
    Start
  else
    Stop;
end;

procedure TTimer.SetInterval(Value: Cardinal);
begin
  FInterval := Value;
  if Value = 0 then
    Stop
  else if FRunning then
    Start;
end;

procedure TTimer.Timer;
begin
  if Assigned(OnTimer) then
    OnTimer(Self);
end;

{ ---- TControl and standard controls ---- }

constructor TControl.Create(AParent: TWindow; AId: Integer; ATitle: PChar;
  X, Y, W, H: Integer);
begin
  inherited Create(AParent, ATitle);
  Attr.Style := Attr.Style or WS_GROUP;   { radio buttons clear this }
  Attr.Id := AId;
  Attr.X := X;
  Attr.Y := Y;
  Attr.W := W;
  Attr.H := H;
end;

procedure TControl.SetupWindow;
begin
  SendMessage(HWindow, WM_SETFONT, WPARAM(OwletFont), 0);
  inherited SetupWindow;
end;

procedure TControl.DoClick;
begin
  if Assigned(OnClick) then
    OnClick(Self);
end;

procedure TControl.DoChange;
begin
  if Assigned(OnChange) then
    OnChange(Self);
end;

procedure TControl.DoDblClick;
begin
  if Assigned(OnDblClick) then
    OnDblClick(Self);
end;

procedure TButton.ParentNotify(var Msg: TMessage);
begin
  if HiWord(Msg.WParam) = BN_CLICKED then
    DoClick;
end;

constructor TButton.Create(AParent: TWindow; AId: Integer; ATitle: PChar;
  X, Y, W, H: Integer; IsDefault: Boolean);
begin
  inherited Create(AParent, AId, ATitle, X, Y, W, H);
  Attr.Style := Attr.Style or WS_TABSTOP;
  if IsDefault then
    Attr.Style := Attr.Style or BS_DEFPUSHBUTTON
  else
    Attr.Style := Attr.Style or BS_PUSHBUTTON;
end;

function TButton.WndClassName: PChar;
begin
  Result := 'BUTTON';
end;

function TStatic.WndClassName: PChar;
begin
  Result := 'STATIC';
end;

constructor TEdit.Create(AParent: TWindow; AId: Integer; AText: PChar;
  X, Y, W, H: Integer; Multiline: Boolean);
begin
  inherited Create(AParent, AId, AText, X, Y, W, H);
  Attr.ExStyle := WS_EX_CLIENTEDGE;
  Attr.Style := Attr.Style or WS_TABSTOP or ES_AUTOHSCROLL;
  if Multiline then
    Attr.Style := Attr.Style or ES_MULTILINE or ES_AUTOVSCROLL or
      ES_WANTRETURN or WS_VSCROLL;
end;

function TEdit.WndClassName: PChar;
begin
  Result := 'EDIT';
end;

procedure TEdit.ParentNotify(var Msg: TMessage);
begin
  if HiWord(Msg.WParam) = EN_CHANGE then
    DoChange;
end;

procedure TEdit.SetSelection(StartPos, EndPos: Integer);
begin
  SendMessage(HWindow, EM_SETSEL, StartPos, EndPos);
end;

procedure TEdit.GetSelection(var StartPos, EndPos: Integer);
begin
  SendMessage(HWindow, EM_GETSEL, WPARAM(@StartPos), LPARAM(@EndPos));
end;

procedure TEdit.SelectAll;
begin
  SendMessage(HWindow, EM_SETSEL, 0, -1);
end;

function TEdit.IsModified: Boolean;
begin
  Result := SendMessage(HWindow, EM_GETMODIFY, 0, 0) <> 0;
end;

procedure TEdit.ClearModify;
begin
  SendMessage(HWindow, EM_SETMODIFY, 0, 0);
end;

function TEdit.CanUndo: Boolean;
begin
  Result := SendMessage(HWindow, EM_CANUNDO, 0, 0) <> 0;
end;

procedure TEdit.Undo;
begin
  SendMessage(HWindow, WM_UNDO, 0, 0);
end;

procedure TEdit.Cut;
begin
  SendMessage(HWindow, WM_CUT, 0, 0);
end;

procedure TEdit.Copy;
begin
  SendMessage(HWindow, WM_COPY, 0, 0);
end;

procedure TEdit.Paste;
begin
  SendMessage(HWindow, WM_PASTE, 0, 0);
end;

procedure TEdit.DeleteSelection;
begin
  SendMessage(HWindow, WM_CLEAR, 0, 0);
end;

{ ---- TApplication ---- }

{ ---- TPopupMenu ---- }

function OwAppendMenuW(Menu: HMENU; Flags: UINT; Id: PtrUInt; Text: PWideChar): BOOL;
  stdcall; external user32 name 'AppendMenuW';
function OwTrackPopupMenu(Menu: HMENU; Flags: UINT; X, Y, Reserved: Integer;
  Wnd: HWND; R: Pointer): Integer; stdcall; external user32 name 'TrackPopupMenu';
function OwSetMenuDefaultItem(Menu: HMENU; Item, ByPos: UINT): BOOL;
  stdcall; external user32 name 'SetMenuDefaultItem';

constructor TPopupMenu.Create;
begin
  inherited Create;
  FMenu := CreatePopupMenu;
  FOwned := True;
end;

destructor TPopupMenu.Destroy;
begin
  if FOwned and (FMenu <> 0) then
    DestroyMenu(FMenu);
  inherited Destroy;
end;

procedure TPopupMenu.AddW(Cmd: Integer; Caption: PWideChar);
begin
  OwAppendMenuW(FMenu, MF_STRING, Cmd, Caption);
end;

procedure TPopupMenu.Add(Cmd: Integer; Caption: PChar);
var
  W: PWideChar;
begin
  if Caption = nil then Caption := '';
  W := WideAlloc(Caption);
  AddW(Cmd, W);
  FreeMem(W);
end;

procedure TPopupMenu.AddSeparator;
begin
  OwAppendMenuW(FMenu, MF_SEPARATOR, 0, nil);
end;

procedure TPopupMenu.AddSubmenu(Caption: PChar; Sub: TPopupMenu);
var
  W: PWideChar;
begin
  if Caption = nil then Caption := '';
  W := WideAlloc(Caption);
  OwAppendMenuW(FMenu, MF_POPUP, PtrUInt(Sub.FMenu), W);
  FreeMem(W);
  Sub.FOwned := False;                 { destroyed together with this menu }
end;

procedure TPopupMenu.Enable(Cmd: Integer; Value: Boolean);
begin
  if Value then
    EnableMenuItem(FMenu, Cmd, MF_BYCOMMAND or MF_ENABLED)
  else
    EnableMenuItem(FMenu, Cmd, MF_BYCOMMAND or MF_GRAYED);
end;

procedure TPopupMenu.Check(Cmd: Integer; Value: Boolean);
begin
  if Value then
    CheckMenuItem(FMenu, Cmd, MF_BYCOMMAND or MF_CHECKED)
  else
    CheckMenuItem(FMenu, Cmd, MF_BYCOMMAND or MF_UNCHECKED);
end;

procedure TPopupMenu.SetDefault(Cmd: Integer);
begin
  OwSetMenuDefaultItem(FMenu, Cmd, 0);
end;

{ the commands go to the top-level window (where menu commands are
  handled); TPM_RETURNCMD lets OnCommand take them instead }
function TPopupMenu.Popup(Owner: TWindow; X, Y: Integer): Integer;
const
  TPM_RIGHTBUTTON_ = $0002;
  TPM_RETURNCMD_   = $0100;
  GA_ROOT = 2;
var
  Root: HWND;
begin
  Result := 0;
  Root := 0;
  if (Owner <> nil) and (Owner.HWindow <> 0) then
    Root := OwGetAncestor(Owner.HWindow, GA_ROOT)
  else if (App <> nil) and (App.MainWindow <> nil) then
    Root := App.MainWindow.HWindow;
  if Root = 0 then
    Exit;
  if Assigned(OnPopup) then
    OnPopup(Self);
  SetForegroundWindow(Root);           { so the menu closes on a click outside }
  Result := OwTrackPopupMenu(FMenu, TPM_RIGHTBUTTON_ or TPM_RETURNCMD_,
    X, Y, 0, Root, nil);
  if Result <> 0 then
    if Assigned(OnCommand) then
      OnCommand(Self, Result)
    else
      SendMessage(Root, WM_COMMAND, WPARAM(Result), 0);
end;

function TPopupMenu.PopupAtCursor(Owner: TWindow): Integer;
var
  P: TPoint;
begin
  OwGetCursorPos(P);
  Result := Popup(Owner, P.X, P.Y);
end;

constructor TApplication.Create(AName: PChar);
begin
  inherited Create;
  Name := AName;
  App := Self;
  CmdShow := SW_SHOWDEFAULT;
end;

destructor TApplication.Destroy;
begin
  MainWindow.Free;
  if App = Self then
    App := nil;
  inherited Destroy;
end;

procedure TApplication.InitMainWindow;
begin
  MainWindow := TWindow.Create(nil, Name);
end;

procedure TApplication.InitInstance;
begin
  InitMainWindow;
  if (MainWindow <> nil) and MainWindow.CreateWnd then
    MainWindow.Show(CmdShow);
end;

procedure TApplication.Run;
begin
  InitInstance;
  if (MainWindow <> nil) and (MainWindow.HWindow <> 0) then
    MessageLoop
  else
    Status := -1;
end;

function TApplication.ProcessAppMsg(var M: TMsg): Boolean;
const
  GA_ROOT = 2;
begin
  { shortcuts only for the main window and its controls, not for keys
    typed in a dialog (Alt+letter there picks a field) }
  Result := ((HAccTable <> 0) and (MainWindow <> nil) and
             (OwGetAncestor(M.hwnd, GA_ROOT) = MainWindow.HWindow) and
             (OwTranslateAccelerator(MainWindow.HWindow, HAccTable, M) <> 0))
         or ((ModelessWnd <> 0) and OwIsDialogMessage(ModelessWnd, M))
         or ((KBHandlerWnd <> 0) and OwIsDialogMessage(KBHandlerWnd, M));
end;

procedure TApplication.ProcessMessages;
var
  M: TMsg;
begin
  while OwPeekMessage(M, 0, 0, 0, PM_REMOVE) do
  begin
    if M.message = WM_QUIT then
    begin
      Terminated := True;
      PostQuitMessage(M.wParam);    { leave it for the main message loop }
      Exit;
    end;
    if not ProcessAppMsg(M) then
    begin
      TranslateMessage(M);
      OwDispatchMessage(M);
    end;
  end;
end;

procedure TApplication.MessageLoop;
var
  M: TMsg;
begin
  while OwGetMessage(M, 0, 0, 0) > 0 do
    if not ProcessAppMsg(M) then
    begin
      TranslateMessage(M);
      OwDispatchMessage(M);
    end;
  Status := M.wParam;
end;

{ ---- unit initialization: register the Owlet window class ---- }

procedure RegisterOwletClass;
var
  WC: TWndClassW;
begin
  FillChar(WC, SizeOf(WC), 0);
  WC.style := CS_HREDRAW or CS_VREDRAW;
  WC.lpfnWndProc := @OwletWndProc;
  WC.hInstance := HInstance;
  { the program's own icon (resource id 1, e.g. from owletinfo.py), else the
    default one; Windows picks the 16x16 image for the title bar itself }
  WC.hIcon := LoadIcon(HInstance, MAKEINTRESOURCE(1));
  if WC.hIcon = 0 then WC.hIcon := LoadIcon(0, IDI_APPLICATION);
  WC.hCursor := LoadCursor(0, IDC_ARROW);
  WC.hbrBackground := HBRUSH(COLOR_BTNFACE + 1);
  WC.lpszClassName := WideAlloc(OwletClassName);   { kept for the program's life }
  OwRegisterClass(WC);
end;

{ load Common Controls (version 6 with the manifest: modern styles) }
procedure InitControls;
var
  ICC: TInitCommonControlsEx;
begin
  ICC.dwSize := SizeOf(ICC);
  ICC.dwICC := $000000FF;              { ICC_WIN95_CLASSES }
  OwInitCommonControlsEx(ICC);
end;

{ the font Windows uses for message boxes: Segoe UI 9 pt on Vista and later }
procedure CreateOwletFont;
var
  NCM: TNonClientMetrics;
begin
  FillChar(NCM, SizeOf(NCM), 0);
  NCM.cbSize := SizeOf(NCM);
  if SystemParametersInfo(SPI_GETNONCLIENTMETRICS, SizeOf(NCM), @NCM, 0) then
    OwletFont := CreateFontIndirect(@NCM.lfMessageFont);
  if OwletFont = 0 then
    OwletFont := GetStockObject(DEFAULT_GUI_FONT);
end;

procedure GetScreenDpi;
var
  DC: HDC;
begin
  DC := GetDC(0);
  ScreenDpi := GetDeviceCaps(DC, LOGPIXELSY);
  ReleaseDC(0, DC);
  if ScreenDpi < 96 then
    ScreenDpi := 96;
end;

initialization
  GetScreenDpi;
  InitControls;
  CreateOwletFont;
  RegisterOwletClass;
end.

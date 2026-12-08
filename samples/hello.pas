program Hello;
{ Owlet test program: main window, menu, edit, button, Paint, CanClose. }

{$mode objfpc}{$H-}
 {$APPTYPE GUI}
uses
  Windows, Owlet;

const
  id_Name  = 101;
  id_Hello = 102;
  cm_Hello = 201;
  cm_Exit  = 202;
  cm_About = 203;

type
  TMainWindow = class(TWindow)
    NameEdit: TEdit;
    constructor Create;
    procedure SetupWindow; override;
    procedure Paint(DC: HDC; var PS: TPaintStruct); override;
    function CanClose: Boolean; override;
    procedure SayHello;
    procedure IdHello(var Msg: TMessage); message id_First + id_Hello;
    procedure CmHello(var Msg: TMessage); message cm_First + cm_Hello;
    procedure CmExit(var Msg: TMessage);  message cm_First + cm_Exit;
    procedure CmAbout(var Msg: TMessage); message cm_First + cm_About;
    procedure DMGetDefID(var Msg: TMessage); message DM_GETDEFID;
  end;

  TMyApp = class(TApplication)
    procedure InitMainWindow; override;
  end;

function BuildMenu: HMENU;
var
  FileMenu, HelpMenu: HMENU;
begin
  FileMenu := CreatePopupMenu;
  AppendMenu(FileMenu, MF_STRING, cm_Hello, '&Say hello');
  AppendMenu(FileMenu, MF_SEPARATOR, 0, nil);
  AppendMenu(FileMenu, MF_STRING, cm_Exit, 'E&xit');
  HelpMenu := CreatePopupMenu;
  AppendMenu(HelpMenu, MF_STRING, cm_About, '&About');
  Result := CreateMenu;
  AppendMenu(Result, MF_POPUP, UINT_PTR(FileMenu), '&File');
  AppendMenu(Result, MF_POPUP, UINT_PTR(HelpMenu), '&Help');
end;

constructor TMainWindow.Create;
begin
  inherited Create(nil, 'Καλησπέρα');
  Attr.Style := WS_OVERLAPPED or WS_CAPTION or WS_SYSMENU or WS_MINIMIZEBOX;
  Attr.W := 360;
  Attr.H := 160;
  Attr.Menu := BuildMenu;
  NameEdit := TEdit.Create(Self, id_Name, 'Κόσμε', 12, 36, 220, 24, False);
  TButton.Create(Self, id_Hello, 'Πες Γεια!', 244, 35, 90, 26, True);
end;

procedure TMainWindow.SetupWindow;
begin
  inherited SetupWindow;          { creates the child controls }
  EnableKBHandler;                { Tab between edit and button }
  SetFocus(NameEdit.HWindow);
  NameEdit.SetSelection(0, -1);
end;

procedure TMainWindow.Paint(DC: HDC; var PS: TPaintStruct);
const
  S: PChar = 'Type a name:';
begin
  SetBkMode(DC, TRANSPARENT);
  SelectObject(DC, GetStockObject(DEFAULT_GUI_FONT));
  TextOut(DC, 12, 14, S, 12);
end;

procedure TMainWindow.SayHello;
var
  Buf: array[0..127] of Char;
  S: string[160];
begin
  NameEdit.GetText(Buf, SizeOf(Buf));
  S := 'Hello, ' + PChar(Buf) + '!' + #0;
  MessageBox(HWindow, @S[1], 'Owlet', MB_OK or MB_ICONINFORMATION);
end;

procedure TMainWindow.IdHello(var Msg: TMessage);
begin
  if HiWord(Msg.WParam) = BN_CLICKED then
    SayHello;
end;

procedure TMainWindow.CmHello(var Msg: TMessage);
begin
  SayHello;
end;

procedure TMainWindow.CmExit(var Msg: TMessage);
begin
  PostMessage(HWindow, WM_CLOSE, 0, 0);
end;

procedure TMainWindow.CmAbout(var Msg: TMessage);
begin
  MessageBox(HWindow, 'Owlet - a tiny OWL-style framework for Free Pascal.',
    'About', MB_OK);
end;

procedure TMainWindow.DMGetDefID(var Msg: TMessage);
begin
  { Enter in the edit "clicks" the default button (via IsDialogMessage) }
  Msg.Result := MakeLong(id_Hello, DC_HASDEFID);
end;

function TMainWindow.CanClose: Boolean;
begin
  Result := MessageBox(HWindow, 'Quit?', 'Owlet',
    MB_YESNO or MB_ICONQUESTION) = IDYES;
end;

procedure TMyApp.InitMainWindow;
begin
  MainWindow := TMainWindow.Create;
end;

var
  MyApp: TMyApp;
begin
  MyApp := TMyApp.Create('Hello');
  MyApp.Run;
  MyApp.Free;
end.

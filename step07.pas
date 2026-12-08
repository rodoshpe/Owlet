program Step07;
{ Owlet tutorial, step 7: menus and shortcut keys

  A menu bar (File, Color, Help) and shortcut keys (Ctrl+R, Ctrl+G...).

  - A menu is built with the Windows functions CreateMenu,
    CreatePopupMenu and AppendMenu, and given to the window in
    Attr.Menu. Each item has a command number: the cm_ constants.
  - A '&' marks the letter for Alt; #9 (a tab) puts the shortcut text
    on the right. That text is only shown: the keys themselves come from
    the accelerator table, set in the application's InitInstance.
  - Commands from the menu and the keys arrive in ONE event method,
    OnCommand, as a number: a  case  statement handles them. (The
    classic style has a  message cm_First + cm_Red  method for each.)
  - CanClose is asked before the window closes; returning False keeps
    it open. Here it asks to confirm. File > Exit closes the window the
    way the X button does, so it asks too.
  - ShowMessage and Confirm (unit OwletDlg) are ready-made message boxes.

  Try this:
  - Add a Color > Blue item and a Ctrl+B shortcut.
  - Tick the current color in the menu: CheckMenuItem(ColorMenu, ...). }

{$mode objfpc}{$H-}
{$APPTYPE GUI}

uses
  Windows, Owlet, OwletDlg;

const
  { command numbers: any numbers, the same in the menu and the keys }
  cm_Exit  = 101;
  cm_Red   = 201;
  cm_Green = 202;
  cm_About = 301;

type
  TMainWindow = class(TWindow)
    Info: TStatic;
    constructor Create;
    function CanClose: Boolean; override;
    procedure Command(Sender: TObject; Cmd: Integer);
  end;

  TMyApp = class(TApplication)
    procedure InitMainWindow; override;
    procedure InitInstance; override;
  end;

function BuildMenu: HMENU;
var
  M: HMENU;
begin
  Result := CreateMenu;                       { the bar }

  M := CreatePopupMenu;                       { one drop-down menu }
  AppendMenu(M, MF_STRING, cm_Exit, 'E&xit'#9'Alt+F4');
  AppendMenu(Result, MF_POPUP, UINT_PTR(M), '&File');

  M := CreatePopupMenu;
  AppendMenu(M, MF_STRING, cm_Red,   '&Red'#9'Ctrl+R');
  AppendMenu(M, MF_STRING, cm_Green, '&Green'#9'Ctrl+G');
  AppendMenu(Result, MF_POPUP, UINT_PTR(M), '&Color');

  M := CreatePopupMenu;
  AppendMenu(M, MF_STRING, cm_About, '&About'#9'F1');
  AppendMenu(Result, MF_POPUP, UINT_PTR(M), '&Help');
end;

constructor TMainWindow.Create;
begin
  inherited Create(nil, 'Owlet step 7: menus');
  Attr.Style := WS_OVERLAPPED or WS_CAPTION or WS_SYSMENU or WS_MINIMIZEBOX;
  Attr.Menu := BuildMenu;
  SetClientSize(320, 120);
  Info := TStatic.Create(Self, -1, 'Pick a color from the menu, or press Ctrl+R or Ctrl+G.',
    12, 16, 296, 90);
  OnCommand := @Command;                      { every command comes here }
end;

procedure TMainWindow.Command(Sender: TObject; Cmd: Integer);
begin
  case Cmd of
    cm_Red:   Info.SetText('You chose red.');
    cm_Green: Info.SetText('You chose green.');
    cm_About: ShowMessage(Self, 'Owlet tutorial, step 7.');
    cm_Exit:  PostMessage(HWindow, WM_CLOSE, 0, 0);   { as the X button }
  end;
end;

function TMainWindow.CanClose: Boolean;
begin
  Result := Confirm(Self, 'Close the program?');
end;

procedure TMyApp.InitMainWindow;
begin
  MainWindow := TMainWindow.Create;
end;

{ the shortcut keys: each sends a command, as if its menu item was chosen }
procedure TMyApp.InitInstance;
const
  Keys: array[0..2] of TAccel = (
    (fVirt: FVIRTKEY or FCONTROL; key: Ord('R'); cmd: cm_Red),
    (fVirt: FVIRTKEY or FCONTROL; key: Ord('G'); cmd: cm_Green),
    (fVirt: FVIRTKEY;             key: VK_F1;    cmd: cm_About));
begin
  HAccTable := CreateAcceleratorTable(@Keys, Length(Keys));
  inherited InitInstance;                     { creates and shows the window }
end;

var
  MyApp: TMyApp;
begin
  MyApp := TMyApp.Create('Step07');
  MyApp.Run;
  MyApp.Free;
end.

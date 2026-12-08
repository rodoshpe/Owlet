program Step02;
{ Owlet tutorial, step 2: controls

  The window gets controls: a label (TStatic), a text box (TEdit) and a
  button (TButton). They don't do anything yet; that is step 3.

  - Controls are created in the window's constructor, with the window
    (Self) as their parent. Their windows appear later, when the main
    window is created, and Owlet frees them together with it.
  - Positions and sizes are X, Y, Width, Height inside the parent, in
    pixels of a 96-DPI screen; Owlet scales them for larger text.
  - The number after the parent is the control's id. Event methods
    (step 3) don't need it; 0 or -1 is fine when nothing refers to it.
  - A '&' in a label underlines the next letter: Alt+N jumps to the
    control after the label, here the text box.

  Try this:
  - Move the button below the text box.
  - Make the window wider and the text box with it. }

{$mode objfpc}{$H-}
{$APPTYPE GUI}

uses
  Windows, Owlet;

type
  TMainWindow = class(TWindow)
    NameEdit: TEdit;              { kept in a field to use it later }
    constructor Create;
    procedure SetupWindow; override;
  end;

  TMyApp = class(TApplication)
    procedure InitMainWindow; override;
  end;

constructor TMainWindow.Create;
begin
  inherited Create(nil, 'Owlet step 2: controls');
  { a fixed-size window: no maximize button, no resizing border }
  Attr.Style := WS_OVERLAPPED or WS_CAPTION or WS_SYSMENU or WS_MINIMIZEBOX;
  SetClientSize(360, 110);

  {                parent  id  text           X   Y    W   H }
  TStatic.Create(Self, -1, '&Name:',      12, 16,  60, 20);
  NameEdit := TEdit.Create(Self, 0, 'World', 76, 12, 180, 24, False);
  { the last parameter: True would make it a multi-line box }
  TButton.Create(Self, 0, 'Say &hello',  266, 11,  82, 26, True);
  { the last parameter: True = the default button (drawn with a frame) }

  TStatic.Create(Self, -1, 'The button does nothing yet: see step 3.',
    12, 60, 336, 20);
end;

{ SetupWindow runs once the window and all its controls exist: the place
  for anything that needs them on the screen }
procedure TMainWindow.SetupWindow;
begin
  inherited SetupWindow;          { creates the controls' windows }
  EnableKBHandler;                { Tab and Shift+Tab move between controls }
  SetFocus(NameEdit.HWindow);     { the keyboard starts in the text box }
  NameEdit.SelectAll;
end;

procedure TMyApp.InitMainWindow;
begin
  MainWindow := TMainWindow.Create;
end;

var
  MyApp: TMyApp;
begin
  MyApp := TMyApp.Create('Step02');
  MyApp.Run;
  MyApp.Free;
end.

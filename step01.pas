program Step01;
{ Owlet tutorial, step 1: a window

  The smallest Owlet program: one empty window that can be moved,
  resized, minimized and closed. Every Owlet program has the same shape:

    1. a window class, derived from TWindow;
    2. an application class, derived from TApplication, that creates the
       main window in InitMainWindow;
    3. a main block that creates the application and runs it.

  Closing the main window ends the program. Nothing more is needed:
  Windows itself draws the frame, the title bar and its buttons.

  Try this:
  - Change the title, or the size in SetClientSize.
  - Remove the SetClientSize line: Windows then picks a size. }

{$mode objfpc}{$H-}     { Owlet's usual modes: objects, short strings }
{$APPTYPE GUI}          { a window program: no console window behind it }

uses
  Windows, Owlet;

type
  { the main window }
  TMainWindow = class(TWindow)
    constructor Create;
  end;

  { the application: its one job is to make the main window }
  TMyApp = class(TApplication)
    procedure InitMainWindow; override;
  end;

constructor TMainWindow.Create;
begin
  { nil = no parent: a top-level window with this title }
  inherited Create(nil, 'Owlet step 1: a window');
  { the inside of the window (without frame and title bar), in pixels
    of a 96-DPI screen; Owlet scales it for larger text settings }
  SetClientSize(400, 250);
end;

procedure TMyApp.InitMainWindow;
begin
  MainWindow := TMainWindow.Create;
end;

var
  MyApp: TMyApp;
begin
  MyApp := TMyApp.Create('Step01');   { the name is used for the window class }
  MyApp.Run;                          { shows the window, returns when it closes }
  MyApp.Free;
end.

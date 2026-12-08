program Step03;
{ Owlet tutorial, step 3: events

  A click counter. Clicking a button runs a method of the window: an
  event. The method is connected where the button is created:

      Button.OnClick := @CountClick;

  and has the form  procedure CountClick(Sender: TObject);  where Sender
  is the control that fired it. Two buttons can share one method and
  tell themselves apart by Sender, as Reset and Count do below.

  The result goes into a label with SetText. SetText takes a PChar (a
  pointer to text ending in #0); a ShortString becomes one by adding #0
  and passing the address of its first character: @S[1].

  The same thing in the classic Win32 style, with a message method
  instead of an event, looks like this (see dialogsmsg.pas):
      procedure IdCount(var Msg: TMessage); message id_First + id_Count;
  Owlet keeps both styles; these lessons use events.

  Try this:
  - Add a "-1" button that counts down, sharing CountClick.
  - Disable Reset while the count is 0: EnableWindow(ResetBtn.HWindow, False). }

{$mode objfpc}{$H-}
{$APPTYPE GUI}

uses
  Windows, Owlet;

type
  TMainWindow = class(TWindow)
    CountLabel: TStatic;
    CountBtn, ResetBtn: TButton;
    Count: Integer;
    constructor Create;
    procedure SetupWindow; override;
    procedure ShowCount;
    procedure CountClick(Sender: TObject);   { the event method }
  end;

  TMyApp = class(TApplication)
    procedure InitMainWindow; override;
  end;

constructor TMainWindow.Create;
begin
  inherited Create(nil, 'Owlet step 3: events');
  Attr.Style := WS_OVERLAPPED or WS_CAPTION or WS_SYSMENU or WS_MINIMIZEBOX;
  SetClientSize(300, 110);

  CountLabel := TStatic.Create(Self, -1, '', 12, 16, 276, 20);
  CountLabel.Attr.Style := CountLabel.Attr.Style or SS_CENTER;   { centered text }

  CountBtn := TButton.Create(Self, 0, '&Count', 60, 56, 86, 30, True);
  ResetBtn := TButton.Create(Self, 0, '&Reset', 154, 56, 86, 30, False);
  { both buttons run the same method }
  CountBtn.OnClick := @CountClick;
  ResetBtn.OnClick := @CountClick;
end;

procedure TMainWindow.SetupWindow;
begin
  inherited SetupWindow;
  EnableKBHandler;
  ShowCount;                     { the label exists now: fill it }
end;

procedure TMainWindow.ShowCount;
var
  S: ShortString;
begin
  Str(Count, S);                 { number -> text }
  S := 'Clicked ' + S + ' times' + #0;
  CountLabel.SetText(@S[1]);
end;

procedure TMainWindow.CountClick(Sender: TObject);
begin
  if Sender = ResetBtn then
    Count := 0
  else
    Inc(Count);
  ShowCount;
end;

procedure TMyApp.InitMainWindow;
begin
  MainWindow := TMainWindow.Create;
end;

var
  MyApp: TMyApp;
begin
  MyApp := TMyApp.Create('Step03');
  MyApp.Run;
  MyApp.Free;
end.

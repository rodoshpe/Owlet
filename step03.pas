program Step03;
{ Owlet tutorial, step 3: events

  A click counter. Clicking a button runs a method of the window: an
  event. The method is connected where the button is created:

      Button.OnClick := @CountClick;

  and has the form  procedure CountClick(Sender: TObject);  where Sender
  is the control that fired it. Two buttons can share one method and
  tell themselves apart by Sender, as Reset and Count do below.

  The result goes into the label's Text property, like in Delphi:
      CountLabel.Text := 'Clicked ' + IntToStr(Count) + ' times';
  Every window and control has Text: its caption, label or contents
  (up to 255 characters). IntToStr (unit Owlet) turns a number into text.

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
    CountBtn, ResetBtn,MinusBtn: TButton;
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
  SetClientSize(340, 110);

  CountLabel := TStatic.Create(Self, -1, '', 12, 16, 276, 20);
  CountLabel.Attr.Style := CountLabel.Attr.Style or SS_CENTER;   { centered text }

  CountBtn := TButton.Create(Self, 0, '&Count', 20, 56, 86, 30, True);
  ResetBtn := TButton.Create(Self, 0, '&Reset', 120, 56, 86, 30, False);
  MinusBtn := TButton.Create(Self, 0, '&Minus', 220, 56, 86, 30, False);
  { both buttons run the same method }
  CountBtn.OnClick := @CountClick;
  ResetBtn.OnClick := @CountClick;
  MinusBtn.OnClick:=@CountClick;
end;

procedure TMainWindow.SetupWindow;
begin
  inherited SetupWindow;
  EnableKBHandler;
  ShowCount;                     { the label exists now: fill it }
  EnableWindow(ResetBtn.HWindow, False)
end;

procedure TMainWindow.ShowCount;
begin
  CountLabel.Text := 'Clicked ' + IntToStr(Count) + ' times';
end;

procedure TMainWindow.CountClick(Sender: TObject);
begin

  if Sender = ResetBtn then
    Count := 0
  else if Sender=CountBtn then
    Inc(Count)
  else
    Dec(Count);
  if Count=0 then
   EnableWindow(ResetBtn.HWindow, False)
  else
 EnableWindow(ResetBtn.HWindow, True);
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

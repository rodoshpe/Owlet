program Step08;
{ Owlet tutorial, step 8: a window that resizes

  A notepad whose text area grows with the window, while the buttons
  stay in the bottom-right corner.

  - Anchors tie a control to the edges of its parent. The default,
    [akLeft, akTop], keeps it where it is. [akLeft, akTop, akRight,
    akBottom] keeps all four distances, so it stretches with the window;
    [akRight, akBottom] keeps it in the bottom-right corner.
  - MinWidth and MinHeight stop the window from getting so small that
    controls overlap. They are inside sizes, like SetClientSize.
  - WS_CLIPCHILDREN in the style avoids flicker while resizing.
  - TMemo is a multi-line text box with scroll bars. Its text can be
    longer than the 255 characters of the Text property, so UPPER works
    on it with GetText / SetText and a buffer of the right size.

  Try this:
  - Anchor the label to [akLeft, akRight, akBottom] and give it
    SS_CENTER: it stays centered under the text.
  - Remove the Anchors lines and resize: see what anchors do. }

{$mode objfpc}{$H-}
{$APPTYPE GUI}

uses
  Windows, Owlet, OwletCtl;

type
  TMainWindow = class(TWindow)
    Memo: TMemo;
    InfoLabel: TStatic;
    ClearBtn, UpperBtn: TButton;
    constructor Create;
    procedure SetupWindow; override;
    procedure MemoChange(Sender: TObject);
    procedure ClearClick(Sender: TObject);
    procedure UpperClick(Sender: TObject);
  end;

  TMyApp = class(TApplication)
    procedure InitMainWindow; override;
  end;

constructor TMainWindow.Create;
begin
  inherited Create(nil, 'Owlet step 8: resizing');
  { the default style, WS_OVERLAPPEDWINDOW, can be resized and maximized }
  Attr.Style := Attr.Style or WS_CLIPCHILDREN;
  SetClientSize(400, 300);
  MinWidth := 300;                   { no smaller than this }
  MinHeight := 160;

  Memo := TMemo.Create(Self, 0, 'Make the window bigger and smaller.',
    8, 8, 384, 246);
  Memo.Anchors := [akLeft, akTop, akRight, akBottom];   { grows both ways }

  InfoLabel := TStatic.Create(Self, -1, '', 8, 268, 180, 20);
  InfoLabel.Anchors := [akLeft, akBottom];              { stays at the bottom }

  ClearBtn := TButton.Create(Self, 0, '&Clear', 216, 262, 84, 28, False);
  ClearBtn.Anchors := [akRight, akBottom];              { bottom-right corner }
  UpperBtn := TButton.Create(Self, 0, '&UPPER', 308, 262, 84, 28, False);
  UpperBtn.Anchors := [akRight, akBottom];

  Memo.OnChange := @MemoChange;
  ClearBtn.OnClick := @ClearClick;
  UpperBtn.OnClick := @UpperClick;
end;

procedure TMainWindow.SetupWindow;
begin
  inherited SetupWindow;
  MemoChange(nil);
end;

{ count the characters as the text changes }
procedure TMainWindow.MemoChange(Sender: TObject);
begin
  InfoLabel.Text := IntToStr(Memo.GetTextLen) + ' characters';
end;

procedure TMainWindow.ClearClick(Sender: TObject);
begin
  Memo.SelectAll;
  Memo.DeleteSelection;              { unlike SetText(''), Ctrl+Z brings it back }
  SetFocus(Memo.HWindow);
end;

{ all text in capitals: get it, change it, put it back }
procedure TMainWindow.UpperClick(Sender: TObject);
var
  Buf: PChar;
  N: Integer;
begin
  N := Memo.GetTextLen;
  GetMem(Buf, N + 1);                { a buffer as big as the text }
  Memo.GetText(Buf, N + 1);
  CharUpperBuff(Buf, N);             { Windows: upper case, Greek too on a Greek Windows }
  Memo.SetText(Buf);
  FreeMem(Buf);
  SetFocus(Memo.HWindow);
end;

procedure TMyApp.InitMainWindow;
begin
  MainWindow := TMainWindow.Create;
end;

var
  MyApp: TMyApp;
begin
  MyApp := TMyApp.Create('Step08');
  MyApp.Run;
  MyApp.Free;
end.

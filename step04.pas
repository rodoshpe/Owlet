program Step04;
{ Owlet tutorial, step 4: reading input

  A calculator that answers while you type: no "=" button. Each text box
  fires OnChange whenever its text changes, and both run Calculate.

  - GetText copies a control's text into a buffer (an array of Char) and
    returns its length. The buffer's size goes with it, so a long text
    is cut instead of overflowing.
  - Val turns text into a number. Its third parameter is 0 when the text
    was a valid number, otherwise the position of the first wrong
    character: the program shows a hint instead of a result.
  - Str with :0:2 writes a real number with two decimals.

  Try this:
  - Add a combo box or radio buttons for + - x /  (step 6 shows how).
  - Show the result in red when it is negative (see step 9 for colors). }

{$mode objfpc}{$H-}
{$APPTYPE GUI}

uses
  Windows, Owlet;

type
  TMainWindow = class(TWindow)
    AEdit, BEdit: TEdit;
    SumLabel, ProductLabel: TStatic;
    constructor Create;
    procedure SetupWindow; override;
    function ReadNumber(Edit: TEdit; var Value: Double): Boolean;
    procedure Calculate(Sender: TObject);
  end;

  TMyApp = class(TApplication)
    procedure InitMainWindow; override;
  end;

constructor TMainWindow.Create;
begin
  inherited Create(nil, 'Owlet step 4: input');
  Attr.Style := WS_OVERLAPPED or WS_CAPTION or WS_SYSMENU or WS_MINIMIZEBOX;
  SetClientSize(320, 150);

  TStatic.Create(Self, -1, 'First number:', 12, 16, 110, 20);
  AEdit := TEdit.Create(Self, 0, '12', 130, 12, 178, 24, False);
  TStatic.Create(Self, -1, 'Second number:', 12, 50, 110, 20);
  BEdit := TEdit.Create(Self, 0, '3.5', 130, 46, 178, 24, False);

  SumLabel := TStatic.Create(Self, -1, '', 12, 90, 296, 20);
  ProductLabel := TStatic.Create(Self, -1, '', 12, 114, 296, 20);

  { typing in either box recalculates }
  AEdit.OnChange := @Calculate;
  BEdit.OnChange := @Calculate;
end;

procedure TMainWindow.SetupWindow;
begin
  inherited SetupWindow;
  EnableKBHandler;
  Calculate(nil);                { the first answer, for the starting text }
end;

{ the number in a text box; False if it isn't one }
function TMainWindow.ReadNumber(Edit: TEdit; var Value: Double): Boolean;
var
  Buf: array[0..63] of Char;
  S: ShortString;
  Code: Integer;
begin
  Edit.GetText(Buf, SizeOf(Buf));
  S := PChar(Buf);               { the buffer as a ShortString }
  Val(S, Value, Code);
  Result := (S <> '') and (Code = 0);
end;

procedure TMainWindow.Calculate(Sender: TObject);
var
  A, B: Double;
  S: ShortString;
begin
  if ReadNumber(AEdit, A) and ReadNumber(BEdit, B) then
  begin
    Str(A + B:0:2, S);
    S := 'Sum: ' + S + #0;
    SumLabel.SetText(@S[1]);
    Str(A * B:0:2, S);
    S := 'Product: ' + S + #0;
    ProductLabel.SetText(@S[1]);
  end
  else
  begin
    SumLabel.SetText('Type two numbers (use a dot for decimals).');
    ProductLabel.SetText('');
  end;
end;

procedure TMyApp.InitMainWindow;
begin
  MainWindow := TMainWindow.Create;
end;

var
  MyApp: TMyApp;
begin
  MyApp := TMyApp.Create('Step04');
  MyApp.Run;
  MyApp.Free;
end.

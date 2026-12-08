program Step06;
{ Owlet tutorial, step 6: choices

  A pizza order. Every choice updates the summary at the bottom at once.

  - TComboBox (ckDropDownList): pick one item from a drop-down list;
    ItemIndex is the chosen one, OnChange fires when it changes.
  - TRadioButton: one of a group. FirstInGroup = True starts a group;
    the buttons after it belong to it until the next FirstInGroup.
    Windows unchecks the others by itself. OnClick fires on a choice.
  - TCheckBox: on or off, independently. Checked reads or sets it.
  - TGroupBox: only a frame with a title, drawn around controls placed
    inside its area. The controls still belong to the window.

  All the controls share one event method, UpdateOrder: it doesn't
  matter which choice changed, the whole summary is built again.

  Try this:
  - Add a "Large" size that costs 3 more.
  - Add a TListBox of extra toppings and add up the ones selected. }

{$mode objfpc}{$H-}
{$APPTYPE GUI}

uses
  Windows, Owlet, OwletCtl;

type
  TMainWindow = class(TWindow)
    PizzaCombo: TComboBox;
    SmallRadio, MediumRadio: TRadioButton;
    CheeseCheck, OlivesCheck: TCheckBox;
    Summary: TStatic;
    constructor Create;
    procedure SetupWindow; override;
    procedure UpdateOrder(Sender: TObject);
  end;

  TMyApp = class(TApplication)
    procedure InitMainWindow; override;
  end;

constructor TMainWindow.Create;
begin
  inherited Create(nil, 'Owlet step 6: choices');
  Attr.Style := WS_OVERLAPPED or WS_CAPTION or WS_SYSMENU or WS_MINIMIZEBOX;
  SetClientSize(330, 250);

  TStatic.Create(Self, -1, '&Pizza:', 12, 16, 60, 20);
  { the height includes the drop-down part: room for the list }
  PizzaCombo := TComboBox.Create(Self, 0, 80, 12, 238, 150, ckDropDownList);

  TGroupBox.Create(Self, -1, 'Size', 12, 48, 150, 84);
  SmallRadio := TRadioButton.Create(Self, 0, '&Small (8.00)', 24, 72, 130, 20, True);
  MediumRadio := TRadioButton.Create(Self, 0, '&Medium (10.00)', 24, 98, 130, 20, False);

  TGroupBox.Create(Self, -1, 'Extras', 170, 48, 148, 84);
  CheeseCheck := TCheckBox.Create(Self, 0, '&Cheese (+1.50)', 182, 72, 130, 20);
  OlivesCheck := TCheckBox.Create(Self, 0, '&Olives (+1.00)', 182, 98, 130, 20);

  Summary := TStatic.Create(Self, -1, '', 12, 148, 306, 90);

  { one method for every choice }
  PizzaCombo.OnChange := @UpdateOrder;
  SmallRadio.OnClick := @UpdateOrder;
  MediumRadio.OnClick := @UpdateOrder;
  CheeseCheck.OnClick := @UpdateOrder;
  OlivesCheck.OnClick := @UpdateOrder;
end;

procedure TMainWindow.SetupWindow;
begin
  inherited SetupWindow;
  EnableKBHandler;
  PizzaCombo.Add('Margherita');
  PizzaCombo.Add('Pepperoni');
  PizzaCombo.Add('Vegetarian');
  PizzaCombo.ItemIndex := 0;           { setting it in code fires no event }
  MediumRadio.Checked := True;
  UpdateOrder(nil);
end;

procedure TMainWindow.UpdateOrder(Sender: TObject);
var
  Name: array[0..63] of Char;
  Price: Double;
  S, P: ShortString;
begin
  Name[0] := #0;
  if PizzaCombo.ItemIndex >= 0 then
    PizzaCombo.GetItem(PizzaCombo.ItemIndex, Name, SizeOf(Name));
  S := PChar(Name);

  if SmallRadio.Checked then
  begin
    Price := 8.00;
    S := S + ', small';
  end
  else
  begin
    Price := 10.00;
    S := S + ', medium';
  end;
  if CheeseCheck.Checked then
  begin
    Price := Price + 1.50;
    S := S + ', extra cheese';
  end;
  if OlivesCheck.Checked then
  begin
    Price := Price + 1.00;
    S := S + ', olives';
  end;

  Str(Price:0:2, P);
  S := 'Your order: ' + S + #13#10#13#10 + 'Total: ' + P + ' euros' + #0;
  Summary.SetText(@S[1]);              { #13#10 starts a new line }
end;

procedure TMyApp.InitMainWindow;
begin
  MainWindow := TMainWindow.Create;
end;

var
  MyApp: TMyApp;
begin
  MyApp := TMyApp.Create('Step06');
  MyApp.Run;
  MyApp.Free;
end.

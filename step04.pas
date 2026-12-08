program Step04;

{$mode objfpc}{$H-}
{$APPTYPE GUI}

uses
  Windows, Owlet,OwletCtl;

type
  TMainWindow = class(TWindow)
    AEdit, BEdit: TEdit;
    OperCombo:TComboBox;
    ResultLabel: TStatic;
    constructor Create;
    procedure SetupWindow; override;
    procedure Calculate(Sender: TObject);
  end;

  TMyApp = class(TApplication)
    procedure InitMainWindow; override;
  end;

constructor TMainWindow.Create;
begin
  inherited Create(nil, 'Owlet step 4: input');
  Attr.Style := WS_OVERLAPPED or WS_CAPTION or WS_SYSMENU or WS_MINIMIZEBOX;
  SetClientSize(450, 150);

  TStatic.Create(Self, -1, 'First number:', 12, 16, 100, 20);
  AEdit := TEdit.Create(Self, 0, '12', 140, 12, 128, 24, False);
  TStatic.Create(Self, -1, 'Second number:', 12, 50, 100, 20);
  BEdit := TEdit.Create(Self, 0, '3.5', 140, 46, 128, 24, False);
  OperCombo:=TComboBox.Create(Self,0,290,12,128,24,ckDropDownList);

  ResultLabel := TStatic.Create(Self, -1, '', 12, 90, 296, 20);

  { typing in either box recalculates }
  AEdit.OnChange := @Calculate;
  BEdit.OnChange := @Calculate;
  OperCombo.OnChange:=@Calculate;
end;

procedure TMainWindow.SetupWindow;
begin
  inherited SetupWindow;
  EnableKBHandler;
  OperCombo.Add('Addition');
  OperCombo.Add('Subtraction');
  OperCombo.Add('Multiplication');
  OperCombo.Add('Division');
end;

procedure TMainWindow.Calculate(Sender: TObject);
var
  A, B: Double;
begin
  if TryStrToFloat(AEdit.Text, A) and TryStrToFloat(BEdit.Text, B) then
  begin
    if OperCombo.Itemindex=0 then
    ResultLabel.Text := OperCombo.Items[OperCombo.Itemindex] + ': ' + FloatToStr(A + B, 2)
    else
    if OperCombo.Itemindex=1 then
    ResultLabel.Text := OperCombo.Items[OperCombo.Itemindex] + ': ' + FloatToStr(A - B, 2)
    else
    if OperCombo.Itemindex=2 then
    ResultLabel.Text := OperCombo.Items[OperCombo.Itemindex] + ': ' + FloatToStr(A * B, 2)
    else
    ResultLabel.Text := OperCombo.Items[OperCombo.Itemindex] + ': ' + FloatToStr(A / B, 2);
  end
  else
  begin
    ResultLabel.Text := 'Type two numbers.';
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

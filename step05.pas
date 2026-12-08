program Step05;
{ Owlet tutorial, step 5: a list

  A shopping list: type an item and press Add (or Enter), select one and
  press Remove, or double-click it. A label below counts the items.

  - TListBox keeps the items itself: Add, Delete(Index), Clear, Count,
    Items[I] (the text of item I), and ItemIndex (the selected item,
    -1 when none).
  - OnChange fires when the selection changes, OnDblClick on a double
    click; here they enable Remove and remove the item.
  - Enter "clicks" the default button: Add is created with IsDefault =
    True, and the window answers DM_GETDEFID with its id. That is a
    window message, so it is a message method (step 9 has more of them);
    the button needs an id for it, id_Add.
  - EnableWindow greys a button out, or brings it back.

  Try this:
  - Create the list box with Sorted = True: the items stay in order.
  - Add an "Up" button that moves the selected item up one place. }

{$mode objfpc}{$H-}
{$APPTYPE GUI}

uses
  Windows, Owlet, OwletCtl;      { OwletCtl: list boxes and the other controls }

const
  id_Add = 101;

type
  TMainWindow = class(TWindow)
    ItemEdit: TEdit;
    List: TListBox;
    AddBtn, RemoveBtn, ClearBtn,UpBtn: TButton;
    CountLabel: TStatic;
    constructor Create;
    procedure SetupWindow; override;
    procedure UpdateButtons;
    procedure AddClick(Sender: TObject);
    procedure RemoveClick(Sender: TObject);
    procedure ClearClick(Sender: TObject);
    procedure ListChange(Sender: TObject);
    procedure MoveUpClick(Sender: TObject);
    { Enter = the default button }
    procedure DMGetDefID(var Msg: TMessage); message DM_GETDEFID;
  end;

  TMyApp = class(TApplication)
    procedure InitMainWindow; override;
  end;

constructor TMainWindow.Create;
begin
  inherited Create(nil, 'Owlet step 5: a list');
  Attr.Style := WS_OVERLAPPED or WS_CAPTION or WS_SYSMENU or WS_MINIMIZEBOX;
  SetClientSize(330, 290);

  ItemEdit := TEdit.Create(Self, 0, '', 12, 12, 210, 24, False);
  AddBtn := TButton.Create(Self, id_Add, '&Add', 232, 11, 86, 26, True);

  List := TListBox.Create(Self, 0, 12, 46, 210, 200, True);   { not sorted }
  RemoveBtn := TButton.Create(Self, 0, '&Remove', 232, 46, 86, 26, False);
  ClearBtn := TButton.Create(Self, 0, '&Clear', 232, 78, 86, 26, False);
  UpBtn := TButton.Create(Self, 0, '&Up', 232,110, 86, 26, False);


  CountLabel := TStatic.Create(Self, -1, '', 12, 258, 306, 20);

  AddBtn.OnClick := @AddClick;
  UpBtn.OnClick:=@MoveUpClick;
  RemoveBtn.OnClick := @RemoveClick;
  ClearBtn.OnClick := @ClearClick;
  List.OnChange := @ListChange;       { a new item selected }
  List.OnDblClick := @RemoveClick;    { double click = remove it }
end;

procedure TMainWindow.SetupWindow;
begin
  inherited SetupWindow;
  EnableKBHandler;
  { the list exists now: a few items to start with }
  List.Add('Bread');
  List.Add('Milk');
  List.Add('Olive oil');
  UpdateButtons;
  SetFocus(ItemEdit.HWindow);
end;

{ grey out what can't be done, and count the items }
procedure TMainWindow.UpdateButtons;
begin
  EnableWindow(RemoveBtn.HWindow, List.ItemIndex >= 0);
  EnableWindow(ClearBtn.HWindow, List.Count > 0);
  CountLabel.Text := IntToStr(List.Count) + ' items on the list';
end;

procedure TMainWindow.AddClick(Sender: TObject);
var
  S: string;                           { a ShortString: the $H- mode }
begin
  S := Trim(ItemEdit.Text);            { no spaces around it }
  if S <> '' then
  begin
    List.ItemIndex := List.Add(S);     { Add returns the new item's place }
    ItemEdit.Text := '';
  end;
  SetFocus(ItemEdit.HWindow);          { ready for the next item }
  UpdateButtons;
end;

procedure TMainWindow.MoveUpClick(Sender: TObject);
var oldSel,newSel,temp:String;
    i,j:integer;
begin
if List.Count>1 then
   begin
   i:=List.ItemIndex;
   oldSel:=List.Items[i];
   //List.ItemIndex:=List.ItemIndex -1 ;
   j:=List.ItemIndex-1;
   newSel:=List.Items[j];
   temp:=newSel;
   newSel:=oldSel;
   oldSel:=temp;
//   List.Item[j]:= ' hello';


 //  List.Items[i]:=s;
   end;

end;

procedure TMainWindow.RemoveClick(Sender: TObject);
var
  I: Integer;
begin
  I := List.ItemIndex;
  if I < 0 then
    Exit;
  List.Delete(I);
  if I >= List.Count then              { select the next one, or the last }
    I := List.Count - 1;
  List.ItemIndex := I;
  UpdateButtons;
end;

procedure TMainWindow.ClearClick(Sender: TObject);
begin
  List.Clear;
  UpdateButtons;
end;

procedure TMainWindow.ListChange(Sender: TObject);
begin
  UpdateButtons;
end;

procedure TMainWindow.DMGetDefID(var Msg: TMessage);
begin
  Msg.Result := MakeLong(id_Add, DC_HASDEFID);
end;

procedure TMyApp.InitMainWindow;
begin
  MainWindow := TMainWindow.Create;
end;

var
  MyApp: TMyApp;
begin
  MyApp := TMyApp.Create('Step05');
  MyApp.Run;
  MyApp.Free;
end.

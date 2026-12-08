program SortLines;
{ Owlet sample: sort lines of text with TStringList.
  Type or paste lines on the left; Sort puts them in order on the right.
  Shows TStringList (SetText, Sorted, CaseSensitive, Duplicates, Count,
  SaveToFile), TMemo, TListBox, TCheckBox and TButton. }

{$mode objfpc}{$H-}
{$APPTYPE GUI}

uses
  Windows, Owlet, OwletCtl, OwletDlg, OwletClasses;

const
  id_Input  = 101;
  id_Output = 102;
  id_Case   = 103;
  id_Unique = 104;
  id_Sort   = 105;
  id_Save   = 106;
  AppTitle  = 'Owlet Sort Lines';

type
  TSortWindow = class(TWindow)
    Input: TMemo;
    Output: TListBox;
    CaseBox, UniqueBox: TCheckBox;
    Status: TStatic;
    Lines: TStringList;
    constructor Create;
    destructor Destroy; override;
    procedure SetupWindow; override;
    procedure SortNow;
    procedure SaveResult;
    procedure IdSort(var Msg: TMessage); message id_First + id_Sort;
    procedure IdSave(var Msg: TMessage); message id_First + id_Save;
  end;

  TSortApp = class(TApplication)
    procedure InitMainWindow; override;
  end;

constructor TSortWindow.Create;
var
  R: TRect;
begin
  inherited Create(nil, AppTitle);
  Attr.Style := WS_OVERLAPPED or WS_CAPTION or WS_SYSMENU or WS_MINIMIZEBOX;
  SetClientSize(560, 400);             { inside size, scaled for DPI }

  TStatic.Create(Self, -1, '&Lines to sort:', 12, 10, 260, 18);
  Input := TMemo.Create(Self, id_Input, '', 12, 30, 260, 290);
  TStatic.Create(Self, -1, 'Sorted:', 288, 10, 260, 18);
  Output := TListBox.Create(Self, id_Output, 288, 30, 260, 290, False);

  CaseBox := TCheckBox.Create(Self, id_Case, '&Case sensitive', 12, 330, 130, 20);
  UniqueBox := TCheckBox.Create(Self, id_Unique, '&Remove duplicates', 150, 330, 140, 20);
  UniqueBox.Checked := True;
  TButton.Create(Self, id_Sort, '&Sort', 336, 326, 100, 28, False);
  TButton.Create(Self, id_Save, 'Sa&ve...', 448, 326, 100, 28, False);
  Status := TStatic.Create(Self, -1, '', 12, 366, 536, 18);

  Lines := TStringList.Create;
end;

destructor TSortWindow.Destroy;
begin
  Lines.Free;
  inherited Destroy;
end;

procedure TSortWindow.SetupWindow;
begin
  inherited SetupWindow;
  Input.SetText('banana'#13#10'Apple'#13#10'cherry'#13#10'apple'#13#10 +
    'Banana'#13#10'date');
  SetFocus(Input.HWindow);
end;

procedure TSortWindow.SortNow;
var
  I, Before: Integer;
begin
  { the memo's lines into our own list (unsorted while copying, so
    Before counts every line); Input.Lines is the memo's, ours is kept
    for Save }
  Lines.Sorted := False;
  Lines.Assign(Input.Lines);
  Before := Lines.Count;

  { options, then sort }
  Lines.CaseSensitive := CaseBox.Checked;
  if UniqueBox.Checked then
    Lines.Duplicates := dupIgnore
  else
    Lines.Duplicates := dupAccept;
  Lines.Sorted := True;

  { list -> list box, drawn once at the end }
  Output.BeginUpdate;
  Output.Clear;
  for I := 0 to Lines.Count - 1 do
    Output.Add(Lines[I]);
  Output.EndUpdate;

  Status.Text := IntToStr(Before) + ' lines in, ' + IntToStr(Lines.Count) + ' out';
end;

procedure TSortWindow.SaveResult;
var
  Name: TFileNameW;                   { UTF-16: any file name works }
begin
  if Lines.Count = 0 then
    SortNow;
  Name[0] := #0;
  if SaveFileDialog(Self, 'Text files|*.txt|All files|*.*', Name, 'txt') then
    if Lines.SaveToFile(Name) then
      Status.Text := 'Saved.'
    else
      ShowMessage(Self, 'Cannot save the file.');
end;

procedure TSortWindow.IdSort(var Msg: TMessage);
begin
  if HiWord(Msg.WParam) = BN_CLICKED then
    SortNow;
end;

procedure TSortWindow.IdSave(var Msg: TMessage);
begin
  if HiWord(Msg.WParam) = BN_CLICKED then
    SaveResult;
end;

procedure TSortApp.InitMainWindow;
begin
  MainWindow := TSortWindow.Create;
end;

var
  SortApp: TSortApp;
begin
  SortApp := TSortApp.Create(AppTitle);
  SortApp.Run;
  SortApp.Free;
end.

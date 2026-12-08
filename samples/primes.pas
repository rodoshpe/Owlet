program Primes;
{ Owlet sample: lists the prime numbers up to N (1..100000).
  Shows TEdit (numbers only), TButton, TListBox, TStatic and validation. }

{$mode objfpc}{$H-}
{$APPTYPE GUI}

uses
  Windows, Owlet, OwletCtl;

const
  id_Number = 101;
  id_Find   = 102;
  id_Clear  = 103;
  id_List   = 104;

  AppTitle  = 'Owlet Primes';
  MaxNumber = 10000000;

type
  TPrimesWindow = class(TWindow)
    NumberEdit: TEdit;
    List: TListBox;
    Status: TStatic;
    constructor Create;
    procedure SetupWindow; override;
    procedure FindPrimes;
    procedure SetStatus(const S: ShortString);
    procedure IdFind(var Msg: TMessage);  message id_First + id_Find;
    procedure IdClear(var Msg: TMessage); message id_First + id_Clear;
    procedure DMGetDefID(var Msg: TMessage); message DM_GETDEFID;
  end;

  TPrimesApp = class(TApplication)
    procedure InitMainWindow; override;
  end;

var
  { Sieve of Eratosthenes: Composite[i] = True if i is not prime.
    A global array adds nothing to the .exe size (it lives in BSS). }
  Composite: array[0..MaxNumber] of Boolean;

function IntStr(N: Integer): ShortString;
begin
  Str(N, Result);
end;

constructor TPrimesWindow.Create;
begin
  inherited Create(nil, AppTitle);
  Attr.Style := WS_OVERLAPPED or WS_CAPTION or WS_SYSMENU or WS_MINIMIZEBOX;
  Attr.W := 330;
  Attr.H := 420;

  TStatic.Create(Self, -1, '&Find primes up to (1..100000):', 12, 12, 290, 18);
  NumberEdit := TEdit.Create(Self, id_Number, '100', 12, 34, 110, 24, False);
  NumberEdit.Attr.Style := NumberEdit.Attr.Style or ES_NUMBER;   { digits only }
  TButton.Create(Self, id_Find,  '&Find',  132, 33, 80, 26, True);
  TButton.Create(Self, id_Clear, '&Clear', 220, 33, 80, 26, False);
  List := TListBox.Create(Self, id_List, 12, 68, 288, 280, False);
  Status := TStatic.Create(Self, -1, '', 12, 354, 288, 18);
end;

procedure TPrimesWindow.SetupWindow;
begin
  inherited SetupWindow;
  SendMessage(NumberEdit.HWindow, EM_LIMITTEXT, 6, 0);
  EnableKBHandler;
  SetFocus(NumberEdit.HWindow);
  NumberEdit.SelectAll;
end;

procedure TPrimesWindow.SetStatus(const S: ShortString);
var
  T: ShortString;
begin
  T := S + #0;
  Status.SetText(@T[1]);
end;

procedure TPrimesWindow.FindPrimes;
var
  Buf: array[0..15] of Char;
  S: ShortString;
  N, Code, I, J, Count: Integer;
begin
  NumberEdit.GetText(Buf, SizeOf(Buf));
  S := PChar(Buf);
  Val(S, N, Code);
  if (Code <> 0) or (N < 1) or (N > MaxNumber) then
  begin
    MessageBox(HWindow, 'Please enter a whole number from 1 to 100000.',
      AppTitle, MB_OK or MB_ICONWARNING);
    SetFocus(NumberEdit.HWindow);
    NumberEdit.SelectAll;
    Exit;
  end;

  SetCursor(LoadCursor(0, IDC_WAIT));

  { sieve }
  FillChar(Composite, SizeOf(Composite), 0);
  I := 2;
  while I * I <= N do
  begin
    if not Composite[I] then
    begin
      J := I * I;
      while J <= N do
      begin
        Composite[J] := True;
        Inc(J, I);
      end;
    end;
    Inc(I);
  end;

  { fill the list without redrawing after every item }
  SendMessage(List.HWindow, WM_SETREDRAW, 0, 0);
  List.Clear;
  SendMessage(List.HWindow, LB_INITSTORAGE, 10000, 10000 * 8);
  Count := 0;
  for I := 2 to N do
    if not Composite[I] then
    begin
      S := IntStr(I) + #0;
      List.Add(@S[1]);
      Inc(Count);
    end;
  SendMessage(List.HWindow, WM_SETREDRAW, 1, 0);
  InvalidateRect(List.HWindow, nil, True);

  SetCursor(LoadCursor(0, IDC_ARROW));
  if Count = 0 then
    SetStatus('There are no primes up to ' + IntStr(N) + '.')
  else if Count = 1 then
    SetStatus('1 prime up to ' + IntStr(N) + '.')
  else
    SetStatus(IntStr(Count) + ' primes up to ' + IntStr(N) + '.');
end;

procedure TPrimesWindow.IdFind(var Msg: TMessage);
begin
  if HiWord(Msg.WParam) = BN_CLICKED then
    FindPrimes;
end;

procedure TPrimesWindow.IdClear(var Msg: TMessage);
begin
  if HiWord(Msg.WParam) = BN_CLICKED then
  begin
    List.Clear;
    SetStatus('');
    SetFocus(NumberEdit.HWindow);
  end;
end;

procedure TPrimesWindow.DMGetDefID(var Msg: TMessage);
begin
  Msg.Result := MakeLong(id_Find, DC_HASDEFID);   { Enter = Find }
end;

procedure TPrimesApp.InitMainWindow;
begin
  MainWindow := TPrimesWindow.Create;
end;

var
  PrimesApp: TPrimesApp;
begin
  PrimesApp := TPrimesApp.Create(AppTitle);
  PrimesApp.Run;
  PrimesApp.Free;
end.

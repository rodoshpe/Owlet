{ OwletClasses - small general-purpose classes for Owlet programs:
  TList, TObjectList, TStringList, TIniFile and TThread, in the spirit of Delphi's, without
  the Classes and SysUtils units (which add well over 100 KB).

  Differences from Delphi / FPC Classes:
  - No exceptions: a bad index is ignored, and getters return nil, ''
    or -1; file methods return False when they fail.
  - TStringList items are PChar (any length) and are copied on Add.
    Read one as a ShortString with  S := List[I];  add one with
    List.Add('text') or List.Add(SomePChar).
  - Comparisons convert the text to Unicode with CodePage (CP_ACP by
    default, CP_UTF8 for UTF-8 text) and use Windows' CompareStringW,
    so Greek and other languages sort by their own alphabet whatever
    the user's regional settings are.
  - Text is kept as bytes: ANSI or UTF-8, whatever the file holds
    (a UTF-8 BOM is skipped on load). }

unit OwletClasses;

{$mode objfpc}{$H-}
{$SMARTLINK ON}

interface

uses
  Windows;

type
  TListCompare = function(A, B: Pointer): Integer;

  { ---- a list of pointers ---- }
  TList = class
  private
    FItems: PPointer;
    FCount, FCapacity: Integer;
    function Get(Index: Integer): Pointer;
    procedure Put(Index: Integer; P: Pointer);
    procedure Grow;
  public
    destructor Destroy; override;
    function Add(P: Pointer): Integer;
    procedure Insert(Index: Integer; P: Pointer);
    procedure Delete(Index: Integer); virtual;
    function Remove(P: Pointer): Integer;
    function IndexOf(P: Pointer): Integer;
    procedure Exchange(Index1, Index2: Integer);
    procedure Move(CurIndex, NewIndex: Integer);
    procedure Clear; virtual;
    procedure Sort(Compare: TListCompare);
    function First: Pointer;
    function Last: Pointer;
    property Count: Integer read FCount;
    property Items[Index: Integer]: Pointer read Get write Put; default;
  end;

  { ---- a list of objects that (by default) frees them ---- }
  TObjectList = class(TList)
  private
    FOwnsObjects: Boolean;
    function GetObj(Index: Integer): TObject;
    procedure PutObj(Index: Integer; Obj: TObject);
  public
    constructor Create(AOwnsObjects: Boolean = True);
    procedure Delete(Index: Integer); override;
    procedure Clear; override;
    property OwnsObjects: Boolean read FOwnsObjects write FOwnsObjects;
    property Items[Index: Integer]: TObject read GetObj write PutObj; default;
  end;

  { ---- a list of strings ---- }
  TDuplicates = (dupAccept, dupIgnore);

  TStrItem = record
    S: PChar;
    Obj: Pointer;
  end;
  PStrItem = ^TStrItem;

  TStringList = class
  private
    FItems: PStrItem;
    FCount, FCapacity: Integer;
    FSorted, FCaseSensitive: Boolean;
    FDuplicates: TDuplicates;
    FCodePage: UINT;
    function Get(Index: Integer): PChar;
    procedure Put(Index: Integer; S: PChar);
    function GetObject(Index: Integer): Pointer;
    procedure PutObject(Index: Integer; Obj: Pointer);
    procedure SetSorted(Value: Boolean);
    procedure SetCaseSensitive(Value: Boolean);
    procedure Grow;
    procedure InsertItem(Index: Integer; S: PChar; Len: Integer; Obj: Pointer);
    function AddLen(S: PChar; Len: Integer): Integer;
    procedure QuickSort(L, R: Integer);
    function LoadFromHandle(H: THandle): Boolean;
    function SaveToHandle(H: THandle): Boolean;
  public
    destructor Destroy; override;
    { compare two strings the way this list does: < 0, 0, > 0 }
    function CompareStrings(A, B: PChar): Integer; virtual;
    function Add(S: PChar): Integer; overload;
    function Add(const S: ShortString): Integer; overload;
    function AddObject(S: PChar; Obj: Pointer): Integer;
    procedure Insert(Index: Integer; S: PChar); overload;
    procedure Insert(Index: Integer; const S: ShortString); overload;
    procedure Delete(Index: Integer);
    procedure Clear;
    procedure Exchange(Index1, Index2: Integer);
    procedure Sort;
    function Find(S: PChar; var Index: Integer): Boolean;
    function IndexOf(S: PChar): Integer; overload;
    function IndexOf(const S: ShortString): Integer; overload;
    procedure Assign(Source: TStringList);
    procedure AddStrings(Source: TStringList);
    { name=value lines }
    function IndexOfName(Name: PChar): Integer;
    function GetName(Index: Integer; Buf: PChar; MaxLen: Integer): Integer;
    function Values(Name: PChar): PChar;        { points into the list, or nil }
    procedure SetValue(Name, Value: PChar);     { nil or '' removes the line }
    { all lines joined with CR LF; release the result with FreeMem }
    function GetText: PChar;
    procedure SetText(P: PChar);
    function LoadFromFile(Name: PChar): Boolean; overload;
    function LoadFromFile(Name: PWideChar): Boolean; overload;
    function SaveToFile(Name: PChar): Boolean; overload;
    function SaveToFile(Name: PWideChar): Boolean; overload;
    property Count: Integer read FCount;
    property Strings[Index: Integer]: PChar read Get write Put; default;
    property Objects[Index: Integer]: Pointer read GetObject write PutObject;
    property Sorted: Boolean read FSorted write SetSorted;
    property CaseSensitive: Boolean read FCaseSensitive write SetCaseSensitive;
    property Duplicates: TDuplicates read FDuplicates write FDuplicates;
    { code page of the text, for comparing: CP_ACP (default) or CP_UTF8 }
    property CodePage: UINT read FCodePage write FCodePage;
  end;

type
  { ---- settings in an .ini file ----
    Sections and keys are short ASCII names; values can be any text.
    The file is written in UTF-16, so values in any language (Greek file
    names, for instance) come back unchanged: the W methods take and give
    UTF-16, the others text in CodePage (CP_ACP by default).
    Each Write goes to the file at once (Windows caches it); no Free is
    needed for saving, but Free the object when done. }
  TIniFile = class
  private
    FFileName: array[0..MAX_PATH + 1] of WideChar;
    FCodePage: UINT;
    procedure Prepare;                     { a new file starts as UTF-16 }
    function ToWide(S: PChar): PWideChar;  { nil stays nil; FreeMem it }
    function ReadRaw(Section, Key: PChar; Buf: PWideChar; Size: Integer): Integer;
    procedure ReadList(Section: PChar; Strings: TStringList);
  public
    constructor Create(AName: PChar);
    constructor CreateW(AName: PWideChar);
    { the program's own settings file: MyProg.ini next to MyProg.exe if
      that file exists (a portable copy), else
      %APPDATA%\MyProg\MyProg.ini (the folder is made when first written) }
    constructor CreateForApp;
    function FileName: PWideChar;
    function ReadString(Section, Key: PChar; const Default: ShortString): ShortString;
    procedure WriteString(Section, Key, Value: PChar); overload;
    procedure WriteString(Section, Key: PChar; const Value: ShortString); overload;
    { UTF-16 values; ReadStringW returns the length, Default may be nil }
    function ReadStringW(Section, Key: PChar; Default: PWideChar;
      Buf: PWideChar; Size: Integer): Integer;
    procedure WriteStringW(Section, Key: PChar; Value: PWideChar);
    function ReadInteger(Section, Key: PChar; Default: Integer): Integer;
    procedure WriteInteger(Section, Key: PChar; Value: Integer);
    function ReadBool(Section, Key: PChar; Default: Boolean): Boolean;
    procedure WriteBool(Section, Key: PChar; Value: Boolean);
    function ValueExists(Section, Key: PChar): Boolean;
    function SectionExists(Section: PChar): Boolean;
    procedure DeleteKey(Section, Key: PChar);
    procedure EraseSection(Section: PChar);
    procedure ReadSection(Section: PChar; Keys: TStringList);   { key names }
    procedure ReadSections(Sections: TStringList);
    procedure UpdateFile;                  { write Windows' cache to disk }
    property CodePage: UINT read FCodePage write FCodePage;
  end;

  { ---- a background thread ---- }

  { Long work (a search, a calculation, a download) in Execute keeps the
    window responsive. Execute runs in the new thread: it must not touch
    windows or controls. To show results, put them in fields and call
    Synchronize(@Method) (or Queue): Method then runs in the main
    thread, where it may update controls.
      type TWorker = class(TThread)
        procedure Execute; override;    (check Terminated now and then)
      end;
      W := TWorker.Create(False);       (False = starts at once)
    Stop it with Terminate (it ends at its next Terminated check), wait
    for it with WaitFor, free it with Free (stops and waits first).
    A lite version of Delphi's TThread: no exceptions, no priorities,
    no Suspend / Resume. }
  TThreadMethod = procedure of object;
  TThreadNotify = procedure(Sender: TObject) of object;

  TThread = class
  private
    FHandle: THandle;
    FThreadID: TThreadID;
    FTerminated, FFinished, FStarted: Boolean;
    FFreeOnTerminate: Boolean;
    FReturnValue: Integer;
    procedure CallOnTerminate;
  protected
    { the thread's work; runs in the new thread }
    procedure Execute; virtual; abstract;
    { run Method in the main thread and wait until it has run }
    procedure Synchronize(Method: TThreadMethod);
    { run Method in the main thread soon, without waiting: the fields it
      reads may have changed by then }
    procedure Queue(Method: TThreadMethod);
    property ReturnValue: Integer read FReturnValue write FReturnValue;
  public
    { called in the main thread when Execute has ended (also when it was
      stopped); a good place to re-enable a Start button }
    OnTerminate: TThreadNotify;
    { create it in the main thread; CreateSuspended = True: call Start later }
    constructor Create(CreateSuspended: Boolean);
    procedure AfterConstruction; override;
    { stops a thread that is still running (Terminate + WaitFor) }
    destructor Destroy; override;
    procedure Start;
    { asks it to stop: Terminated becomes True }
    procedure Terminate;
    { waits until Execute has ended (the window stays responsive to
      Synchronize meanwhile); returns ReturnValue }
    function WaitFor: Integer;
    property Terminated: Boolean read FTerminated;
    property Finished: Boolean read FFinished;
    { True: the thread frees itself when done. Then don't use or free the
      object after Start, except in OnTerminate. }
    property FreeOnTerminate: Boolean read FFreeOnTerminate write FFreeOnTerminate;
    property Handle: THandle read FHandle;
    property ThreadID: TThreadID read FThreadID;
  end;

implementation

function OwCreateFileW(Name: PWideChar; Access, Share: DWORD; Security: Pointer;
  Disposition, Attributes: DWORD; Template: THandle): THandle; stdcall;
  external 'kernel32.dll' name 'CreateFileW';
function OwCompareStringW(Locale: LCID; Flags: DWORD; A: PWideChar; LenA: Integer;
  B: PWideChar; LenB: Integer): Integer; stdcall;
  external 'kernel32.dll' name 'CompareStringW';
function OwMultiByteToWideChar(CodePage: UINT; Flags: DWORD; Src: PChar;
  SrcLen: Integer; Dest: PWideChar; DestLen: Integer): Integer; stdcall;
  external 'kernel32.dll' name 'MultiByteToWideChar';

const
  EmptyStr: Char = #0;
  CSTR_EQUAL = 2;

function StrLength(S: PChar): Integer;
begin
  Result := 0;
  if S <> nil then
    while S[Result] <> #0 do
      Inc(Result);
end;

function NewStr(S: PChar; Len: Integer): PChar;
begin
  GetMem(Result, Len + 1);
  if Len > 0 then
    System.Move(S^, Result^, Len);
  Result[Len] := #0;
end;

{ Compare LA bytes of A with LB bytes of B, both in code page CP, as Unicode:
  < 0, 0 or > 0. Converting first means the letters are compared as the
  text's own code page says, whatever the user's regional settings are. }
function CompareBytes(CP: UINT; Flags: DWORD; A: PChar; LA: Integer;
  B: PChar; LB: Integer): Integer;
var
  BufA, BufB: array[0..255] of WideChar;
  WA, WB: PWideChar;
  NA, NB: Integer;
begin
  NA := 0;
  NB := 0;
  if LA > 0 then NA := OwMultiByteToWideChar(CP, 0, A, LA, nil, 0);
  if LB > 0 then NB := OwMultiByteToWideChar(CP, 0, B, LB, nil, 0);
  if NA <= Length(BufA) then WA := @BufA[0] else GetMem(WA, NA * SizeOf(WideChar));
  if NB <= Length(BufB) then WB := @BufB[0] else GetMem(WB, NB * SizeOf(WideChar));
  if NA > 0 then OwMultiByteToWideChar(CP, 0, A, LA, WA, NA);
  if NB > 0 then OwMultiByteToWideChar(CP, 0, B, LB, WB, NB);
  Result := OwCompareStringW(LOCALE_USER_DEFAULT, Flags, WA, NA, WB, NB) - CSTR_EQUAL;
  if WA <> @BufA[0] then FreeMem(WA);
  if WB <> @BufB[0] then FreeMem(WB);
end;

{ ShortString -> #0-terminated buffer }
procedure ShortToBuf(const S: ShortString; var Buf: array of Char);
begin
  System.Move(S[1], Buf[0], Length(S));
  Buf[Length(S)] := #0;
end;

{ ================= TList ================= }

destructor TList.Destroy;
begin
  Clear;
  inherited Destroy;
end;

procedure TList.Grow;
begin
  if FCount < FCapacity then
    Exit;
  if FCapacity < 16 then FCapacity := 16 else FCapacity := FCapacity * 2;
  ReallocMem(FItems, FCapacity * SizeOf(Pointer));
end;

function TList.Get(Index: Integer): Pointer;
begin
  if (Index >= 0) and (Index < FCount) then
    Result := FItems[Index]
  else
    Result := nil;
end;

procedure TList.Put(Index: Integer; P: Pointer);
begin
  if (Index >= 0) and (Index < FCount) then
    FItems[Index] := P;
end;

function TList.Add(P: Pointer): Integer;
begin
  Grow;
  FItems[FCount] := P;
  Result := FCount;
  Inc(FCount);
end;

procedure TList.Insert(Index: Integer; P: Pointer);
begin
  if (Index < 0) or (Index > FCount) then
    Exit;
  Grow;
  if Index < FCount then
    System.Move(FItems[Index], FItems[Index + 1], (FCount - Index) * SizeOf(Pointer));
  FItems[Index] := P;
  Inc(FCount);
end;

procedure TList.Delete(Index: Integer);
begin
  if (Index < 0) or (Index >= FCount) then
    Exit;
  Dec(FCount);
  if Index < FCount then
    System.Move(FItems[Index + 1], FItems[Index], (FCount - Index) * SizeOf(Pointer));
end;

function TList.Remove(P: Pointer): Integer;
begin
  Result := IndexOf(P);
  if Result >= 0 then
    Delete(Result);
end;

function TList.IndexOf(P: Pointer): Integer;
begin
  for Result := 0 to FCount - 1 do
    if FItems[Result] = P then
      Exit;
  Result := -1;
end;

procedure TList.Exchange(Index1, Index2: Integer);
var
  T: Pointer;
begin
  if (Index1 < 0) or (Index1 >= FCount) or (Index2 < 0) or (Index2 >= FCount) then
    Exit;
  T := FItems[Index1];
  FItems[Index1] := FItems[Index2];
  FItems[Index2] := T;
end;

procedure TList.Move(CurIndex, NewIndex: Integer);
var
  P: Pointer;
begin
  if (CurIndex < 0) or (CurIndex >= FCount) or (NewIndex < 0) or
     (NewIndex >= FCount) or (CurIndex = NewIndex) then
    Exit;
  { shift the items in between by one place; nothing is freed }
  P := FItems[CurIndex];
  if CurIndex < NewIndex then
    System.Move(FItems[CurIndex + 1], FItems[CurIndex],
      (NewIndex - CurIndex) * SizeOf(Pointer))
  else
    System.Move(FItems[NewIndex], FItems[NewIndex + 1],
      (CurIndex - NewIndex) * SizeOf(Pointer));
  FItems[NewIndex] := P;
end;

procedure TList.Clear;
begin
  if FItems <> nil then
    FreeMem(FItems);
  FItems := nil;
  FCount := 0;
  FCapacity := 0;
end;

procedure TList.Sort(Compare: TListCompare);

  procedure QSort(L, R: Integer);
  var
    I, J: Integer;
    P, T: Pointer;
  begin
    repeat
      I := L;
      J := R;
      P := FItems[(L + R) shr 1];
      repeat
        while Compare(FItems[I], P) < 0 do Inc(I);
        while Compare(FItems[J], P) > 0 do Dec(J);
        if I <= J then
        begin
          T := FItems[I];
          FItems[I] := FItems[J];
          FItems[J] := T;
          Inc(I);
          Dec(J);
        end;
      until I > J;
      if L < J then
        QSort(L, J);
      L := I;
    until I >= R;
  end;

begin
  if FCount > 1 then
    QSort(0, FCount - 1);
end;

function TList.First: Pointer;
begin
  Result := Get(0);
end;

function TList.Last: Pointer;
begin
  Result := Get(FCount - 1);
end;

{ ================= TObjectList ================= }

constructor TObjectList.Create(AOwnsObjects: Boolean);
begin
  inherited Create;
  FOwnsObjects := AOwnsObjects;
end;

function TObjectList.GetObj(Index: Integer): TObject;
begin
  Result := TObject(Get(Index));
end;

procedure TObjectList.PutObj(Index: Integer; Obj: TObject);
begin
  Put(Index, Obj);
end;

procedure TObjectList.Delete(Index: Integer);
begin
  if FOwnsObjects and (Index >= 0) and (Index < Count) then
    TObject(FItems[Index]).Free;
  inherited Delete(Index);
end;

procedure TObjectList.Clear;
var
  I: Integer;
begin
  if FOwnsObjects then
    for I := 0 to Count - 1 do
      TObject(FItems[I]).Free;
  inherited Clear;
end;

{ ================= TStringList ================= }

destructor TStringList.Destroy;
begin
  Clear;
  inherited Destroy;
end;

procedure TStringList.Grow;
begin
  if FCount < FCapacity then
    Exit;
  if FCapacity < 16 then FCapacity := 16 else FCapacity := FCapacity * 2;
  ReallocMem(FItems, FCapacity * SizeOf(TStrItem));
end;

function TStringList.CompareStrings(A, B: PChar): Integer;
var
  Flags: DWORD;
begin
  if FCaseSensitive then Flags := 0 else Flags := NORM_IGNORECASE;
  Result := CompareBytes(FCodePage, Flags, A, StrLength(A), B, StrLength(B));
end;

procedure TStringList.InsertItem(Index: Integer; S: PChar; Len: Integer; Obj: Pointer);
begin
  Grow;
  if Index < FCount then
    System.Move(FItems[Index], FItems[Index + 1], (FCount - Index) * SizeOf(TStrItem));
  FItems[Index].S := NewStr(S, Len);
  FItems[Index].Obj := Obj;
  Inc(FCount);
end;

function TStringList.AddLen(S: PChar; Len: Integer): Integer;
var
  Tmp: PChar;
begin
  if not FSorted then
  begin
    Result := FCount;
    InsertItem(Result, S, Len, nil);
    Exit;
  end;
  Tmp := NewStr(S, Len);                     { Find needs a #0 end }
  if Find(Tmp, Result) and (FDuplicates = dupIgnore) then
  begin
    FreeMem(Tmp);
    Exit;
  end;
  InsertItem(Result, Tmp, Len, nil);
  FreeMem(Tmp);
end;

function TStringList.Add(S: PChar): Integer;
begin
  if S = nil then S := @EmptyStr;
  Result := AddLen(S, StrLength(S));
end;

function TStringList.Add(const S: ShortString): Integer;
var
  Buf: array[0..255] of Char;
begin
  ShortToBuf(S, Buf);
  Result := AddLen(Buf, Length(S));
end;

function TStringList.AddObject(S: PChar; Obj: Pointer): Integer;
begin
  Result := Add(S);
  if (Result >= 0) and (Result < FCount) then
    FItems[Result].Obj := Obj;
end;

procedure TStringList.Insert(Index: Integer; S: PChar);
begin
  if S = nil then S := @EmptyStr;
  if FSorted then
    Add(S)                          { a sorted list decides the place }
  else if (Index >= 0) and (Index <= FCount) then
    InsertItem(Index, S, StrLength(S), nil);
end;

procedure TStringList.Insert(Index: Integer; const S: ShortString);
var
  Buf: array[0..255] of Char;
begin
  ShortToBuf(S, Buf);
  Insert(Index, PChar(@Buf[0]));
end;

procedure TStringList.Delete(Index: Integer);
begin
  if (Index < 0) or (Index >= FCount) then
    Exit;
  FreeMem(FItems[Index].S);
  Dec(FCount);
  if Index < FCount then
    System.Move(FItems[Index + 1], FItems[Index], (FCount - Index) * SizeOf(TStrItem));
end;

procedure TStringList.Clear;
var
  I: Integer;
begin
  for I := 0 to FCount - 1 do
    FreeMem(FItems[I].S);
  if FItems <> nil then
    FreeMem(FItems);
  FItems := nil;
  FCount := 0;
  FCapacity := 0;
end;

function TStringList.Get(Index: Integer): PChar;
begin
  if (Index >= 0) and (Index < FCount) then
    Result := FItems[Index].S
  else
    Result := @EmptyStr;
end;

procedure TStringList.Put(Index: Integer; S: PChar);
var
  Obj: Pointer;
begin
  if (Index < 0) or (Index >= FCount) then
    Exit;
  if S = nil then S := @EmptyStr;
  if FSorted then
  begin                             { keep the order: remove, then add }
    Obj := FItems[Index].Obj;
    Delete(Index);
    Index := Add(S);
    if (Index >= 0) and (Index < FCount) then
      FItems[Index].Obj := Obj;
  end
  else
  begin
    FreeMem(FItems[Index].S);
    FItems[Index].S := NewStr(S, StrLength(S));
  end;
end;

function TStringList.GetObject(Index: Integer): Pointer;
begin
  if (Index >= 0) and (Index < FCount) then
    Result := FItems[Index].Obj
  else
    Result := nil;
end;

procedure TStringList.PutObject(Index: Integer; Obj: Pointer);
begin
  if (Index >= 0) and (Index < FCount) then
    FItems[Index].Obj := Obj;
end;

procedure TStringList.Exchange(Index1, Index2: Integer);
var
  T: TStrItem;
begin
  if (Index1 < 0) or (Index1 >= FCount) or (Index2 < 0) or (Index2 >= FCount) then
    Exit;
  T := FItems[Index1];
  FItems[Index1] := FItems[Index2];
  FItems[Index2] := T;
end;

procedure TStringList.QuickSort(L, R: Integer);
var
  I, J: Integer;
  P: PChar;
  T: TStrItem;
begin
  repeat
    I := L;
    J := R;
    P := FItems[(L + R) shr 1].S;
    repeat
      while CompareStrings(FItems[I].S, P) < 0 do Inc(I);
      while CompareStrings(FItems[J].S, P) > 0 do Dec(J);
      if I <= J then
      begin
        T := FItems[I];
        FItems[I] := FItems[J];
        FItems[J] := T;
        Inc(I);
        Dec(J);
      end;
    until I > J;
    if L < J then
      QuickSort(L, J);
    L := I;
  until I >= R;
end;

procedure TStringList.Sort;
begin
  if FCount > 1 then
    QuickSort(0, FCount - 1);
end;

procedure TStringList.SetSorted(Value: Boolean);
var
  I: Integer;
begin
  if Value = FSorted then
    Exit;
  FSorted := Value;
  if not Value then
    Exit;
  Sort;
  if FDuplicates = dupIgnore then   { drop repeats the sort brought together }
    for I := FCount - 1 downto 1 do
      if CompareStrings(FItems[I].S, FItems[I - 1].S) = 0 then
        Delete(I);
end;

procedure TStringList.SetCaseSensitive(Value: Boolean);
begin
  if Value = FCaseSensitive then
    Exit;
  FCaseSensitive := Value;
  if FSorted then
    Sort;
end;

{ binary search in a sorted list; Index = where S is or would go }
function TStringList.Find(S: PChar; var Index: Integer): Boolean;
var
  L, H, I, C: Integer;
begin
  Result := False;
  L := 0;
  H := FCount - 1;
  while L <= H do
  begin
    I := (L + H) shr 1;
    C := CompareStrings(FItems[I].S, S);
    if C < 0 then
      L := I + 1
    else
    begin
      H := I - 1;
      if C = 0 then
      begin
        Result := True;
        if FDuplicates <> dupAccept then
          L := I;
      end;
    end;
  end;
  Index := L;
end;

function TStringList.IndexOf(S: PChar): Integer;
begin
  if S = nil then S := @EmptyStr;
  if FSorted then
  begin
    if not Find(S, Result) then
      Result := -1;
    Exit;
  end;
  for Result := 0 to FCount - 1 do
    if CompareStrings(FItems[Result].S, S) = 0 then
      Exit;
  Result := -1;
end;

function TStringList.IndexOf(const S: ShortString): Integer;
var
  Buf: array[0..255] of Char;
begin
  ShortToBuf(S, Buf);
  Result := IndexOf(PChar(@Buf[0]));
end;

procedure TStringList.Assign(Source: TStringList);
begin
  if Source = Self then
    Exit;
  Clear;
  AddStrings(Source);
end;

procedure TStringList.AddStrings(Source: TStringList);
var
  I, J: Integer;
begin
  for I := 0 to Source.Count - 1 do
  begin
    J := Add(Source.FItems[I].S);
    if (J >= 0) and (J < FCount) then
      FItems[J].Obj := Source.FItems[I].Obj;
  end;
end;

{ ---- name=value ---- }

function TStringList.IndexOfName(Name: PChar): Integer;
var
  L: Integer;
  S: PChar;
begin
  L := StrLength(Name);
  if L > 0 then
    for Result := 0 to FCount - 1 do
    begin
      S := FItems[Result].S;
      if (StrLength(S) > L) and (S[L] = '=') and
         (CompareBytes(FCodePage, NORM_IGNORECASE, S, L, Name, L) = 0) then
        Exit;
    end;
  Result := -1;
end;

function TStringList.GetName(Index: Integer; Buf: PChar; MaxLen: Integer): Integer;
var
  S: PChar;
begin
  Result := 0;
  if MaxLen < 1 then
    Exit;
  S := Get(Index);
  while (S[Result] <> #0) and (S[Result] <> '=') and (Result < MaxLen - 1) do
  begin
    Buf[Result] := S[Result];
    Inc(Result);
  end;
  Buf[Result] := #0;
end;

function TStringList.Values(Name: PChar): PChar;
var
  I: Integer;
begin
  I := IndexOfName(Name);
  if I >= 0 then
    Result := FItems[I].S + StrLength(Name) + 1
  else
    Result := nil;
end;

procedure TStringList.SetValue(Name, Value: PChar);
var
  I, LN, LV: Integer;
  Line: PChar;
begin
  I := IndexOfName(Name);
  if (Value = nil) or (Value^ = #0) then
  begin
    Delete(I);
    Exit;
  end;
  LN := StrLength(Name);
  LV := StrLength(Value);
  GetMem(Line, LN + LV + 2);
  System.Move(Name^, Line^, LN);
  Line[LN] := '=';
  System.Move(Value^, Line[LN + 1], LV);
  Line[LN + LV + 1] := #0;
  if I >= 0 then
    Put(I, Line)
  else
    Add(Line);
  FreeMem(Line);
end;

{ ---- text ---- }

function TStringList.GetText: PChar;
var
  I, Total, L: Integer;
  P: PChar;
begin
  Total := 0;
  for I := 0 to FCount - 1 do
    Inc(Total, StrLength(FItems[I].S) + 2);
  GetMem(Result, Total + 1);
  P := Result;
  for I := 0 to FCount - 1 do
  begin
    L := StrLength(FItems[I].S);
    System.Move(FItems[I].S^, P^, L);
    Inc(P, L);
    P[0] := #13;
    P[1] := #10;
    Inc(P, 2);
  end;
  P^ := #0;
end;

procedure TStringList.SetText(P: PChar);
var
  Start: PChar;
  WasSorted: Boolean;
begin
  Clear;
  if P = nil then
    Exit;
  WasSorted := FSorted;           { add fast, sort once at the end }
  FSorted := False;
  while P^ <> #0 do
  begin
    Start := P;
    while not (P^ in [#0, #10, #13]) do
      Inc(P);
    AddLen(Start, P - Start);
    if P^ = #13 then Inc(P);
    if P^ = #10 then Inc(P);
  end;
  SetSorted(WasSorted);
end;

function TStringList.LoadFromHandle(H: THandle): Boolean;
var
  Size, Got: DWORD;
  Buf, P: PChar;
begin
  Result := H <> INVALID_HANDLE_VALUE;
  if not Result then
    Exit;
  Size := GetFileSize(H, nil);
  GetMem(Buf, Size + 1);
  Got := 0;
  Result := ReadFile(H, Buf^, Size, Got, nil);
  CloseHandle(H);
  Buf[Got] := #0;
  P := Buf;
  if (Got >= 3) and (Byte(P[0]) = $EF) and (Byte(P[1]) = $BB) and
     (Byte(P[2]) = $BF) then
    Inc(P, 3);                    { skip a UTF-8 BOM }
  if Result then
    SetText(P);
  FreeMem(Buf);
end;

function TStringList.SaveToHandle(H: THandle): Boolean;
var
  Text: PChar;
  Len: Integer;
  Written: DWORD;
begin
  Result := H <> INVALID_HANDLE_VALUE;
  if not Result then
    Exit;
  Text := GetText;
  Len := StrLength(Text);
  Written := 0;
  Result := WriteFile(H, Text^, Len, Written, nil);
  Result := Result and (Written = DWORD(Len));
  CloseHandle(H);
  FreeMem(Text);
end;

function TStringList.LoadFromFile(Name: PChar): Boolean;
begin
  Result := LoadFromHandle(CreateFile(Name, GENERIC_READ, FILE_SHARE_READ, nil,
    OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0));
end;

function TStringList.LoadFromFile(Name: PWideChar): Boolean;
begin
  Result := LoadFromHandle(OwCreateFileW(Name, GENERIC_READ, FILE_SHARE_READ, nil,
    OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0));
end;

function TStringList.SaveToFile(Name: PChar): Boolean;
begin
  Result := SaveToHandle(CreateFile(Name, GENERIC_WRITE, 0, nil,
    CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0));
end;

function TStringList.SaveToFile(Name: PWideChar): Boolean;
begin
  Result := SaveToHandle(OwCreateFileW(Name, GENERIC_WRITE, 0, nil,
    CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0));
end;

{ ---- TIniFile ---- }

function OwGetPrivateProfileStringW(Section, Key, Default: PWideChar;
  Buf: PWideChar; Size: DWORD; FileName: PWideChar): DWORD; stdcall;
  external 'kernel32.dll' name 'GetPrivateProfileStringW';
function OwWritePrivateProfileStringW(Section, Key, Value,
  FileName: PWideChar): BOOL; stdcall;
  external 'kernel32.dll' name 'WritePrivateProfileStringW';
function OwGetModuleFileNameW(Module: HMODULE; Buf: PWideChar;
  Size: DWORD): DWORD; stdcall;
  external 'kernel32.dll' name 'GetModuleFileNameW';
function OwGetFileAttributesW(Name: PWideChar): DWORD; stdcall;
  external 'kernel32.dll' name 'GetFileAttributesW';
function OwCreateDirectoryW(Name: PWideChar; Security: Pointer): BOOL; stdcall;
  external 'kernel32.dll' name 'CreateDirectoryW';
function OwGetEnvironmentVariableW(Name, Buf: PWideChar; Size: DWORD): DWORD;
  stdcall; external 'kernel32.dll' name 'GetEnvironmentVariableW';
function OwWideCharToMultiByte(CodePage: UINT; Flags: DWORD; Src: PWideChar;
  SrcLen: Integer; Dest: PChar; DestLen: Integer; DefChar: PChar;
  UsedDef: Pointer): Integer; stdcall;
  external 'kernel32.dll' name 'WideCharToMultiByte';

function WLength(S: PWideChar): Integer;
begin
  Result := 0;
  if S <> nil then
    while S[Result] <> #0 do
      Inc(Result);
end;

{ append Src to the MAX_PATH-sized Dest }
procedure WAppend(Dest, Src: PWideChar);
var
  I: Integer;
begin
  I := WLength(Dest);
  while (Src^ <> #0) and (I < MAX_PATH) do
  begin
    Dest[I] := Src^;
    Inc(I);
    Inc(Src);
  end;
  Dest[I] := #0;
end;

procedure WAppendA(Dest: PWideChar; Src: PChar);
var
  I: Integer;
begin
  I := WLength(Dest);
  while (Src^ <> #0) and (I < MAX_PATH) do
  begin
    Dest[I] := WideChar(Ord(Src^));
    Inc(I);
    Inc(Src);
  end;
  Dest[I] := #0;
end;

constructor TIniFile.Create(AName: PChar);
var
  W: PWideChar;
begin
  FCodePage := CP_ACP;
  W := ToWide(AName);
  if W <> nil then
  begin
    WAppend(@FFileName[0], W);
    FreeMem(W);
  end;
end;

constructor TIniFile.CreateW(AName: PWideChar);
begin
  FCodePage := CP_ACP;
  if AName <> nil then
    WAppend(@FFileName[0], AName);
end;

constructor TIniFile.CreateForApp;
var
  Exe: array[0..MAX_PATH + 1] of WideChar;
  Base: array[0..MAX_PATH + 1] of WideChar;
  Env: PWideChar;
  N, I, Slash, Dot: Integer;
begin
  FCodePage := CP_ACP;
  Exe[0] := #0;
  N := OwGetModuleFileNameW(0, @Exe[0], MAX_PATH);
  if (N <= 0) or (N >= MAX_PATH) then
    Exit;
  Exe[N] := #0;
  Slash := -1;
  Dot := -1;
  for I := 0 to N - 1 do
    if (Exe[I] = '\') or (Exe[I] = '/') then
    begin
      Slash := I;
      Dot := -1;
    end
    else if Exe[I] = '.' then
      Dot := I;
  if Dot < 0 then
    Dot := N;
  { the program's name without folder and extension }
  Base[0] := #0;
  for I := Slash + 1 to Dot - 1 do
    Base[I - Slash - 1] := Exe[I];
  Base[Dot - Slash - 1] := #0;

  { portable: an .ini beside the .exe }
  Exe[Dot] := #0;
  WAppend(@FFileName[0], @Exe[0]);
  WAppendA(@FFileName[0], '.ini');
  if OwGetFileAttributesW(@FFileName[0]) <> $FFFFFFFF then
    Exit;

  { else %APPDATA%\Name\Name.ini }
  FFileName[0] := #0;
  Env := ToWide('APPDATA');
  N := OwGetEnvironmentVariableW(Env, @FFileName[0], MAX_PATH);
  FreeMem(Env);
  if (N <= 0) or (N >= MAX_PATH - 2 * WLength(@Base[0]) - 8) then
  begin                               { no APPDATA: beside the .exe after all }
    FFileName[0] := #0;
    WAppend(@FFileName[0], @Exe[0]);
    WAppendA(@FFileName[0], '.ini');
    Exit;
  end;
  WAppendA(@FFileName[0], '\');
  WAppend(@FFileName[0], @Base[0]);
  WAppendA(@FFileName[0], '\');
  WAppend(@FFileName[0], @Base[0]);
  WAppendA(@FFileName[0], '.ini');
end;

function TIniFile.FileName: PWideChar;
begin
  Result := @FFileName[0];
end;

function TIniFile.ToWide(S: PChar): PWideChar;
var
  L, N: Integer;
begin
  Result := nil;
  if S = nil then
    Exit;
  L := StrLength(S);
  N := 0;
  if L > 0 then
    N := OwMultiByteToWideChar(FCodePage, 0, S, L, nil, 0);
  GetMem(Result, (N + 1) * SizeOf(WideChar));
  if N > 0 then
    OwMultiByteToWideChar(FCodePage, 0, S, L, Result, N);
  Result[N] := #0;
end;

{ Windows writes UTF-16 only into a file that already is UTF-16, so a new
  file (and its folder) is made with the UTF-16 mark first }
procedure TIniFile.Prepare;
var
  Folder: array[0..MAX_PATH + 1] of WideChar;
  I, Last: Integer;
  H: THandle;
  Bom: Word;
  Written: DWORD;
begin
  if (FFileName[0] = #0) or (OwGetFileAttributesW(@FFileName[0]) <> $FFFFFFFF) then
    Exit;
  Last := -1;
  I := 0;
  while FFileName[I] <> #0 do
  begin
    Folder[I] := FFileName[I];
    if (FFileName[I] = '\') or (FFileName[I] = '/') then
      Last := I;
    Inc(I);
  end;
  if Last > 0 then
  begin
    Folder[Last] := #0;
    OwCreateDirectoryW(@Folder[0], nil);   { fails harmlessly if it exists }
  end;
  H := OwCreateFileW(@FFileName[0], GENERIC_WRITE, 0, nil, CREATE_NEW,
    FILE_ATTRIBUTE_NORMAL, 0);
  if H <> INVALID_HANDLE_VALUE then
  begin
    Bom := $FEFF;
    WriteFile(H, Bom, 2, Written, nil);
    CloseHandle(H);
  end;
end;

{ the value as UTF-16 in Buf; -1 if the key isn't there }
function TIniFile.ReadRaw(Section, Key: PChar; Buf: PWideChar; Size: Integer): Integer;
const
  Missing: array[0..2] of WideChar = (#1, #2, #0);   { an unlikely default }
var
  S, K: PWideChar;
begin
  S := ToWide(Section);
  K := ToWide(Key);
  Result := OwGetPrivateProfileStringW(S, K, @Missing[0], Buf, Size, @FFileName[0]);
  if S <> nil then FreeMem(S);
  if K <> nil then FreeMem(K);
  if (Result = 2) and (Buf[0] = #1) and (Buf[1] = #2) then
  begin
    Buf[0] := #0;
    Result := -1;
  end;
end;

function TIniFile.ReadStringW(Section, Key: PChar; Default: PWideChar;
  Buf: PWideChar; Size: Integer): Integer;
begin
  Result := ReadRaw(Section, Key, Buf, Size);
  if Result < 0 then
  begin
    Buf[0] := #0;
    Result := 0;
    if Default <> nil then
    begin
      while (Default[Result] <> #0) and (Result < Size - 1) do
      begin
        Buf[Result] := Default[Result];
        Inc(Result);
      end;
      Buf[Result] := #0;
    end;
  end;
end;

function TIniFile.ReadString(Section, Key: PChar; const Default: ShortString): ShortString;
var
  W: array[0..255] of WideChar;
  N: Integer;
begin
  N := ReadRaw(Section, Key, @W[0], Length(W));
  if N < 0 then
  begin
    Result := Default;
    Exit;
  end;
  N := OwWideCharToMultiByte(FCodePage, 0, @W[0], N, @Result[1], 255, nil, nil);
  Result[0] := Chr(N);
end;

procedure TIniFile.WriteStringW(Section, Key: PChar; Value: PWideChar);
var
  S, K: PWideChar;
begin
  Prepare;
  S := ToWide(Section);
  K := ToWide(Key);
  OwWritePrivateProfileStringW(S, K, Value, @FFileName[0]);
  if S <> nil then FreeMem(S);
  if K <> nil then FreeMem(K);
end;

procedure TIniFile.WriteString(Section, Key: PChar; const Value: ShortString);
var
  Buf: array[0..255] of Char;
begin
  if Length(Value) > 0 then
    Move(Value[1], Buf[0], Length(Value));
  Buf[Length(Value)] := #0;
  WriteString(Section, Key, PChar(@Buf[0]));
end;

procedure TIniFile.WriteString(Section, Key, Value: PChar);
var
  V: PWideChar;
begin
  if Value = nil then Value := '';
  V := ToWide(Value);
  WriteStringW(Section, Key, V);
  FreeMem(V);
end;

function TIniFile.ReadInteger(Section, Key: PChar; Default: Integer): Integer;
var
  S: ShortString;
  Code: Integer;
begin
  S := ReadString(Section, Key, '');
  while (Length(S) > 0) and (S[1] = ' ') do Delete(S, 1, 1);
  while (Length(S) > 0) and (S[Length(S)] = ' ') do Delete(S, Length(S), 1);
  Val(S, Result, Code);                { also $hex }
  if (S = '') or (Code <> 0) then
    Result := Default;
end;

procedure TIniFile.WriteInteger(Section, Key: PChar; Value: Integer);
var
  S: ShortString;
begin
  Str(Value, S);
  S := S + #0;
  WriteString(Section, Key, @S[1]);
end;

function TIniFile.ReadBool(Section, Key: PChar; Default: Boolean): Boolean;
begin
  Result := ReadInteger(Section, Key, Ord(Default)) <> 0;
end;

procedure TIniFile.WriteBool(Section, Key: PChar; Value: Boolean);
begin
  WriteInteger(Section, Key, Ord(Value));
end;

function TIniFile.ValueExists(Section, Key: PChar): Boolean;
var
  W: array[0..3] of WideChar;
begin
  Result := ReadRaw(Section, Key, @W[0], Length(W)) >= 0;
end;

function TIniFile.SectionExists(Section: PChar): Boolean;
var
  L: TStringList;
begin
  L := TStringList.Create;
  ReadSection(Section, L);
  Result := L.Count > 0;
  L.Free;
end;

procedure TIniFile.DeleteKey(Section, Key: PChar);
begin
  WriteStringW(Section, Key, nil);
end;

procedure TIniFile.EraseSection(Section: PChar);
begin
  WriteStringW(Section, nil, nil);
end;

{ Windows hands the names over as one block: name #0 name #0 ... #0 #0 }
procedure TIniFile.ReadList(Section: PChar; Strings: TStringList);
var
  Buf: PWideChar;
  P: PWideChar;
  S: PWideChar;
  Size, N, L, B: Integer;
  A: PChar;
  Empty: array[0..0] of WideChar;
begin
  Strings.Clear;
  if FFileName[0] = #0 then
    Exit;
  S := ToWide(Section);
  Empty[0] := #0;
  Size := 4096;
  repeat
    GetMem(Buf, Size * SizeOf(WideChar));
    N := OwGetPrivateProfileStringW(S, nil, @Empty[0], Buf, Size, @FFileName[0]);
    if N < Size - 2 then
      Break;
    FreeMem(Buf);                       { didn't fit: try a bigger buffer }
    Size := Size * 4;
  until False;
  if S <> nil then FreeMem(S);
  P := Buf;
  while P^ <> #0 do
  begin
    L := WLength(P);
    B := OwWideCharToMultiByte(FCodePage, 0, P, L, nil, 0, nil, nil);
    GetMem(A, B + 1);
    if B > 0 then
      OwWideCharToMultiByte(FCodePage, 0, P, L, A, B, nil, nil);
    A[B] := #0;
    Strings.Add(A);
    FreeMem(A);
    Inc(P, L + 1);
  end;
  FreeMem(Buf);
end;

procedure TIniFile.ReadSection(Section: PChar; Keys: TStringList);
begin
  ReadList(Section, Keys);
end;

procedure TIniFile.ReadSections(Sections: TStringList);
begin
  ReadList(nil, Sections);
end;

procedure TIniFile.UpdateFile;
begin
  OwWritePrivateProfileStringW(nil, nil, nil, @FFileName[0]);
end;

{ ---- TThread ---- }

const
  wm_Sync  = WM_USER + 1;   { WParam = the method to run (SendMessage) }
  wm_Queue = WM_USER + 2;   { WParam = a copy of it, freed after (PostMessage) }
  OwHwndMessage = HWND(-3); { HWND_MESSAGE: an invisible, message-only window }

type
  PThreadMethod = ^TThreadMethod;

var
  OwMainThread: DWORD = 0;  { set in initialization, which runs in the main thread }
  SyncWnd: HWND = 0;        { lives in the main thread; runs the methods }

function OwMsgWaitForMultipleObjects(Count: DWORD; Handles: Pointer;
  WaitAll: BOOL; Ms, WakeMask: DWORD): DWORD; stdcall;
  external 'user32.dll' name 'MsgWaitForMultipleObjects';

function OwPeekMessage(var M: TMsg; Wnd: HWND; First, Last, Remove: UINT): BOOL;
  stdcall; external 'user32.dll' name 'PeekMessageW';

function SyncWndProc(Wnd: HWND; Msg: UINT; WP: WPARAM; LP: LPARAM): LRESULT; stdcall;
begin
  Result := 0;
  case Msg of
    wm_Sync:
      PThreadMethod(WP)^();
    wm_Queue:
      begin
        PThreadMethod(WP)^();
        FreeMem(Pointer(WP));
      end;
  else
    Result := DefWindowProc(Wnd, Msg, WP, LP);
  end;
end;

procedure MakeSyncWnd;
var
  WC: TWndClass;
begin
  if SyncWnd <> 0 then
    Exit;
  FillChar(WC, SizeOf(WC), 0);
  WC.lpfnWndProc := @SyncWndProc;
  WC.hInstance := HInstance;
  WC.lpszClassName := 'OwletThreadSync';
  RegisterClass(WC);
  SyncWnd := CreateWindowEx(0, 'OwletThreadSync', nil, 0, 0, 0, 0, 0,
    OwHwndMessage, 0, HInstance, nil);
end;

{ what the new thread runs: Execute, then OnTerminate in the main thread }
function ThreadProc(P: Pointer): PtrInt;
var
  T: TThread;
  FreeIt: Boolean;
begin
  T := TThread(P);
  if not T.FTerminated then
  begin
    T.Execute;
    if Assigned(T.OnTerminate) then
      T.Synchronize(@T.CallOnTerminate);
  end;
  Result := T.FReturnValue;
  FreeIt := T.FFreeOnTerminate;
  T.FFinished := True;
  if FreeIt then
    T.Free;
end;

constructor TThread.Create(CreateSuspended: Boolean);
begin
  inherited Create;
  MakeSyncWnd;
  { BeginThread (not CreateThread) prepares Pascal's heap and strings for
    the thread. It starts suspended, so that descendants' constructors
    finish first: AfterConstruction lets it run. }
  FHandle := THandle(BeginThread(nil, 0, @ThreadProc, Pointer(Self),
    CREATE_SUSPENDED, FThreadID));
  FStarted := not CreateSuspended;
end;

procedure TThread.AfterConstruction;
begin
  inherited AfterConstruction;
  if FStarted and (FHandle <> 0) then
    ResumeThread(FHandle);
end;

destructor TThread.Destroy;
begin
  if (FHandle <> 0) and not FFinished then
  begin
    if GetCurrentThreadId <> FThreadID then
    begin
      Terminate;
      if not FStarted then
      begin
        FFreeOnTerminate := False;  { ends at once, without Execute }
        Start;
      end;
      WaitFor;
    end;
  end;
  if FHandle <> 0 then
    CloseHandle(FHandle);
  inherited Destroy;
end;

procedure TThread.Start;
begin
  if FHandle = 0 then
    Exit;
  if not FStarted then
  begin
    FStarted := True;
    ResumeThread(FHandle);
  end;
end;

procedure TThread.Terminate;
begin
  FTerminated := True;
end;

function TThread.WaitFor: Integer;
var
  M: TMsg;
begin
  Result := FReturnValue;
  if (FHandle = 0) or not FStarted or (GetCurrentThreadId = FThreadID) then
    Exit;
  if GetCurrentThreadId = OwMainThread then
    { wake for SendMessage (Synchronize) and run it, so the thread can't
      wait for us while we wait for it }
    while OwMsgWaitForMultipleObjects(1, @FHandle, False, INFINITE,
      QS_SENDMESSAGE) = WAIT_OBJECT_0 + 1 do
      OwPeekMessage(M, 0, 0, 0, PM_NOREMOVE)
  else
    WaitForSingleObject(FHandle, INFINITE);
  Result := FReturnValue;
end;

procedure TThread.Synchronize(Method: TThreadMethod);
var
  M: TThreadMethod;
begin
  if (GetCurrentThreadId = OwMainThread) or (SyncWnd = 0) then
    Method()
  else
  begin
    M := Method;
    SendMessage(SyncWnd, wm_Sync, WPARAM(@M), 0);
  end;
end;

procedure TThread.Queue(Method: TThreadMethod);
var
  P: PThreadMethod;
begin
  if (GetCurrentThreadId = OwMainThread) or (SyncWnd = 0) then
    Method()
  else
  begin
    GetMem(P, SizeOf(TThreadMethod));
    P^ := Method;
    if not PostMessage(SyncWnd, wm_Queue, WPARAM(P), 0) then
      FreeMem(P);
  end;
end;

procedure TThread.CallOnTerminate;
begin
  if Assigned(OnTerminate) then
    OnTerminate(Self);
end;

initialization
  OwMainThread := GetCurrentThreadId;
end.

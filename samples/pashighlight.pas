{ PasHighlight - finds the parts of Pascal source to color: keywords,
  comments, strings, numbers and compiler directives. It only scans
  text; drawing the colors is up to the caller (see NothingPad).

  ScanPascal reads Text from the start (so a comment that began earlier
  is known), and calls Emit for every token that touches the range
  FromPos..ToPos-1. Positions count UTF-16 characters. }

unit PasHighlight;

{$mode objfpc}{$H-}
{$SMARTLINK ON}

interface

type
  TTokenKind = (tkKeyword, tkComment, tkString, tkNumber, tkDirective);
  TTokenEvent = procedure(Start, Len: Integer; Kind: TTokenKind) of object;

procedure ScanPascal(Text: PWideChar; Len, FromPos, ToPos: Integer;
  Emit: TTokenEvent);

{ True for .pas .pp .dpr .lpr .inc .dpk .lpk file names }
function IsPascalFileName(Name: PWideChar): Boolean;

implementation

const
  { reserved words and common directives, lowercase, in ASCII order
    (IsKeyword uses a binary search) }
  Keywords: array[0..85] of string[14] = (
    'absolute', 'abstract', 'and', 'array', 'as', 'asm', 'begin', 'case',
    'cdecl', 'class', 'const', 'constructor', 'default', 'destructor', 'div',
    'do', 'downto', 'else', 'end', 'except', 'exports', 'external', 'file',
    'finalization', 'finally', 'for', 'forward', 'function', 'generic',
    'goto', 'if', 'implementation', 'in', 'inherited', 'initialization',
    'inline', 'interface', 'is', 'label', 'library', 'message', 'mod',
    'nil', 'not', 'object', 'of', 'on', 'operator', 'or', 'out',
    'overload', 'override', 'packed', 'private', 'procedure', 'program',
    'property', 'protected', 'public', 'published', 'raise', 'read',
    'record', 'repeat', 'resourcestring', 'set', 'shl', 'shr', 'specialize',
    'stdcall', 'strict', 'string', 'then', 'threadvar', 'to', 'try', 'type',
    'unit', 'until', 'uses', 'var', 'virtual', 'while', 'with', 'write',
    'xor');

function IsKeyword(P: PWideChar; L: Integer): Boolean;
var
  S: string[16];
  I, Lo, Hi, Mid: Integer;
  C: Word;
begin
  Result := False;
  if (L < 2) or (L > 14) then
    Exit;
  S[0] := Chr(L);
  for I := 0 to L - 1 do
  begin
    C := Ord(P[I]);
    if C > 127 then
      Exit;                          { keywords are plain ASCII }
    if (C >= Ord('A')) and (C <= Ord('Z')) then
      Inc(C, 32);
    S[I + 1] := Chr(C);
  end;
  Lo := 0;
  Hi := High(Keywords);
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) shr 1;
    if Keywords[Mid] = S then
      Exit(True)
    else if Keywords[Mid] < S then
      Lo := Mid + 1
    else
      Hi := Mid - 1;
  end;
end;

function IsDigit(C: WideChar): Boolean;
begin
  Result := (C >= '0') and (C <= '9');
end;

function IsHex(C: WideChar): Boolean;
begin
  Result := IsDigit(C) or ((C >= 'a') and (C <= 'f')) or ((C >= 'A') and (C <= 'F'));
end;

function IsIdent(C: WideChar): Boolean;
begin
  Result := IsDigit(C) or (C = '_') or ((C >= 'a') and (C <= 'z')) or
    ((C >= 'A') and (C <= 'Z'));
end;

procedure ScanPascal(Text: PWideChar; Len, FromPos, ToPos: Integer;
  Emit: TTokenEvent);
var
  I, Start: Integer;
  Kind: TTokenKind;

  { report Start..I-1 if it touches the wanted range }
  procedure Put(K: TTokenKind);
  begin
    if (I > FromPos) and (Start < ToPos) then
      Emit(Start, I - Start, K);
  end;

begin
  if ToPos > Len then
    ToPos := Len;
  I := 0;
  while I < ToPos do
  begin
    Start := I;
    case Text[I] of
      '{':                                     { comment or directive }
        begin
          if (I + 1 < Len) and (Text[I + 1] = '$') then
            Kind := tkDirective
          else
            Kind := tkComment;
          while (I < Len) and (Text[I] <> '}') do
            Inc(I);
          if I < Len then Inc(I);
          Put(Kind);
        end;
      '(':                                     { (* comment *) }
        if (I + 1 < Len) and (Text[I + 1] = '*') then
        begin
          if (I + 2 < Len) and (Text[I + 2] = '$') then
            Kind := tkDirective
          else
            Kind := tkComment;
          Inc(I, 2);
          while (I < Len) and not ((Text[I] = '*') and (I + 1 < Len) and
                (Text[I + 1] = ')')) do
            Inc(I);
          if I < Len then Inc(I, 2);
          Put(Kind);
        end
        else
          Inc(I);
      '/':                                     { // to the end of the line }
        if (I + 1 < Len) and (Text[I + 1] = '/') then
        begin
          while (I < Len) and (Text[I] <> #13) and (Text[I] <> #10) do
            Inc(I);
          Put(tkComment);
        end
        else
          Inc(I);
      '''':                                    { 'string', '' inside }
        begin
          Inc(I);
          while (I < Len) and (Text[I] <> #13) and (Text[I] <> #10) do
            if Text[I] = '''' then
            begin
              Inc(I);
              if (I < Len) and (Text[I] = '''') then
                Inc(I)
              else
                Break;
            end
            else
              Inc(I);
          Put(tkString);
        end;
      '#':                                     { #13, #$0A }
        begin
          Inc(I);
          if (I < Len) and (Text[I] = '$') then
            Inc(I);
          while (I < Len) and IsHex(Text[I]) do
            Inc(I);
          Put(tkString);
        end;
      '$':                                     { $FF }
        begin
          Inc(I);
          while (I < Len) and IsHex(Text[I]) do
            Inc(I);
          if I - Start > 1 then
            Put(tkNumber);
        end;
      '0'..'9':                                { 12, 3.14, 1e-5 }
        begin
          while (I < Len) and IsDigit(Text[I]) do
            Inc(I);
          if (I + 1 < Len) and (Text[I] = '.') and IsDigit(Text[I + 1]) then
          begin                                { not the .. of a range }
            Inc(I);
            while (I < Len) and IsDigit(Text[I]) do
              Inc(I);
          end;
          if (I < Len) and ((Text[I] = 'e') or (Text[I] = 'E')) then
          begin
            Inc(I);
            if (I < Len) and ((Text[I] = '+') or (Text[I] = '-')) then
              Inc(I);
            while (I < Len) and IsDigit(Text[I]) do
              Inc(I);
          end;
          Put(tkNumber);
        end;
      'A'..'Z', 'a'..'z', '_':                 { identifier or keyword }
        begin
          while (I < Len) and IsIdent(Text[I]) do
            Inc(I);
          { before the wanted range only the position matters }
          if (I > FromPos) and IsKeyword(@Text[Start], I - Start) then
            Put(tkKeyword);
        end;
    else
      Inc(I);
    end;
  end;
end;

function IsPascalFileName(Name: PWideChar): Boolean;
const
  Exts: array[0..6] of string[3] = ('pas', 'pp', 'dpr', 'lpr', 'inc', 'dpk', 'lpk');
var
  Dot: PWideChar;
  S: string[3];
  I, L: Integer;
  C: Word;
begin
  Result := False;
  Dot := nil;
  while Name^ <> #0 do
  begin
    if Name^ = '.' then Dot := Name
    else if (Name^ = '\') or (Name^ = '/') then Dot := nil;
    Inc(Name);
  end;
  if Dot = nil then
    Exit;
  Inc(Dot);
  L := 0;
  while Dot[L] <> #0 do Inc(L);
  if (L < 2) or (L > 3) then
    Exit;
  S[0] := Chr(L);
  for I := 0 to L - 1 do
  begin
    C := Ord(Dot[I]);
    if (C >= Ord('A')) and (C <= Ord('Z')) then Inc(C, 32);
    if C > 127 then Exit;
    S[I + 1] := Chr(C);
  end;
  for I := 0 to High(Exts) do
    if Exts[I] = S then
      Exit(True);
end;

end.

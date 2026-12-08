program Mixer;
{ Owlet sample: an RGB color mixer.
  Shows TTrackBar (sliders), TStatic, TCheckBox, TRadioButton + TGroupBox,
  TComboBox, TListBox, TButton, Paint, the clipboard and keyboard navigation.
  Written with event methods (OnClick, OnChange): each control is connected
  to a named method where it is created. }

{$mode objfpc}{$H-}
{$APPTYPE GUI}

uses
  Windows, Owlet, OwletCtl;

const
  id_Red    = 101;
  id_Green  = 102;
  id_Blue   = 103;
  id_Lock   = 110;
  id_Hex    = 120;
  id_Pascal = 121;
  id_Delphi = 122;
  id_Preset = 130;
  id_Copy   = 140;
  id_Save   = 141;
  id_Saved  = 150;

  AppTitle = 'Owlet Color Mixer';
  MaxSaved = 100;

  PresetCount = 11;
  PresetNames: array[0..PresetCount - 1] of PChar = (
    'Black', 'White', 'Gray', 'Red', 'Green', 'Blue', 'Yellow',
    'Cyan', 'Magenta', 'Orange', 'Turbo Pascal blue');
  PresetColors: array[0..PresetCount - 1] of COLORREF = (
    $000000, $FFFFFF, $808080, $0000FF, $008000, $FF0000, $00FFFF,
    $FFFF00, $FF00FF, $00A5FF, $AA0000);   { COLORREF is $00BBGGRR }

type
  TMixerWindow = class(TWindow)
    Bars: array[0..2] of TTrackBar;
    Values: array[0..2] of TStatic;
    Lock: TCheckBox;
    FmtHex, FmtPascal, FmtDelphi: TRadioButton;
    Presets: TComboBox;
    Saved: TListBox;
    ColorText: TStatic;
    SavedColors: array[0..MaxSaved - 1] of COLORREF;
    SavedCount: Integer;
    Preview: TRect;
    Updating: Boolean;
    constructor Create;
    procedure SetupWindow; override;
    procedure Paint(DC: HDC; var PS: TPaintStruct); override;
    function CurrentColor: COLORREF;
    procedure SetColor(C: COLORREF);
    procedure SliderMoved(Index: Integer);
    procedure ColorChanged;
    function FormatColor: ShortString;
    procedure CopyToClipboard;
    { events }
    procedure SliderChange(Sender: TObject);
    procedure FormatClick(Sender: TObject);
    procedure PresetChange(Sender: TObject);
    procedure CopyClick(Sender: TObject);
    procedure SaveClick(Sender: TObject);
    procedure SavedChange(Sender: TObject);
    procedure DMGetDefID(var Msg: TMessage); message DM_GETDEFID;
  end;

  TMixerApp = class(TApplication)
    procedure InitMainWindow; override;
  end;

{ ---- small string helpers (no SysUtils) ---- }

function IntStr(N: Integer): ShortString;
begin
  Str(N, Result);
end;

function Hex2(N: Integer): ShortString;
const
  Digits: array[0..15] of Char = '0123456789ABCDEF';
begin
  Result := Digits[(N shr 4) and $F] + Digits[N and $F];
end;

{ ---- construction ---- }

constructor TMixerWindow.Create;
const
  Names: array[0..2] of PChar = ('&Red', '&Green', '&Blue');
var
  I, Y: Integer;
  Btn: TButton;
begin
  inherited Create(nil, AppTitle);
  Attr.Style := WS_OVERLAPPED or WS_CAPTION or WS_SYSMENU or WS_MINIMIZEBOX;
  Attr.W := 510;
  Attr.H := 380;

  for I := 0 to 2 do
  begin
    Y := 14 + I * 40;
    TStatic.Create(Self, -1, Names[I], 16, Y + 6, 50, 18);
    Bars[I] := TTrackBar.Create(Self, id_Red + I, 66, Y, 260, 32, False);
    Bars[I].SetRange(0, 255);
    Bars[I].SetTicFreq(16);
    Bars[I].OnChange := @SliderChange;      { one method for all three }
    Values[I] := TStatic.Create(Self, -1, '0', 332, Y + 6, 36, 18);
  end;
  Preview.Left := Scale(384);              { Paint pixels: scaled for DPI }
  Preview.Top := Scale(14);
  Preview.Right := Scale(484);
  Preview.Bottom := Scale(126);

  Lock := TCheckBox.Create(Self, id_Lock, '&Lock sliders together',
    16, 140, 200, 20);

  TGroupBox.Create(Self, -1, 'Copy format', 16, 170, 220, 104);
  FmtHex    := TRadioButton.Create(Self, id_Hex, 'HTML  #RRGGBB',
    30, 192, 196, 20, True);
  FmtPascal := TRadioButton.Create(Self, id_Pascal, 'Pascal  RGB(r, g, b)',
    30, 216, 196, 20, False);
  FmtDelphi := TRadioButton.Create(Self, id_Delphi, 'Delphi  $00BBGGRR',
    30, 240, 196, 20, False);
  FmtHex.Checked := True;
  FmtHex.OnClick := @FormatClick;
  FmtPascal.OnClick := @FormatClick;
  FmtDelphi.OnClick := @FormatClick;

  TStatic.Create(Self, -1, '&Presets:', 250, 142, 60, 18);
  Presets := TComboBox.Create(Self, id_Preset, 310, 138, 174, 220,
    ckDropDownList);
  Presets.OnChange := @PresetChange;

  ColorText := TStatic.Create(Self, -1, '', 250, 176, 234, 18);
  Btn := TButton.Create(Self, id_Copy, '&Copy', 250, 198, 112, 26, True);
  Btn.OnClick := @CopyClick;
  Btn := TButton.Create(Self, id_Save, '&Save color', 372, 198, 112, 26, False);
  Btn.OnClick := @SaveClick;
  TStatic.Create(Self, -1, 'Saved colors:', 250, 232, 234, 16);
  Saved := TListBox.Create(Self, id_Saved, 250, 250, 234, 84, False);
  Saved.OnChange := @SavedChange;
end;

procedure TMixerWindow.SetupWindow;
var
  I: Integer;
begin
  inherited SetupWindow;            { creates all the controls }
  for I := 0 to PresetCount - 1 do
    Presets.Add(PresetNames[I]);
  EnableKBHandler;                  { Tab, arrows, Alt+letter }
  SetColor(PresetColors[PresetCount - 1]);
  SetFocus(Bars[0].HWindow);
end;

{ ---- color logic ---- }

function TMixerWindow.CurrentColor: COLORREF;
begin
  Result := RGB(Bars[0].Position, Bars[1].Position, Bars[2].Position);
end;

procedure TMixerWindow.SetColor(C: COLORREF);
begin
  Updating := True;
  Bars[0].Position := GetRValue(C);
  Bars[1].Position := GetGValue(C);
  Bars[2].Position := GetBValue(C);
  Updating := False;
  ColorChanged;
end;

procedure TMixerWindow.SliderMoved(Index: Integer);
var
  I, V: Integer;
begin
  if Updating then
    Exit;
  if Lock.Checked then
  begin
    Updating := True;
    V := Bars[Index].Position;
    for I := 0 to 2 do
      if I <> Index then
        Bars[I].Position := V;
    Updating := False;
  end;
  ColorChanged;
end;

procedure TMixerWindow.ColorChanged;
var
  I: Integer;
  S: ShortString;
begin
  for I := 0 to 2 do
  begin
    S := IntStr(Bars[I].Position) + #0;
    Values[I].SetText(@S[1]);
  end;
  S := FormatColor + #0;
  ColorText.SetText(@S[1]);
  InvalidateRect(HWindow, @Preview, False);
end;

function TMixerWindow.FormatColor: ShortString;
var
  R, G, B: Integer;
begin
  R := Bars[0].Position;
  G := Bars[1].Position;
  B := Bars[2].Position;
  if FmtPascal.Checked then
    Result := 'RGB(' + IntStr(R) + ', ' + IntStr(G) + ', ' + IntStr(B) + ')'
  else if FmtDelphi.Checked then
    Result := '$00' + Hex2(B) + Hex2(G) + Hex2(R)
  else
    Result := '#' + Hex2(R) + Hex2(G) + Hex2(B);
end;

procedure TMixerWindow.CopyToClipboard;
var
  S: ShortString;
  Mem: HGLOBAL;
  P: PChar;
begin
  S := FormatColor + #0;
  if not OpenClipboard(HWindow) then
    Exit;
  EmptyClipboard;
  Mem := GlobalAlloc(GMEM_MOVEABLE, Length(S));
  if Mem <> 0 then
  begin
    P := GlobalLock(Mem);
    Move(S[1], P^, Length(S));
    GlobalUnlock(Mem);
    if SetClipboardData(CF_TEXT, Mem) = 0 then
      GlobalFree(Mem);              { the clipboard owns it on success }
  end;
  CloseClipboard;
end;

{ ---- painting: the preview swatch ---- }

procedure TMixerWindow.Paint(DC: HDC; var PS: TPaintStruct);
var
  Brush, OldBrush: HBRUSH;
begin
  Brush := CreateSolidBrush(CurrentColor);
  OldBrush := SelectObject(DC, Brush);
  SelectObject(DC, GetStockObject(BLACK_PEN));
  with Preview do
    Rectangle(DC, Left, Top, Right, Bottom);
  SelectObject(DC, OldBrush);
  DeleteObject(Brush);
end;

{ ---- events ---- }

{ Sender tells which slider moved }
procedure TMixerWindow.SliderChange(Sender: TObject);
var
  I: Integer;
begin
  for I := 0 to 2 do
    if Sender = Bars[I] then
      SliderMoved(I);
end;

procedure TMixerWindow.FormatClick(Sender: TObject);
begin
  ColorChanged;
end;

procedure TMixerWindow.PresetChange(Sender: TObject);
begin
  if Presets.ItemIndex >= 0 then
    SetColor(PresetColors[Presets.ItemIndex]);
end;

procedure TMixerWindow.CopyClick(Sender: TObject);
begin
  CopyToClipboard;
end;

procedure TMixerWindow.SaveClick(Sender: TObject);
var
  S: ShortString;
begin
  if SavedCount >= MaxSaved then
    Exit;
  SavedColors[SavedCount] := CurrentColor;
  Inc(SavedCount);
  S := FormatColor + #0;
  Saved.Add(@S[1]);
  Saved.ItemIndex := SavedCount - 1;
end;

procedure TMixerWindow.SavedChange(Sender: TObject);
var
  I: Integer;
begin
  I := Saved.ItemIndex;
  if (I >= 0) and (I < SavedCount) then
    SetColor(SavedColors[I]);
end;

procedure TMixerWindow.DMGetDefID(var Msg: TMessage);
begin
  Msg.Result := MakeLong(id_Copy, DC_HASDEFID);   { Enter = Copy }
end;

{ ---- application ---- }

procedure TMixerApp.InitMainWindow;
begin
  MainWindow := TMixerWindow.Create;
end;

var
  MixerApp: TMixerApp;
begin
  MixerApp := TMixerApp.Create(AppTitle);
  MixerApp.Run;
  MixerApp.Free;
end.

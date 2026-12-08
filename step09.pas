program Step09;
{ Owlet tutorial, step 9: painting and the mouse

  Click to put a colored dot; the dots are joined by a line. Right-click
  to start again.

  - A window draws itself in Paint. Windows calls it whenever the window
    has to be drawn: when it appears, after it was covered, after a
    resize. Paint must draw EVERYTHING, every time; so the program keeps
    what it shows (here, the dots) in fields.
  - To change the picture, change the fields and ask for a repaint with
    InvalidateRect. Don't draw from the click itself.
  - Drawing uses Windows GDI: brushes fill, pens draw lines; create,
    select into the DC, draw, select the old one back, delete it.
  - The mouse: Owlet has events for controls (OnClick...), but a
    window's own mouse and key messages arrive as message methods:
        procedure WMLButtonDown(var Msg: TMessage); message WM_LBUTTONDOWN;
    The mouse position is packed in Msg.LParam: X in the low word, Y in
    the high word (SmallInt: negative when outside on the left or top).
  - Scale(N) turns 96-DPI sizes into pixels on this screen.

  Try this:
  - Draw squares with Rectangle instead of Ellipse.
  - Make the dots bigger while the Shift key is down:
    (Msg.WParam and MK_SHIFT) <> 0 }

{$mode objfpc}{$H-}
{$APPTYPE GUI}

uses
  Windows, Owlet;

const
  MaxDots = 200;
  Palette: array[0..4] of COLORREF =             { $00BBGGRR }
    ($003C14DC, $00D77800, $0000A5FF, $0050AF4C, $00B4499B);

type
  TDot = record
    X, Y: Integer;
    Color: COLORREF;
  end;

  TMainWindow = class(TWindow)
    Dots: array[0..MaxDots - 1] of TDot;
    DotCount: Integer;
    constructor Create;
    procedure Paint(DC: HDC; var PS: TPaintStruct); override;
    procedure WMLButtonDown(var Msg: TMessage); message WM_LBUTTONDOWN;
    procedure WMRButtonDown(var Msg: TMessage); message WM_RBUTTONDOWN;
  end;

  TMyApp = class(TApplication)
    procedure InitMainWindow; override;
  end;

constructor TMainWindow.Create;
begin
  inherited Create(nil, 'Owlet step 9: painting');
  SetClientSize(480, 320);
end;

procedure TMainWindow.Paint(DC: HDC; var PS: TPaintStruct);
const
  Hint: PChar = 'Click to add a dot, right-click to clear.';
var
  I, R: Integer;
  Pen, OldPen: HPEN;
  Brush, OldBrush: HBRUSH;
begin
  { the text, in the system's font }
  SetBkMode(DC, TRANSPARENT);
  SelectObject(DC, OwletFont);
  TextOut(DC, Scale(8), Scale(8), Hint, lstrlen(Hint));

  { the line through the dots: a gray pen, 2 pixels wide }
  if DotCount > 1 then
  begin
    Pen := CreatePen(PS_SOLID, Scale(2), RGB(170, 170, 170));
    OldPen := SelectObject(DC, Pen);
    MoveToEx(DC, Dots[0].X, Dots[0].Y, nil);
    for I := 1 to DotCount - 1 do
      LineTo(DC, Dots[I].X, Dots[I].Y);
    SelectObject(DC, OldPen);
    DeleteObject(Pen);
  end;

  { the dots: each with a brush of its color }
  R := Scale(10);
  for I := 0 to DotCount - 1 do
  begin
    Brush := CreateSolidBrush(Dots[I].Color);
    OldBrush := SelectObject(DC, Brush);
    Ellipse(DC, Dots[I].X - R, Dots[I].Y - R, Dots[I].X + R, Dots[I].Y + R);
    SelectObject(DC, OldBrush);
    DeleteObject(Brush);
  end;
end;

procedure TMainWindow.WMLButtonDown(var Msg: TMessage);
begin
  if DotCount < MaxDots then
  begin
    Dots[DotCount].X := SmallInt(LoWord(Msg.LParam));
    Dots[DotCount].Y := SmallInt(HiWord(Msg.LParam));
    Dots[DotCount].Color := Palette[DotCount mod Length(Palette)];
    Inc(DotCount);
    InvalidateRect(HWindow, nil, True);    { "please repaint": Paint runs soon }
  end;
end;

procedure TMainWindow.WMRButtonDown(var Msg: TMessage);
begin
  DotCount := 0;
  InvalidateRect(HWindow, nil, True);
end;

procedure TMyApp.InitMainWindow;
begin
  MainWindow := TMainWindow.Create;
end;

var
  MyApp: TMyApp;
begin
  MyApp := TMyApp.Create('Step09');
  MyApp.Run;
  MyApp.Free;
end.

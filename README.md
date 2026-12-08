# Owlet

A tiny object-oriented GUI library for **Free Pascal** on **Windows**, in the
spirit of Borland's ObjectWindows (OWL), with a few Delphi-style conveniences.

Owlet is a thin object layer over the Win32 API: a window is a `TWindow`, a
Windows message is a `message` method, and every handle is there when you need
it. It uses only the `Windows` unit (no `Classes`, no `SysUtils`), so programs
stay very small: a picture viewer with a menu and a status bar is about 61 KB.

Owlet is a clean-room design: no Borland source code is used.

```pascal
program Hello;
{$mode objfpc}{$H-}
{$APPTYPE GUI}
uses Windows, Owlet;

type
  TMyApp = class(TApplication)
    procedure InitMainWindow; override;
  end;

procedure TMyApp.InitMainWindow;
begin
  MainWindow := TWindow.Create(nil, 'Hello, Owlet');
end;

var
  MyApp: TMyApp;
begin
  MyApp := TMyApp.Create('Hello');
  MyApp.Run;
  MyApp.Free;
end.
```

## Features

- **Two ways to handle controls**, use either or both:
  OWL / Win32 style `procedure IdSave(var Msg: TMessage); message id_First + id_Save;`
  or Delphi style `SaveBtn.OnClick := @SaveClick;`.
- **Unicode** windows and message loop; text in the ANSI code page or UTF-8.
- **High DPI** aware: positions are in 96-DPI pixels and scaled to the screen.
- **Modern look**: a Common Controls 6 manifest is linked in (`owletstyle.res`).
- **Anchors** for resizable windows, popup menus, timers, accelerators.
- Easy text: `Lbl.Text := 'Total: ' + IntToStr(N);`, `Memo.Lines` as a string list.

## Units

| Unit | Contents |
|------|----------|
| `owlet.pas` | `TApplication`, `TWindow`, `TControl`, `TButton`, `TStatic`, `TEdit`, `TTimer`, `TPopupMenu`, string helpers |
| `owletctl.pas` | `TCheckBox`, `TRadioButton`, `TGroupBox`, `TIconButton`, `TMemo`, `TRichEdit`, `TListBox`, `TComboBox`, `TScrollBar`, `TTrackBar`, `TPanel`, `TToolBar`, `TStatusBar`, `TTabControl`, `TImage` (JPG/PNG/GIF/BMP/TIFF) |
| `owletdlg.pas` | Message boxes, `InputBox`, open/save/folder/color/font dialogs, `TOpenDialog`, `TSaveDialog`, modal `TDialog` |
| `owletclasses.pas` | `TList`, `TObjectList`, `TStringList`, `TIniFile`, `TThread` |
| `owletstyle.res` | Visual-styles and DPI manifest, linked by `owlet.pas` (source: `owletstyle.rc`, `owletstyle.manifest`) |

Classes you don't use are not linked into your program.

## Tutorial

Twelve small programs, each building on the last, with comments explaining
every new idea:

| Step | Topic |
|------|-------|
| `step01.pas` | A window |
| `step02.pas` | Controls |
| `step03.pas` | Events |
| `step04.pas` | Reading input |
| `step05.pas` | A list |
| `step06.pas` | Choices |
| `step07.pas` | Menus and shortcut keys |
| `step08.pas` | A window that resizes |
| `step09.pas` | Painting and the mouse |
| `step10.pas` | A timer |
| `step11.pas` | Files and dialogs |
| `step12.pas` | A finished program: toolbar, status bar, popup menu, settings |

## Building

Requires Free Pascal 3.2.2 (tested on Win32).

- **In the FPC IDE** (`fp.exe`): open a step, then Compile → Build.
- **From the command line**: `build.bat` builds all steps into `bin\`, with
  the smallest-size options `-O2 -Os -CX -XX -Xs -WG`.

Put the Owlet units in the same folder as your program, or add their folder
to the unit search path (`-Fu`). A program with its own manifest compiles with
`-dOWLET_NO_MANIFEST`.

## License

MIT, see [LICENSE](LICENSE).

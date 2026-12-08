# Owlet samples

Complete small programs built with Owlet. The library units are in the folder
above, so tell the compiler where they are:

- **FPC IDE**: Options → Directories → Unit directories: `..`
- **Command line**: `fpc -Fu.. imageview.pas`, or run `build.bat` here to
  build them all into `bin\`.

| Program | What it shows |
|---------|---------------|
| `hello.pas` | The basics: main window, menu, edit, button, Paint, CanClose |
| `clock.pas` | A live clock and a stopwatch: two TTimers, painting a large font |
| `mixer.pas` | An RGB color mixer: TTrackBar sliders, check boxes, radio buttons |
| `primes.pas` | Prime numbers up to N in a TListBox |
| `sortlines.pas` | Sorting lines of text with TStringList, TMemo.Lines, TSaveDialog |
| `findfiles.pas` | File search with wildcards; open a result or show it in Explorer |
| `mp3play.pas` | An MP3 player (MCI): play, pause, seek, volume, drag & drop |
| `imageview.pas` | A picture viewer with TImage: previous / next picture in the folder |
| `nothingpad_ev.pas` | NothingPad, a tabbed text editor: toolbar, status bar, find / replace, printing, syntax colors, settings |

`nothingpad_ev.pas` also needs `pashighlight.pas` (Pascal syntax colors) and
`nothingpad.res` (icon and version information), both in this folder.

@echo off
rem Owlet - builds the tutorial steps, smallest size (Win32).
rem   -WG  GUI application (no console)
rem   -O2  optimize       -Os  prefer small code
rem   -CX  smartlinkable units   -XX  smartlink   -Xs  strip symbols
if not exist bin mkdir bin
set OPTS=-Mobjfpc -WG -O2 -Os -CX -XX -Xs -FEbin -FUbin
for %%f in (step01 step02 step03 step04 step05 step06 step07 step08 step09 step10 step11 step12) do fpc %OPTS% %%f.pas
dir bin\*.exe

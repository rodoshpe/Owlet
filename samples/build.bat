@echo off
rem Owlet samples - smallest-size builds (Win32). The units are in ..
if not exist bin mkdir bin
set OPTS=-Mobjfpc -WG -O2 -Os -CX -XX -Xs -Fu.. -FEbin -FUbin
for %%f in (hello clock mixer primes sortlines findfiles mp3play imageview nothingpad_ev) do fpc %OPTS% %%f.pas
dir bin\*.exe

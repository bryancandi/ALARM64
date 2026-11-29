@echo off

ml64.exe /c /Zi alarm64.asm
if errorlevel 1 goto :eof

rc.exe alarm64.rc
if errorlevel 1 goto :eof

link.exe alarm64.obj alarm64.res /DEBUG /SUBSYSTEM:console /ENTRY:start /OUT:alarm64.exe
if errorlevel 1 goto :eof

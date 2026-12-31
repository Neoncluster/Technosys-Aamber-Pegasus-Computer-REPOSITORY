@echo off
setlocal
cd /d "%~dp0" || exit /b 1
set "out=C:\Pegasus\Testing\Joust\2026-12-31_v072_01"
if not exist "%out%" mkdir "%out%" || exit /b 1
set "tmpbin=%out%\rebuild_%RANDOM%_%RANDOM%.bin"
if exist "%tmpbin%" exit /b 1
"C:\Pegasus\Tools\LWTOOLS\lwasm.exe" --6809 --format=raw --output="%tmpbin%" joust_v072.asm || exit /b 1
if exist "..\joust_v071_legs32.bin" (
 fc /b "%tmpbin%" "..\joust_v071_legs32.bin" || exit /b 1
)
if not exist joust_v072.bin copy /-y /b "%tmpbin%" joust_v072.bin || exit /b 1
fc /b "%tmpbin%" joust_v072.bin

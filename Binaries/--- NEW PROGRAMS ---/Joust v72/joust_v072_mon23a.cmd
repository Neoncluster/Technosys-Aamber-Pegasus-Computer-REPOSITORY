@echo off
setlocal
set "dir=C:\Pegasus\Testing\Joust\2026-12-31_v072_01\mon23a_%RANDOM%_%RANDOM%"
mkdir "%dir%" || exit /b 1
cd /d "%dir%" || exit /b 1
copy /b "%~dp0joust_v072.bin" . >nul || exit /b 1
copy "%~dp0joust_v072.txt" launch.txt >nul || exit /b 1
if /i "%~1"=="verify" (
 >>launch.txt echo save loaded.bin,5000,6d62
 >>launch.txt echo gtime 2000
 >>launch.txt echo save intro.bin,be00,200
 >>launch.txt echo gtime 7000
 >>launch.txt echo save later.bin,be00,200
 >>launch.txt echo gtime 9000
 >>launch.txt echo save extended.bin,be00,200
 >>launch.txt echo quit
) else (
 >>launch.txt echo g
)
set "speed="
if /i "%~1"=="verify" set "speed=-nothrottle"
"C:\Pegasus\MAME\Experimental\WindowsBuild\pegasustest.exe" pegasusm -bios 23ar2569 -rompath "C:\Pegasus\ROMs\MON23a" -window -resolution 640x480 -skip_gameinfo -noreadconfig -nowriteconfig -debug -debugger windows -debugscript launch.txt %speed%

@echo off
rem ============================================================================
rem probe.cmd CAR backup      CAR is 508 or e2008
rem
rem Copies the NAC's settings (/etc, /opt without the voice data, /Data/mnt-wt) to
rem CAR\backup on this PC. It only reads; nothing is written on the NAC.
rem garage.cmd needs such a backup: it recognises your NAC by it.
rem The backup holds passwords and the car's identity: never post it.
rem ============================================================================
setlocal EnableExtensions DisableDelayedExpansion
for %%I in ("%~dp0..\..") do set "WS=%%~fI"
set "CAR="
if /i "%~1"=="508" set "CAR=508"
if /i "%~1"=="e2008" set "CAR=e2008"
if not defined CAR goto usage
if /i not "%~2"=="backup" goto usage

rem The Windows programs, not the ones of Git Bash: they read the key file's rights the Windows way.
set "SSH=%SystemRoot%\System32\OpenSSH\ssh.exe"
if not exist "%SSH%" set "SSH=ssh"
set "TAR=%SystemRoot%\System32\tar.exe"
if not exist "%TAR%" set "TAR=tar"
if defined NACPROBE_TEST_SSH set "SSH=%NACPROBE_TEST_SSH%"

rem The name of the NAC's own key on this PC: the same one as in garage.py.
set "ALIAS=nac-%CAR%"
if "%CAR%"=="508" set "ALIAS=192.168.4.2"
set "KEY="
if exist "%WS%\%CAR%\.ssh_nac" set KEY=-i "%WS%\%CAR%\.ssh_nac"
if not defined NAC_ADDRESS set "NAC_ADDRESS=192.168.4.2"
set "OPT=-o ConnectTimeout=15 -o ServerAliveInterval=15 -o ServerAliveCountMax=8 -o StrictHostKeyChecking=accept-new -o HostKeyAlias=%ALIAS%"

for /f %%T in ('powershell -NoProfile -Command "Get-Date -Format yyyyMMdd-HHmmss"') do set "STAMP=%%T"
set "DEST=%WS%\%CAR%\backup"
mkdir "%DEST%" 2>nul
if not exist "%DEST%\" (
  echo Cannot create %DEST%
  exit /b 1
)
set "FILE=%DEST%\nac-backup-%STAMP%.tar"
echo Connecting to the NAC of the %CAR% and copying its settings to this PC. This takes one to three minutes.
type nul | "%SSH%" %KEY% %OPT% root@%NAC_ADDRESS% "cd / && tar -cf - etc Data/mnt-wt $(ls -d opt/* opt/oip/* | grep -vE '^opt/oip(/speech)?$')" > "%FILE%"
set "CODE=%ERRORLEVEL%"
set "MISSING="
"%TAR%" -tf "%FILE%" > "%FILE%.list.txt" 2>nul || set "MISSING=its end"
if %CODE% GEQ 255 set "MISSING=its end"
for %%P in ("etc/systemd/system/" "Data/mnt-wt/" "opt/") do "%SystemRoot%\System32\findstr.exe" /b /l /c:%%P "%FILE%.list.txt" >nul || set "MISSING=%%~P"
if defined MISSING goto bad
for %%F in ("%FILE%") do echo Saved %%~zF bytes in %%~fF
if not "%CODE%"=="0" echo Note: one file changed while it was copied, or could not be read (code %CODE%). The rest is complete.
echo It holds passwords and the car's identity: keep it on this PC, never post it.
exit /b 0

:bad
echo.
echo THE COPY IS NOT COMPLETE (%MISSING% is missing). Nothing was changed on the car.
echo Is the laptop on the board's Wi-Fi, is the NAC on, and is no other window connected to it? Then run the same command again.
del "%FILE%" "%FILE%.list.txt" 2>nul
exit /b 1

:usage
echo probe.cmd 508 backup      or      probe.cmd e2008 backup
exit /b 2

@echo off
rem Garage Installer.cmd - a double click opens Garage's installer: one window with buttons. The same can be done with garage.cmd and words.
rem It needs Python, which is free. If it is not on this PC, this asks whether to install it (for you alone, no administrator).
setlocal
title Garage Installer
call :find
if defined PY goto open
echo.
echo  Garage's installer needs Python 3.10 or newer, a free program from python.org. It is not on this PC yet.
echo.
where winget >nul 2>nul
if errorlevel 1 goto by_hand
choice /c YN /n /m "  Install Python now? It takes about two minutes and needs internet.  Y = yes, N = no: "
if errorlevel 2 goto by_hand
winget install --id Python.Python.3.13 --exact --source winget --scope user
call :find
if defined PY goto open
echo.
echo  Python is not there yet. If it was just installed: close this window and double-click "Garage Installer" again.
pause
exit /b 1

:by_hand
echo.
echo  Get it at https://www.python.org/downloads and install it. Then double-click "Garage Installer" again.
pause
exit /b 1

:open
if not exist "%SystemRoot%\System32\OpenSSH\ssh.exe" (
  where ssh >nul 2>nul || (
    echo.
    echo  Windows' "OpenSSH Client" is missing. Switch it on: Settings, Apps, Optional features, Add a feature.
    pause
    exit /b 1
  )
)
start "" %PY% -I -X utf8 "%~dp0tools\window.py" %*
exit /b 0

:find
rem pythonw: without a black window behind it. The one in the Windows store's folder is only a signpost to the store
set "PY="
rem and at least 3.10. Of several the newest
set "TRY=import sys, tkinter; sys.exit(sys.version_info[:2] < (3, 10))"
where pyw >nul 2>nul && pyw -3 -c "%TRY%" >nul 2>nul && set "PY=pyw -3"
if defined PY exit /b 0
for /d %%D in ("%LOCALAPPDATA%\Programs\Python\Python3*") do if exist "%%D\pythonw.exe" "%%D\pythonw.exe" -c "%TRY%" >nul 2>nul && set PY="%%D\pythonw.exe"
if defined PY exit /b 0
python -c "%TRY%" >nul 2>nul && set "PY=pythonw"
exit /b 0

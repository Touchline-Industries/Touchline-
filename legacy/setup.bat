@echo off
setlocal EnableExtensions
cd /d "%~dp0"
title Touchline 0.8.9 Setup

if not exist logs mkdir logs
set "LOG=%~dp0logs\setup.log"

echo ============================================================
echo                 TOUCHLINE 0.8.9 SETUP
echo ============================================================
echo.
echo Installing the same runtime used by the working developer setup.
echo Log: %LOG%
echo.

where py >nul 2>nul
if %errorlevel%==0 (
    py -3 -m venv .venv >> "%LOG%" 2>&1
) else (
    python -m venv .venv >> "%LOG%" 2>&1
)
if errorlevel 1 goto :failed

call .venv\Scripts\activate.bat
if errorlevel 1 goto :failed

python -c "import sys; assert sys.version_info >= (3,11), 'Python 3.11 or newer is required'" >> "%LOG%" 2>&1
if errorlevel 1 goto :failed

python -m pip install --upgrade pip >> "%LOG%" 2>&1
if errorlevel 1 goto :failed

python -m pip install -r requirements.txt >> "%LOG%" 2>&1
if errorlevel 1 goto :failed

python -c "import panda3d.core; from direct.showbase.ShowBase import ShowBase; print('Panda3D runtime OK')" >> "%LOG%" 2>&1
if errorlevel 1 goto :failed

echo installed=0.8.9> .touchline-installed

echo.
echo Touchline installed successfully.
echo Run run.bat to play.
echo.
pause
exit /b 0

:failed
echo.
echo SETUP FAILED. The full diagnostic log is:
echo %LOG%
echo.
pause
exit /b 1

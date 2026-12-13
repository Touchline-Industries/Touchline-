@echo off
setlocal EnableExtensions
cd /d "%~dp0"
title Touchline 0.8.9 Developer Setup
if not exist logs mkdir logs
set "LOG=%~dp0logs\developer-setup.log"
echo =============================================
echo  TOUCHLINE 0.8.9 - DEVELOPER SETUP
echo =============================================
where py >nul 2>nul
if %errorlevel%==0 (py -3 -m venv .venv >> "%LOG%" 2>&1) else (python -m venv .venv >> "%LOG%" 2>&1)
if errorlevel 1 goto :failed
call .venv\Scripts\activate.bat
if errorlevel 1 goto :failed
python -m pip install --upgrade pip >> "%LOG%" 2>&1
if errorlevel 1 goto :failed
python -m pip install -r requirements.txt >> "%LOG%" 2>&1
if errorlevel 1 goto :failed
python -m pip install -r build_requirements.txt >> "%LOG%" 2>&1
if errorlevel 1 goto :failed
python -c "import panda3d.core; from direct.showbase.ShowBase import ShowBase; print('Panda3D runtime OK')" >> "%LOG%" 2>&1
if errorlevel 1 goto :failed
echo Developer runtime and packaging tools installed. Use run.bat to launch.
pause
exit /b 0
:failed
echo Setup failed. See %LOG%
pause
exit /b 1

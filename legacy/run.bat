@echo off
setlocal
cd /d "%~dp0"
title Touchline 0.8.9
if not exist ".venv\Scripts\python.exe" (
    echo Touchline has not been installed in this folder yet.
    echo Run setup.bat first.
    echo.
    pause
    exit /b 1
)
if not exist logs mkdir logs
"%~dp0.venv\Scripts\python.exe" -X faulthandler "%~dp0main.py" >> "%~dp0logs\game-console.log" 2>&1
set "GAME_EXIT=%ERRORLEVEL%"
if not "%GAME_EXIT%"=="0" (
    echo.
    echo Touchline closed with an error. Diagnostic information:
    echo   logs\game.log
    echo   logs\game-console.log
    if exist logs\game-console.log type logs\game-console.log
    echo.
    pause
)
exit /b %GAME_EXIT%

@echo off
setlocal
cd /d "%~dp0"

if not exist .venv\Scripts\python.exe (
    echo Run setup_developer.bat first to create a development environment.
    pause
    exit /b 1
)

.venv\Scripts\python.exe -c "import PyInstaller" >nul 2>nul
if errorlevel 1 (
    echo PyInstaller is missing. Run setup_developer.bat or install build_requirements.txt.
    pause
    exit /b 1
)

.venv\Scripts\python.exe -m PyInstaller --noconfirm --clean --windowed --name Touchline --onedir --collect-all panda3d --collect-all direct main.py
if errorlevel 1 (
    echo.
    echo Build failed. Check the output above for the error.
    pause
    exit /b 1
)

if exist assets xcopy /E /I /Y assets dist\Touchline\assets >nul
if not exist dist\Touchline\saves mkdir dist\Touchline\saves

echo.
echo Build completed: dist\Touchline\Touchline.exe
echo Keep the entire dist\Touchline folder together.
pause

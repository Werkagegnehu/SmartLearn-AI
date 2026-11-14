@echo off
title SmartLearn AI - Run On Real Phone
echo ===================================================
echo     SmartLearn AI - Run on Real Phone (Infinix)
echo ===================================================
echo.

rem Add Flutter to PATH if available in Downloads
if exist "C:\Users\dell\Downloads\flutter_windows_3.47.8-stable\flutter\bin" (
    set "PATH=C:\Users\dell\Downloads\flutter_windows_3.47.8-stable\flutter\bin;%PATH%"
)

rem Add Android SDK platform-tools (adb) to PATH
if exist "%LOCALAPPDATA%\Android\Sdk\platform-tools" (
    set "PATH=%LOCALAPPDATA%\Android\Sdk\platform-tools;%PATH%"
)
if exist "C:\Users\dell\AppData\Local\Android\Sdk\platform-tools" (
    set "PATH=C:\Users\dell\AppData\Local\Android\Sdk\platform-tools;%PATH%"
)

rem Find active Python executable - Prioritizing portable standalone runtime
set "PY_EXE="
if exist "%~dp0backend\runtime\python.exe" set "PY_EXE=%~dp0backend\runtime\python.exe"
if not defined PY_EXE if exist "C:\project\orthodox_ai\backend\runtime\python.exe" set "PY_EXE=C:\project\orthodox_ai\backend\runtime\python.exe"
if not defined PY_EXE if exist "%~dp0backend\.venv\Scripts\python.exe" set "PY_EXE=%~dp0backend\.venv\Scripts\python.exe"
if not defined PY_EXE set "PY_EXE=python"

echo [1/3] Starting FastAPI Backend server on 0.0.0.0:8000...
echo Python Engine: %PY_EXE%
cd /d "%~dp0backend"
start "SmartLearn AI Backend (Phone Compatible)" cmd /k ""%PY_EXE%" -m uvicorn app.main:app --host 0.0.0.0 --port 8000"
cd /d "%~dp0"

echo [2/3] Mapping USB ports to your phone...
rem Attempt adb reverse forward for USB connection
adb -s 09597373AI007122 reverse tcp:8000 tcp:8000 >nul 2>nul
adb reverse tcp:8000 tcp:8000 >nul 2>nul
if %ERRORLEVEL% equ 0 (
    echo [OK] Port 8000 reverse-forwarded to phone via USB cable.
) else (
    echo [Notice] USB adb reverse bypassed. Connecting via local Wi-Fi at 192.168.3.14:8000
)

rem Attempt firewall rule for inbound port 8000
netsh advfirewall firewall add rule name="SmartLearn AI Port 8000" dir=in action=allow protocol=TCP localport=8000 >nul 2>nul

echo.
echo [3/3] Deploying and Launching SmartLearn AI directly to your Infinix phone...
echo Target Device: Infinix X6516 [09597373AI007122]
echo.

rem Run on Infinix device
flutter run -d 09597373AI007122

if %ERRORLEVEL% neq 0 (
    echo.
    echo Trying with generic android device...
    flutter run -d android
)

pause

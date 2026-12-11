@echo off
setlocal enabledelayedexpansion
title SmartLearn AI - Run On Real Phone
echo ===================================================
echo     SmartLearn AI - Run on Real Phone (Android)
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
if not defined PY_EXE if exist "%~dp0backend\.venv\Scripts\python.exe" set "PY_EXE=%~dp0backend\.venv\Scripts\python.exe"
if not defined PY_EXE set "PY_EXE=python"

rem Check if port 8000 is already listening before opening a duplicate server
netstat -ano | findstr ":8000 " | findstr "LISTENING" >nul 2>nul
if %ERRORLEVEL% equ 0 (
    echo [1/3] FastAPI Backend already listening on port 8000. Reusing active server.
) else (
    echo [1/3] Starting FastAPI Backend server on 0.0.0.0:8000...
    echo Python Engine: %PY_EXE%
    cd /d "%~dp0backend"
    start "SmartLearn AI Backend (Phone Compatible)" cmd /k ""%PY_EXE%" -m uvicorn app.main:app --host 0.0.0.0 --port 8000"
    cd /d "%~dp0"
    ping -n 3 127.0.0.1 >nul
)

rem Attempt firewall rule for inbound port 8000 (needs admin on first run if blocked)
netsh advfirewall firewall add rule name="SmartLearn AI Port 8000" dir=in action=allow protocol=TCP localport=8000 >nul 2>nul

echo [2/3] Detecting connected Android phone via USB ADB...
set "TARGET_ID="
for /f "tokens=1,2" %%A in ('adb devices') do (
    if "%%B"=="device" (
        if not defined TARGET_ID set "TARGET_ID=%%A"
        adb -s %%A reverse tcp:8000 tcp:8000 >nul 2>nul
    )
)

if not defined TARGET_ID (
    echo [Notice] No ready Android device found. Restarting ADB server...
    adb kill-server >nul 2>nul
    adb start-server >nul 2>nul
    ping -n 3 127.0.0.1 >nul
    for /f "tokens=1,2" %%A in ('adb devices') do (
        if "%%B"=="device" (
            if not defined TARGET_ID set "TARGET_ID=%%A"
            adb -s %%A reverse tcp:8000 tcp:8000 >nul 2>nul
        )
    )
)

if not defined TARGET_ID goto :adb_help

adb -s %TARGET_ID% shell getprop ro.build.version.sdk >nul 2>nul
if %ERRORLEVEL% neq 0 (
    echo [Notice] ADB shell properties failed on %TARGET_ID%. Restarting ADB server...
    adb kill-server >nul 2>nul
    adb start-server >nul 2>nul
    ping -n 3 127.0.0.1 >nul
    adb -s %TARGET_ID% shell getprop ro.build.version.sdk >nul 2>nul
    if !ERRORLEVEL! neq 0 goto :adb_help
)

adb -s %TARGET_ID% reverse tcp:8000 tcp:8000 >nul 2>nul
if %ERRORLEVEL% equ 0 (
    echo [OK] Port 8000 reverse-forwarded to %TARGET_ID% via USB cable.
) else (
    echo [Notice] USB adb reverse bypassed. App will connect over Wi-Fi LAN:8000.
)

echo.
echo [3/3] Deploying and Launching SmartLearn AI directly to Android [%TARGET_ID%]...
echo.

call flutter run -d %TARGET_ID%
if %ERRORLEVEL% neq 0 (
    echo.
    echo Trying generic Android target...
    call flutter run -d android
)

if /i "%1" neq "--no-pause" pause
exit /b 0

:adb_help
echo.
echo [ERROR] No responsive Android phone found via ADB (or device returned Error 255).
echo Fix on your Infinix phone before running again:
echo   1. Swipe down notification bar - tap USB Charging - choose File Transfer (MTP).
echo   2. Open Settings - System - Developer options:
echo      - Enable "USB debugging"
echo      - Enable "Allow ADB debugging in charge only mode" (if present)
echo      - Turn OFF "Verify apps over USB" or enable "Disable permission monitoring" (if present)
echo   3. Unplug and plug the USB cable firmly, then tap "Always allow" on the RSA popup.
echo   4. Or copy build\app\outputs\flutter-apk\app-debug.apk directly to your phone on Wi-Fi (PC LAN IP port 8000; check with ipconfig).
echo.
adb devices -l
if /i "%1" neq "--no-pause" pause
exit /b 1

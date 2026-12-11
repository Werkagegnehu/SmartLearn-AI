@echo off
title SmartLearn AI - Build Phone APK
echo ===================================================
echo       Building SmartLearn AI Android APK
echo ===================================================
echo.

rem Add Flutter to PATH if available in Downloads
if exist "C:\Users\dell\Downloads\flutter_windows_3.47.8-stable\flutter\bin" (
    set "PATH=C:\Users\dell\Downloads\flutter_windows_3.47.8-stable\flutter\bin;%PATH%"
)

echo Building Android APK (Universal ARM 32/64 Debug mode for fast test & install)...
call flutter build apk --debug --target-platform android-arm,android-arm64

if %ERRORLEVEL% equ 0 (
    echo.
    echo ===================================================
    echo   SUCCESS! Your APK is ready:
    echo   build\app\outputs\flutter-apk\app-debug.apk
    echo ===================================================
    echo Opening folder so you can copy it to your phone...
    explorer "%~dp0build\app\outputs\flutter-apk"
) else (
    echo.
    echo APK Build failed. Please ensure Android SDK is installed.
)

pause

@echo off
title SmartLearn AI - Start All
echo ===================================================
echo      Starting SmartLearn AI (Backend + Frontend)
echo ===================================================
echo.

rem Add Flutter to PATH if available in Downloads
if exist "C:\Users\dell\Downloads\flutter_windows_3.47.8-stable\flutter\bin" (
    set "PATH=C:\Users\dell\Downloads\flutter_windows_3.47.8-stable\flutter\bin;%PATH%"
)

rem Find active Python executable - Prioritize local standalone runtime
set "PY_EXE="
if exist "%~dp0backend\runtime\python.exe" set "PY_EXE=%~dp0backend\runtime\python.exe"
if not defined PY_EXE if exist "C:\project\orthodox_ai\backend\runtime\python.exe" set "PY_EXE=C:\project\orthodox_ai\backend\runtime\python.exe"
if not defined PY_EXE if exist "%~dp0backend\.venv\Scripts\python.exe" set "PY_EXE=%~dp0backend\.venv\Scripts\python.exe"
if not defined PY_EXE set "PY_EXE=python"

echo [1/2] Starting FastAPI Backend server using: %PY_EXE%
cd /d "%~dp0backend"
start "SmartLearn AI Backend (Running)" cmd /k ""%PY_EXE%" -m uvicorn app.main:app --host 0.0.0.0 --port 8000"
cd /d "%~dp0"

echo.
echo Waiting a few seconds for the backend to initialize...
timeout /t 3 /nobreak >nul

echo.
echo [2/2] Starting Flutter Frontend...
flutter run -d edge

pause

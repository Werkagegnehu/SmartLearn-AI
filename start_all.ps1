# SmartLearn AI - Start All PowerShell Script
Write-Host "===================================================" -ForegroundColor Cyan
Write-Host "     Starting SmartLearn AI (Backend + Frontend)   " -ForegroundColor Cyan
Write-Host "===================================================" -ForegroundColor Cyan
Write-Host ""

# Ensure Flutter is in PATH if installed in user downloads
$flutterBin = "C:\Users\dell\Downloads\flutter_windows_3.47.8-stable\flutter\bin"
if (Test-Path $flutterBin) {
    if ($env:PATH -notlike "*$flutterBin*") {
        $env:PATH = "$flutterBin;$env:PATH"
    }
}

# Find Python executable
$pyCandidates = @(
    "$PSScriptRoot\backend\.venv\Scripts\python.exe",
    "$PSScriptRoot\backend\venv\Scripts\python.exe",
    "C:\project\orthodox_ai\backend\runtime\python.exe",
    "C:\Users\dell\AppData\Local\Python\pythoncore-3.15-64\python.exe",
    "python.exe"
)

$pyExe = $null
foreach ($cand in $pyCandidates) {
    if (Test-Path $cand) {
        $pyExe = $cand
        break
    }
}
if (-not $pyExe) { $pyExe = "python.exe" }

Write-Host "[1/2] Starting FastAPI Backend server with $pyExe..." -ForegroundColor Green
$backendDir = Join-Path $PSScriptRoot "backend"
Start-Process cmd.exe -ArgumentList "/k `"$pyExe`" -m uvicorn app.main:app --host 127.0.0.1 --port 8000" -WorkingDirectory $backendDir

Write-Host "Waiting for backend to initialize..." -ForegroundColor Yellow
Start-Sleep -Seconds 3

Write-Host "[2/2] Starting Flutter Frontend..." -ForegroundColor Green
Set-Location $PSScriptRoot
flutter run -d edge

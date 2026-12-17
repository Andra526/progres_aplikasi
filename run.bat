@echo off
chcp 65001 >nul
title GymFit - Jalankan
cd /d "%~dp0"

echo ==============================================
echo   GymFit - Jalankan aplikasi
echo ==============================================
echo   [1] Backend + Website admin + Aplikasi di Chrome
echo   [2] Backend + Website admin + Aplikasi di emulator Android
echo   [3] Backend + Website admin saja
echo   [4] Keluar
echo.
choice /c 1234 /n /m "Pilih 1-4: "
set PILIH=%errorlevel%
if "%PILIH%"=="4" exit /b 0

where docker >nul 2>nul && docker compose -f docker-compose.dev.yml up -d --wait

start "GymFit Backend (port 3000)" /d "%~dp0backend" cmd /k npm run start:dev
start "GymFit Website Admin" /d "%~dp0admin-web" cmd /k npm run dev
if exist "%~dp0ai-service\.venv\Scripts\python.exe" start "GymFit AI Service (port 8000)" /d "%~dp0ai-service" cmd /k ".venv\Scripts\python.exe -m uvicorn inference_service:app --host 0.0.0.0 --port 8000"

if "%PILIH%"=="3" goto selesai

echo.
echo Menunggu backend menyala...
timeout /t 12 /nobreak >nul

cd /d "%~dp0mobile"
if "%PILIH%"=="1" flutter run -d chrome
if "%PILIH%"=="2" flutter run

:selesai
echo.
echo Backend: http://localhost:3000/health   ^|  Website admin: lihat alamat di jendela "Website Admin".
pause

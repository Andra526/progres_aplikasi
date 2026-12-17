@echo off
chcp 65001 >nul
title GymFit AI Service (port 8000)
cd /d "%~dp0ai-service"
if not exist .venv\Scripts\python.exe (
  echo Layanan AI belum dipasang. Jalankan setup-ai.bat dulu.
  pause & exit /b 1
)
echo Layanan AI berjalan di http://localhost:8000  ^(cek: /health^)
echo Tutup jendela ini untuk menghentikannya.
.venv\Scripts\python.exe -m uvicorn inference_service:app --host 0.0.0.0 --port 8000
pause

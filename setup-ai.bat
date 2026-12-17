@echo off
chcp 65001 >nul
title GymFit - Setup layanan AI
cd /d "%~dp0ai-service"

echo ==============================================
echo   GymFit - Setup layanan AI deteksi gerakan
echo ==============================================
echo.
where python >nul 2>nul || (
  echo [X] Python belum terpasang ^> https://www.python.org/downloads ^(versi 3.10 - 3.13^)
  echo     Centang "Add python.exe to PATH" saat memasang, lalu jalankan file ini lagi.
  pause & exit /b 1
)

if not exist .venv\Scripts\python.exe (
  echo [1/2] Membuat lingkungan Python ^(.venv^)...
  python -m venv .venv || (echo [X] Gagal membuat .venv & pause & exit /b 1)
)

echo [2/2] Memasang paket ^(TensorFlow + PyTorch, unduhan besar, sabar ya^)...
.venv\Scripts\python.exe -m pip install --upgrade pip
.venv\Scripts\python.exe -m pip install -r requirements.txt || (echo [X] Pemasangan paket gagal & pause & exit /b 1)

echo.
echo [OK] Selesai. Jalankan layanan AI dengan: run-ai.bat
echo      ^(atau pilih lewat run.bat, layanan AI ikut menyala otomatis^)
pause

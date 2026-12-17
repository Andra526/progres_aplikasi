@echo off
setlocal EnableDelayedExpansion
chcp 65001 >nul
title GymFit - Setup instalasi
cd /d "%~dp0"

echo ==============================================
echo   GymFit - Setup instalasi (sekali saja)
echo ==============================================
echo.

rem ---------- 1. Cek prasyarat ----------
set FAIL=0
where node >nul 2>nul || (echo [X] Node.js belum terpasang  ^> https://nodejs.org ^(versi 22 ke atas^) & set FAIL=1)
where npm >nul 2>nul || (echo [X] npm belum terpasang & set FAIL=1)
where flutter >nul 2>nul || (echo [X] Flutter belum terpasang  ^> https://docs.flutter.dev/get-started/install & set FAIL=1)
if "%FAIL%"=="1" (
  echo.
  echo Pasang yang belum ada di atas, buka ulang terminal, lalu jalankan setup.bat lagi.
  pause & exit /b 1
)
echo [OK] Node.js, npm, dan Flutter ditemukan.

set HAS_DOCKER=1
where docker >nul 2>nul || set HAS_DOCKER=0

rem ---------- 2. Database PostgreSQL (Docker) ----------
if "%HAS_DOCKER%"=="1" (
  echo.
  echo [1/5] Menyalakan database PostgreSQL lewat Docker...
  docker compose -f docker-compose.dev.yml up -d --wait
  if errorlevel 1 (
    echo [!] Database gagal menyala. Pastikan Docker Desktop sudah berjalan, lalu ulangi.
    pause & exit /b 1
  )
) else (
  echo.
  echo [!] Docker tidak ditemukan. Langkah database dilewati.
  echo     Pasang Docker Desktop ^(https://www.docker.com/products/docker-desktop^)
  echo     ATAU isi DATABASE_URL di backend\.env dengan PostgreSQL/Supabase milik Anda.
)

rem ---------- 3. File .env ----------
echo.
echo [2/5] Menyiapkan file konfigurasi .env...
if not exist backend\.env (
  for /f %%i in ('powershell -NoProfile -Command "[guid]::NewGuid().ToString('N')+[guid]::NewGuid().ToString('N')"') do set SECRET=%%i
  (
    echo PORT=3000
    echo NODE_ENV=development
    echo JWT_SECRET="!SECRET!"
    echo JWT_EXPIRES_IN="7d"
    echo CORS_ORIGINS=""
    echo TRUST_PROXY=0
    echo DATABASE_URL="postgresql://gymfit:gymfit@localhost:5432/gymfit"
    echo DIRECT_URL="postgresql://gymfit:gymfit@localhost:5432/gymfit"
    echo DATABASE_SSL="disable"
    echo DATABASE_POOL_MAX=10
    echo UPLOAD_DRIVER=local
    echo TEST_DATABASE_URL="postgresql://gymfit:gymfit@localhost:5432/gymfit_test"
  ) > backend\.env
  echo     backend\.env dibuat ^(database lokal Docker^).
) else (
  echo     backend\.env sudah ada, tidak diubah.
)
if not exist admin-web\.env (
  echo VITE_API_URL=http://localhost:3000> admin-web\.env
  echo     admin-web\.env dibuat.
) else (
  echo     admin-web\.env sudah ada, tidak diubah.
)

rem ---------- 4. Backend ----------
echo.
echo [3/5] Memasang paket backend ^(bisa beberapa menit^)...
pushd backend
call npm install || (echo [X] npm install backend gagal & popd & pause & exit /b 1)
call npx prisma generate || (echo [X] prisma generate gagal ^& popd ^& pause ^& exit /b 1)
echo.
echo [4/5] Menyiapkan tabel database + data demo...
call npm run setup
if errorlevel 1 (
  echo [!] Setup database tidak sepenuhnya berhasil. Jika database sudah berisi data,
  echo     ini normal ^(seed menolak menimpa data^). Jika tidak, cek DATABASE_URL di backend\.env.
)
popd

rem ---------- 5. Website admin & Flutter ----------
echo.
echo [5/5] Memasang paket website admin dan aplikasi Flutter...
pushd admin-web
call npm install || (echo [X] npm install admin-web gagal & popd & pause & exit /b 1)
popd
pushd mobile
call flutter pub get || (echo [X] flutter pub get gagal & popd & pause & exit /b 1)
popd

echo.
echo ==============================================
echo   SELESAI. Jalankan aplikasi dengan: run.bat
echo.
echo   OPSIONAL - deteksi gerakan dengan model AI ^(YOLO + LSTM^):
echo   jalankan setup-ai.bat sekali ^(butuh Python 3.10 - 3.13^).
echo ==============================================
pause

# Instalasi GymFit (Windows)

## Yang harus dipasang dulu
| Aplikasi | Untuk apa | Unduh |
|---|---|---|
| Node.js 22+ | Backend & website admin | https://nodejs.org |
| Flutter SDK | Aplikasi mobile | https://docs.flutter.dev/get-started/install |
| Docker Desktop | Database PostgreSQL lokal | https://www.docker.com/products/docker-desktop |
| Android Studio *(opsional)* | Emulator Android | https://developer.android.com/studio |

Setelah memasang, **buka ulang terminal** agar perintahnya terbaca.

## Langkah
1. Ekstrak zip proyek, buka folder `gym-ai-app`.
2. Klik dua kali **`setup.bat`** (cukup sekali). Skrip ini otomatis:
   menyalakan database Docker → membuat `backend\.env` & `admin-web\.env` →
   memasang paket backend, website admin, dan Flutter → membuat tabel + data demo.
3. Klik dua kali **`run.bat`**, lalu pilih:
   - `1` Aplikasi di Chrome, `2` emulator Android, `3` backend + website saja.

## Akun demo (password `password123`)
| Peran | Email |
|---|---|
| Member | andra.setya@email.com |
| Personal Trainer | alex.pt@gymfit.com |
| Admin gym | admin@gymfit.com |
| Superadmin (login di website) | superadmin@gymfit.com |

## HP asli
Satu Wi-Fi dengan komputer, lalu:
```
cd mobile
flutter run --dart-define=API_BASE_URL=http://IP-KOMPUTER:3000
```
Cek IP komputer dengan `ipconfig` (IPv4 Address).

## Build APK untuk dibagikan
```
cd mobile
flutter build apk --release --dart-define=API_BASE_URL=https://alamat-api-anda
```
Hasil: `mobile\build\app\outputs\flutter-apk\app-release.apk`

## Masalah umum
- **`node`/`flutter` is not recognized** → belum terpasang atau terminal belum dibuka ulang.
- **Database gagal menyala** → buka Docker Desktop dulu, tunggu sampai statusnya *running*.
- **Port 3000 / 5432 dipakai** → tutup program lain yang memakainya.
- **Seed menolak berjalan** → database sudah berisi data; itu normal.
- Detail lain: `docs/setup-guide.md`.

## Backend error `Property 'user' does not exist on type 'PrismaService'`
Artinya klien Prisma belum dibuat (folder `backend\src\generated` tidak ada). Perbaiki:
```
cd backend
npx prisma generate
npm run start:dev
```
(`npm run start:dev` sekarang menjalankan `prisma generate` otomatis.)

## Opsional: deteksi gerakan dengan model AI
Jalankan `setup-ai.bat` sekali (butuh Python 3.10 - 3.13), lalu `run.bat` akan ikut menyalakan layanan AI.
Penjelasan lengkap: `docs/DETEKSI_GERAKAN.md`.

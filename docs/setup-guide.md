# Panduan setup

## Prasyarat
Node.js 22+, Flutter (sesuai `mobile/pubspec.yaml`).

## 1. Backend
```bash
cd backend
npm install
cp .env.example .env        # ganti JWT_SECRET
npm run setup               # prisma generate + migrate deploy + seed (butuh DATABASE_URL Supabase, lihat docs/supabase-migration.md)
npm run start:dev           # http://localhost:3000/health
npm test                    # 13 tes end-to-end
```
Akun demo (password `password123`): `andra.setya@email.com` (member), `alex.pt@gymfit.com` (PT), `admin@gymfit.com` (admin gym), `superadmin@gymfit.com` (Superadmin, login di website).

### Superadmin & pendaftaran PT
- Database lama (sudah ada data) -> jalankan `npx prisma generate`, `npx prisma migrate deploy` (membuat tabel `TrainerApplication`), lalu `npm run superadmin:create` (membuat/memperbarui akun Superadmin tanpa menghapus data). Seed biasa menolak berjalan bila database sudah berisi data.
- Website: login di `/masuk` memakai akun Superadmin -> panel `/superadmin` (Ringkasan, Pendaftaran PT: lihat data & berkas, Terima / Tolak + alasan).
- PT tidak lagi bisa daftar langsung. Alur: aplikasi -> "Daftar sebagai PT" (data + foto, KTP, CV, 1 sertifikat) -> status PENDING + kode `PT-XXXXXX` -> Superadmin menerima/menolak -> bila diterima akun TRAINER otomatis dibuat dan bisa login.
- Berkas KTP/CV/sertifikat disimpan privat di `PRIVATE_UPLOAD_DIR` (default `backend/private-uploads`), tidak punya URL publik; hanya Superadmin yang bisa membukanya. Foto diterbitkan sebagai foto profil saat diterima.
- Email notifikasi (opsional): isi `RESEND_API_KEY` dan `MAIL_FROM` di `.env`. Tanpa itu isi email hanya muncul di log server. Catatan: pengirim uji `onboarding@resend.dev` hanya bisa mengirim ke email pemilik akun Resend; untuk email ke siapa saja, verifikasi domain sendiri di Resend. Pendaftar tetap bisa cek status lewat aplikasi (email + kode).
- Mobile: jalankan `flutter pub get` (ada paket baru `file_picker`, `http_parser`).

## 2. Mobile
```bash
cd mobile
flutter pub get
flutter analyze && flutter test
flutter run                                              # emulator Android
flutter run --dart-define=API_BASE_URL=http://IP-KOMPUTER:3000   # HP asli (satu Wi-Fi)
```
Android emulator memakai `10.0.2.2` untuk menjangkau komputer. Pada HP asli gunakan IP komputer.

## Masuk dengan Google (opsional)
Tombol ada di halaman Masuk dan Daftar (mode User/Member). Akun baru otomatis berperan MEMBER; email yang sudah terdaftar akan ditautkan. Admin gym & Superadmin tetap memakai password; PT baru wajib lewat formulir PT.

1. Buka https://console.cloud.google.com -> buat project -> **APIs & Services > OAuth consent screen** (External, isi nama aplikasi & email; tambahkan email Anda di *Test users*).
2. **Credentials > Create credentials > OAuth client ID**:
   - Tipe **Web application**. *Authorized JavaScript origins*: `http://localhost:5000` (untuk Flutter web). Salin **Client ID**-nya.
   - (HP Android) tipe **Android**: isi package name aplikasi + SHA-1 (`cd mobile/android && ./gradlew signingReport`).
3. Backend: tambahkan ke `backend/.env` lalu restart:
   `GOOGLE_CLIENT_ID="<client id web>.apps.googleusercontent.com"`
4. Jalankan migrasi: `npx prisma generate` dan `npx prisma migrate deploy` (menambah kolom `googleId`).
5. Mobile: `flutter pub get`, lalu
   - Chrome: `flutter run -d chrome --web-port=5000 --dart-define=GOOGLE_CLIENT_ID=<client id web>`
   - HP Android: `flutter run --dart-define=GOOGLE_CLIENT_ID=<client id web>` (pakai Client ID **Web** yang sama; client Android hanya perlu terdaftar di console).

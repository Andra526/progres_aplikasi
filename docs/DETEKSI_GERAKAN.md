# Deteksi gerakan (centang otomatis)

Di **Program Latihan**, tiap gerakan yang belum selesai punya ikon kamera.
Ketuk ikon itu: kamera menyala, repetisi dihitung otomatis, dan setelah SEMUA
set tercapai gerakan tercentang sendiri.

## Alur
1. Hitung mundur 3 detik.
2. Set 1: repetisi dihitung. Set selesai bila mencapai batas atas (mis. 10 dari "8-10"),
   atau mencapai batas bawah lalu badan diam 5 detik, atau tombol "Selesai set (manual)".
3. Istirahat sesuai `restSec` gerakan, bisa dilewati.
4. Setelah set terakhir: tercentang otomatis dan tercatat di Progress.

## Cara memasang kamera
- Posisikan badan dari SAMPING, seluruh badan masuk layar, ruangan cukup terang.
- Push-up / bench press / curl: bahu, siku, pergelangan harus terlihat.
- Squat / lunge: pinggul, lutut, pergelangan kaki harus terlihat.
- Kalau muncul "Tubuh belum terlihat jelas", mundur sedikit.

## Gerakan yang dikenali (dari NAMA gerakan yang disusun PT)
| Kata dalam nama | Yang diamati | Ambang (tekuk / lurus) |
|---|---|---|
| squat, lunge, leg press/extension/curl, step up | sudut lutut | 105° / 155° |
| deadlift, romanian, good morning, hip thrust | sudut pinggul | 120° / 160° |
| curl, bicep | sudut siku | 75° / 140° |
| push, bench, press, dip, tricep, row, pull, chin, face | sudut siku | 100° / 150° |
| lainnya | sudut siku (perkiraan) | 100° / 150° |

Gerakan berbasis waktu ("30 dtk", plank) belum bisa dihitung; centang manual.

Ambang ada di `mobile/lib/features/motion/exercise_profile.dart` dan mudah disetel.
Layar deteksi menampilkan sudut sendi yang sedang diamati di bagian bawah, berguna
untuk menyetel ambang bila hitungan terasa terlalu sensitif atau terlambat.

## Mode AI (model YOLO11-Pose + LSTM)
Folder `ai-service/` berisi model buatanmu (squat, push-up, barbell bicep curl, shoulder press).
Bila layanan ini menyala, layar deteksi otomatis memakainya:
- Lencana di kanan atas kamera menampilkan hasilnya, mis. "AI • Squat 97%".
- Titik tubuh (kerangka) berasal dari YOLO11-Pose, dan dipakai juga untuk menghitung repetisi.
- Bila gerakan yang ditugaskan salah satu dari 4 kelas model dan AI **yakin** gerakan yang
  dilakukan berbeda (mis. tugasnya Squat tetapi AI melihat Push-up), repetisi tidak dihitung
  dan muncul peringatan merah. Bila AI belum yakin / badan diam, repetisi tetap dihitung.
- Gerakan di luar 4 kelas (mis. leg press, row) tetap dihitung dari sudut sendi tanpa pengecekan AI.

Bila layanan AI mati / tidak terjangkau, aplikasi otomatis memakai deteksi di perangkat
(lencana: "Di perangkat"), jadi fitur tetap bisa dipakai.

### Menyalakan layanan AI (Windows)
1. `setup-ai.bat` sekali saja (butuh Python 3.10 - 3.13; unduhan besar).
2. `run-ai.bat` (atau lewat `run.bat`, layanan AI ikut menyala bila sudah dipasang).
   Cek di browser: http://localhost:8000/health

### Alamat server AI
| Dijalankan di | Alamat (otomatis) |
|---|---|
| Chrome | `ws://localhost:8000/ws/workout` |
| Emulator Android | `ws://10.0.2.2:8000/ws/workout` |
| HP asli | isi IP komputer: `flutter run --dart-define=AI_WS_URL=ws://192.168.1.10:8000/ws/workout` |

HP dan komputer harus satu Wi-Fi, dan firewall Windows harus mengizinkan port 8000.
Matikan AI: `--dart-define=AI_WS_URL=off`.

## Teknis
- Mode AI: kamera -> JPEG ~320 px (~8 fps) -> WebSocket -> `ai-service` -> label + 17 titik COCO.
- Cadangan di Chrome: MediaPipe Pose di iframe (`mobile/web/pose/`), model dibundel (tanpa internet).
- Cadangan di Android/iOS: paket `camera` + `google_mlkit_pose_detection`.
- Penghitung repetisi satu untuk semua platform: `motion/rep_counter.dart`.
- Uji logika: `flutter test test/motion_test.dart`.

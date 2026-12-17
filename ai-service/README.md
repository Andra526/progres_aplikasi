# GymFit AI Service (deteksi gerakan)

Layanan FastAPI: YOLO11-Pose (titik tubuh) + LSTM (jenis gerakan).
Kelas: squat, push_up, barbell_bicep_curl, shoulder_press.

Pasang & jalankan (Windows): `setup-ai.bat` lalu `run-ai.bat` (di folder induk).
Manual:
```
python -m venv .venv
.venv\Scripts\python.exe -m pip install -r requirements.txt
.venv\Scripts\python.exe -m uvicorn inference_service:app --host 0.0.0.0 --port 8000
```

Endpoint
- `GET  /health`      cek layanan
- `POST /predict`     unggah video -> prediksi klip
- `WS   /ws/workout`  kamera live: kirim JPEG (binary) -> JSON {status, label, confidence, keypoints}; kirim teks "reset" untuk mengulang

Akurasi pada data uji (model_metrics.json): ~97,7% (4 kelas).
Berkas model: `workout_lstm.keras`, `yolo11s-pose.pt`, `preprocessing_config.json`, `workout_labels.json`.
Kode inti: `workout_pipeline.py` (tidak diubah dari ekspor).

"""inference_service.py — layanan AI Workout Detection (FastAPI).
Endpoint:
  GET  /health            cek layanan
  POST /predict           upload video -> hasil prediksi (klip)
  WS   /ws/workout        kamera live: kirim frame JPEG (binary) -> terima JSON {status, label, confidence, keypoints}
                          kirim teks "reset" untuk mengulang sesi (mis. ganti gerakan)
Jalankan:
  pip install fastapi "uvicorn[standard]" python-multipart ultralytics tensorflow opencv-python-headless
  uvicorn inference_service:app --host 0.0.0.0 --port 8000
"""
import json, os, tempfile, threading
from pathlib import Path

import cv2
import numpy as np
from fastapi import FastAPI, File, HTTPException, UploadFile, WebSocket
from starlette.concurrency import run_in_threadpool
from tensorflow import keras
from ultralytics import YOLO

from workout_pipeline import LivePredictor, predict_video

BASE = Path(__file__).parent
cfg = json.loads((BASE / "preprocessing_config.json").read_text(encoding="utf-8"))
info = json.loads((BASE / "workout_labels.json").read_text(encoding="utf-8"))
labels = [info["id2label"][str(i)] for i in range(len(info["id2label"]))]
model = keras.models.load_model(str(BASE / "workout_lstm.keras"))
yolo_path = BASE / cfg["yolo_weights"]
yolo = YOLO(str(yolo_path) if yolo_path.exists() else cfg["yolo_weights"])

app = FastAPI(title="AI Workout Detection")
infer_lock = threading.Lock()      # YOLO/TF dipakai bersama oleh semua koneksi


@app.get("/health")
def health():
    return {"status": "ok", "classes": labels}


@app.post("/predict")
async def predict(file: UploadFile = File(...)):
    suffix = Path(file.filename or "video.mp4").suffix or ".mp4"
    with tempfile.NamedTemporaryFile(delete=False, suffix=suffix) as tmp:
        tmp.write(await file.read())
        path = tmp.name
    try:
        with infer_lock:
            res = predict_video(path, model, yolo, cfg, labels, out_path=None, n_preview=0)
    finally:
        os.remove(path)
    if "error" in res:
        raise HTTPException(status_code=422, detail=res["error"])
    res.pop("preview_frames", None)
    return res


def _process(live, frame):
    with infer_lock:
        return live.process_frame(frame)


@app.websocket("/ws/workout")
async def ws_workout(ws: WebSocket):
    await ws.accept()
    live = LivePredictor(model, yolo, cfg, labels)
    while True:
        msg = await ws.receive()
        if msg["type"] == "websocket.disconnect":
            break
        if msg.get("bytes"):
            frame = cv2.imdecode(np.frombuffer(msg["bytes"], np.uint8), cv2.IMREAD_COLOR)
            if frame is None:
                await ws.send_text(json.dumps({"status": "bad_frame", "label": None, "confidence": 0.0, "keypoints": []}))
                continue
            out = await run_in_threadpool(_process, live, frame)
            await ws.send_text(json.dumps(out))
        elif msg.get("text") == "reset":
            live.reset()

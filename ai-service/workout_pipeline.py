"""workout_pipeline.py — fungsi inti AI Workout Detection (dipakai notebook training DAN layanan backend).
Alur: video -> YOLO11-Pose -> keypoints mentah -> normalisasi -> sequence -> prediksi LSTM.
"""
import time
from collections import deque

import cv2
import numpy as np
import torch

DEVICE = 0 if torch.cuda.is_available() else "cpu"
HALF = bool(torch.cuda.is_available())

KP_NAMES = ["nose", "left_eye", "right_eye", "left_ear", "right_ear", "left_shoulder", "right_shoulder",
            "left_elbow", "right_elbow", "left_wrist", "right_wrist", "left_hip", "right_hip",
            "left_knee", "right_knee", "left_ankle", "right_ankle"]
COCO_SKELETON = [(5, 6), (5, 7), (7, 9), (6, 8), (8, 10), (5, 11), (6, 12), (11, 12), (11, 13),
                 (13, 15), (12, 14), (14, 16), (0, 1), (0, 2), (1, 3), (2, 4)]
FLIP_PAIRS = [(1, 2), (3, 4), (5, 6), (7, 8), (9, 10), (11, 12), (13, 14), (15, 16)]


def resize_frame(frame, max_side):
    h, w = frame.shape[:2]
    m = max(h, w)
    if m <= max_side:
        return frame
    s = max_side / m
    return cv2.resize(frame, (int(round(w * s)), int(round(h * s))), interpolation=cv2.INTER_AREA)


def pick_person(result):
    """Dari hasil YOLO satu frame, ambil orang dengan kotak (area x confidence) terbesar."""
    kp = np.zeros((17, 3), np.float32)
    bb = np.zeros(4, np.float32)
    if result.boxes is None or result.keypoints is None or len(result.boxes) == 0:
        return kp, bb, False
    xyxy = result.boxes.xyxy.cpu().numpy()
    conf = result.boxes.conf.cpu().numpy()
    kps = result.keypoints.data.cpu().numpy()
    if kps.ndim != 3 or kps.shape[1:] != (17, 3) or len(kps) == 0:
        return kp, bb, False
    area = (xyxy[:, 2] - xyxy[:, 0]) * (xyxy[:, 3] - xyxy[:, 1])
    j = int(np.argmax(area * conf))
    return kps[j].astype(np.float32), xyxy[j].astype(np.float32), True


def extract_raw_keypoints(video_path, yolo, cfg):
    """Baca video, sampling frame, jalankan YOLO11-Pose. Return dict keypoints mentah (piksel) atau None bila gagal."""
    cap = cv2.VideoCapture(str(video_path))
    if not cap.isOpened():
        return None
    fps = cap.get(cv2.CAP_PROP_FPS)
    if not fps or not np.isfinite(fps) or fps <= 1:
        fps = 30.0
    step = max(1, int(round(fps / cfg["target_fps"])))
    kps, boxes, dets, fidx = [], [], [], []
    batch, batch_idx = [], []

    def flush():
        if not batch:
            return
        res = yolo.predict(batch, imgsz=cfg["yolo_imgsz"], conf=cfg["yolo_conf"],
                           device=DEVICE, half=HALF, verbose=False)
        for r, fi in zip(res, batch_idx):
            k, b, d = pick_person(r)
            kps.append(k); boxes.append(b); dets.append(d); fidx.append(fi)
        batch.clear(); batch_idx.clear()

    i, taken = 0, 0
    while taken < cfg["max_frames_per_video"]:
        if not cap.grab():
            break
        if i % step == 0:
            ok, frame = cap.retrieve()
            if ok and frame is not None:
                batch.append(resize_frame(frame, cfg["max_side"]))
                batch_idx.append(i)
                taken += 1
                if len(batch) >= cfg["batch_infer"]:
                    flush()
        i += 1
    flush()
    cap.release()
    if not kps:
        return None
    return {"kp": np.asarray(kps, np.float32), "bbox": np.asarray(boxes, np.float32),
            "detected": np.asarray(dets, bool), "frame_idx": np.asarray(fidx, np.int32),
            "fps": np.float32(fps), "step": np.int32(step)}


def normalize_video(raw):
    """Normalisasi keypoints piksel -> koordinat relatif terhadap pusat & ukuran orang. Return (T,17,3) atau None."""
    kp = raw["kp"].astype(np.float32)
    bb = raw["bbox"].astype(np.float32)
    det = raw["detected"].astype(bool)
    if det.sum() == 0:
        return None
    T = len(kp)
    size = np.maximum(bb[:, 2] - bb[:, 0], bb[:, 3] - bb[:, 1])
    scale = max(float(np.median(size[det])), 1.0)
    cx = (bb[:, 0] + bb[:, 2]) / 2.0
    cy = (bb[:, 1] + bb[:, 3]) / 2.0
    out = kp.copy()
    out[:, :, 0] = (kp[:, :, 0] - cx[:, None]) / scale
    out[:, :, 1] = (kp[:, :, 1] - cy[:, None]) / scale
    empty = (kp[:, :, 0] == 0) & (kp[:, :, 1] == 0)      # titik yang tidak terdeteksi sama sekali
    out[empty] = 0.0
    out[:, :, :2] = np.clip(out[:, :, :2], -1.5, 1.5)
    if not det.all():                                      # isi frame tanpa manusia dengan interpolasi linear
        t = np.arange(T)
        flat = out.reshape(T, -1)
        for j in range(flat.shape[1]):
            flat[:, j] = np.interp(t, t[det], flat[det, j])
        out = flat.reshape(T, 17, 3)
    return out.astype(np.float32)


def make_sequences(feats, seq_len, stride):
    """feats: (T, F) -> (N, seq_len, F) dengan jendela geser. Video pendek di-pad dengan frame terakhir."""
    T = len(feats)
    if T < seq_len:
        pad = np.repeat(feats[-1:], seq_len - T, axis=0)
        return np.stack([np.concatenate([feats, pad], axis=0)]).astype(np.float32), np.array([0])
    starts = list(range(0, T - seq_len + 1, stride))
    if starts[-1] != T - seq_len:
        starts.append(T - seq_len)
    return np.stack([feats[s:s + seq_len] for s in starts]).astype(np.float32), np.array(starts)


def draw_skeleton(frame_bgr, kp, thr=0.3):
    for a, b in COCO_SKELETON:
        if kp[a, 2] > thr and kp[b, 2] > thr:
            cv2.line(frame_bgr, (int(kp[a, 0]), int(kp[a, 1])), (int(kp[b, 0]), int(kp[b, 1])), (0, 255, 255), 2)
    for k in range(17):
        if kp[k, 2] > thr:
            cv2.circle(frame_bgr, (int(kp[k, 0]), int(kp[k, 1])), 4, (0, 0, 255), -1)
    return frame_bgr


def predict_video(video_path, model, yolo, cfg, labels, out_path=None, n_preview=4):
    """Prediksi gerakan dari satu video. Mengembalikan dict (aman untuk JSON kecuali 'preview_frames')."""
    raw = extract_raw_keypoints(video_path, yolo, cfg)
    if raw is None:
        return {"error": "Video tidak bisa dibaca atau tidak memiliki frame."}
    ratio = float(raw["detected"].mean())
    if ratio < cfg.get("min_detect_ratio", 0.5):
        return {"error": f"Manusia hanya terdeteksi pada {ratio:.0%} frame. Pastikan seluruh badan terlihat jelas."}
    norm = normalize_video(raw)
    T = len(norm)
    L = int(cfg["seq_len"])
    seqs, starts = make_sequences(norm.reshape(T, -1), L, int(cfg["seq_stride"]))
    probs = np.asarray(model.predict(seqs, verbose=0))
    video_probs = probs.mean(axis=0)

    acc = np.zeros((T, probs.shape[1])); cnt = np.zeros(T)
    for s, p in zip(starts, probs):
        e = min(int(s) + L, T)
        acc[int(s):e] += p; cnt[int(s):e] += 1
    frame_probs = acc / np.maximum(cnt, 1)[:, None]

    previews = []
    if out_path is not None or n_preview > 0:
        cap = cv2.VideoCapture(str(video_path))
        idx_to_t = {int(f): t for t, f in enumerate(raw["frame_idx"])}
        prev_t = set(np.linspace(0, T - 1, n_preview).astype(int).tolist()) if n_preview > 0 else set()
        last = int(raw["frame_idx"].max())
        out_fps = max(1.0, float(raw["fps"]) / float(raw["step"]))
        writer, i = None, 0
        while i <= last:
            if not cap.grab():
                break
            t = idx_to_t.get(i)
            if t is not None:
                ok, frame = cap.retrieve()
                if ok and frame is not None:
                    frame = resize_frame(frame, cfg["max_side"]).copy()
                    if raw["detected"][t]:
                        draw_skeleton(frame, raw["kp"][t])
                    k = int(frame_probs[t].argmax())
                    cv2.rectangle(frame, (0, 0), (frame.shape[1], 34), (0, 0, 0), -1)
                    cv2.putText(frame, f"{labels[k].replace('_', ' ')} {frame_probs[t][k]:.0%}", (8, 24),
                                cv2.FONT_HERSHEY_SIMPLEX, 0.7, (0, 255, 0), 2)
                    if out_path is not None:
                        if writer is None:
                            writer = cv2.VideoWriter(str(out_path), cv2.VideoWriter_fourcc(*"mp4v"), out_fps,
                                                     (frame.shape[1], frame.shape[0]))
                        writer.write(frame)
                    if t in prev_t:
                        previews.append(cv2.cvtColor(frame, cv2.COLOR_BGR2RGB))
            i += 1
        cap.release()
        if writer is not None:
            writer.release()

    best = int(video_probs.argmax())
    seq_preds = []
    for s, p in zip(starts, probs):
        e = min(int(s) + L, T) - 1
        k = int(p.argmax())
        seq_preds.append({"start_frame": int(raw["frame_idx"][int(s)]), "end_frame": int(raw["frame_idx"][e]),
                          "label": labels[k], "confidence": float(p[k])})
    return {"predicted_class": labels[best], "confidence": float(video_probs[best]),
            "class_probs": {labels[i]: float(video_probs[i]) for i in range(len(labels))},
            "n_sequences": int(len(seqs)), "detect_ratio": ratio,
            "sequence_predictions": seq_preds, "annotated_video": str(out_path) if out_path else None,
            "preview_frames": previews}


class LivePredictor:
    """Prediksi gerakan dari ALIRAN frame kamera. Satu instance = satu pengguna/sesi.
    Cara kerja: tiap frame -> YOLO11-Pose -> buffer berstempel waktu -> tiap `predict_every` detik,
    3 detik terakhir di-resample ke 30 frame @10fps -> normalisasi (sama dgn training) -> LSTM -> EMA.
    Status: collecting | no_person | idle | uncertain | ok
    """

    def __init__(self, model, yolo, cfg, labels, ema=0.6, predict_every=0.5, min_conf=0.6, min_motion=0.02):
        self.model, self.yolo, self.cfg, self.labels = model, yolo, cfg, labels
        self.ema, self.predict_every = ema, predict_every
        self.min_conf, self.min_motion = min_conf, min_motion
        self.window_sec = cfg["seq_len"] / float(cfg["target_fps"])
        self.reset()

    def reset(self):
        self.buf = deque()
        self.smooth = None
        self.last_pred_t = -1e9
        self.state = {"status": "collecting", "label": None, "confidence": 0.0, "motion": 0.0}

    def process_frame(self, frame_bgr, t=None):
        t = time.time() if t is None else float(t)
        frame = resize_frame(frame_bgr, self.cfg["max_side"])
        h, w = frame.shape[:2]
        r = self.yolo.predict(frame, imgsz=self.cfg["yolo_imgsz"], conf=self.cfg["yolo_conf"],
                              device=DEVICE, half=HALF, verbose=False)[0]
        kp, bb, det = pick_person(r)
        self.buf.append((t, kp, bb, det))
        while self.buf and t - self.buf[0][0] > self.window_sec + 1.5:
            self.buf.popleft()
        span = self.buf[-1][0] - self.buf[0][0]
        if len(self.buf) > 5 and span >= self.window_sec * 0.8:
            if t - self.last_pred_t >= self.predict_every:
                self._predict(t)
                self.last_pred_t = t
        else:
            self.state = {"status": "collecting", "label": None, "confidence": 0.0, "motion": 0.0}

        out = dict(self.state)
        out["person_detected"] = bool(det)
        out["buffer_seconds"] = round(float(span), 2)
        out["probs"] = ({self.labels[i]: round(float(self.smooth[i]), 4) for i in range(len(self.labels))}
                        if self.smooth is not None else {})
        out["keypoints"] = ([[round(float(x) / w, 4), round(float(y) / h, 4), round(float(c), 3)] for x, y, c in kp]
                            if det else [])
        return out

    def _predict(self, t):
        L = int(self.cfg["seq_len"])
        ts = np.array([b[0] for b in self.buf])
        target = t - np.arange(L)[::-1] / float(self.cfg["target_fps"])
        idx = np.clip(np.searchsorted(ts, target), 0, len(ts) - 1)
        raw = {"kp": np.stack([self.buf[i][1] for i in idx]), "bbox": np.stack([self.buf[i][2] for i in idx]),
               "detected": np.array([self.buf[i][3] for i in idx])}
        if raw["detected"].mean() < self.cfg.get("min_detect_ratio", 0.5):
            self.smooth = None
            self.state = {"status": "no_person", "label": None, "confidence": 0.0, "motion": 0.0}
            return
        nw = normalize_video(raw)
        motion = float(np.std(nw[:, :, :2], axis=0).mean())
        if motion < self.min_motion:                      # model tidak punya kelas "diam"; deteksi manual lewat gerakan
            self.smooth = None
            self.state = {"status": "idle", "label": None, "confidence": 0.0, "motion": round(motion, 4)}
            return
        p = np.asarray(self.model(nw.reshape(1, L, -1), training=False))[0]
        self.smooth = p if self.smooth is None else self.ema * self.smooth + (1 - self.ema) * p
        k = int(self.smooth.argmax())
        conf = float(self.smooth[k])
        if conf < self.min_conf:
            self.state = {"status": "uncertain", "label": None, "confidence": round(conf, 4), "motion": round(motion, 4)}
        else:
            self.state = {"status": "ok", "label": self.labels[k], "confidence": round(conf, 4), "motion": round(motion, 4)}

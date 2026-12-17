import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show DeviceOrientation;
import 'package:flutter/widgets.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:image/image.dart' as img;
import 'package:web_socket_channel/web_socket_channel.dart';

import 'pose_models.dart';
import 'pose_source.dart';

PoseSource createPoseSource({String? aiUrl}) => MobilePoseSource(aiUrl: aiUrl);

/// Urutan 33 titik BlazePose (sama dengan MediaPipe di Chrome).
const List<PoseLandmarkType> _order = [
  PoseLandmarkType.nose,
  PoseLandmarkType.leftEyeInner,
  PoseLandmarkType.leftEye,
  PoseLandmarkType.leftEyeOuter,
  PoseLandmarkType.rightEyeInner,
  PoseLandmarkType.rightEye,
  PoseLandmarkType.rightEyeOuter,
  PoseLandmarkType.leftEar,
  PoseLandmarkType.rightEar,
  PoseLandmarkType.leftMouth,
  PoseLandmarkType.rightMouth,
  PoseLandmarkType.leftShoulder,
  PoseLandmarkType.rightShoulder,
  PoseLandmarkType.leftElbow,
  PoseLandmarkType.rightElbow,
  PoseLandmarkType.leftWrist,
  PoseLandmarkType.rightWrist,
  PoseLandmarkType.leftPinky,
  PoseLandmarkType.rightPinky,
  PoseLandmarkType.leftIndex,
  PoseLandmarkType.rightIndex,
  PoseLandmarkType.leftThumb,
  PoseLandmarkType.rightThumb,
  PoseLandmarkType.leftHip,
  PoseLandmarkType.rightHip,
  PoseLandmarkType.leftKnee,
  PoseLandmarkType.rightKnee,
  PoseLandmarkType.leftAnkle,
  PoseLandmarkType.rightAnkle,
  PoseLandmarkType.leftHeel,
  PoseLandmarkType.rightHeel,
  PoseLandmarkType.leftFootIndex,
  PoseLandmarkType.rightFootIndex,
];

const Map<DeviceOrientation, int> _orientations = {
  DeviceOrientation.portraitUp: 0,
  DeviceOrientation.landscapeLeft: 90,
  DeviceOrientation.portraitDown: 180,
  DeviceOrientation.landscapeRight: 270,
};

/// Dijalankan di isolate terpisah (compute) agar UI tidak macet:
/// CameraImage -> JPEG tegak ~320 px. Mengembalikan {jpg, w, h}.
Map<String, Object>? _frameToJpeg(Map<String, Object?> a) {
  final w = a['w'] as int;
  final h = a['h'] as int;
  final rot = a['rot'] as int;
  final bytes = a['bytes'] as Uint8List;
  img.Image image;
  if (a['android'] == true) {
    // NV21 -> RGB sambil mengecilkan 2x (cepat).
    final ow = w ~/ 2, oh = h ~/ 2;
    image = img.Image(width: ow, height: oh);
    final frameSize = w * h;
    for (var y = 0; y < oh; y++) {
      for (var x = 0; x < ow; x++) {
        final sx = x * 2, sy = y * 2;
        final yy = bytes[sy * w + sx];
        final uv = frameSize + (sy >> 1) * w + (sx & ~1);
        final v = bytes[uv] - 128;
        final u = bytes[uv + 1] - 128;
        final r = (yy + 1.402 * v).round().clamp(0, 255).toInt();
        final g = (yy - 0.344136 * u - 0.714136 * v).round().clamp(0, 255).toInt();
        final b = (yy + 1.772 * u).round().clamp(0, 255).toInt();
        image.setPixelRgb(x, y, r, g, b);
      }
    }
  } else {
    image = img.Image.fromBytes(
      width: w,
      height: h,
      bytes: bytes.buffer,
      rowStride: a['stride'] as int,
      order: img.ChannelOrder.bgra,
      numChannels: 4,
    );
    image = img.copyResize(image, width: w ~/ 2);
  }
  if (rot != 0) image = img.copyRotate(image, angle: rot);
  return {
    'jpg': Uint8List.fromList(img.encodeJpg(image, quality: 70)),
    'w': image.width,
    'h': image.height,
  };
}

/// Android/iOS: kamera + pengenalan gerakan.
///
/// - Bila [aiUrl] terhubung: setiap ~8 fps bingkai dikirim ke layanan AI
///   (YOLO11-Pose + LSTM) lewat WebSocket; balasannya berisi gerakan yang
///   dikenali dan 17 titik tubuh.
/// - Bila tidak (server mati / tidak terjangkau): Google ML Kit Pose di perangkat.
class MobilePoseSource extends PoseSource {
  MobilePoseSource({this.aiUrl});

  final String? aiUrl;

  WebSocketChannel? _ws;
  bool _aiMode = false;
  bool _aiBusy = false;
  DateTime _aiSentAt = DateTime.fromMillisecondsSinceEpoch(0);
  int _aiW = 240;
  int _aiH = 320;

  CameraController? _controller;
  CameraDescription? _camera;
  PoseDetector? _detector;
  bool _busy = false;
  bool _disposed = false;

  /// Bingkai terakhir untuk menggambar kerangka (piksel gambar tegak).
  final ValueNotifier<_Overlay?> overlay = ValueNotifier(null);

  @override
  Future<void> start() async {
    if (!(Platform.isAndroid || Platform.isIOS)) {
      fail('Deteksi gerakan hanya tersedia di Android, iOS, dan Chrome.');
      return;
    }
    try {
      final cams = await availableCameras();
      if (cams.isEmpty) {
        fail('Kamera tidak ditemukan di perangkat ini.');
        return;
      }
      _camera = cams.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cams.first,
      );
      final controller = CameraController(
        _camera!,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid ? ImageFormatGroup.nv21 : ImageFormatGroup.bgra8888,
      );
      _controller = controller;
      await controller.initialize();
      if (_disposed) return;

      final url = aiUrl;
      if (url != null) {
        _aiMode = await _connectAi(url);
        if (_disposed) return;
      }
      if (!_aiMode) {
        _detector = PoseDetector(
          options: PoseDetectorOptions(mode: PoseDetectionMode.stream, model: PoseDetectionModel.base),
        );
      }
      await controller.startImageStream((image) => _aiMode ? _onImageAi(image) : _onImage(image));
      setReady();
    } on CameraException catch (e) {
      if (e.code == 'CameraAccessDenied' || e.code == 'CameraAccessDeniedWithoutPrompt') {
        fail('Izin kamera ditolak. Aktifkan izin kamera untuk GymFit di Pengaturan HP.');
      } else {
        fail('Kamera gagal dinyalakan (${e.code}).');
      }
    } catch (e) {
      fail('Kamera gagal dinyalakan: $e');
    }
  }

  /// Coba sambung ke layanan AI (maks 3 detik). Gagal -> false (pakai ML Kit).
  Future<bool> _connectAi(String url) async {
    try {
      final ch = WebSocketChannel.connect(Uri.parse(url));
      await ch.ready.timeout(const Duration(seconds: 3));
      _ws = ch;
      ch.stream.listen(_onAiMessage, onError: (_) => _aiLost(), onDone: _aiLost);
      setMode('ai');
      return true;
    } catch (e) {
      debugPrint('Server AI tidak terhubung: $e');
      setMode('device', note: 'Server AI tidak terhubung, memakai deteksi di perangkat.');
      return false;
    }
  }

  /// Koneksi ke server AI putus di tengah jalan -> beralih ke ML Kit.
  void _aiLost() {
    if (_disposed || !_aiMode) return;
    _aiMode = false;
    _ws = null;
    _detector ??= PoseDetector(
      options: PoseDetectorOptions(mode: PoseDetectionMode.stream, model: PoseDetectionModel.base),
    );
    setMode('device', note: 'Koneksi ke server AI terputus, memakai deteksi di perangkat.');
  }

  Future<void> _onImageAi(CameraImage image) async {
    if (_disposed || _ws == null) return;
    final now = DateTime.now();
    if (_aiBusy) {
      if (now.difference(_aiSentAt).inSeconds > 2) {
        _aiBusy = false; // server tidak membalas -> coba lagi
      } else {
        return;
      }
    }
    if (now.difference(_aiSentAt).inMilliseconds < 120) return; // maks ~8 fps
    _aiBusy = true;
    _aiSentAt = now;
    try {
      final p = image.planes[0];
      final out = await compute(_frameToJpeg, <String, Object?>{
        'bytes': p.bytes,
        'w': image.width,
        'h': image.height,
        'stride': p.bytesPerRow,
        'rot': _camera?.sensorOrientation ?? 0,
        'android': Platform.isAndroid,
      });
      final ws = _ws;
      if (out == null || ws == null || _disposed) {
        _aiBusy = false;
        return;
      }
      _aiW = out['w'] as int;
      _aiH = out['h'] as int;
      ws.sink.add(out['jpg'] as Uint8List);
    } catch (e) {
      _aiBusy = false;
      debugPrint('Gagal mengirim frame ke AI: $e');
    }
  }

  void _onAiMessage(dynamic data) {
    _aiBusy = false;
    if (_disposed || data is! String) return;
    try {
      final m = jsonDecode(data) as Map<String, dynamic>;
      emitAi(AiResult(
        (m['status'] as String?) ?? 'collecting',
        m['label'] as String?,
        (m['confidence'] as num?)?.toDouble() ?? 0,
      ));
      final raw = m['keypoints'];
      if (raw is! List || raw.length != 17) {
        overlay.value = null;
        emit(null);
        return;
      }
      final frame = PoseFrame.fromCoco(
        [
          for (final k in raw)
            [((k as List)[0] as num).toDouble(), (k[1] as num).toDouble(), (k[2] as num).toDouble()],
        ],
        _aiW.toDouble(),
        _aiH.toDouble(),
      );
      overlay.value = _Overlay(
        frame,
        Size(_aiW.toDouble(), _aiH.toDouble()),
        _camera?.lensDirection == CameraLensDirection.front,
      );
      emit(frame);
    } catch (e) {
      debugPrint('Balasan AI tidak terbaca: $e');
    }
  }

  Future<void> _onImage(CameraImage image) async {
    if (_busy || _disposed) return;
    _busy = true;
    try {
      final input = _toInputImage(image);
      if (input == null) return;
      final poses = await _detector!.processImage(input);
      if (_disposed) return;
      final meta = input.metadata!;
      // Gambar diputar 90/270 derajat -> lebar dan tinggi tegak tertukar.
      final rotated = meta.rotation == InputImageRotation.rotation90deg ||
          meta.rotation == InputImageRotation.rotation270deg;
      final size = rotated ? Size(meta.size.height, meta.size.width) : meta.size;
      if (poses.isEmpty) {
        overlay.value = null;
        emit(null);
        return;
      }
      final lm = poses.first.landmarks;
      final pts = <BodyPoint>[
        for (final t in _order)
          if (lm[t] != null) BodyPoint(lm[t]!.x, lm[t]!.y, lm[t]!.likelihood) else const BodyPoint(0, 0, 0),
      ];
      final frame = PoseFrame(pts);
      overlay.value = _Overlay(frame, size, _camera?.lensDirection == CameraLensDirection.front);
      emit(frame);
    } catch (e) {
      debugPrint('Pose gagal diproses: $e');
    } finally {
      _busy = false;
    }
  }

  InputImage? _toInputImage(CameraImage image) {
    final camera = _camera;
    final controller = _controller;
    if (camera == null || controller == null) return null;
    final sensorOrientation = camera.sensorOrientation;
    InputImageRotation? rotation;
    if (Platform.isIOS) {
      rotation = InputImageRotationValue.fromRawValue(sensorOrientation);
    } else {
      var comp = _orientations[controller.value.deviceOrientation];
      if (comp == null) return null;
      if (camera.lensDirection == CameraLensDirection.front) {
        comp = (sensorOrientation + comp) % 360;
      } else {
        comp = (sensorOrientation - comp + 360) % 360;
      }
      rotation = InputImageRotationValue.fromRawValue(comp);
    }
    if (rotation == null) return null;
    final format = InputImageFormatValue.fromRawValue(image.format.raw);
    if (format == null ||
        (Platform.isAndroid && format != InputImageFormat.nv21) ||
        (Platform.isIOS && format != InputImageFormat.bgra8888)) {
      return null;
    }
    if (image.planes.length != 1) return null;
    final plane = image.planes.first;
    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }

  @override
  Widget buildPreview(BuildContext context) {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return const SizedBox.shrink();
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          // previewSize berada pada orientasi sensor (landscape): tukar untuk potret.
          width: c.value.previewSize!.height,
          height: c.value.previewSize!.width,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CameraPreview(c),
              ValueListenableBuilder<_Overlay?>(
                valueListenable: overlay,
                builder: (_, o, _) => CustomPaint(painter: _SkeletonPainter(o)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    final c = _controller;
    _controller = null;
    try {
      if (c != null && c.value.isStreamingImages) await c.stopImageStream();
    } catch (_) {}
    await c?.dispose();
    await _detector?.close();
    _aiMode = false;
    try {
      await _ws?.sink.close();
    } catch (_) {}
    _ws = null;
    overlay.dispose();
    await super.dispose();
  }
}

class _Overlay {
  final PoseFrame frame;
  final Size size;

  /// Kamera depan tampil seperti cermin, jadi kerangka ikut dibalik.
  final bool mirror;
  const _Overlay(this.frame, this.size, this.mirror);
}

class _SkeletonPainter extends CustomPainter {
  final _Overlay? o;
  _SkeletonPainter(this.o);

  @override
  void paint(Canvas canvas, Size size) {
    final ov = o;
    if (ov == null) return;
    final sx = size.width / ov.size.width;
    final sy = size.height / ov.size.height;
    final line = Paint()
      ..color = const Color(0xF2C8F03C)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final dot = Paint()..color = const Color(0xFFFFFFFF);
    final p = ov.frame.points;
    Offset at(int i) => Offset(ov.mirror ? size.width - p[i].x * sx : p[i].x * sx, p[i].y * sy);
    bool ok(int i) => p[i].visibility >= 0.4;
    for (final l in kSkeleton) {
      if (ok(l[0]) && ok(l[1])) canvas.drawLine(at(l[0]), at(l[1]), line);
    }
    for (final i in const [11, 12, 13, 14, 15, 16, 23, 24, 25, 26, 27, 28]) {
      if (ok(i)) canvas.drawCircle(at(i), 5, dot);
    }
  }

  @override
  bool shouldRepaint(covariant _SkeletonPainter old) => true;
}

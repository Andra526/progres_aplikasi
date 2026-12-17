import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import 'pose_models.dart';
import 'pose_source.dart';

PoseSource createPoseSource({String? aiUrl}) => WebPoseSource(aiUrl: aiUrl);

int _viewCounter = 0;

/// Chrome: halaman web/pose/pose.html (MediaPipe Pose) ditanam sebagai iframe.
/// Halaman itu menyalakan kamera, menggambar kerangka, dan mengirim titik tubuh
/// lewat postMessage.
class WebPoseSource extends PoseSource {
  WebPoseSource({this.aiUrl});

  /// Alamat WebSocket layanan AI; null = langsung pakai MediaPipe di browser.
  final String? aiUrl;

  /// Tiap instance memakai tipe view sendiri (alamat iframe bisa berbeda).
  final String _viewType = 'gymfit-pose-iframe-${_viewCounter++}';

  JSFunction? _listener;
  double _w = 640;
  double _h = 480;

  @override
  Future<void> start() async {
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
      final iframe = web.HTMLIFrameElement()
        ..src = aiUrl == null
            ? 'pose/pose.html'
            : 'pose/pose.html?ai=${Uri.encodeComponent(aiUrl!)}'
        ..allow = 'camera';
      iframe.style
        ..border = 'none'
        ..width = '100%'
        ..height = '100%';
      return iframe;
    });

    _listener = ((web.MessageEvent e) {
      final data = e.data.dartify();
      if (data is! String) return;
      Map<String, dynamic> m;
      try {
        final decoded = jsonDecode(data);
        if (decoded is! Map<String, dynamic>) return;
        m = decoded;
      } catch (_) {
        return;
      }
      if (m['src'] != 'gymfit-pose') return;
      switch (m['t']) {
        case 'ready':
          _w = (m['w'] as num?)?.toDouble() ?? _w;
          _h = (m['h'] as num?)?.toDouble() ?? _h;
          setMode(
            (m['mode'] as String?) == 'ai' ? 'ai' : 'device',
            note: modeNote,
          );
          setReady();
        case 'mode':
          setMode(
            (m['mode'] as String?) == 'ai' ? 'ai' : 'device',
            note: m['note'] as String?,
          );
        case 'ai':
          final raw = m['kp'];
          emitAi(
            AiResult(
              (m['status'] as String?) ?? 'collecting',
              m['label'] as String?,
              (m['confidence'] as num?)?.toDouble() ?? 0,
            ),
          );
          if (raw is! List || raw.length != 17) {
            emit(null);
            return;
          }
          emit(
            PoseFrame.fromCoco(
              [
                for (final k in raw)
                  [
                    ((k as List)[0] as num).toDouble(),
                    (k[1] as num).toDouble(),
                    (k[2] as num).toDouble(),
                  ],
              ],
              _w,
              _h,
            ),
          );
        case 'error':
          fail((m['message'] as String?) ?? 'Kamera gagal dinyalakan.');
        case 'lm':
          final p = m['p'];
          if (p is! List) {
            emit(null);
            return;
          }
          emit(
            PoseFrame([
              for (final pt in p)
                BodyPoint(
                  ((pt as List)[0] as num).toDouble() * _w,
                  (pt[1] as num).toDouble() * _h,
                  (pt[2] as num).toDouble(),
                ),
            ]),
          );
      }
    }).toJS;
    web.window.addEventListener('message', _listener);
  }

  @override
  Widget buildPreview(BuildContext context) =>
      HtmlElementView(viewType: _viewType);

  @override
  Future<void> dispose() async {
    final l = _listener;
    if (l != null) web.window.removeEventListener('message', l);
    _listener = null;
    await super.dispose();
  }
}

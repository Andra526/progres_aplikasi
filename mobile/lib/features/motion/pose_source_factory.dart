// Memilih implementasi sesuai platform saat kompilasi.
export 'pose_source_stub.dart'
    if (dart.library.js_interop) 'pose_source_web.dart'
    if (dart.library.io) 'pose_source_mobile.dart';

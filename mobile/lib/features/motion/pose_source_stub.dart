import 'package:flutter/widgets.dart';

import 'pose_source.dart';

PoseSource createPoseSource({String? aiUrl}) => _UnsupportedPoseSource();

class _UnsupportedPoseSource extends PoseSource {
  @override
  Future<void> start() async => fail('Deteksi gerakan tidak didukung di platform ini.');

  @override
  Widget buildPreview(BuildContext context) => const SizedBox.shrink();
}

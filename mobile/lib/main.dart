import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';

/// Aplikasi dirancang untuk potret; dikunci agar tata letak tidak rusak saat HP diputar.
const kAppOrientations = [
  DeviceOrientation.portraitUp,
  DeviceOrientation.portraitDown,
];

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations(kAppOrientations);
  runApp(const GymFitApp());
}

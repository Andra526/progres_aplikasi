import 'package:flutter/material.dart';

import 'core/config/app_config.dart';
import 'core/network/api_client.dart';
import 'core/router/app_router.dart';
import 'core/storage/token_storage.dart';
import 'core/theme/app_theme.dart';
import 'features/authentication/session_controller.dart';

class GymFitApp extends StatefulWidget {
  const GymFitApp({super.key});

  @override
  State<GymFitApp> createState() => _GymFitAppState();
}

class _GymFitAppState extends State<GymFitApp> {
  @override
  void initState() {
    super.initState();
    // Token ditolak server (kedaluwarsa) -> logout otomatis ke halaman login.
    ApiClient.instance.interceptor.onUnauthorized = () async {
      await TokenStorage.instance.clear();
      session.setUser(null);
      AppRouter.navigatorKey.currentState?.pushNamedAndRemoveUntil(
        AppRouter.login,
        (route) => false,
      );
    };
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      navigatorKey: AppRouter.navigatorKey,
      initialRoute: AppRouter.splash,
      onGenerateRoute: AppRouter.onGenerateRoute,
      builder: _responsiveShell,
    );
  }

  /// Lebar maksimal konten. Di layar lebih lebar (tablet, jendela web/desktop)
  /// aplikasi tampil sebagai kolom di tengah, tidak melar.
  static const double _maxAppWidth = 520;

  /// Pengaman tampilan untuk semua perangkat:
  /// - skala huruf sistem dibatasi (0.85x-1.2x) agar teks besar tidak merusak tata letak,
  /// - lebar konten dibatasi dan dipusatkan di layar lebar.
  static Widget _responsiveShell(BuildContext context, Widget? child) {
    final mq = MediaQuery.of(context);
    final scaler = mq.textScaler.clamp(minScaleFactor: 0.85, maxScaleFactor: 1.2);
    final app = child ?? const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth > _maxAppWidth;
        final width = wide ? _maxAppWidth : constraints.maxWidth;
        final content = MediaQuery(
          data: mq.copyWith(
            textScaler: scaler,
            size: Size(width, mq.size.height),
          ),
          child: app,
        );
        if (!wide) return content;
        return ColoredBox(
          color: const Color(0xFFE9E9E6),
          child: Center(
            child: Container(
              width: width,
              decoration: BoxDecoration(
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.10),
                    blurRadius: 24,
                  ),
                ],
              ),
              child: ClipRect(child: content),
            ),
          ),
        );
      },
    );
  }
}

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import 'fx.dart';

/// Gaya tombol aksi.
enum ActionTone {
  /// Aksi utama: lime dengan cahaya.
  lime,

  /// Aksi penting di latar terang: hitam bergradasi, ikon lime.
  dark,

  /// Aksi sekunder: putih berbingkai.
  outline,

  /// Aksi berisiko (tolak, batalkan, keluar): merah lembut.
  danger,

  /// Aksi ringan: lime muda.
  soft,

  /// Di atas latar gelap: transparan berbingkai putih.
  ghost,
}

class _ToneStyle {
  final Color? bg;
  final Gradient? gradient;
  final Color fg;
  final Color? icon;
  final Color? border;
  final List<BoxShadow>? shadow;
  const _ToneStyle({this.bg, this.gradient, required this.fg, this.icon, this.border, this.shadow});
}

/// Tombol aksi seragam: sudut membulat, ikon, efek tekan, cahaya, dan keadaan memuat.
/// Dipakai di seluruh bagian personal trainer agar tombol tidak polos.
class ActionButton extends StatelessWidget {
  final String label;
  final IconData? icon;

  /// Letakkan ikon setelah teks (mis. panah "Lihat semua →").
  final bool iconAfter;
  final ActionTone tone;
  final VoidCallback? onTap;
  final bool loading;
  final double height;
  final double fontSize;
  final double horizontalPadding;

  /// true: selebar ruang yang tersedia. false: seukuran isi.
  final bool expand;

  const ActionButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.iconAfter = false,
    this.tone = ActionTone.lime,
    this.loading = false,
    this.height = 46,
    this.fontSize = 13.5,
    this.horizontalPadding = 18,
    this.expand = true,
  });

  _ToneStyle get _style {
    switch (tone) {
      case ActionTone.lime:
        return _ToneStyle(
          bg: AppColors.lime,
          fg: Colors.black,
          shadow: [
            BoxShadow(color: AppColors.lime.withValues(alpha: 0.45), blurRadius: 12, offset: const Offset(0, 4)),
          ],
        );
      case ActionTone.dark:
        return _ToneStyle(
          gradient: const LinearGradient(
            colors: [Color(0xFF0E0E0E), Color(0xFF2A2A2A)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          fg: Colors.white,
          icon: AppColors.lime,
          shadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 12, offset: const Offset(0, 5)),
          ],
        );
      case ActionTone.outline:
        return const _ToneStyle(bg: Colors.white, fg: Colors.black, border: Colors.black87);
      case ActionTone.danger:
        return const _ToneStyle(
          bg: Color(0xFFFFF4F4),
          fg: Color(0xFFD32F2F),
          border: Color(0xFFF1A5A5),
        );
      case ActionTone.soft:
        return const _ToneStyle(bg: AppColors.limeSoft, fg: Colors.black);
      case ActionTone.ghost:
        return const _ToneStyle(fg: Colors.white, border: Colors.white54);
    }
  }

  @override
  Widget build(BuildContext context) {
    final style = _style;
    final enabled = onTap != null && !loading;
    final iconWidget = loading
        ? SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2.2, color: style.icon ?? style.fg),
          )
        : (icon == null ? null : Icon(icon, size: 18, color: style.icon ?? style.fg));
    final text = Flexible(
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: style.fg, fontWeight: FontWeight.w800, fontSize: fontSize),
      ),
    );

    final body = Container(
      height: height,
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: style.bg,
        gradient: style.gradient,
        borderRadius: BorderRadius.circular(14),
        border: style.border == null ? null : Border.all(color: style.border!, width: 1.5),
        boxShadow: enabled ? style.shadow : null,
      ),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (iconWidget != null && !iconAfter) ...[iconWidget, const SizedBox(width: 8)],
          text,
          if (iconWidget != null && iconAfter) ...[const SizedBox(width: 8), iconWidget],
        ],
      ),
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: enabled ? onTap : null,
        child: Opacity(
          opacity: onTap == null && !loading ? 0.5 : 1,
          child: expand ? body : IntrinsicWidth(child: body),
        ),
      ),
    );
  }
}

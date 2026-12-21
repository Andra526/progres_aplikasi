import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import 'network_thumb.dart';

/// Foto profil bersudut kotak membulat; tanpa foto tampil inisial di atas lime.
class UserAvatar extends StatelessWidget {
  final String? photoUrl;
  final String name;
  final double size;
  final double radius;

  const UserAvatar({
    super.key,
    required this.photoUrl,
    required this.name,
    this.size = 48,
    this.radius = 12,
  });

  Widget _initial() {
    final n = name.trim();
    return Container(
      color: AppColors.lime,
      alignment: Alignment.center,
      child: Text(
        n.isEmpty ? '?' : n[0].toUpperCase(),
        style: TextStyle(fontSize: size * 0.42, fontWeight: FontWeight.w900),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = photoUrl?.trim() ?? '';
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: size,
        height: size,
        child: url.isEmpty
            ? _initial()
            : Image.network(
                resolveImageUrl(url),
                fit: BoxFit.cover,
                errorBuilder: (context, error, stack) => _initial(),
                loadingBuilder: (context, child, progress) =>
                    progress == null ? child : _initial(),
              ),
      ),
    );
  }
}

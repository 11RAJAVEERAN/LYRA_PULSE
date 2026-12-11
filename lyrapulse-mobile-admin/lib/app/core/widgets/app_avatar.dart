import 'package:flutter/material.dart';

import '../theme/app_text_styles.dart';

class AppAvatar extends StatelessWidget {
  final String name;
  final double radius;
  const AppAvatar({super.key, required this.name, this.radius = 22});

  static const _colors = [
    Color(0xFF4F46E5),
    Color(0xFF0EA5E9),
    Color(0xFF10B981),
    Color(0xFFF59E0B),
    Color(0xFFEF4444),
    Color(0xFF8B5CF6),
  ];

  @override
  Widget build(BuildContext context) {
    final c = _colors[name.hashCode.abs() % _colors.length];
    final initial = name.trim().isEmpty || name == '-'
        ? '?'
        : name.trim()[0].toUpperCase();
    return CircleAvatar(
      radius: radius,
      backgroundColor: c.withValues(alpha: 0.14),
      child: Text(initial,
          style: AppTextStyles.label.copyWith(
            color: c,
            fontWeight: FontWeight.w600,
            fontSize: radius * 0.7,
          )),
    );
  }
}

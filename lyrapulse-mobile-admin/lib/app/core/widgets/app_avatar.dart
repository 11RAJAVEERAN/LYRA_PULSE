import 'package:flutter/material.dart';

import '../theme/app_text_styles.dart';
import '../theme/app_colors.dart';

class AppAvatar extends StatelessWidget {
  final String name;
  final double radius;
  const AppAvatar({super.key, required this.name, this.radius = 22});

  static const _colors = [
    AppColors.secondary,
    AppColors.avatarSky,
    AppColors.avatarGreen,
    AppColors.warning,
    AppColors.danger,
    AppColors.avatarPurple,
  ];

  @override
  Widget build(BuildContext context) {
    final c = _colors[name.hashCode.abs() % _colors.length];
    final initial =
        name.trim().isEmpty || name == '-' ? '?' : name.trim()[0].toUpperCase();
    return CircleAvatar(
      radius: radius,
      backgroundColor: c.withValues(alpha: 0.14),
      child: Text(initial,
          style: AppTextStyles.label.copyWith(
            color: c,
            fontWeight: AppTextStyles.weightSemiBold,
            fontSize: radius * 0.7,
          )),
    );
  }
}

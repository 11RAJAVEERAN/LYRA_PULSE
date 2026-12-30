import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_text_styles.dart';

// ---------------- Home Card ----------------

class HomeCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;

  const HomeCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppDimensions.cardRadius),
        ),
        child: child,
      );
}

// ---------------- Small Label ----------------

class SmallLabel extends StatelessWidget {
  final String text;

  const SmallLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Text(
        text.toUpperCase(),
        style: AppTextStyles.label.copyWith(
          color: AppColors.textSecondary,
          fontSize: AppTextStyles.size12,
          letterSpacing: 1,
          fontWeight: AppTextStyles.weightMedium,
        ),
      );
}

// ---------------- Stat Block ----------------

class StatBlock extends StatelessWidget {
  final int value;
  final String label;
  final Color color;

  const StatBlock({
    super.key,
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$value',
            style: AppTextStyles.title.copyWith(
              color: color,
              fontSize: AppTextStyles.size24,
              fontWeight: AppTextStyles.weightSemiBold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.textSecondary,
              fontSize: AppTextStyles.size12,
            ),
          ),
        ],
      );
}

// ---------------- Round Icon Button ----------------

class RoundIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const RoundIconButton({
    super.key,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.surface,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Icon(
              icon,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      );
}

// ---------------- Filter Card ----------------

class FilterCard extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final String value;
  final VoidCallback onTap;

  const FilterCard({
    super.key,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppDimensions.cardRadius),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppDimensions.cardRadius),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius:
                        BorderRadius.circular(AppDimensions.inputRadius),
                  ),
                  child: Icon(
                    icon,
                    color: iconColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label.toUpperCase(),
                        style: AppTextStyles.label.copyWith(
                          color: AppColors.textSecondary,
                          fontSize: AppTextStyles.size10,
                          letterSpacing: 0.8,
                          fontWeight: AppTextStyles.weightMedium,
                        ),
                      ),
                      Text(
                        value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.label.copyWith(
                          fontSize: AppTextStyles.size14,
                          fontWeight: AppTextStyles.weightSemiBold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.keyboard_arrow_down,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      );
}

// ---------------- Donut Chart ----------------

class DonutChart extends StatelessWidget {
  final List<int> values;
  final List<Color> colors;
  final int centerValue;
  final String centerLabel;
  final Color centerColor;

  const DonutChart({
    super.key,
    required this.values,
    required this.colors,
    required this.centerValue,
    required this.centerLabel,
    required this.centerColor,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 112,
        height: 112,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: const Size(112, 112),
              painter: _DonutPainter(values, colors),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$centerValue',
                  style: AppTextStyles.title.copyWith(
                    color: centerColor,
                    fontSize: AppTextStyles.size22,
                    fontWeight: AppTextStyles.weightSemiBold,
                  ),
                ),
                Text(
                  centerLabel,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: AppTextStyles.size11,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
}

class _DonutPainter extends CustomPainter {
  final List<int> values;
  final List<Color> colors;

  _DonutPainter(this.values, this.colors);

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 17.0;

    final center = Offset(
      size.width / 2,
      size.height / 2,
    );

    final radius = (math.min(size.width, size.height) - stroke) / 2;

    final rect = Rect.fromCircle(
      center: center,
      radius: radius,
    );

    final total = values.fold<int>(
      0,
      (sum, value) => sum + value,
    );

    // Background track
    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = AppColors.border.withValues(alpha: 0.55)
      ..isAntiAlias = true;

    canvas.drawCircle(center, radius, trackPaint);

    if (total <= 0) return;

    final nonZero = values.where((v) => v > 0).length;

    const gap = 0.10;

    var startAngle = -math.pi / 2;

    for (var i = 0; i < values.length; i++) {
      final value = values[i];

      if (value <= 0) continue;

      final sweepAngle = (value / total) * 2 * math.pi;

      final actualSweep = math.max(
        0.001,
        sweepAngle - (nonZero > 1 ? gap : 0),
      );

      final segmentPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = colors[i]
        ..isAntiAlias = true;

      // Soft shadow behind segment
      final shadowPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke + 2
        ..strokeCap = StrokeCap.round
        ..color = colors[i].withValues(alpha: 0.10)
        ..maskFilter = const MaskFilter.blur(
          BlurStyle.normal,
          4,
        );

      canvas.drawArc(
        rect,
        startAngle,
        actualSweep,
        false,
        shadowPaint,
      );

      // Main segment
      canvas.drawArc(
        rect,
        startAngle + (nonZero > 1 ? gap / 2 : 0),
        actualSweep,
        false,
        segmentPaint,
      );

      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) {
    return oldDelegate.values.toString() != values.toString() ||
        oldDelegate.colors.toString() != colors.toString();
  }
}

// ---------------- Legend Row ----------------

class LegendRow extends StatelessWidget {
  final Color color;
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  const LegendRow({
    super.key,
    required this.color,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(AppDimensions.inputRadius),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            color: selected ? AppColors.surface : AppColors.transparent,
            borderRadius: BorderRadius.circular(AppDimensions.inputRadius),
          ),
          child: Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textPrimary,
                    fontSize: AppTextStyles.size13,
                    fontWeight: selected
                        ? AppTextStyles.weightSemiBold
                        : AppTextStyles.weightRegular,
                  ),
                ),
              ),
              Text(
                '$count',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textPrimary,
                  fontSize: AppTextStyles.size13,
                  fontWeight: AppTextStyles.weightSemiBold,
                ),
              ),
            ],
          ),
        ),
      );
}

// ---------------- Person Tile ----------------

class PersonTile extends StatelessWidget {
  final String name;
  final String code;
  final String subtitle;
  final String worked;
  final bool late;
  final VoidCallback onTap;

  const PersonTile({
    super.key,
    required this.name,
    required this.code,
    required this.subtitle,
    required this.worked,
    required this.late,
    required this.onTap,
  });

  static const _colors = [
    AppColors.secondary,
    AppColors.primaryBlue,
    AppColors.success,
    AppColors.warning,
    AppColors.primary,
    AppColors.error,
  ];

  static String initials(String n) {
    final p =
        n.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();

    if (p.isEmpty || n.trim() == '-') return '?';

    if (p.length == 1) {
      return p[0].substring(0, p[0].length >= 2 ? 2 : 1).toUpperCase();
    }

    return (p[0][0] + p[1][0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final c = _colors[name.hashCode.abs() % _colors.length];

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppDimensions.cardRadius),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppDimensions.cardRadius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: c,
                child: Text(
                  initials(name),
                  style: AppTextStyles.label.copyWith(
                    color: AppColors.surface,
                    fontWeight: AppTextStyles.weightSemiBold,
                    fontSize: AppTextStyles.size16,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.label.copyWith(
                        color: AppColors.textPrimary,
                        fontSize: AppTextStyles.size14,
                        fontWeight: AppTextStyles.weightSemiBold,
                      ),
                    ),
                    if (code.isNotEmpty)
                      Text(
                        'ID: $code',
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                          fontSize: AppTextStyles.size12,
                        ),
                      ),
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                          fontSize: AppTextStyles.size12,
                        ),
                      ),
                  ],
                ),
              ),
              if (worked.isNotEmpty) ...[
                const SizedBox(width: 6),
                const Icon(
                  Icons.timer_outlined,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 4),
                Text(
                  worked,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textPrimary,
                    fontSize: AppTextStyles.size12,
                    fontWeight: AppTextStyles.weightSemiBold,
                  ),
                ),
                if (late) ...[
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.warning_amber_rounded,
                    size: 18,
                    color: AppColors.warning,
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------- Option Bottom Sheet ----------------

class SheetOption {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  SheetOption(this.label, this.selected, this.onTap);
}

void showOptionSheet(String title, List<SheetOption> options) {
  Get.bottomSheet(
    Container(
      constraints: BoxConstraints(maxHeight: Get.height * 0.55),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppDimensions.cardRadius),
        ),
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Text(
              title,
              style: AppTextStyles.title.copyWith(
                color: AppColors.textPrimary,
                fontSize: AppTextStyles.size16,
                fontWeight: AppTextStyles.weightSemiBold,
              ),
            ),
            const SizedBox(height: 6),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final o in options)
                    ListTile(
                      visualDensity: VisualDensity.compact,
                      title: Text(
                        o.label,
                        style: AppTextStyles.body.copyWith(
                          fontWeight: o.selected
                              ? AppTextStyles.weightSemiBold
                              : AppTextStyles.weightRegular,
                          color: o.selected
                              ? AppColors.primary
                              : AppColors.textPrimary,
                        ),
                      ),
                      trailing: o.selected
                          ? const Icon(
                              Icons.check,
                              color: AppColors.primary,
                            )
                          : null,
                      onTap: () {
                        Get.back();
                        o.onTap();
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    ),
    isScrollControlled: true,
  );
}

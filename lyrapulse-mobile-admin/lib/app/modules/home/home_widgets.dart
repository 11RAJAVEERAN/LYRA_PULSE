import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:get/get.dart';

class HomeColors {
  static const bg = Color(0xFFF3F5F9);
  static const blue = Color(0xFF0B88DE);
  static const orange = Color(0xFFE59A0B);
  static const purple = Color(0xFF8B5CF6);
  static const coral = Color(0xFFFF7468);
  static const label = Color(0xFF7C8794);
  static const text = Color(0xFF111B2B);
  static const soft = Color(0xFFF1F3F6);
}

class HomeCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const HomeCard(
      {super.key, required this.child, this.padding = const EdgeInsets.all(18)});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(22)),
        child: child,
      );
}

class SmallLabel extends StatelessWidget {
  final String text;
  const SmallLabel(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Text(text.toUpperCase(),
      style: GoogleFonts.inter(
          color: HomeColors.label,
          fontSize: 13,
          letterSpacing: 1.1,
          fontWeight: FontWeight.w500));
}

class StatBlock extends StatelessWidget {
  final int value;
  final String label;
  final Color color;
  const StatBlock(
      {super.key, required this.value, required this.label, required this.color});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$value',
              style: GoogleFonts.inter(
                  color: color, fontSize: 34, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(label,
              style: GoogleFonts.inter(color: HomeColors.label, fontSize: 15)),
        ],
      );
}

class RoundIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const RoundIconButton({super.key, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
              width: 56,
              height: 56,
              child: Icon(icon, color: HomeColors.text)),
        ),
      );
}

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
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                      color: iconBg, borderRadius: BorderRadius.circular(12)),
                  child: Icon(icon, color: iconColor, size: 22),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label.toUpperCase(),
                          style: GoogleFonts.inter(
                              color: HomeColors.label,
                              fontSize: 11.5,
                              letterSpacing: 1)),
                      Text(value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                              fontSize: 16, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
                const Icon(Icons.keyboard_arrow_down, color: HomeColors.label),
              ],
            ),
          ),
        ),
      );
}

// ---------------- Donut chart ----------------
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
        width: 130,
        height: 130,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
                size: const Size(130, 130),
                painter: _DonutPainter(values, colors)),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$centerValue',
                    style: GoogleFonts.inter(
                        color: centerColor,
                        fontSize: 30,
                        fontWeight: FontWeight.w800)),
                Text(centerLabel,
                    style: GoogleFonts.inter(
                        color: HomeColors.label, fontSize: 12.5)),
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
    const stroke = 16.0;
    final rect = Rect.fromLTWH(
        stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    final total = values.fold<int>(0, (a, b) => a + b);

    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = const Color(0xFFE9EDF2);

    if (total == 0) {
      canvas.drawArc(rect, 0, 2 * math.pi, false, base);
      return;
    }

    final nonZero = values.where((v) => v > 0).length;
    final gap = nonZero > 1 ? 0.22 : 0.0;
    var start = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      if (values[i] == 0) continue;
      final sweep = values[i] / total * 2 * math.pi;
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = nonZero > 1 ? StrokeCap.round : StrokeCap.butt
        ..color = colors[i];
      canvas.drawArc(rect, start + gap / 2, math.max(0.001, sweep - gap), false, p);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) =>
      old.values.toString() != values.toString();
}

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
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: selected ? HomeColors.soft : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
              const SizedBox(width: 10),
              Expanded(
                  child: Text(label,
                      style: GoogleFonts.inter(
                          fontSize: 15,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500))),
              Text('$count',
                  style: GoogleFonts.inter(
                      fontSize: 16, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      );
}

// ---------------- Person tile ----------------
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
    Color(0xFFA64D96),
    Color(0xFF3B82F6),
    Color(0xFF10B981),
    Color(0xFFF97316),
    Color(0xFF6366F1),
    Color(0xFFEF4444),
  ];

  static String initials(String n) {
    final p = n.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();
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
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: c,
                child: Text(initials(name),
                    style: GoogleFonts.inter(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 18)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                            fontSize: 16, fontWeight: FontWeight.w700)),
                    if (code.isNotEmpty)
                      Text('ID: $code',
                          style: GoogleFonts.inter(
                              color: HomeColors.label, fontSize: 14)),
                    if (subtitle.isNotEmpty)
                      Text(subtitle,
                          style: GoogleFonts.inter(
                              color: HomeColors.label, fontSize: 14)),
                  ],
                ),
              ),
              if (worked.isNotEmpty) ...[
                const SizedBox(width: 8),
                const Icon(Icons.timer_outlined,
                    size: 18, color: HomeColors.label),
                const SizedBox(width: 4),
                Text(worked,
                    style: GoogleFonts.inter(
                        fontSize: 15, fontWeight: FontWeight.w700)),
                if (late) ...[
                  const SizedBox(width: 4),
                  const Icon(Icons.warning_amber_rounded,
                      size: 18, color: HomeColors.orange),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------- Option bottom sheet ----------------
class SheetOption {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  SheetOption(this.label, this.selected, this.onTap);
}

void showOptionSheet(String title, List<SheetOption> options) {
  Get.bottomSheet(
    Container(
      constraints: BoxConstraints(maxHeight: Get.height * 0.6),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 16),
            Text(title,
                style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final o in options)
                    ListTile(
                      title: Text(o.label,
                          style: GoogleFonts.inter(
                              fontWeight:
                                  o.selected ? FontWeight.w800 : FontWeight.w500,
                              color: o.selected
                                  ? HomeColors.blue
                                  : HomeColors.text)),
                      trailing: o.selected
                          ? const Icon(Icons.check, color: HomeColors.blue)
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

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(text,
                style: GoogleFonts.inter(
                    fontSize: 16, fontWeight: FontWeight.w700)),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const InfoRow(this.label, this.value, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
              flex: 4,
              child: Text(label,
                  style: GoogleFonts.inter(color: AppColors.muted, fontSize: 13))),
          Expanded(
              flex: 6,
              child: Text(value,
                  textAlign: TextAlign.right,
                  style: GoogleFonts.inter(fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }
}

class InfoCard extends StatelessWidget {
  final List<MapEntry<String, String>> rows;
  const InfoCard({super.key, required this.rows});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              InfoRow(rows[i].key, rows[i].value),
              if (i != rows.length - 1) const Divider(),
            ],
          ],
        ),
      ),
    );
  }
}

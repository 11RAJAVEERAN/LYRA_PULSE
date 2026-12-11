import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';
import '../utils/helpers.dart';
import 'details_sheet.dart';
import 'status_chip.dart';

/// Branches / Shifts / Departments / Designations - ellathukum oru style tile.
class MasterTile extends StatelessWidget {
  final Map<String, dynamic> item;
  final IconData icon;
  final String subtitle;
  const MasterTile(
      {super.key, required this.item, required this.icon, this.subtitle = ''});

  @override
  Widget build(BuildContext context) {
    final title = textOf(pick(item, ['name', 'title', 'code'], 'ID ${item['id']}'));
    String? status;
    if (item['status'] != null) {
      status = '${item['status']}';
    } else if (item['is_active'] is bool) {
      status = item['is_active'] ? 'Active' : 'Inactive';
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showDetailsSheet(title, item),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, color: AppColors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: GoogleFonts.inter(
                            fontWeight: FontWeight.w700, fontSize: 15)),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                              color: AppColors.muted, fontSize: 13)),
                    ],
                  ],
                ),
              ),
              if (status != null) StatusChip(status),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import 'soft_surface.dart';

class FamilyProtectionCriterion {
  final String title;
  final String subtitle;
  final int earnedPoints;
  final int maxPoints;
  final bool isCompleted;

  const FamilyProtectionCriterion({
    required this.title,
    required this.subtitle,
    required this.earnedPoints,
    required this.maxPoints,
    required this.isCompleted,
  });
}

class FamilyProtectionReport {
  final int percent;
  final String summary;
  final List<FamilyProtectionCriterion> criteria;

  const FamilyProtectionReport({
    required this.percent,
    required this.summary,
    required this.criteria,
  });
}

class FamilyProtectionCard extends StatelessWidget {
  final FamilyProtectionReport report;
  final VoidCallback? onTap;
  final String role;
  final String gender;

  const FamilyProtectionCard({
    super.key,
    required this.report,
    this.onTap,
    this.role = 'parent',
    this.gender = 'boy',
  });

  Color get _shieldColor {
    if (report.percent >= 80) return AppTheme.successColor;
    if (report.percent >= 50) return AppTheme.warningColor;
    return AppTheme.errorColor;
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context, role: role, gender: gender);
    final shieldColor = _shieldColor;
    final clampedPercent = report.percent.clamp(0, 100);

    return SoftSurface(
      radius: 20,
      padding: const EdgeInsets.all(14),
      role: role,
      gender: gender,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Защита семьи',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: soft.textPrimary,
                ),
              ),
              Text(
                '$clampedPercent%',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: shieldColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: shieldColor.withValues(alpha: soft.isDark ? 0.2 : 0.12),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: shieldColor.withValues(alpha: 0.45),
                  ),
                ),
                child: Icon(
                  Icons.shield_rounded,
                  size: 28,
                  color: shieldColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SoftInsetBox(
                      radius: 10,
                      padding: EdgeInsets.zero,
                      showInsetShadow: false,
                      role: role,
                      gender: gender,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: LinearProgressIndicator(
                          value: clampedPercent / 100.0,
                          minHeight: 8,
                          backgroundColor: Colors.transparent,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(shieldColor),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            report.summary,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: soft.textSecondary,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 16,
                          color: soft.textSecondary,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
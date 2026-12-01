import 'package:material_ui/material_ui.dart';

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

  const FamilyProtectionCard({
    super.key,
    required this.report,
    this.onTap,
  });

  Color get _shieldColor {
    if (report.percent >= 80) return Colors.green.shade600;
    if (report.percent >= 50) return Colors.orange.shade700;
    return Colors.redAccent;
  }

  @override
  Widget build(BuildContext context) {
    final shieldColor = _shieldColor;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Card(
        elevation: 4,
        color: Colors.white.withValues(alpha: 0.9),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Защита семьи',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  Text(
                    '${report.percent}%',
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
                      color: shieldColor.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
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
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: report.percent / 100.0,
                            minHeight: 8,
                            backgroundColor: Colors.grey.shade300,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(shieldColor),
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
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.black54,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 16,
                              color: Colors.black45,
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
        ),
      ),
    );
  }
}
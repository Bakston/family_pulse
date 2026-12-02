import 'package:material_ui/material_ui.dart';

import '../../child/screens/child_analytics_screen.dart';

class ChildDeviceStatsCard extends StatelessWidget {
  final bool isOnline;
  final String lastResponseText;
  final String protectionStatus;
  final String? childId;
  final String? childName;
  final VoidCallback? onTap;
  final VoidCallback? onOpenAnalytics;
  final String analyticsButtonLabel;

  const ChildDeviceStatsCard({
    super.key,
    required this.isOnline,
    required this.lastResponseText,
    this.protectionStatus = 'Активны',
    this.childId,
    this.childName,
    this.onTap,
    this.onOpenAnalytics,
    this.analyticsButtonLabel = 'Аналитика и отчёты',
  });

  void _handleAnalyticsTap(BuildContext context) {
    if (onOpenAnalytics != null) {
      onOpenAnalytics!();
      return;
    }

    final resolvedChildId = childId?.trim() ?? '';
    if (resolvedChildId.isNotEmpty) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ChildAnalyticsScreen(
            childId: resolvedChildId,
            childName: childName?.trim() ?? '',
          ),
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Не указан идентификатор профиля для аналитики'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 4,
      color: Colors.white.withValues(alpha: 0.92),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Статистика устройства',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const Divider(),
                _DeviceStatRow(
                  icon: Icons.wifi_tethering_rounded,
                  color:
                      isOnline ? Colors.green.shade600 : Colors.orange.shade700,
                  title: 'Статус связи',
                  value: isOnline ? 'В сети' : 'Ожидание сигнала',
                ),
                const SizedBox(height: 10),
                _DeviceStatRow(
                  icon: Icons.shield_outlined,
                  color: Colors.blue.shade700,
                  title: 'Защита и контроль',
                  value: protectionStatus,
                ),
                const SizedBox(height: 10),
                _DeviceStatRow(
                  icon: Icons.update_rounded,
                  color: Colors.blueGrey.shade600,
                  title: 'Последний отклик',
                  value: lastResponseText,
                ),
                const SizedBox(height: 12),
                const Divider(height: 1),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _handleAnalyticsTap(context),
                    icon: const Icon(Icons.insights_rounded, size: 18),
                    label: Text(
                      analyticsButtonLabel,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.blue.shade700,
                      side: BorderSide(color: Colors.blue.shade200),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DeviceStatRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String value;

  const _DeviceStatRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14,
              color: Colors.black87,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
        ),
      ],
    );
  }
}
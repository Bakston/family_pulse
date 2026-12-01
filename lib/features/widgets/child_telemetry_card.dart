import 'package:material_ui/material_ui.dart';

class ChildTelemetryCard extends StatelessWidget {
  final int batteryLevel;
  final bool isCharging;
  final double speedKmh;
  final double accuracyMeters;

  const ChildTelemetryCard({
    super.key,
    required this.batteryLevel,
    this.isCharging = false,
    required this.speedKmh,
    required this.accuracyMeters,
  });

  @override
  Widget build(BuildContext context) {
    final bool isLowBattery = !isCharging && batteryLevel <= 20;
    final Color batteryColor = isCharging
        ? Colors.green.shade700
        : (isLowBattery ? Colors.red.shade600 : Colors.green.shade600);

    final IconData batteryIcon = isCharging
        ? Icons.battery_charging_full_rounded
        : (isLowBattery
              ? Icons.battery_alert_rounded
              : Icons.battery_full_rounded);

    final String batteryValue =
        '${batteryLevel.clamp(0, 100)}%${isCharging ? ' ⚡' : ''}';
    final String speedValue = '${speedKmh.toStringAsFixed(1)} км/ч';
    final String accuracyValue =
        accuracyMeters > 0 ? '${accuracyMeters.toStringAsFixed(0)} м' : '—';

    return Card(
      elevation: 4,
      color: Colors.white.withValues(alpha: 0.9),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        child: Row(
          children: [
            Expanded(
              child: _TelemetryMetricTile(
                icon: batteryIcon,
                iconColor: batteryColor,
                label: 'Заряд',
                value: batteryValue,
              ),
            ),
            Container(
              width: 1,
              height: 36,
              color: Colors.black.withValues(alpha: 0.08),
            ),
            Expanded(
              child: _TelemetryMetricTile(
                icon: Icons.speed_rounded,
                iconColor: Colors.blue.shade700,
                label: 'Скорость',
                value: speedValue,
              ),
            ),
            Container(
              width: 1,
              height: 36,
              color: Colors.black.withValues(alpha: 0.08),
            ),
            Expanded(
              child: _TelemetryMetricTile(
                icon: Icons.gps_fixed_rounded,
                iconColor: Colors.indigo.shade600,
                label: 'Точность',
                value: accuracyValue,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TelemetryMetricTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;

  const _TelemetryMetricTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: iconColor, size: 24),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        Text(
          label,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 11,
            color: Colors.black54,
          ),
        ),
      ],
    );
  }
}
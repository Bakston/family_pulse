import 'package:material_ui/material_ui.dart';

import '../../child/screens/child_analytics_screen.dart';
import 'folder_card_shell.dart';

class ChildDeviceStatsCard extends StatefulWidget {
  final bool isOnline;
  final String lastResponseText;
  final String protectionStatus;
  final bool isProtectionActive;
  final int? batteryLevel;
  final bool isCharging;
  final Future<void> Function()? onForceRefresh;
  final String? childId;
  final String? childName;
  final VoidCallback? onTap;
  final VoidCallback? onOpenAnalytics;
  final String analyticsButtonLabel;
  final bool initiallyExpanded;
  final bool initiallyLocked;
  final ValueChanged<bool>? onLockChanged;
  final GlobalKey<FolderCardShellState>? shellKey;

  const ChildDeviceStatsCard({
    super.key,
    required this.isOnline,
    required this.lastResponseText,
    this.protectionStatus = 'Активны',
    this.isProtectionActive = true,
    this.batteryLevel,
    this.isCharging = false,
    this.onForceRefresh,
    this.childId,
    this.childName,
    this.onTap,
    this.onOpenAnalytics,
    this.analyticsButtonLabel = 'Аналитика и отчёты',
    this.initiallyExpanded = false,
    this.initiallyLocked = false,
    this.onLockChanged,
    this.shellKey,
  });

  @override
  State<ChildDeviceStatsCard> createState() => _ChildDeviceStatsCardState();
}

class _ChildDeviceStatsCardState extends State<ChildDeviceStatsCard>
    with SingleTickerProviderStateMixin {
  static const double _dividerToCutoutGap = 14.0;
  static const double _cutoutRadius = 24.0;

  static const Color _buttonSurface = Color(0xFFF9FAFB);
  static const Color _buttonBorder = Color(0xFFE5E7EB);
  static const Color _textPrimary = Color(0xFF1F2937);

  late final AnimationController _spinController;
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void dispose() {
    _spinController.dispose();
    super.dispose();
  }

  void setLocked(bool value, {bool notify = true}) {
    widget.shellKey?.currentState?.setLocked(value, notify: notify);
  }

  Future<void> _handleRefreshTap() async {
    if (widget.onForceRefresh == null || _isRefreshing) return;
    setState(() => _isRefreshing = true);
    _spinController.repeat();
    try {
      await widget.onForceRefresh!();
    } finally {
      await Future.delayed(const Duration(seconds: 2));
      if (mounted) {
        _spinController.stop();
        _spinController.reset();
        setState(() => _isRefreshing = false);
      }
    }
  }

  void _handleAnalyticsPressed(BuildContext context) {
    if (widget.onOpenAnalytics != null) {
      widget.onOpenAnalytics!();
      return;
    }

    final resolvedChildId = widget.childId?.trim() ?? '';
    if (resolvedChildId.isNotEmpty) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ChildAnalyticsScreen(
            childId: resolvedChildId,
            childName: widget.childName?.trim() ?? '',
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

  Widget _buildHeader() {
    return const Padding(
      padding: EdgeInsets.fromLTRB(18, 14, 18, 8),
      child: Text(
        'Статистика устройства',
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: _textPrimary,
        ),
      ),
    );
  }

  Widget _buildBody() {
    final onlineLabel = widget.isOnline ? 'В сети' : 'Ожидание сигнала';
    final onlineColor =
        widget.isOnline ? const Color(0xFF1E8E3E) : const Color(0xFFDC2626);
    final protectionColor = widget.isProtectionActive
        ? const Color(0xFF1682D4)
        : const Color(0xFF64748B);

    final int? battery = widget.batteryLevel;
    final bool isLowBattery =
        battery != null && !widget.isCharging && battery <= 20;
    final Color batteryColor = widget.isCharging
        ? const Color(0xFF1E8E3E)
        : (isLowBattery ? const Color(0xFFDC2626) : const Color(0xFF16A34A));
    final IconData batteryIcon = widget.isCharging
        ? Icons.battery_charging_full_rounded
        : (isLowBattery
            ? Icons.battery_alert_rounded
            : Icons.battery_full_rounded);
    final String batteryLabel = battery != null
        ? '${battery.clamp(0, 100)}%${widget.isCharging ? ' ⚡' : ''}'
        : '—';

    final refreshIcon = widget.onForceRefresh != null
        ? RotationTransition(
            turns: _spinController,
            child: const Icon(
              Icons.history_rounded,
              size: 32,
              color: Color(0xFF334155),
            ),
          )
        : const Icon(
            Icons.history_rounded,
            size: 32,
            color: Color(0xFF475569),
          );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            8,
            12,
            8,
            _dividerToCutoutGap,
          ),
          child: Row(
            children: [
              Expanded(
                child: _MetricColumn(
                  icon: Icon(
                    Icons.wifi_tethering_rounded,
                    size: 32,
                    color: onlineColor,
                  ),
                  label: onlineLabel,
                ),
              ),
              Expanded(
                child: _MetricColumn(
                  icon: Icon(
                    Icons.shield_outlined,
                    size: 32,
                    color: protectionColor,
                  ),
                  label: widget.protectionStatus,
                ),
              ),
              Expanded(
                child: _MetricColumn(
                  icon: Icon(
                    batteryIcon,
                    size: 32,
                    color: batteryColor,
                  ),
                  label: batteryLabel,
                ),
              ),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: _isRefreshing ? null : _handleRefreshTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: _MetricColumn(
                      icon: refreshIcon,
                      label: _isRefreshing
                          ? 'Обновление...'
                          : widget.lastResponseText,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: _cutoutRadius + _dividerToCutoutGap),
      ],
    );
  }

  Widget _buildNav(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        onPressed: () => _handleAnalyticsPressed(context),
        style: OutlinedButton.styleFrom(
          backgroundColor: _buttonSurface,
          padding: const EdgeInsets.symmetric(vertical: 12),
          side: const BorderSide(
            color: _buttonBorder,
            width: 1.2,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          foregroundColor: _textPrimary,
        ),
        child: Text(
          widget.analyticsButtonLabel,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FolderCardShell(
      key: widget.shellKey,
      initiallyExpanded: widget.initiallyExpanded,
      initiallyLocked: widget.initiallyLocked,
      onLockChanged: widget.onLockChanged,
      onHeaderTap: widget.onTap,
      cutoutRadius: _cutoutRadius,
      navTopPadding: 10.0,
      navBottomPadding: 4.0,
      handleHeight: 32.0,
      header: _buildHeader(),
      body: _buildBody(),
      nav: _buildNav(context),
    );
  }
}

class _MetricColumn extends StatelessWidget {
  final Widget icon;
  final String label;

  const _MetricColumn({
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        icon,
        const SizedBox(height: 6),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1F2937),
          ),
        ),
      ],
    );
  }
}
import 'package:material_ui/material_ui.dart';

import '../../child/screens/child_analytics_screen.dart';

class ChildDeviceStatsCard extends StatefulWidget {
  final bool isOnline;
  final String lastResponseText;
  final String protectionStatus;
  final String? childId;
  final String? childName;
  final VoidCallback? onTap;
  final VoidCallback? onOpenAnalytics;
  final String analyticsButtonLabel;
  final bool initiallyExpanded;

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
    this.initiallyExpanded = false,
  });

  @override
  State<ChildDeviceStatsCard> createState() => _ChildDeviceStatsCardState();
}

class _ChildDeviceStatsCardState extends State<ChildDeviceStatsCard> {
  late bool _isExpanded;
  double _dragDelta = 0.0;

  @override
  void initState() {
    super.initState();
    _isExpanded = widget.initiallyExpanded;
  }

  void _setExpanded(bool value) {
    if (_isExpanded == value) return;
    setState(() => _isExpanded = value);
  }

  void _toggleExpanded() {
    setState(() => _isExpanded = !_isExpanded);
    widget.onTap?.call();
  }

  void _handleVerticalDragUpdate(DragUpdateDetails details) {
    _dragDelta += details.delta.dy;
    if (!_isExpanded && _dragDelta > 16) {
      _dragDelta = 0.0;
      _setExpanded(true);
    } else if (_isExpanded && _dragDelta < -16) {
      _dragDelta = 0.0;
      _setExpanded(false);
    }
  }

  void _handleVerticalDragEnd(DragEndDetails details) {
    final vy = details.primaryVelocity ?? 0.0;
    if (vy > 160) {
      _setExpanded(true);
    } else if (vy < -160) {
      _setExpanded(false);
    }
    _dragDelta = 0.0;
  }

  void _handleAnalyticsTap(BuildContext context) {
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

  @override
  Widget build(BuildContext context) {
    final topSurface = Colors.white.withValues(alpha: 0.92);
    final drawerSurface = Colors.white.withValues(alpha: 0.88);
    final softBorder = Colors.blueGrey.withValues(alpha: 0.16);

    final onlineLabel = widget.isOnline ? 'В сети' : 'Не в сети';
    final onlineColor =
        widget.isOnline ? Colors.green.shade600 : Colors.orange.shade700;

    return GestureDetector(
      onVerticalDragUpdate: _handleVerticalDragUpdate,
      onVerticalDragEnd: _handleVerticalDragEnd,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Верхняя карточка с выемкой-язычком снизу по центру
          Stack(
            alignment: Alignment.bottomCenter,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  elevation: 4,
                  margin: EdgeInsets.zero,
                  color: topSurface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: _toggleExpanded,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Статистика устройства',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Divider(height: 1),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              _TopStatusItem(
                                icon: Icons.wifi_tethering_rounded,
                                color: onlineColor,
                                label: onlineLabel,
                              ),
                              _TopStatusItem(
                                icon: Icons.shield_outlined,
                                color: Colors.blue.shade700,
                                label: widget.protectionStatus,
                              ),
                              _TopStatusItem(
                                icon: Icons.update_rounded,
                                color: Colors.blueGrey.shade600,
                                label: widget.lastResponseText,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          const Divider(height: 1),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              _CenterNotchChevron(
                surfaceColor: topSurface,
                borderColor: softBorder,
                isExpanded: _isExpanded,
                onTap: _toggleExpanded,
              ),
            ],
          ),

          // Лёгкий «просвет» нижней панели в свёрнутом состоянии (как на левом скетче)
          if (!_isExpanded)
            GestureDetector(
              onTap: () => _setExpanded(true),
              child: Container(
                height: 7,
                margin: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: drawerSurface,
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(14),
                  ),
                  border: Border.all(color: softBorder),
                ),
              ),
            ),

          // Выдвижная нижняя панель (раскрывается тапом или свайпом вниз)
          AnimatedSize(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: !_isExpanded
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Card(
                      elevation: 3,
                      margin: EdgeInsets.zero,
                      color: drawerSurface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: BorderSide(color: softBorder),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: () => _handleAnalyticsTap(context),
                                icon: const Icon(Icons.insights_rounded, size: 18),
                                label: Text(
                                  widget.analyticsButtonLabel,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.blue.shade700,
                                  backgroundColor:
                                      Colors.white.withValues(alpha: 0.7),
                                  side: BorderSide(color: Colors.blue.shade200),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () => _setExpanded(false),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 2,
                                ),
                                child: Icon(
                                  Icons.keyboard_arrow_up_rounded,
                                  size: 22,
                                  color: Colors.black87,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _CenterNotchChevron extends StatelessWidget {
  final Color surfaceColor;
  final Color borderColor;
  final bool isExpanded;
  final VoidCallback onTap;

  const _CenterNotchChevron({
    required this.surfaceColor,
    required this.borderColor,
    required this.isExpanded,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 56,
        height: 24,
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(16),
            bottom: Radius.circular(12),
          ),
          border: Border.all(color: borderColor),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Icon(
          isExpanded
              ? Icons.keyboard_arrow_up_rounded
              : Icons.keyboard_arrow_down_rounded,
          size: 20,
          color: Colors.black87,
        ),
      ),
    );
  }
}

class _TopStatusItem extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;

  const _TopStatusItem({
    required this.icon,
    required this.color,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
        ],
      ),
    );
  }
}
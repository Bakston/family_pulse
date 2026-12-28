import 'package:material_ui/material_ui.dart';

import '../../core/services/app_control_service.dart';
import 'folder_card_shell.dart';

class ChildScreenTimeCard extends StatefulWidget {
  final String childName;
  final Map<dynamic, dynamic> childData;
  final VoidCallback onConfigurePressed;
  final bool initiallyExpanded;

  /// Простая панель без «папки» — для нижнего листа.
  final bool flat;
  final bool initiallyLocked;
  final ValueChanged<bool>? onLockChanged;
  final GlobalKey<FolderCardShellState>? shellKey;

  const ChildScreenTimeCard({
    super.key,
    required this.childName,
    required this.childData,
    required this.onConfigurePressed,
    this.initiallyExpanded = false,
    this.flat = false,
    this.initiallyLocked = false,
    this.onLockChanged,
    this.shellKey,
  });

  @override
  State<ChildScreenTimeCard> createState() => _ChildScreenTimeCardState();
}

class _ChildScreenTimeCardState extends State<ChildScreenTimeCard> {
  static const double _cutoutRadius = 24.0;
  static const double _dividerToCutoutGap = 14.0;

  static const Color _buttonSurface = Color(0xFFF9FAFB);
  static const Color _buttonBorder = Color(0xFFE5E7EB);
  static const Color _textPrimary = Color(0xFF1F2937);

  static const List<Color> _paletteColors = [
    Colors.deepPurple,
    Colors.blue,
    Colors.green,
    Colors.orange,
    Colors.teal,
    Colors.pink,
    Colors.indigo,
  ];

  void setLocked(bool value, {bool notify = true}) {
    widget.shellKey?.currentState?.setLocked(value, notify: notify);
  }

  String _formatDurationRu(int minutes) {
    if (minutes <= 0) return '0 мин';
    if (minutes < 60) return '$minutes мин';
    final hours = minutes / 60.0;
    return '${hours.toStringAsFixed(1).replaceAll('.', ',')} ч';
  }

  String _todayKey(DateTime now) {
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '${now.year}-$m-$d';
  }

  String _formatClock(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$h:$min';
  }

  DateTime? _parseToDateTime(dynamic raw) {
    if (raw == null) return null;
    if (raw is int) {
      return DateTime.fromMillisecondsSinceEpoch(
        raw < 10000000000 ? raw * 1000 : raw,
      );
    }
    if (raw is num) {
      final v = raw.toInt();
      return DateTime.fromMillisecondsSinceEpoch(
        v < 10000000000 ? v * 1000 : v,
      );
    }
    final str = raw.toString().trim();
    if (str.isEmpty) return null;
    final asInt = int.tryParse(str);
    if (asInt != null) {
      return DateTime.fromMillisecondsSinceEpoch(
        asInt < 10000000000 ? asInt * 1000 : asInt,
      );
    }
    if (RegExp(r'^\d{1,2}:\d{2}(:\d{2})?$').hasMatch(str)) {
      final parts = str.split(':').map(int.parse).toList();
      final now = DateTime.now();
      return DateTime(
        now.year,
        now.month,
        now.day,
        parts[0],
        parts[1],
        parts.length > 2 ? parts[2] : 0,
      );
    }
    return DateTime.tryParse(str)?.toLocal();
  }

  List _extractTodayLaunches({
    required String packageKey,
    required Map<dynamic, dynamic> appMap,
  }) {
    final now = DateTime.now();
    final todayStr = _todayKey(now);
    final rawCandidates = <dynamic>[];

    void collectFrom(dynamic source) {
      if (source is List<dynamic>) {
        rawCandidates.addAll(source);
      } else if (source is Map) {
        rawCandidates.addAll(source.values);
      }
    }

    collectFrom(appMap['launchTimes']);
    collectFrom(appMap['launches']);
    collectFrom(appMap['sessions']);

    if (widget.childData['screenTimeLogs'] is Map) {
      final logsByDate = Map<dynamic, dynamic>.from(
        widget.childData['screenTimeLogs'] as Map,
      );
      final dayNode = logsByDate[todayStr];
      if (dayNode is Map) {
        final dayMap = Map<dynamic, dynamic>.from(dayNode);
        collectFrom(dayMap[packageKey]);
      }
    }

    final result = [];

    for (final entry in rawCandidates) {
      if (entry == null) continue;

      if (entry is Map) {
        final m = Map<dynamic, dynamic>.from(entry);
        final startDt = _parseToDateTime(
          m['startAt'] ?? m['startedAt'] ?? m['timestamp'] ?? m['time'],
        );
        if (startDt == null) continue;
        if (startDt.year != now.year ||
            startDt.month != now.month ||
            startDt.day != now.day) {
          continue;
        }
        final endDt = _parseToDateTime(m['endAt'] ?? m['endedAt']);
        final durMin = int.tryParse(m['durationMinutes']?.toString() ?? '') ??
            (endDt != null && endDt.isAfter(startDt)
                ? endDt.difference(startDt).inMinutes
                : null);

        result.add({
          'start': startDt,
          'end': endDt,
          'durationMinutes': durMin,
        });
      } else {
        final dt = _parseToDateTime(entry);
        if (dt == null) continue;
        if (dt.year != now.year || dt.month != now.month || dt.day != now.day) {
          continue;
        }
        result.add({
          'start': dt,
          'end': null,
          'durationMinutes': null,
        });
      }
    }

    result.sort(
      (a, b) => (b['start'] as DateTime).compareTo(a['start'] as DateTime),
    );
    return result;
  }

  void _openAppLaunchesSheet(
    BuildContext context,
    Map<String, dynamic> appItem,
  ) {
    final launches = (appItem['launches'] as List?) ?? const [];
    final appName = appItem['appName'] as String;
    final category = appItem['category'] as String;
    final totalMins = appItem['minutes'] as int;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => DraggableScrollableSheet(
        initialChildSize: 0.55,
        minChildSize: 0.35,
        maxChildSize: 0.85,
        expand: false,
        builder: (context, scrollController) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  appName,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$category • За сегодня: ${_formatDurationRu(totalMins)}',
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const Divider(height: 20),
                Expanded(
                  child: launches.isEmpty
                      ? const Center(
                          child: Text(
                            'Тайминг запусков за сегодня пока не зафиксирован.\n'
                            'Добавьте запись времени запуска при открытии приложения на устройстве ребёнка.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.black54,
                              height: 1.4,
                            ),
                          ),
                        )
                      : ListView.separated(
                          controller: scrollController,
                          itemCount: launches.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, idx) {
                            final launch = launches[idx];
                            final start = launch['start'] as DateTime;
                            final end = launch['end'] as DateTime?;
                            final dur = launch['durationMinutes'] as int?;

                            final timeLabel = end != null
                                ? '${_formatClock(start)} — ${_formatClock(end)}'
                                : 'Запуск в ${_formatClock(start)}';

                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                Icons.schedule_rounded,
                                color: Colors.indigo.shade600,
                                size: 20,
                              ),
                              title: Text(
                                timeLabel,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14.5,
                                  color: Colors.black87,
                                ),
                              ),
                              trailing: dur != null && dur > 0
                                  ? Text(
                                      _formatDurationRu(dur),
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                        color: Colors.blue.shade700,
                                      ),
                                    )
                                  : null,
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openDetailsSheet(BuildContext context, List<dynamic> rawCategories) {
    final categories = rawCategories
        .whereType()
        .map((c) => Map<String, dynamic>.from(c))
        .toList();
    final titleById = <String, String>{};
    for (final c in categories) {
      titleById[c['id'].toString()] = c['title'].toString();
    }

    final List appsList = [];
    if (widget.childData['installedApps'] is Map) {
      final appsMap = Map<dynamic, dynamic>.from(
        widget.childData['installedApps'] as Map,
      );
      appsMap.forEach((key, val) {
        final keyStr = key.toString();
        if (keyStr.startsWith('_') || val is! Map) return;
        final appMap = Map<dynamic, dynamic>.from(val);
        final mins =
            int.tryParse(appMap['timeSpentMinutes']?.toString() ?? '0') ?? 0;
        if (mins > 0) {
          final rawCat = appMap['category']?.toString() ?? 'other';
          appsList.add({
            'packageKey': keyStr,
            'appName': appMap['appName']?.toString() ?? 'Приложение',
            'category': titleById[rawCat] ?? 'Прочее',
            'minutes': mins,
            'launches': _extractTodayLaunches(
              packageKey: keyStr,
              appMap: appMap,
            ),
          });
        }
      });
    }

    appsList.sort(
      (a, b) => (b['minutes'] as int).compareTo(a['minutes'] as int),
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => DraggableScrollableSheet(
        initialChildSize: 0.65,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, scrollController) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Экранное время: ${widget.childName}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Нажмите на приложение, чтобы посмотреть тайминг запусков за сегодня',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const Divider(height: 20),
                Expanded(
                  child: appsList.isEmpty
                      ? const Center(
                          child: Text(
                            'Сегодня приложения ещё не использовались',
                            style: TextStyle(color: Colors.black54),
                          ),
                        )
                      : ListView.separated(
                          controller: scrollController,
                          itemCount: appsList.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, idx) {
                            final item = appsList[idx];
                            final mins = item['minutes'] as int;
                            final launches = item['launches'] as List;

                            return Material(
                              type: MaterialType.transparency,
                              child: InkWell(
                                onTap: () => _openAppLaunchesSheet(context, item),
                                child: ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(
                                    item['appName'] as String,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 15,
                                      color: Colors.black87,
                                    ),
                                  ),
                                  subtitle: Text(
                                    launches.isNotEmpty
                                        ? '${item['category']} • Запусков: ${launches.length}'
                                        : item['category'] as String,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Colors.black54,
                                    ),
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        _formatDurationRu(mins),
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                          color: Colors.blue.shade700,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      const Icon(
                                        Icons.chevron_right_rounded,
                                        size: 18,
                                        color: Colors.black45,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return const Padding(
      padding: EdgeInsets.fromLTRB(18, 14, 18, 8),
      child: Text(
        'Экранное время сегодня',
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

  Widget _buildBody(
    String totalLabel,
    List<dynamic> categories,
    Map<String, int> catStats,
    int totalMins,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            14,
            12,
            14,
            _dividerToCutoutGap,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 96,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 36,
                      color: Colors.indigo.shade600,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      totalLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(categories.length, (idx) {
                    final cat = categories[idx];
                    final catId = cat['id'].toString();
                    final catTitle = cat['title'].toString();
                    final mins = catStats[catId] ?? 0;
                    final color = _paletteColors[idx % _paletteColors.length];
                    final double ratio = totalMins > 0
                        ? (mins / totalMins).clamp(0.0, 1.0)
                        : 0.0;

                    return Padding(
                      padding: EdgeInsets.only(
                        bottom: idx == categories.length - 1 ? 0 : 7,
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 62,
                            child: Text(
                              catTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: _textPrimary,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 44,
                            child: Text(
                              _formatDurationRu(mins),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: Colors.black54,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: ratio,
                                minHeight: 7,
                                backgroundColor: const Color(0xFFE8CE96)
                                    .withValues(alpha: 0.45),
                                valueColor:
                                    AlwaysStoppedAnimation<Color>(color),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: _cutoutRadius + _dividerToCutoutGap),
      ],
    );
  }

  Widget _buildFlat(
    BuildContext context,
    String totalLabel,
    List<dynamic> categories,
    Map<String, int> catStats,
    int totalMins,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Экранное время сегодня',
          style: Theme.of(context)
              .textTheme
              .titleLarge
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFFBF5EA),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                totalLabel,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: _textPrimary,
                ),
              ),
              for (var i = 0; i < categories.length; i++) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        categories[i]['title'].toString(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          color: _textPrimary,
                        ),
                      ),
                    ),
                    Text(
                      _formatDurationRu(
                        catStats[categories[i]['id'].toString()] ?? 0,
                      ),
                      style: const TextStyle(
                        fontSize: 13,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: totalMins > 0
                        ? ((catStats[categories[i]['id'].toString()] ?? 0) /
                                totalMins)
                            .clamp(0.0, 1.0)
                        : 0.0,
                    minHeight: 8,
                    backgroundColor: _buttonBorder,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      _paletteColors[i % _paletteColors.length],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        _buildNav(context, categories),
      ],
    );
  }

  Widget _buildNav(BuildContext context, List<dynamic> categories) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        OutlinedButton.icon(
          onPressed: () => _openDetailsSheet(context, categories),
          icon: const Icon(Icons.bar_chart_rounded, size: 18),
          label: const Text('Подробнее'),
          style: OutlinedButton.styleFrom(
            backgroundColor: _buttonSurface,
            padding: const EdgeInsets.symmetric(vertical: 11),
            side: const BorderSide(color: _buttonBorder, width: 1.2),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            foregroundColor: _textPrimary,
          ),
        ),
        if (!widget.flat) const SizedBox(height: 8),
        if (!widget.flat)
          OutlinedButton.icon(
          onPressed: widget.onConfigurePressed,
          icon: const Icon(Icons.phonelink_lock_rounded, size: 18),
          label: const Text('Настроить экранное время'),
          style: OutlinedButton.styleFrom(
            backgroundColor: _buttonSurface,
            padding: const EdgeInsets.symmetric(vertical: 11),
            side: const BorderSide(color: _buttonBorder, width: 1.2),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            foregroundColor: _textPrimary,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final categories = AppControlService.getOrderedCategories(widget.childData);
    final rawStats =
        AppControlService.calculateCategoryMinutes(widget.childData);
    final catStats = <String, int>{
      for (final entry in rawStats.entries)
        entry.key.toString(): int.tryParse(entry.value.toString()) ?? 0,
    };
    final totalMins = catStats['total'] ?? 0;
    final totalLabel = AppControlService.formatTotalDuration(totalMins);

    if (widget.flat) {
      return _buildFlat(context, totalLabel, categories, catStats, totalMins);
    }

    return FolderCardShell(
      key: widget.shellKey,
      initiallyExpanded: widget.initiallyExpanded,
      initiallyLocked: widget.initiallyLocked,
      onLockChanged: widget.onLockChanged,
      cutoutRadius: _cutoutRadius,
      navTopPadding: 10.0,
      navBottomPadding: 6.0,
      handleHeight: 34.0,
      header: _buildHeader(),
      body: _buildBody(totalLabel, categories, catStats, totalMins),
      nav: _buildNav(context, categories),
    );
  }
}
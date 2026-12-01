import 'package:material_ui/material_ui.dart';

import '../../core/services/app_control_service.dart';

class ChildScreenTimeCard extends StatelessWidget {
  final String childName;
  final Map<dynamic, dynamic> childData;
  final VoidCallback onConfigurePressed;

  const ChildScreenTimeCard({
    super.key,
    required this.childName,
    required this.childData,
    required this.onConfigurePressed,
  });

  static const List<Color> _paletteColors = [
    Colors.deepPurple,
    Colors.blue,
    Colors.green,
    Colors.orange,
    Colors.teal,
    Colors.pink,
    Colors.indigo,
  ];

  String _formatDurationRu(int minutes) {
    if (minutes <= 0) return '0 мин';
    if (minutes < 60) return '$minutes мин';
    final hours = minutes / 60.0;
    return '${hours.toStringAsFixed(1).replaceAll('.', ',')} ч';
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
    if (childData['installedApps'] is Map) {
      final appsMap = Map<dynamic, dynamic>.from(
        childData['installedApps'] as Map,
      );
      appsMap.forEach((key, val) {
        if (key.toString().startsWith('_') || val is! Map) return;
        final mins =
            int.tryParse(val['timeSpentMinutes']?.toString() ?? '0') ?? 0;
        if (mins > 0) {
          final rawCat = val['category']?.toString() ?? 'other';
          appsList.add({
            'appName': val['appName']?.toString() ?? 'Приложение',
            'category': titleById[rawCat] ?? 'Прочее',
            'minutes': mins,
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
                  'Экранное время: $childName',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Подробная статистика использования приложений за сегодня',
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
                            return Material(
                              type: MaterialType.transparency,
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
                                  item['category'] as String,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.black54,
                                  ),
                                ),
                                trailing: Text(
                                  _formatDurationRu(mins),
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: Colors.blue.shade700,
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

  @override
  Widget build(BuildContext context) {
    final categories = AppControlService.getOrderedCategories(childData);
    final catStats = AppControlService.calculateCategoryMinutes(childData);
    final totalMins = catStats['total'] ?? 0;

    return Card(
      elevation: 4,
      color: Colors.white.withValues(alpha: 0.92),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _openDetailsSheet(context, categories),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.bar_chart_rounded,
                          color: Colors.indigo,
                          size: 20,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Экранное время сегодня',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: Colors.black45,
                      size: 20,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ...List.generate(categories.length, (idx) {
                  final cat = categories[idx];
                  final catId = cat['id'].toString();
                  final catTitle = cat['title'].toString();
                  final mins = catStats[catId] ?? 0;
                  final color = _paletteColors[idx % _paletteColors.length];
                  final double ratio = totalMins > 0
                      ? (mins / totalMins).clamp(0.0, 1.0)
                      : 0.0;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 82,
                          child: Text(
                            catTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Colors.black87,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 52,
                          child: Text(
                            _formatDurationRu(mins),
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.black54,
                            ),
                          ),
                        ),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: ratio,
                              minHeight: 8,
                              backgroundColor: Colors.grey.shade200,
                              valueColor: AlwaysStoppedAnimation<Color>(color),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                const Divider(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Итого:',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    Text(
                      AppControlService.formatTotalDuration(totalMins),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue.shade700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.indigo.shade700,
                      side: BorderSide(color: Colors.indigo.shade200),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: onConfigurePressed,
                    icon: const Icon(Icons.phonelink_lock_rounded, size: 18),
                    label: const Text(
                      'Настроить экранное время',
                      style: TextStyle(fontWeight: FontWeight.w600),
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

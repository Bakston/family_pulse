import 'package:material_ui/material_ui.dart';
import 'package:firebase_database/firebase_database.dart';
import '../../core/app_theme.dart';
import '../../features/widgets/family_calendar_widget.dart';
import '../../features/widgets/soft_form.dart';
import '../../features/widgets/soft_surface.dart';

class ChildTasksHistoryScreen extends StatefulWidget {
  final String childId;
  final String childName;

  const ChildTasksHistoryScreen({
    super.key,
    required this.childId,
    required this.childName,
  });

  @override
  State<ChildTasksHistoryScreen> createState() =>
      _ChildTasksHistoryScreenState();
}

class _ChildTasksHistoryScreenState extends State<ChildTasksHistoryScreen> {
  String _filter = 'all'; // 'all', 'completed', 'failed', 'penalty'
  DateTime? _selectedDate;

  DatabaseReference get _historyRef =>
      FirebaseDatabase.instance.ref('children/${widget.childId}/taskHistory');

  String _formatDateTime(int millis) {
    if (millis <= 0) return 'Дата неизвестна';
    final dt = DateTime.fromMillisecondsSinceEpoch(millis);
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$d.$m.${dt.year} в $h:$min';
  }

  String _formatShortDate(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d.$m.${dt.year}';
  }

  Future<void> _pickFilterDate() async {
    final now = DateTime.now();
    final picked = await FamilyCalendarWidget.showPickerDialog(
      context: context,
      initialDate: _selectedDate ?? now,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now,
      title: 'Фильтр по дате',
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);

    return Scaffold(
      appBar: AppBar(
        title: Text('История: ${widget.childName}'),
        actions: [
          if (_selectedDate != null)
            IconButton(
              tooltip: 'Сбросить дату',
              icon: const Icon(Icons.filter_alt_off_rounded),
              onPressed: () => setState(() => _selectedDate = null),
            ),
          IconButton(
            tooltip: 'Выбрать дату в календаре',
            icon: Icon(
              Icons.calendar_month_rounded,
              color: _selectedDate != null ? soft.accent : null,
            ),
            onPressed: _pickFilterDate,
          ),
        ],
      ),
      body: Column(
        children: [
          // Фильтры
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: Row(
              children: [
                for (final filter in const [
                  ('all', 'Все'),
                  ('completed', 'Выполнено'),
                  ('failed', 'Не выполнено'),
                  ('penalty', 'Штрафы'),
                ]) ...[
                  SoftChoice(
                    label: filter.$2,
                    selected: _filter == filter.$1,
                    onTap: () => setState(() => _filter = filter.$1),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          if (_selectedDate != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'За дату: ${_formatShortDate(_selectedDate!)}',
                style: TextStyle(fontSize: 12, color: soft.textSecondary),
              ),
            ),
          Expanded(
            child: StreamBuilder<DatabaseEvent>(
              stream: _historyRef.onValue,
              builder: (context, snapshot) {
                final List<Map<String, dynamic>> items = [];

                if (snapshot.hasData &&
                    snapshot.data!.snapshot.value != null) {
                  final rawMap = Map<dynamic, dynamic>.from(
                    snapshot.data!.snapshot.value as Map,
                  );
                  rawMap.forEach((key, val) {
                    if (val is Map) {
                      final status = val['status']?.toString() ?? 'completed';
                      final int finishedAt = int.tryParse(
                            val['finishedAt']?.toString() ?? '0',
                          ) ??
                          0;

                      if (_selectedDate != null && finishedAt > 0) {
                        final dt = DateTime.fromMillisecondsSinceEpoch(finishedAt);
                        if (dt.year != _selectedDate!.year ||
                            dt.month != _selectedDate!.month ||
                            dt.day != _selectedDate!.day) {
                          return;
                        }
                      }

                      if (_filter == 'completed' && status != 'completed') {
                        return;
                      }
                      if (_filter == 'failed' &&
                          status != 'failed' &&
                          status != 'penalty') {
                        return;
                      }
                      if (_filter == 'penalty' && status != 'penalty') {
                        return;
                      }

                      items.add({
                        'key': key.toString(),
                        'title': val['title']?.toString() ?? 'Задание',
                        'points': int.tryParse(
                              val['points']?.toString() ?? '0',
                            ) ??
                            0,
                        'status': status,
                        'isGoal': val['isGoal'] == true,
                        'finishedAt': finishedAt,
                      });
                    }
                  });

                  items.sort(
                    (a, b) => (b['finishedAt'] as int)
                        .compareTo(a['finishedAt'] as int),
                  );
                }

                if (items.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        _selectedDate != null
                            ? 'За ${_formatShortDate(_selectedDate!)} записей не найдено'
                            : 'Записей в истории заданий пока нет',
                        style: TextStyle(color: soft.textSecondary),
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final status = item['status'] as String;
                    final isCompleted = status == 'completed';
                    final isPenalty = status == 'penalty';
                    final isGoal = item['isGoal'] == true;
                    final points = item['points'] as int;
                    final finishedAt = item['finishedAt'] as int;

                    final statusLabel = isCompleted
                        ? 'Выполнено'
                        : (isPenalty ? 'Штраф за пропуск' : 'Не выполнено');
                    final statusColor = isCompleted
                        ? AppTheme.successColor
                        : AppTheme.errorColor;
                    final pointsLabel = points == 0
                        ? ''
                        : (points > 0 ? '+$points ★' : '$points ★');

                    return SoftSurface(
                      radius: 16,
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                      child: Row(
                        children: [
                          Icon(
                            isGoal
                                ? Icons.emoji_events_rounded
                                : (isCompleted
                                    ? Icons.check_circle_rounded
                                    : (isPenalty
                                        ? Icons.warning_amber_rounded
                                        : Icons.cancel_rounded)),
                            color: statusColor,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isGoal
                                      ? 'Цель: ${item['title']}'
                                      : item['title'] as String,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: soft.textPrimary,
                                  ),
                                ),
                                Text(
                                  '$statusLabel • ${_formatDateTime(finishedAt)}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: soft.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (pointsLabel.isNotEmpty)
                            Text(
                              pointsLabel,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: isCompleted
                                    ? soft.accent
                                    : (isPenalty
                                        ? AppTheme.errorColor
                                        : soft.textSecondary),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

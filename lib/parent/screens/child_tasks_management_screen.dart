import 'package:material_ui/material_ui.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_theme.dart';
import '../../core/services/daily_tasks_service.dart';
import '../../core/services/family_chat_service.dart';
import '../../features/widgets/soft_action_button.dart';
import '../../features/widgets/soft_form.dart';
import '../../features/widgets/soft_surface.dart';

class ChildTasksManagementScreen extends StatefulWidget {
  final String childId;
  final String childName;

  const ChildTasksManagementScreen({
    super.key,
    required this.childId,
    required this.childName,
  });

  @override
  State<ChildTasksManagementScreen> createState() =>
      _ChildTasksManagementScreenState();
}

class _ChildTasksManagementScreenState
    extends State<ChildTasksManagementScreen> {
  DatabaseReference get _childRef =>
      FirebaseDatabase.instance.ref('children/${widget.childId}');

  @override
  void initState() {
    super.initState();
    DailyTasksService.processDailyTasks(widget.childId);
  }

  String _formatDateTime(dynamic timestamp) {
    if (timestamp == null) return '';
    final int? millis = int.tryParse(timestamp.toString());
    if (millis == null || millis <= 0) return '';
    final dt = DateTime.fromMillisecondsSinceEpoch(millis);
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$d.$m.${dt.year} в $h:$min';
  }

  Future<void> _publishParentSystemEvent(
    String Function(String actorName) buildText, {
    Map<String, dynamic>? action,
  }) async {
    if (widget.childId.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final currentUid = prefs.getString('user_uid') ?? '';
      final localRole = prefs.getString('user_role') ?? 'Родитель';
      final localName = prefs.getString('user_name') ?? '';
      final actorName =
          localName.isNotEmpty ? '$localRole $localName' : localRole;

      String primaryParentUid = currentUid;
      if (primaryParentUid.isEmpty) {
        final parentSnap = await _childRef.child('parentUid').get();
        primaryParentUid = parentSnap.value?.toString() ?? '';
      }
      if (primaryParentUid.isEmpty) return;

      final chatId = await FamilyChatService.resolveChatIdForChild(
        primaryParentUid,
      );
      if (chatId.isEmpty) return;

      final memberIds = await FamilyChatService.resolveAllFamilyMemberIds(
        primaryParentUid: primaryParentUid,
      );

      await FamilyChatService.sendSystemEvent(
        chatId: chatId,
        text: buildText(actorName),
        notifyMemberIds: memberIds,
        excludeMemberId: currentUid.isNotEmpty ? currentUid : null,
        action: action ?? {'kind': 'open_tasks', 'childId': widget.childId},
      );
    } catch (e) {
      debugPrint('Ошибка публикации события родителя в чат: $e');
    }
  }

  Future<void> _showTaskForm({
    String? existingTaskKey,
    String? initialTitle,
    int initialPoints = 250,
    bool initialIsDaily = false,
    int initialPenaltyPoints = 100,
    String? requestKeyToClose,
  }) async {
    final isEditing = existingTaskKey != null;
    final result = await showSoftSheet<
        ({String title, int points, bool isDaily, int penalty})>(
      context,
      _TaskFormSheet(
        isEditing: isEditing,
        title: initialTitle ?? '',
        points: initialPoints,
        isDaily: initialIsDaily,
        penalty: initialPenaltyPoints,
      ),
    );
    if (result == null) return;

    final title = result.title;
    final points = result.points;
    final isDaily = result.isDaily;
    final penalty = result.penalty;

    final todayKey = DailyTasksService.buildDateKey(
      DateTime.now(),
    );

    if (isEditing) {
      await _childRef
          .child('tasks/$existingTaskKey')
          .update({
            'title': title,
            'points': points,
            'isDaily': isDaily,
            'penaltyPoints': penalty,
            if (isDaily) 'activeDate': todayKey,
            'updatedAt': ServerValue.timestamp,
          });
    } else {
      final newTaskRef = _childRef.child('tasks').push();
      final newTaskId = newTaskRef.key ?? '';

      await newTaskRef.set({
        'title': title,
        'points': points,
        'isDaily': isDaily,
        'penaltyPoints': penalty,
        'activeDate': todayKey,
        'status': 'available',
        'createdAt': ServerValue.timestamp,
      });

      if (newTaskId.isNotEmpty) {
        final dailyLabel =
            isDaily
                ? (penalty > 0
                    ? ' (ежедневно, штраф -$penalty ★)'
                    : ' (ежедневно)')
                : '';
        await _publishParentSystemEvent(
          (actor) =>
              '📋 $actor добавил(а) задание для ${widget.childName}: «$title» (+$points ★)$dailyLabel',
          action: {
            'kind': 'accept_task',
            'childId': widget.childId,
            'taskId': newTaskId,
            'buttonLabel': 'Принять задание',
            'isCompleted': false,
          },
        );
      }
    }

    if (requestKeyToClose != null) {
      await _childRef
          .child('taskRequests/$requestKeyToClose')
          .update({'status': 'accepted'});
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isEditing
              ? 'Задание «$title» обновлено'
              : 'Задание «$title» (+$points ★) добавлено',
        ),
      ),
    );
  }

  /// Подтвердить выполнение задания -> начислить баллы + записать в историю + отправить событие в чат
  Future<void> _approveTask(String taskKey, String title, int points) async {
    final nowMillis = DateTime.now().millisecondsSinceEpoch;

    await _childRef.child('tasks/$taskKey').update({
      'status': 'done',
      'approvedAt': nowMillis,
    });
    await _childRef.child('goal').update({
      'current': ServerValue.increment(points),
    });
    await _childRef.child('taskHistory').push().set({
      'title': title,
      'points': points,
      'status': 'completed',
      'finishedAt': nowMillis,
    });

    await _publishParentSystemEvent(
      (actor) =>
          '🏆 $actor подтвердил(а) задание «$title» для ${widget.childName} (+$points ★)',
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Выполнение «$title» подтверждено (+$points ★)'),
      ),
    );
  }

  /// Отклонить выполнение задания (или зафиксировать как невыполненное со штрафом)
  Future<void> _rejectTask(
    String taskKey,
    String title,
    int points, {
    bool isDaily = false,
    int penaltyPoints = 0,
  }) async {
    final action = await showSoftSheet<String>(
      context,
      Builder(
        builder: (sheetContext) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SoftSheetTitle(
              'Отклонить выполнение?',
              subtitle: penaltyPoints > 0
                  ? 'Задание «$title» можно вернуть на доработку или закрыть как невыполненное со штрафом -$penaltyPoints ★.'
                  : 'Задание «$title» можно вернуть на доработку или закрыть как невыполненное.',
            ),
            SoftActionButton(
              variant: SoftActionButtonVariant.primary,
              onPressed: () => Navigator.pop(sheetContext, 'rework'),
              child: const Text('На доработку'),
            ),
            const SizedBox(height: 10),
            SoftActionButton(
              onPressed: () => Navigator.pop(sheetContext, 'failed'),
              child: Text(
                penaltyPoints > 0
                    ? 'Не выполнено (-$penaltyPoints ★)'
                    : 'Не выполнено',
                style: const TextStyle(color: AppTheme.errorColor),
              ),
            ),
            const SizedBox(height: 10),
            SoftActionButton(
              onPressed: () => Navigator.pop(sheetContext),
              child: const Text('Отмена'),
            ),
          ],
        ),
      ),
    );

    if (action == null) return;

    if (action == 'rework') {
      await _childRef.child('tasks/$taskKey').update({
        'status': 'available',
        'rejectedAt': ServerValue.timestamp,
      });

      await _publishParentSystemEvent(
        (actor) =>
            '🔄 $actor вернул(а) задание «$title» на доработку для ${widget.childName}',
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Задание «$title» возвращено на доработку')),
      );
    } else if (action == 'failed') {
      final nowMillis = DateTime.now().millisecondsSinceEpoch;
      final int appliedPenalty = penaltyPoints > 0 ? penaltyPoints : 0;

      await _childRef.child('taskHistory').push().set({
        'title': title,
        'points': appliedPenalty > 0 ? -appliedPenalty : points,
        'status': appliedPenalty > 0 ? 'penalty' : 'failed',
        'finishedAt': nowMillis,
      });

      if (appliedPenalty > 0) {
        await _childRef.child('goal/current').runTransaction((Object? val) {
          final currentBalance = int.tryParse(val?.toString() ?? '0') ?? 0;
          return Transaction.success(currentBalance - appliedPenalty);
        });
      }

      if (isDaily) {
        // Ежедневное задание оставляем на завтра, но закрываем на сегодня как выполненное/прошедшее
        await _childRef.child('tasks/$taskKey').update({
          'status': 'done',
          'activeDate': DailyTasksService.buildDateKey(DateTime.now()),
        });
      } else {
        await _childRef.child('tasks/$taskKey').remove();
      }

      final penaltyMsg =
          appliedPenalty > 0 ? ' (штраф -$appliedPenalty ★)' : '';
      await _publishParentSystemEvent(
        (actor) =>
            '❌ $actor закрыл(а) задание «$title» как невыполненное$penaltyMsg',
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            appliedPenalty > 0
                ? 'Задание закрыто как невыполненное (-$appliedPenalty ★)'
                : 'Задание «$title» отмечено как невыполненное',
          ),
        ),
      );
    }
  }

  Future<void> _deleteTask(String taskKey) async {
    await _childRef.child('tasks/$taskKey').remove();
  }

  Future<void> _confirmDeleteTask(String taskKey, String title) async {
    final confirmed = await confirmSoftSheet(
      context,
      title: 'Удалить задание?',
      message: '«$title» пропадёт из списка ребёнка.',
      confirmLabel: 'Удалить',
      danger: true,
    );
    if (confirmed) await _deleteTask(taskKey);
  }

  Future<void> _dismissTaskRequest(String requestKey) async {
    await _childRef.child('taskRequests/$requestKey').update({
      'status': 'dismissed',
    });
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);
    return Scaffold(
      appBar: AppBar(title: Text('Задания: ${widget.childName}')),
      body: StreamBuilder<DatabaseEvent>(
        stream: _childRef.onValue,
        builder: (context, snapshot) {
          Map<dynamic, dynamic> childData = {};
          if (snapshot.hasData && snapshot.data!.snapshot.value != null) {
            childData = Map<dynamic, dynamic>.from(
              snapshot.data!.snapshot.value as Map,
            );
          }

          final List pendingRequests = [];
          if (childData['taskRequests'] is Map) {
            final rawReqs = Map<dynamic, dynamic>.from(
              childData['taskRequests'] as Map,
            );
            rawReqs.forEach((key, val) {
              if (val is Map && val['status']?.toString() == 'pending') {
                pendingRequests.add({
                  'key': key.toString(),
                  'note': val['note']?.toString() ?? 'Запрос на новое задание',
                });
              }
            });
          }

          final List currentTasks = [];
          final List completedTasks = [];

          if (childData['tasks'] is Map) {
            final rawTasks = Map<dynamic, dynamic>.from(
              childData['tasks'] as Map,
            );
            rawTasks.forEach((key, val) {
              if (val is Map) {
                final status = val['status']?.toString() ?? 'available';
                final item = {
                  'key': key.toString(),
                  'title': val['title']?.toString() ?? 'Задание',
                  'points':
                      int.tryParse(val['points']?.toString() ?? '100') ?? 100,
                  'isDaily': val['isDaily'] == true,
                  'penaltyPoints':
                      int.tryParse(val['penaltyPoints']?.toString() ?? '0') ??
                      0,
                  'status': status,
                  'approvedAt': val['approvedAt'],
                };
                if (status == 'done') {
                  completedTasks.add(item);
                } else {
                  currentTasks.add(item);
                }
              }
            });

            const order = {'review': 0, 'in_progress': 1, 'available': 2};
            currentTasks.sort(
              (a, b) =>
                  (order[a['status']] ?? 9).compareTo(order[b['status']] ?? 9),
            );
          }

          Widget section(String text) => Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 10),
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: soft.textPrimary,
                  ),
                ),
              );

          Widget hint(String text) => Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text(
                  text,
                  style: TextStyle(fontSize: 13, color: soft.textSecondary),
                ),
              );

          Widget iconButton(
            String tooltip,
            IconData icon,
            VoidCallback onPressed,
          ) {
            return IconButton(
              tooltip: tooltip,
              icon: Icon(icon, size: 20, color: soft.textSecondary),
              onPressed: onPressed,
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              // Запросы от ребёнка
              if (pendingRequests.isNotEmpty) ...[
                section('Запросы заданий от ребёнка'),
                for (final req in pendingRequests)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: SoftSurface(
                      radius: 16,
                      borderColor: AppTheme.warningColor,
                      padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              req['note'] as String,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: soft.textPrimary,
                              ),
                            ),
                          ),
                          iconButton(
                            'Отклонить запрос',
                            Icons.close_rounded,
                            () => _dismissTaskRequest(req['key'] as String),
                          ),
                          SoftButton(
                            filled: true,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            onPressed: () => _showTaskForm(
                              initialTitle: req['note'] as String,
                              requestKeyToClose: req['key'] as String,
                            ),
                            child: const Text('Дать'),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],

              // Текущие задания
              section('Текущие задания (${currentTasks.length})'),
              if (currentTasks.isEmpty) hint('Активных заданий сейчас нет.'),
              ...currentTasks.map((task) {
                final key = task['key'] as String;
                final title = task['title'] as String;
                final points = task['points'] as int;
                final isDaily = task['isDaily'] as bool;
                final penaltyPoints = task['penaltyPoints'] as int;
                final status = task['status'] as String;

                final isReview = status == 'review';
                final statusText = isReview
                    ? 'Ожидает подтверждения'
                    : (status == 'in_progress'
                        ? 'Выполняется ребёнком'
                        : 'Назначено');

                final details = [
                  '+$points ★',
                  if (isDaily) 'каждый день',
                  if (isDaily && penaltyPoints > 0) 'штраф -$penaltyPoints ★',
                ].join(' • ');

                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: SoftSurface(
                    radius: 18,
                    borderColor: isReview ? AppTheme.warningColor : null,
                    padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                title,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: soft.textPrimary,
                                ),
                              ),
                            ),
                            iconButton(
                              'Редактировать',
                              Icons.edit_outlined,
                              () => _showTaskForm(
                                existingTaskKey: key,
                                initialTitle: title,
                                initialPoints: points,
                                initialIsDaily: isDaily,
                                initialPenaltyPoints:
                                    penaltyPoints > 0 ? penaltyPoints : 100,
                              ),
                            ),
                            iconButton(
                              'Удалить',
                              Icons.delete_outline_rounded,
                              () => _confirmDeleteTask(key, title),
                            ),
                          ],
                        ),
                        Text(
                          details,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: soft.accent,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          statusText,
                          style: TextStyle(
                            fontSize: 12,
                            color: isReview
                                ? AppTheme.warningColor
                                : soft.textSecondary,
                          ),
                        ),
                        if (isReview) ...[
                          const SizedBox(height: 12),
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: Row(
                              children: [
                                Expanded(
                                  child: SoftActionButton(
                                    variant: SoftActionButtonVariant.primary,
                                    onPressed: () =>
                                        _approveTask(key, title, points),
                                    child: const Text('Подтвердить'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: SoftActionButton(
                                    onPressed: () => _rejectTask(
                                      key,
                                      title,
                                      points,
                                      isDaily: isDaily,
                                      penaltyPoints: penaltyPoints,
                                    ),
                                    child: const Text('Отклонить'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }),
              SoftActionButton(
                onPressed: () => _showTaskForm(),
                child: const Text('Добавить задание'),
              ),
              const SizedBox(height: 16),

              // Выполненные задания
              section('Выполненные задания (${completedTasks.length})'),
              if (completedTasks.isEmpty)
                hint('Выполненных заданий в текущем списке пока нет.'),
              ...completedTasks.map((task) {
                final key = task['key'] as String;
                final title = task['title'] as String;
                final points = task['points'] as int;
                final isDaily = task['isDaily'] as bool;
                final dateStr = _formatDateTime(task['approvedAt']);

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SoftSurface(
                    radius: 16,
                    padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.check_circle_rounded,
                          color: AppTheme.successColor,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: soft.textPrimary,
                                ),
                              ),
                              Text(
                                [
                                  '+$points ★',
                                  if (isDaily) 'каждый день',
                                  if (dateStr.isNotEmpty) dateStr,
                                ].join(' • '),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: soft.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        iconButton(
                          'Удалить из списка',
                          Icons.delete_outline_rounded,
                          () => _deleteTask(key),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }
}

class _TaskFormSheet extends StatefulWidget {
  final bool isEditing;
  final String title;
  final int points;
  final bool isDaily;
  final int penalty;

  const _TaskFormSheet({
    required this.isEditing,
    required this.title,
    required this.points,
    required this.isDaily,
    required this.penalty,
  });

  @override
  State<_TaskFormSheet> createState() => _TaskFormSheetState();
}

class _TaskFormSheetState extends State<_TaskFormSheet> {
  late final TextEditingController _title =
      TextEditingController(text: widget.title);
  late final TextEditingController _points =
      TextEditingController(text: '${widget.points}');
  late final TextEditingController _penalty =
      TextEditingController(text: '${widget.penalty}');
  late bool _isDaily = widget.isDaily;

  @override
  void dispose() {
    _title.dispose();
    _points.dispose();
    _penalty.dispose();
    super.dispose();
  }

  void _submit() {
    final title = _title.text.trim();
    final points = int.tryParse(_points.text.trim()) ?? 0;
    if (title.isEmpty || points <= 0) return;
    final penalty = _isDaily
        ? (int.tryParse(_penalty.text.trim()) ?? 0).clamp(0, 100000)
        : 0;
    Navigator.pop(context, (
      title: title,
      points: points,
      isDaily: _isDaily,
      penalty: penalty,
    ));
  }

  Widget _presets(
    TextEditingController controller,
    List<int> values,
    String Function(int) label,
  ) {
    final current = int.tryParse(controller.text.trim());
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final value in values)
          SoftChoice(
            label: label(value),
            selected: current == value,
            onTap: () => setState(() => controller.text = '$value'),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SoftSheetTitle(
          widget.isEditing ? 'Задание' : 'Новое задание',
        ),
        SoftField(
          controller: _title,
          hint: 'Например: Заправить кровать',
          autofocus: !widget.isEditing,
        ),
        const SoftLabel('Награда за выполнение'),
        SoftField(
          controller: _points,
          hint: '250',
          suffix: '★',
          keyboardType: TextInputType.number,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        _presets(_points, const [100, 250, 500, 1000], (v) => '+$v ★'),
        const SizedBox(height: 14),
        SoftSwitchRow(
          title: 'Повторять каждый день',
          subtitle: 'Задание обновляется каждые сутки',
          value: _isDaily,
          onChanged: (v) => setState(() => _isDaily = v),
        ),
        if (_isDaily) ...[
          const SoftLabel('Штраф, если не выполнено за день'),
          SoftField(
            controller: _penalty,
            hint: '0',
            suffix: '★',
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),
          _presets(
            _penalty,
            const [0, 50, 100, 250],
            (v) => v == 0 ? 'Без штрафа' : '-$v ★',
          ),
        ],
        const SizedBox(height: 20),
        SoftActionButton(
          variant: SoftActionButtonVariant.primary,
          onPressed: _submit,
          child: Text(widget.isEditing ? 'Сохранить' : 'Добавить'),
        ),
      ],
    );
  }
}

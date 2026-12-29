import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/family_chat_service.dart';
import 'soft_action_button.dart';
import 'soft_form.dart';

class ChildGoalActions {
  final String childId;

  const ChildGoalActions({required this.childId});

  DatabaseReference get _childRef =>
      FirebaseDatabase.instance.ref('children/$childId');

  Future<void> _publishParentGoalEvent(
    String Function(String actorName) buildText,
  ) async {
    if (childId.isEmpty) return;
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
        action: {'kind': 'open_tasks', 'childId': childId},
      );
    } catch (e) {
      debugPrint('Ошибка отправки события цели в чат: $e');
    }
  }

  Future<void> approveGoalDirectly({
    required BuildContext context,
    required String currentChildName,
    required String goalTitle,
    required int targetPoints,
  }) async {
    if (childId.isEmpty) return;
    await _childRef.child('goal').update({
      'status': 'active',
      'approvedAt': ServerValue.timestamp,
    });

    final titlePart = goalTitle.isNotEmpty ? ' «$goalTitle»' : '';
    final ptsPart = targetPoints > 0 ? ' ($targetPoints ★)' : '';
    await _publishParentGoalEvent(
      (actor) =>
          '🎉 $actor одобрил(а) цель$titlePart$ptsPart для $currentChildName!',
    );

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Цель ребёнка принята!'),
      ),
    );
  }

  Future<void> rejectGoal({
    required BuildContext context,
    required String currentChildName,
    required String goalTitle,
    required int targetPoints,
  }) async {
    if (childId.isEmpty) return;
    final nowMillis = DateTime.now().millisecondsSinceEpoch;
    if (goalTitle.isNotEmpty) {
      await _childRef.child('taskHistory').push().set({
        'title': goalTitle,
        'points': targetPoints,
        'status': 'failed',
        'isGoal': true,
        'finishedAt': nowMillis,
      });
    }

    await _childRef.child('goal').update({
      'status': 'rejected',
      'rejectedAt': nowMillis,
    });

    final titlePart = goalTitle.isNotEmpty ? ' «$goalTitle»' : '';
    await _publishParentGoalEvent(
      (actor) => '🚫 $actor отклонил(а) цель$titlePart для $currentChildName',
    );

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Цель отклонена — ребёнок сможет предложить новую'),
      ),
    );
  }

  Future<void> completeGoalEarly({
    required BuildContext context,
    required String currentChildName,
    required String goalTitle,
    required int currentPoints,
    required int targetPoints,
  }) async {
    if (childId.isEmpty) return;
    final confirmed = await confirmSoftSheet(
      context,
      title: 'Завершить цель и выдать награду?',
      message:
          'Цель «$goalTitle» будет отмечена выполненной (накоплено $currentPoints из $targetPoints ★), а счётчик звёзд обнулится для новой цели.',
      confirmLabel: 'Выдать награду',
    );

    if (!confirmed) return;

    final nowMillis = DateTime.now().millisecondsSinceEpoch;
    await _childRef.child('taskHistory').push().set({
      'title': goalTitle,
      'points': targetPoints,
      'status': 'completed',
      'isGoal': true,
      'finishedAt': nowMillis,
    });

    await _childRef.child('goal').update({
      'status': 'completed',
      'current': 0,
      'completedAt': nowMillis,
    });

    await _publishParentGoalEvent(
      (actor) =>
          '🎁 $actor выдал(а) награду за цель «$goalTitle» ($targetPoints ★) для $currentChildName!',
    );

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Награда за цель «$goalTitle» выдана!'),
      ),
    );
  }

  Future<void> showEditGoalDialog({
    required BuildContext context,
    required String currentChildName,
    required String currentTitle,
    required int currentTarget,
    required int currentPoints,
    required bool isPendingApproval,
  }) async {
    if (childId.isEmpty) return;

    final result = await showSoftSheet<({String title, int target, int current})>(
      context,
      _GoalSheet(
        title: currentTitle,
        target: currentTarget,
        current: currentPoints,
        isPendingApproval: isPendingApproval,
      ),
    );
    if (result == null) return;

    final title = result.title;
    final target = result.target;

    await _childRef.child('goal').update({
      'title': title,
      'target': target,
      'current': result.current,
      'status': 'active',
      'approvedAt': ServerValue.timestamp,
    });

    await _publishParentGoalEvent(
      (actor) => isPendingApproval
          ? '🎉 $actor одобрил(а) цель для $currentChildName: «$title» ($target ★)'
          : '✏️ $actor обновил(а) цель для $currentChildName: «$title» ($target ★)',
    );

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isPendingApproval
              ? 'Цель «$title» одобрена!'
              : 'Условия цели обновлены',
        ),
      ),
    );
  }
}

class _GoalSheet extends StatefulWidget {
  final String title;
  final int target;
  final int current;
  final bool isPendingApproval;

  const _GoalSheet({
    required this.title,
    required this.target,
    required this.current,
    required this.isPendingApproval,
  });

  @override
  State<_GoalSheet> createState() => _GoalSheetState();
}

class _GoalSheetState extends State<_GoalSheet> {
  late final TextEditingController _title =
      TextEditingController(text: widget.title);
  late final TextEditingController _target = TextEditingController(
    text: widget.target > 0 ? '${widget.target}' : '5000',
  );
  late final TextEditingController _current =
      TextEditingController(text: '${widget.current}');

  @override
  void dispose() {
    _title.dispose();
    _target.dispose();
    _current.dispose();
    super.dispose();
  }

  void _submit() {
    final title = _title.text.trim();
    final target = int.tryParse(_target.text.trim()) ?? 0;
    final current = int.tryParse(_current.text.trim()) ?? widget.current;
    if (title.isEmpty || target <= 0) return;
    Navigator.pop(context, (
      title: title,
      target: target,
      current: current < 0 ? 0 : current,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SoftSheetTitle(
          widget.isPendingApproval ? 'Согласование цели' : 'Цель',
        ),
        const SoftLabel('Награда'),
        SoftField(controller: _title, hint: 'Например: Велосипед'),
        const SoftLabel('Стоимость цели'),
        SoftField(
          controller: _target,
          hint: '5000',
          suffix: '★',
          keyboardType: TextInputType.number,
        ),
        const SoftLabel('Текущий баланс ребёнка'),
        SoftField(
          controller: _current,
          hint: '0',
          suffix: '★',
          keyboardType: TextInputType.number,
        ),
        const SizedBox(height: 20),
        SoftActionButton(
          variant: SoftActionButtonVariant.primary,
          onPressed: _submit,
          child: Text(
            widget.isPendingApproval ? 'Сохранить и принять' : 'Сохранить',
          ),
        ),
      ],
    );
  }
}

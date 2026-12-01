import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/family_chat_service.dart';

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
    final ptsPart = targetPoints > 0 ? ' ($targetPoints Б)' : '';
    await _publishParentGoalEvent(
      (actor) =>
          '🎉 $actor одобрил(а) цель$titlePart$ptsPart для $currentChildName!',
    );

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Цель ребёнка принята!'),
        backgroundColor: Colors.green,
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
        backgroundColor: Colors.orange,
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Завершить цель и выдать награду?'),
        content: Text(
          'Цель «$goalTitle» будет отмечена как выполненная (накоплено $currentPoints из $targetPoints Б), а счётчик баллов обнулится для новой цели.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Выдать награду'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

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
          '🎁 $actor выдал(а) награду за цель «$goalTitle» ($targetPoints Б) для $currentChildName!',
    );

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Награда за цель «$goalTitle» выдана!'),
        backgroundColor: Colors.green,
      ),
    );
  }

  void showEditGoalDialog({
    required BuildContext context,
    required String currentChildName,
    required String currentTitle,
    required int currentTarget,
    required int currentPoints,
    required bool isPendingApproval,
  }) {
    if (childId.isEmpty) return;
    final titleController = TextEditingController(text: currentTitle);
    final targetController = TextEditingController(
      text: currentTarget > 0 ? currentTarget.toString() : '5000',
    );
    final pointsController = TextEditingController(
      text: currentPoints.toString(),
    );

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.emoji_events, color: Colors.amber, size: 26),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                isPendingApproval ? 'Согласование цели' : 'Редактировать цель',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: MediaQuery.of(context).size.width,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                decoration: InputDecoration(
                  labelText: 'Название цели (награда)',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: targetController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Стоимость цели в баллах',
                  suffixText: 'Б',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: pointsController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Текущий баланс ребёнка',
                  suffixText: 'Б',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: () async {
              final title = titleController.text.trim();
              final target = int.tryParse(targetController.text.trim()) ?? 0;
              final current =
                  int.tryParse(pointsController.text.trim()) ?? currentPoints;
              if (title.isEmpty || target <= 0) return;

              await _childRef.child('goal').update({
                'title': title,
                'target': target,
                'current': current < 0 ? 0 : current,
                'status': 'active',
                'approvedAt': ServerValue.timestamp,
              });

              await _publishParentGoalEvent(
                (actor) => isPendingApproval
                    ? '🎉 $actor одобрил(а) цель для $currentChildName: «$title» ($target Б)'
                    : '✏️ $actor обновил(а) цель для $currentChildName: «$title» ($target Б)',
              );

              if (dialogContext.mounted) {
                Navigator.pop(dialogContext);
              }
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    isPendingApproval
                        ? 'Цель «$title» одобрена!'
                        : 'Условия цели обновлены',
                  ),
                  backgroundColor: Colors.green,
                ),
              );
            },
            child: Text(
              isPendingApproval ? 'Сохранить и принять' : 'Сохранить',
            ),
          ),
        ],
      ),
    ).whenComplete(() {
      titleController.dispose();
      targetController.dispose();
      pointsController.dispose();
    });
  }
}
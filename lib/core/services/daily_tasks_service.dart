import 'package:flutter/foundation.dart';
import 'package:firebase_database/firebase_database.dart';

import 'companion_service.dart';
import 'family_chat_service.dart';

class DailyTasksService {
  static const int oneTimeTaskEnergy = 15;
  static const int oneTimeTaskXp = 20;

  static const int dailyTaskEnergy = 10;
  static const int dailyTaskXp = 15;

  static const int screenLimitCompliantEnergy = 25;
  static const int screenLimitCompliantXp = 30;

  static String buildDateKey(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String _formatShortRuDate(String dateKey) {
    final parts = dateKey.split('-');
    if (parts.length != 3) return dateKey;
    return '${parts[2]}.${parts[1]}';
  }

  /// Вызывается при выполнении / подтверждении задачи ребёнком.
  /// Начисляет параллельную «энергию заботы» и опыт компаньону без изменения основного баланса цели.
  static Future<void> onTaskCompleted({
    required String childId,
    required String taskId,
    bool isDaily = false,
  }) async {
    if (childId.isEmpty || taskId.isEmpty) return;

    await CompanionService.grantCareReward(
      childId: childId,
      energyDelta: isDaily ? dailyTaskEnergy : oneTimeTaskEnergy,
      xpDelta: isDaily ? dailyTaskXp : oneTimeTaskXp,
      source: isDaily ? 'daily_task:$taskId' : 'task:$taskId',
    );
  }

  /// Проверяет соблюдение дневного лимита экранного времени и начисляет энергию компаньону
  /// (не чаще одного раза за календарный день).
  static Future<void> evaluateScreenTimeCompliance({
    required String childId,
    required int usedMinutesToday,
    required int limitMinutesPerDay,
  }) async {
    if (childId.isEmpty || limitMinutesPerDay <= 0) return;
    if (usedMinutesToday > limitMinutesPerDay) return;

    final todayKey = buildDateKey(DateTime.now());
    final rewardFlagRef = FirebaseDatabase.instance
        .ref('children/$childId/companion/lastScreenLimitRewardDate');

    try {
      final snap = await rewardFlagRef.get();
      if (snap.exists && snap.value?.toString() == todayKey) {
        return;
      }

      await rewardFlagRef.set(todayKey);
      await CompanionService.grantCareReward(
        childId: childId,
        energyDelta: screenLimitCompliantEnergy,
        xpDelta: screenLimitCompliantXp,
        source: 'screen_limit:$todayKey',
      );
    } catch (e) {
      debugPrint(
        '[DailyTasksService] Ошибка начисления награды за лимит экрана: $e',
      );
    }
  }

  /// Проверяет ежедневные задания ребёнка и соблюдение дневного лимита экранного времени:
  /// - если день сменился, а задание не подтверждено родителем (`status != 'done'`),
  ///   списывает штраф из баланса баллов, пишет в историю и обновляет задание на новый день;
  /// - при соблюдении лимита экранного времени начисляет энергию заботы компаньону.
  static Future<void> processDailyTasks(String childId) async {
    if (childId.isEmpty) return;

    try {
      final db = FirebaseDatabase.instance;
      final childRef = db.ref('children/$childId');
      final childSnap = await childRef.get();
      if (!childSnap.exists || childSnap.value is! Map) return;

      final childData = Map<dynamic, dynamic>.from(childSnap.value as Map);
      final String todayKey = buildDateKey(DateTime.now());
      final String childName = childData['name']?.toString() ?? 'Ребёнок';
      final String parentUid = childData['parentUid']?.toString() ?? '';

      if (childData['tasks'] is Map) {
        final rawTasks = Map<dynamic, dynamic>.from(childData['tasks'] as Map);
        final List<String> chatEvents = [];
        int totalPenaltyToDeduct = 0;

        for (final entry in rawTasks.entries) {
          final taskId = entry.key.toString();
          if (entry.value is! Map) continue;

          final task = Map<dynamic, dynamic>.from(entry.value as Map);
          final bool isDaily = task['isDaily'] == true;
          if (!isDaily) continue;

          final String activeDate = task['activeDate']?.toString() ?? '';
          if (activeDate.isEmpty) {
            await childRef.child('tasks/$taskId/activeDate').set(todayKey);
            continue;
          }

          // Если активная дата меньше сегодняшней — сутки закончились
          if (activeDate.compareTo(todayKey) < 0) {
            final taskRef = childRef.child('tasks/$taskId');
            bool wonTransaction = false;
            String title = task['title']?.toString() ?? 'Задание';
            String prevStatus = task['status']?.toString() ?? 'available';
            int penalty =
                int.tryParse(task['penaltyPoints']?.toString() ?? '0') ?? 0;

            final txResult =
                await taskRef.runTransaction((Object? currentData) {
              if (currentData is! Map) return Transaction.abort();
              final map = Map<dynamic, dynamic>.from(currentData);
              final currentActiveDate = map['activeDate']?.toString() ?? '';

              // Другое устройство уже закрыло этот день
              if (currentActiveDate.compareTo(todayKey) >= 0) {
                return Transaction.abort();
              }

              title = map['title']?.toString() ?? title;
              prevStatus = map['status']?.toString() ?? 'available';
              penalty =
                  int.tryParse(map['penaltyPoints']?.toString() ?? '0') ?? 0;

              map['activeDate'] = todayKey;
              map['status'] = 'available';
              map['updatedAt'] = ServerValue.timestamp;
              return Transaction.success(map);
            });

            wonTransaction = txResult.committed;

            if (wonTransaction && prevStatus != 'done' && penalty > 0) {
              totalPenaltyToDeduct += penalty;

              final nowMillis = DateTime.now().millisecondsSinceEpoch;
              await childRef.child('taskHistory').push().set({
                'title': '$title (Ежедневное)',
                'points': -penalty,
                'status': 'penalty',
                'finishedAt': nowMillis,
              });

              final shortDate = _formatShortRuDate(activeDate);
              chatEvents.add(
                '⚠️ Штраф за $shortDate: $childName не выполнил(а) ежедневное задание «$title» (-$penalty Б)',
              );
            }
          }
        }

        if (totalPenaltyToDeduct > 0) {
          // Списываем штраф из баланса (допускается уход в минус)
          await childRef.child('goal/current').runTransaction((Object? val) {
            final currentBalance = int.tryParse(val?.toString() ?? '0') ?? 0;
            return Transaction.success(currentBalance - totalPenaltyToDeduct);
          });
        }

        if (chatEvents.isNotEmpty && parentUid.isNotEmpty) {
          final chatId =
              await FamilyChatService.resolveChatIdForChild(parentUid);
          if (chatId.isNotEmpty) {
            final memberIds =
                await FamilyChatService.resolveAllFamilyMemberIds(
              primaryParentUid: parentUid,
            );
            for (final text in chatEvents) {
              await FamilyChatService.sendSystemEvent(
                chatId: chatId,
                text: text,
                notifyMemberIds: memberIds,
                action: {
                  'kind': 'open_tasks',
                  'childId': childId,
                },
              );
            }
          }
        }
      }

      if (childData['screenTime'] is Map) {
        final screenTime =
            Map<dynamic, dynamic>.from(childData['screenTime'] as Map);
        final usedMinutes =
            int.tryParse(screenTime['usedMinutesToday']?.toString() ?? '0') ??
                0;
        final limitMinutes =
            int.tryParse(screenTime['dailyLimitMinutes']?.toString() ?? '0') ??
                0;

        if (limitMinutes > 0) {
          await evaluateScreenTimeCompliance(
            childId: childId,
            usedMinutesToday: usedMinutes,
            limitMinutesPerDay: limitMinutes,
          );
        }
      }
    } catch (e) {
      debugPrint('[DailyTasksService] Ошибка проверки ежедневных заданий: $e');
    }
  }
}
import 'package:firebase_database/firebase_database.dart';

import '../models/child_companion.dart';
import 'app_log_service.dart';

class CompanionService {
  static const String _logTag = 'CompanionService';

  static DatabaseReference _childRef(String childId) {
    return FirebaseDatabase.instance.ref('children/$childId');
  }

  static DatabaseReference _companionRef(String childId) {
    return _childRef(childId).child('companion');
  }

  static DatabaseReference _goalRef(String childId) {
    return _childRef(childId).child('goal');
  }

  static String formatDateKey(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Читает дату рождения из профиля ребёнка (`birthDate` / `birthday` / `dateOfBirth`).
  static Future<DateTime?> resolveChildBirthDate(String childId) async {
    if (childId.isEmpty) return null;
    try {
      final snap = await _childRef(childId).get();
      if (!snap.exists || snap.value is! Map) return null;
      final map = Map<dynamic, dynamic>.from(snap.value as Map);
      return extractBirthDateFromChildMap(map);
    } catch (e, st) {
      AppLogService.error(_logTag, 'Ошибка чтения даты рождения: $e', st);
      return null;
    }
  }

  static DateTime? extractBirthDateFromChildMap(Map<dynamic, dynamic> childMap) {
    for (final key in ['birthDate', 'birthday', 'dateOfBirth']) {
      final parsed = ZodiacSign.parseBirthDate(childMap[key]);
      if (parsed != null) return parsed;
    }
    return null;
  }

  /// Сохраняет дату рождения ребёнка и жёстко синхронизирует знак зодиака компаньона.
  static Future<ZodiacSign?> saveBirthDateAndSyncSign({
    required String childId,
    required DateTime birthDate,
  }) async {
    if (childId.isEmpty) return null;
    final isoDate = formatDateKey(birthDate);
    final sign = ZodiacSign.fromBirthDate(birthDate);

    try {
      await _childRef(childId).child('birthDate').set(isoDate);

      final compSnap = await _companionRef(childId).get();
      if (compSnap.exists && compSnap.value is Map) {
        await _companionRef(childId).update({
          'zodiacSign': sign.id,
          'element': sign.element.id,
        });
      }
      return sign;
    } catch (e, st) {
      AppLogService.error(
        _logTag,
        'Ошибка сохранения даты рождения и знака: $e',
        st,
      );
      return null;
    }
  }

  /// Подписка на компаньона с автоматической привязкой знака к дате рождения ребёнка.
  static Stream<ChildCompanion?> watchCompanion(String childId) {
    if (childId.isEmpty) return Stream.value(null);
    return _childRef(childId).onValue.map((event) {
      final rawChild = event.snapshot.value;
      if (rawChild is! Map) return null;
      final childMap = Map<dynamic, dynamic>.from(rawChild);
      final rawCompanion = childMap['companion'];
      if (rawCompanion is! Map) return null;

      final birthDate = extractBirthDateFromChildMap(childMap);
      return ChildCompanion.fromMap(
        Map<dynamic, dynamic>.from(rawCompanion),
        birthDate: birthDate,
      );
    });
  }

  static Future<ChildCompanion?> getCompanion(String childId) async {
    if (childId.isEmpty) return null;
    try {
      final snap = await _childRef(childId).get();
      if (!snap.exists || snap.value is! Map) return null;
      final childMap = Map<dynamic, dynamic>.from(snap.value as Map);
      final rawCompanion = childMap['companion'];
      if (rawCompanion is! Map) return null;

      final birthDate = extractBirthDateFromChildMap(childMap);
      final model = ChildCompanion.fromMap(
        Map<dynamic, dynamic>.from(rawCompanion),
        birthDate: birthDate,
      );

      // Если в БД сохранён устаревший знак/стихия — жёстко приводим к дате рождения
      if (birthDate != null &&
          (rawCompanion['zodiacSign']?.toString() != model.zodiacSign.id ||
              rawCompanion['element']?.toString() != model.element.id)) {
        await _companionRef(childId).update({
          'zodiacSign': model.zodiacSign.id,
          'element': model.element.id,
        });
      }
      return model;
    } catch (e, st) {
      AppLogService.error(_logTag, 'Ошибка загрузки компаньона: $e', st);
      return null;
    }
  }

  /// Создание компаньона после онбординга: знак зодиака жёстко берётся из [birthDate].
  static Future<bool> createCompanion({
    required String childId,
    required DateTime birthDate,
    required String name,
  }) async {
    if (childId.isEmpty) return false;
    final sign = ZodiacSign.fromBirthDate(birthDate);
    final cleanName = name.trim().isNotEmpty ? name.trim() : sign.title;
    final today = formatDateKey(DateTime.now());
    final birthIso = formatDateKey(birthDate);

    final initial = ChildCompanion(
      zodiacSign: sign,
      element: sign.element,
      name: cleanName,
      stage: CompanionStage.baby,
      level: 1,
      xp: 0,
      energy: 80,
      mood: CompanionMood.happy,
      streakDays: 1,
      lastCareDate: today,
      equippedItems: const {
        'skin': 'default',
        'accessory': 'none',
        'background': 'base',
      },
      unlockedItems: const ['default', 'none', 'base'],
      uiDisplayMode: CompanionUiMode.topIcon,
    );

    try {
      await _childRef(childId).child('birthDate').set(birthIso);
      await _companionRef(childId).set(initial.toMap());
      AppLogService.info(
        _logTag,
        'Создан компаньон "$cleanName" (${sign.id}/${sign.element.id}) по дате $birthIso для $childId',
      );
      return true;
    } catch (e, st) {
      AppLogService.error(_logTag, 'Ошибка создания компаньона: $e', st);
      return false;
    }
  }

  /// Начисление энергии и опыта из DailyTasksService (задания, лимит экрана, стрики)
  static Future<void> grantCareReward({
    required String childId,
    required int energyDelta,
    required int xpDelta,
    String source = 'task',
  }) async {
    if (childId.isEmpty) return;
    try {
      final birthDate = await resolveChildBirthDate(childId);

      await _companionRef(childId).runTransaction((currentData) {
        if (currentData is! Map) {
          return Transaction.abort();
        }
        final map = Map<dynamic, dynamic>.from(currentData);
        final current = ChildCompanion.fromMap(map, birthDate: birthDate);

        final todayKey = formatDateKey(DateTime.now());
        int nextStreak = current.streakDays;
        if (current.lastCareDate.isEmpty) {
          nextStreak = current.streakDays > 0 ? current.streakDays : 1;
        } else if (current.lastCareDate != todayKey) {
          final prev = _parseDate(current.lastCareDate);
          final today = _parseDate(todayKey);
          if (prev != null && today != null) {
            final diffDays = today.difference(prev).inDays;
            if (diffDays == 1) {
              nextStreak = current.streakDays + 1;
            } else if (diffDays > 1) {
              // Без штрафа уровня: начинаем новую серию с 1 дня
              nextStreak = 1;
            }
          }
        }

        final streakBonusEnergy = _streakBonusForDay(nextStreak);
        final nextEnergy = (current.energy + energyDelta + streakBonusEnergy)
            .clamp(0, ChildCompanion.maxEnergy);

        final leveled = _applyXpAndLevelUp(
          level: current.level,
          xp: current.xp + xpDelta,
        );

        final nextMood = nextEnergy >= 60
            ? CompanionMood.energetic
            : CompanionMood.happy;

        final updated = current.copyWith(
          zodiacSign: current.zodiacSign,
          element: current.zodiacSign.element,
          level: leveled.$1,
          xp: leveled.$2,
          stage: CompanionStage.fromLevel(leveled.$1),
          energy: nextEnergy,
          mood: nextMood,
          streakDays: nextStreak,
          lastCareDate: todayKey,
        );

        return Transaction.success(updated.toMap());
      });
      AppLogService.info(
        _logTag,
        'Награда компаньону ($source): +$energyDelta energy, +$xpDelta xp',
      );
    } catch (e, st) {
      AppLogService.error(_logTag, 'Ошибка начисления награды ($source): $e', st);
    }
  }

  /// Уход за персонажем за счёт энергии заботы
  static Future<bool> performCareAction({
    required String childId,
    int energyCost = 15,
    int xpGain = 25,
  }) async {
    if (childId.isEmpty) return false;
    bool performed = false;

    try {
      final birthDate = await resolveChildBirthDate(childId);

      await _companionRef(childId).runTransaction((currentData) {
        if (currentData is! Map) return Transaction.abort();
        final current = ChildCompanion.fromMap(
          Map<dynamic, dynamic>.from(currentData),
          birthDate: birthDate,
        );
        if (current.energy < energyCost) {
          return Transaction.abort();
        }

        final todayKey = formatDateKey(DateTime.now());
        final nextStreak = current.lastCareDate == todayKey
            ? (current.streakDays > 0 ? current.streakDays : 1)
            : (current.streakDays + 1);

        final leveled = _applyXpAndLevelUp(
          level: current.level,
          xp: current.xp + xpGain,
        );

        final updated = current.copyWith(
          level: leveled.$1,
          xp: leveled.$2,
          stage: CompanionStage.fromLevel(leveled.$1),
          energy:
              (current.energy - energyCost).clamp(0, ChildCompanion.maxEnergy),
          mood: CompanionMood.happy,
          streakDays: nextStreak,
          lastCareDate: todayKey,
        );

        performed = true;
        return Transaction.success(updated.toMap());
      });
    } catch (e, st) {
      AppLogService.error(_logTag, 'Ошибка ухода за компаньоном: $e', st);
    }
    return performed;
  }

  /// Добровольный обмен основных баллов цели на энергию заботы
  static Future<bool> exchangeGoalPointsToEnergy({
    required String childId,
    required int pointsToSpend,
    int energyPerPoint = 2,
  }) async {
    if (childId.isEmpty || pointsToSpend <= 0) return false;

    bool goalDeducted = false;
    try {
      final goalResult = await _goalRef(childId).runTransaction((currentData) {
        if (currentData is! Map) return Transaction.abort();
        final map = Map<dynamic, dynamic>.from(currentData);
        final currentPoints =
            int.tryParse(map['current']?.toString() ?? '0') ?? 0;
        if (currentPoints < pointsToSpend) {
          return Transaction.abort();
        }
        map['current'] = currentPoints - pointsToSpend;
        return Transaction.success(map);
      });

      if (!goalResult.committed) return false;
      goalDeducted = true;

      final birthDate = await resolveChildBirthDate(childId);
      final addedEnergy = pointsToSpend * energyPerPoint;

      final compResult =
          await _companionRef(childId).runTransaction((currentData) {
        if (currentData is! Map) return Transaction.abort();
        final current = ChildCompanion.fromMap(
          Map<dynamic, dynamic>.from(currentData),
          birthDate: birthDate,
        );
        final nextEnergy = (current.energy + addedEnergy)
            .clamp(0, ChildCompanion.maxEnergy);
        return Transaction.success(
          current
              .copyWith(
                energy: nextEnergy,
                mood: nextEnergy >= 60
                    ? CompanionMood.energetic
                    : CompanionMood.happy,
              )
              .toMap(),
        );
      });

      if (!compResult.committed) {
        await _goalRef(childId).runTransaction((currentData) {
          if (currentData is! Map) return Transaction.abort();
          final map = Map<dynamic, dynamic>.from(currentData);
          final currentPoints =
              int.tryParse(map['current']?.toString() ?? '0') ?? 0;
          map['current'] = currentPoints + pointsToSpend;
          return Transaction.success(map);
        });
        return false;
      }

      return true;
    } catch (e, st) {
      AppLogService.error(
        _logTag,
        'Ошибка обмена баллов на энергию (deducted=$goalDeducted): $e',
        st,
      );
      return false;
    }
  }

  /// Экипировка разблокированного предмета (skin / accessory / background)
  static Future<bool> equipItem({
    required String childId,
    required String slot,
    required String itemId,
  }) async {
    if (childId.isEmpty) return false;
    bool updatedOk = false;

    try {
      final birthDate = await resolveChildBirthDate(childId);

      await _companionRef(childId).runTransaction((currentData) {
        if (currentData is! Map) return Transaction.abort();
        final current = ChildCompanion.fromMap(
          Map<dynamic, dynamic>.from(currentData),
          birthDate: birthDate,
        );
        if (!current.unlockedItems.contains(itemId)) {
          return Transaction.abort();
        }
        final nextEquipped = Map<String, String>.from(current.equippedItems);
        nextEquipped[slot] = itemId;
        updatedOk = true;
        return Transaction.success(
          current.copyWith(equippedItems: nextEquipped).toMap(),
        );
      });
    } catch (e, st) {
      AppLogService.error(_logTag, 'Ошибка экипировки предмета: $e', st);
    }
    return updatedOk;
  }

  /// Выдача бонусного аксессуара/скина от родителя и мгновенная экипировка
  static Future<bool> grantBonusItemFromParent({
    required String childId,
    required String itemId,
    String slot = 'accessory',
  }) async {
    if (childId.isEmpty || itemId.trim().isEmpty) return false;
    bool granted = false;

    try {
      final birthDate = await resolveChildBirthDate(childId);

      await _companionRef(childId).runTransaction((currentData) {
        if (currentData is! Map) return Transaction.abort();
        final current = ChildCompanion.fromMap(
          Map<dynamic, dynamic>.from(currentData),
          birthDate: birthDate,
        );
        final nextUnlocked = {...current.unlockedItems, itemId.trim()}.toList();
        final nextEquipped = Map<String, String>.from(current.equippedItems);
        nextEquipped[slot] = itemId.trim();
        granted = true;
        return Transaction.success(
          current
              .copyWith(
                unlockedItems: nextUnlocked,
                equippedItems: nextEquipped,
                mood: CompanionMood.happy,
              )
              .toMap(),
        );
      });
    } catch (e, st) {
      AppLogService.error(
        _logTag,
        'Ошибка выдачи бонусного предмета от родителя: $e',
        st,
      );
    }
    return granted;
  }

  /// Переключение режима отображения в лаунчере (top_icon / desktop_card)
  static Future<void> setUiDisplayMode({
    required String childId,
    required CompanionUiMode mode,
  }) async {
    if (childId.isEmpty) return;
    try {
      await _companionRef(childId).child('uiDisplayMode').set(mode.id);
    } catch (e, st) {
      AppLogService.error(
        _logTag,
        'Ошибка обновления режима отображения компаньона: $e',
        st,
      );
    }
  }

  static (int, int) _applyXpAndLevelUp({
    required int level,
    required int xp,
  }) {
    var currentLevel = level.clamp(1, 999);
    var currentXp = xp < 0 ? 0 : xp;

    while (currentLevel < 999) {
      final needed = 100 + ((currentLevel - 1) * 40);
      if (currentXp < needed) break;
      currentXp -= needed;
      currentLevel++;
    }
    return (currentLevel, currentXp);
  }

  static int _streakBonusForDay(int streakDays) {
    if (streakDays == 14) return 50;
    if (streakDays == 7) return 30;
    if (streakDays == 3) return 15;
    return 0;
  }

  static DateTime? _parseDate(String isoDate) {
    final parts = isoDate.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }
}
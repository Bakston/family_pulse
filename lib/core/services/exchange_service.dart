import 'dart:math' as math;

import 'package:firebase_database/firebase_database.dart';

import '../models/child_companion.dart';

/// Обмен Звёзд ребёнка на Искры компаньона.
class ExchangeService {
  static DatabaseReference _child(String childId) =>
      FirebaseDatabase.instance.ref('children/$childId');

  /// «1 искра», «2 искры», «5 искр».
  static String sparks(int count) {
    final mod10 = count % 10;
    final mod100 = count % 100;
    if (mod10 == 1 && mod100 != 11) return '$count искра';
    if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) {
      return '$count искры';
    }
    return '$count искр';
  }

  static Future<void> saveSettings(
    String childId, {
    required int sparksPerStar,
    required bool enabled,
  }) {
    return _child(childId).child('companionExchange').update({
      'sparksPerStar': sparksPerStar,
      'enabled': enabled,
    });
  }

  /// Меняет статус только у ожидающего запроса, чтобы два родителя
  /// не обработали его дважды.
  static Future<bool> _moveStatus(
    DatabaseReference ref,
    String from,
    String to,
  ) async {
    final result = await ref.runTransaction((data) {
      // Первый вызов может прийти без данных: дождаться ответа сервера.
      if (data == null) return Transaction.success(data);
      final map = Map<dynamic, dynamic>.from(data as Map);
      if ((map['status'] ?? 'pending') != from) return Transaction.abort();
      map['status'] = to;
      map['resolvedAt'] = ServerValue.timestamp;
      return Transaction.success(map);
    });
    return result.committed && result.snapshot.exists;
  }

  static Future<bool> reject(String childId, String requestId) {
    final ref = _child(childId).child('exchangeRequests/$requestId');
    return _moveStatus(ref, 'pending', 'rejected');
  }

  static Future<bool> _changeStars(String childId, int delta) async {
    final result =
        await _child(childId).child('goal').runTransaction((data) {
      if (data == null) return Transaction.success(data);
      final map = Map<dynamic, dynamic>.from(data as Map);
      final next =
          (int.tryParse(map['current']?.toString() ?? '0') ?? 0) + delta;
      if (next < 0) return Transaction.abort();
      map['current'] = next;
      return Transaction.success(map);
    });
    return result.committed && result.snapshot.exists;
  }

  /// Списывает Звёзды и начисляет Искры. Возвращает текст ошибки
  /// или null, если всё прошло.
  static Future<String?> approve(
    String childId,
    String requestId, {
    required int stars,
    required int expectedSparks,
    required int sparksPerStar,
  }) async {
    final request = _child(childId).child('exchangeRequests/$requestId');
    final companion = _child(childId).child('companion');

    final snap = await companion.get();
    if (snap.value is! Map) return 'Компаньон ещё не создан';
    final energy =
        int.tryParse((snap.value as Map)['energy']?.toString() ?? '80') ?? 80;
    final added =
        math.min(expectedSparks, ChildCompanion.maxEnergy - energy);
    if (added <= 0) return 'Запас искр уже полон';
    // Если шкала успела заполниться, лишние Звёзды не списываются.
    final spent = math.min(stars, (added / sparksPerStar).ceil());

    if (!await _moveStatus(request, 'pending', 'approved')) {
      return 'Запрос уже обработан';
    }
    var charged = false;
    try {
      charged = await _changeStars(childId, -spent);
      if (!charged) {
        await _moveStatus(request, 'approved', 'pending');
        return 'Недостаточно Звёзд';
      }
      await companion.update({'energy': energy + added});
      return null;
    } catch (_) {
      if (charged) await _changeStars(childId, spent);
      await _moveStatus(request, 'approved', 'pending');
      rethrow;
    }
  }
}

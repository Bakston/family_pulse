import 'dart:async';
import 'dart:convert';

import 'package:firebase_database/firebase_database.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'app_log_service.dart';

enum FamilyEventKind { custom, birthday, holiday }

/// Событие на конкретный день календаря.
class FamilyEvent {
  final String id;
  final String title;

  /// Исходная дата: для ежегодных событий год не учитывается.
  final DateTime date;
  final int colorValue;
  final bool yearly;
  final FamilyEventKind kind;

  /// Путь записи в базе (только для своих событий).
  final String path;

  const FamilyEvent({
    required this.id,
    required this.title,
    required this.date,
    required this.colorValue,
    this.yearly = false,
    this.kind = FamilyEventKind.custom,
    this.path = '',
  });

  bool occursOn(DateTime day) {
    if (yearly) {
      if (day.year < date.year) return false;
      // 29 февраля в обычный год отмечается 1 марта.
      final occurrence = DateTime(day.year, date.month, date.day);
      return occurrence.month == day.month && occurrence.day == day.day;
    }
    return date.year == day.year &&
        date.month == day.month &&
        date.day == day.day;
  }
}

/// Правило праздника: фиксированное число или «n-й день недели месяца».
class HolidayRule {
  final String title;
  final int month;
  final int? day;
  final int? weekday;

  /// Порядковый номер дня недели в месяце, -1 — последний.
  final int? nth;

  const HolidayRule(this.title, this.month, {this.day, this.weekday, this.nth});

  static HolidayRule? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final title = raw['title']?.toString() ?? '';
    final month = int.tryParse(raw['month']?.toString() ?? '') ?? 0;
    final day = int.tryParse(raw['day']?.toString() ?? '');
    final weekday = int.tryParse(raw['weekday']?.toString() ?? '');
    final nth = int.tryParse(raw['nth']?.toString() ?? '');
    final fixed = day != null && day >= 1 && day <= 31;
    final floating =
        weekday != null && weekday >= 1 && weekday <= 7 && nth != null;
    if (title.isEmpty || month < 1 || month > 12 || (!fixed && !floating)) {
      return null;
    }
    return HolidayRule(title, month, day: day, weekday: weekday, nth: nth);
  }

  DateTime dateFor(int year) {
    if (day != null) return DateTime(year, month, day!);
    if (nth == -1) {
      final last = DateTime(year, month + 1, 0);
      return DateTime(year, month, last.day - (last.weekday - weekday! + 7) % 7);
    }
    final first = DateTime(year, month, 1);
    final shift = (weekday! - first.weekday + 7) % 7;
    return DateTime(year, month, 1 + shift + 7 * (nth! - 1));
  }
}

class FamilyEventsService {
  /// Список праздников обновляется из репозитория без выпуска новой версии.
  static const String _holidaysUrl =
      'https://raw.githubusercontent.com/Bakston/family_pulse/main/holidays.json';
  static const String _cacheKey = 'family_holidays_json';
  static const String _cacheDayKey = 'family_holidays_day';

  /// Встроенный список на случай, если сети ещё не было.
  static const List<HolidayRule> defaultHolidays = [
    HolidayRule('Новый год', 1, day: 1),
    HolidayRule('Рождество', 1, day: 7),
    HolidayRule('День святого Валентина', 2, day: 14),
    HolidayRule('День защитника Отечества', 2, day: 23),
    HolidayRule('Международный женский день', 3, day: 8),
    HolidayRule('День дочери', 4, day: 25),
    HolidayRule('Праздник Весны и Труда', 5, day: 1),
    HolidayRule('День Победы', 5, day: 9),
    HolidayRule('Международный день семьи', 5, day: 15),
    HolidayRule('День защиты детей', 6, day: 1),
    HolidayRule('День России', 6, day: 12),
    HolidayRule('День семьи, любви и верности', 7, day: 8),
    HolidayRule('День знаний', 9, day: 1),
    HolidayRule('День отца', 10, weekday: 7, nth: 3),
    HolidayRule('День бабушек и дедушек', 10, day: 28),
    HolidayRule('День народного единства', 11, day: 4),
    HolidayRule('День сына', 11, day: 22),
    HolidayRule('День матери', 11, weekday: 7, nth: -1),
  ];

  static List<HolidayRule> _parse(String? body) {
    if (body == null || body.isEmpty) return const [];
    try {
      final decoded = jsonDecode(body);
      if (decoded is! List) return const [];
      return decoded.map(HolidayRule.fromJson).nonNulls.toList();
    } catch (_) {
      return const [];
    }
  }

  static Future<List<HolidayRule>> cachedHolidays() async {
    final prefs = await SharedPreferences.getInstance();
    final cached = _parse(prefs.getString(_cacheKey));
    return cached.isEmpty ? defaultHolidays : cached;
  }

  /// Сверяет список с сетью не чаще раза в сутки. null — обновлять нечего.
  static Future<List<HolidayRule>?> refreshHolidays() async {
    final prefs = await SharedPreferences.getInstance();
    final today = DateTime.now().toIso8601String().substring(0, 10);
    if (prefs.getString(_cacheDayKey) == today) return null;
    try {
      final response = await http
          .get(Uri.parse(_holidaysUrl))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return null;
      final body = utf8.decode(response.bodyBytes);
      final rules = _parse(body);
      if (rules.isEmpty) return null;
      await prefs.setString(_cacheKey, body);
      await prefs.setString(_cacheDayKey, today);
      return rules;
    } catch (e, st) {
      AppLogService.error('HOLIDAYS', 'Не удалось обновить праздники: $e', st);
      return null;
    }
  }

  // События семьи лежат рядом с семейным чатом: familyChats/{id}/events.
  static DatabaseReference eventsRef(String chatId) =>
      FirebaseDatabase.instance.ref('familyChats/$chatId/events');

  static List<FamilyEvent> parseEvents(String chatId, Object? raw) {
    if (raw is! Map) return const [];
    final result = <FamilyEvent>[];
    raw.forEach((key, val) {
      if (val is! Map) return;
      final title = val['title']?.toString() ?? '';
      final date = DateTime.tryParse(val['date']?.toString() ?? '');
      if (title.isEmpty || date == null) return;
      result.add(
        FamilyEvent(
          id: key.toString(),
          title: title,
          date: DateTime(date.year, date.month, date.day),
          colorValue:
              int.tryParse(val['color']?.toString() ?? '') ?? 0xFF3D6A8E,
          yearly: val['yearly'] == true,
          path: 'familyChats/$chatId/events/$key',
        ),
      );
    });
    return result;
  }

  static Future<void> save({
    required String chatId,
    FamilyEvent? existing,
    required String title,
    required DateTime date,
    required int colorValue,
    required bool yearly,
  }) async {
    final payload = {
      'title': title,
      'date': date.toIso8601String().substring(0, 10),
      'color': colorValue,
      'yearly': yearly,
      'updatedAt': ServerValue.timestamp,
    };
    if (existing != null) {
      await FirebaseDatabase.instance.ref(existing.path).update(payload);
    } else {
      await eventsRef(chatId).push().set(payload);
    }
  }

  static Future<void> delete(FamilyEvent event) =>
      FirebaseDatabase.instance.ref(event.path).remove();
}

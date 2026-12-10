import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_log_service.dart';

class WebFilterService {
  static const MethodChannel _adminChannel =
      MethodChannel('com.example.family_pulse/device_admin');

  static const String _logTag = 'WebFilter';
  static String _lastAppliedSignature = '';

  /// Определяет, работает ли текущее устройство в детском режиме.
  static Future<bool> isChildMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userType =
          (prefs.getString('user_type') ?? '').trim().toLowerCase();
      if (userType == 'child' || userType == 'kid') {
        return true;
      }

      final role = (prefs.getString('user_role') ??
              prefs.getString('device_role') ??
              '')
          .trim()
          .toLowerCase();
      return role == 'child' ||
          role == 'kid' ||
          role == 'ребёнок' ||
          role == 'ребенок';
    } catch (e, st) {
      AppLogService.error(_logTag, 'Ошибка определения детского режима: $e', st);
      return false;
    }
  }

  /// Гарантирует, что на родительском устройстве локальный VPN-фильтр отключён.
  static Future<void> ensureDisabledForParent() async {
    final childMode = await isChildMode();
    if (!childMode) {
      AppLogService.info(_logTag, 'Режим родителя — отключаем локальный VPN');
      await stopFilter();
    }
  }

  /// Проверка, выдано ли системное разрешение на локальный VPN
  static Future<bool> checkVpnPermission() async {
    try {
      final granted =
          await _adminChannel.invokeMethod<bool>('checkVpnPermission') ?? false;
      return granted;
    } catch (e, st) {
      AppLogService.error(_logTag, 'checkVpnPermission: $e', st);
      return false;
    }
  }

  /// Запрос системного диалога разрешения VPN (только для детского режима)
  static Future<bool> requestVpnPermission() async {
    if (!await isChildMode()) {
      AppLogService.info(
        _logTag,
        'Запрос VPN пропущен: устройство не в детском режиме',
      );
      await stopFilter();
      return false;
    }
    try {
      AppLogService.info(_logTag, 'Запрос системного разрешения VPN');
      final granted =
          await _adminChannel.invokeMethod<bool>('requestVpnPermission') ?? false;
      AppLogService.info(_logTag, 'Результат запроса VPN: $granted');
      return granted;
    } catch (e, st) {
      AppLogService.error(_logTag, 'Ошибка запроса VPN: $e', st);
      return false;
    }
  }

  /// Проверка, запущен ли сейчас нативный FamilyVpnService
  static Future<bool> isVpnActive() async {
    try {
      return await _adminChannel.invokeMethod<bool>('isVpnActive') ?? false;
    } catch (e, st) {
      AppLogService.error(_logTag, 'isVpnActive: $e', st);
      return false;
    }
  }

  /// Парсинг списка доменов из узла Firebase (Map или List)
  static List<String> extractDomains(dynamic rawNode) {
    final Set<String> domains = {};
    if (rawNode is Map) {
      rawNode.forEach((_, val) {
        final d = normalizeDomain(val?.toString() ?? '');
        if (d.isNotEmpty) domains.add(d);
      });
    } else if (rawNode is List) {
      for (final item in rawNode) {
        final d = normalizeDomain(item?.toString() ?? '');
        if (d.isNotEmpty) domains.add(d);
      }
    }
    final list = domains.toList()..sort();
    return list;
  }

  static String normalizeDomain(String raw) {
    var d = raw.trim().toLowerCase();
    if (d.startsWith('https://')) d = d.substring(8);
    if (d.startsWith('http://')) d = d.substring(7);
    if (d.startsWith('www.')) d = d.substring(4);
    final slashIdx = d.indexOf('/');
    if (slashIdx != -1) d = d.substring(0, slashIdx);
    final queryIdx = d.indexOf('?');
    if (queryIdx != -1) d = d.substring(0, queryIdx);
    while (d.endsWith('.')) {
      d = d.substring(0, d.length - 1);
    }
    return d;
  }

  /// Безопасный ключ для сохранения домена в Firebase RTDB
  static String domainToFirebaseKey(String domain) {
    return normalizeDomain(domain).replaceAll(RegExp(r'[.#$\[\]/]'), '_');
  }

  /// Формирует каноническую сигнатуру настроек веб-фильтра без учёта updatedAt и порядка ключей в Map.
  static String buildWebFilterSignature(Map<dynamic, dynamic> childData) {
    final filterMap = childData['webFilter'] is Map
        ? Map<dynamic, dynamic>.from(childData['webFilter'] as Map)
        : <dynamic, dynamic>{};

    final bool enabled = filterMap['enabled'] != false;
    final String mode =
        filterMap['mode']?.toString() == 'whitelist' ? 'whitelist' : 'blacklist';
    final bool blockAdult = filterMap['blockAdult'] != false;
    final List<String> blockedDomains =
        extractDomains(filterMap['blockedDomains']);
    final List<String> allowedDomains =
        extractDomains(filterMap['allowedDomains']);

    return '$enabled|$mode|$blockAdult|${blockedDomains.join(",")}|${allowedDomains.join(",")}';
  }

  /// Синхронизация правил из снимка профиля ребёнка (`children/$childId`) в нативный VPN-сервис.
  static Future<void> syncFromChildData(
    Map<dynamic, dynamic> childData, {
    bool force = false,
  }) async {
    if (!await isChildMode()) {
      if (await isVpnActive()) {
        AppLogService.info(
          _logTag,
          'Активный VPN найден в не-детском режиме — останавливаем',
        );
        await stopFilter();
      }
      return;
    }

    final filterMap = childData['webFilter'] is Map
        ? Map<dynamic, dynamic>.from(childData['webFilter'] as Map)
        : <dynamic, dynamic>{};

    final bool enabled = filterMap['enabled'] != false;
    final String mode =
        filterMap['mode']?.toString() == 'whitelist' ? 'whitelist' : 'blacklist';
    final bool blockAdult = filterMap['blockAdult'] != false;
    final List<String> blockedDomains =
        extractDomains(filterMap['blockedDomains']);
    final List<String> allowedDomains =
        extractDomains(filterMap['allowedDomains']);

    final signature =
        '$enabled|$mode|$blockAdult|${blockedDomains.join(",")}|${allowedDomains.join(",")}';

    if (!force && signature == _lastAppliedSignature) {
      if (!enabled) return;
      final active = await isVpnActive();
      if (active) return;
    }

    try {
      await _adminChannel.invokeMethod('updateWebFilterRules', {
        'enabled': enabled,
        'mode': mode,
        'blockAdult': blockAdult,
        'blockedDomains': blockedDomains,
        'allowedDomains': allowedDomains,
      });
      _lastAppliedSignature = signature;
      AppLogService.info(
        _logTag,
        'Применены правила VPN: enabled=$enabled, mode=$mode, blockAdult=$blockAdult, blocked=${blockedDomains.length}, allowed=${allowedDomains.length}',
      );
    } catch (e, st) {
      AppLogService.error(_logTag, 'Ошибка синхронизации правил VPN: $e', st);
    }
  }

  /// Остановка веб-фильтра
  static Future<void> stopFilter() async {
    _lastAppliedSignature = '';
    try {
      AppLogService.info(_logTag, 'Остановка веб-фильтра (stopWebFilter)');
      await _adminChannel.invokeMethod('stopWebFilter');
    } catch (e, st) {
      AppLogService.error(_logTag, 'Ошибка остановки веб-фильтра: $e', st);
    }
  }

  /// Сохранение базовых переключателей фильтра со стороны родителя
  static Future<void> updateFilterSettings({
    required String childId,
    required bool enabled,
    required String mode,
    required bool blockAdult,
  }) async {
    if (childId.isEmpty) return;
    AppLogService.info(
      _logTag,
      'Обновление настроек фильтра для $childId: enabled=$enabled, mode=$mode, blockAdult=$blockAdult',
    );
    await FirebaseDatabase.instance.ref('children/$childId/webFilter').update({
      'enabled': enabled,
      'mode': mode,
      'blockAdult': blockAdult,
      'updatedAt': ServerValue.timestamp,
    });
  }

  /// Добавление домена в чёрный или белый список
  static Future<void> addDomain({
    required String childId,
    required String listType,
    required String rawDomain,
  }) async {
    final clean = normalizeDomain(rawDomain);
    if (childId.isEmpty || clean.isEmpty || !clean.contains('.')) return;
    final key = domainToFirebaseKey(clean);
    AppLogService.info(
      _logTag,
      'Добавление домена "$clean" в $listType ($childId)',
    );
    await FirebaseDatabase.instance
        .ref('children/$childId/webFilter/$listType/$key')
        .set(clean);
  }

  /// Удаление домена из списка
  static Future<void> removeDomain({
    required String childId,
    required String listType,
    required String domain,
  }) async {
    if (childId.isEmpty) return;
    final key = domainToFirebaseKey(domain);
    AppLogService.info(
      _logTag,
      'Удаление домена "$domain" из $listType ($childId)',
    );
    await FirebaseDatabase.instance
        .ref('children/$childId/webFilter/$listType/$key')
        .remove();
  }
}
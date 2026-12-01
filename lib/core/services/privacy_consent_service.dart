import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_database/firebase_database.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PrivacyPolicyMeta {
  final String version;
  final String updatedAt;
  final String summary;
  final String policyUrl;

  const PrivacyPolicyMeta({
    required this.version,
    this.updatedAt = '',
    this.summary = '',
    this.policyUrl =
        'https://github.com/Bakston/family-pulse-legal/blob/main/index.html',
  });

  factory PrivacyPolicyMeta.fromJson(Map<String, dynamic> json) {
    return PrivacyPolicyMeta(
      version: (json['version'] ?? '').toString().trim(),
      updatedAt: (json['updatedAt'] ?? '').toString().trim(),
      summary: (json['summary'] ?? '').toString().trim(),
      policyUrl: (json['policyUrl'] ??
              'https://github.com/Bakston/family-pulse-legal/blob/main/index.html')
          .toString()
          .trim(),
    );
  }

  Map<String, dynamic> toJson() => {
        'version': version,
        'updatedAt': updatedAt,
        'summary': summary,
        'policyUrl': policyUrl,
      };
}

class PrivacyConsentStatus {
  final bool isConsentRequired;
  final String? acceptedVersion;
  final String? acceptedAtIso;
  final PrivacyPolicyMeta activePolicy;
  final bool isOfflineFallback;

  const PrivacyConsentStatus({
    required this.isConsentRequired,
    required this.acceptedVersion,
    required this.acceptedAtIso,
    required this.activePolicy,
    this.isOfflineFallback = false,
  });
}

class PrivacyConsentService {
  PrivacyConsentService._();

  static const String _versionJsonBaseUrl =
      'https://raw.githubusercontent.com/Bakston/family-pulse-legal/main/version.json';
  static const String defaultPolicyUrl =
      'https://github.com/Bakston/family-pulse-legal/blob/main/index.html';

  static const PrivacyPolicyMeta _fallbackPolicy = PrivacyPolicyMeta(
    version: '1.0.0',
    updatedAt: '',
    summary: 'Актуальная политика конфиденциальности Family Pulse.',
    policyUrl: defaultPolicyUrl,
  );

  static const String _prefAcceptedVersion = 'privacy_accepted_version';
  static const String _prefAcceptedAt = 'privacy_accepted_at';
  static const String _prefCachedMetaJson = 'privacy_cached_meta_json';

  static Future<PrivacyPolicyMeta?> _fetchRemoteMeta({
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final cacheBustUrl =
          '$_versionJsonBaseUrl?t=${DateTime.now().millisecondsSinceEpoch}';
      final request =
          await client.getUrl(Uri.parse(cacheBustUrl)).timeout(timeout);
      request.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');

      final response = await request.close().timeout(timeout);
      if (response.statusCode != HttpStatus.ok) {
        return null;
      }

      final body = await response.transform(utf8.decoder).join().timeout(timeout);
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }

      final meta = PrivacyPolicyMeta.fromJson(decoded);
      if (meta.version.isEmpty) {
        return null;
      }
      return meta;
    } on SocketException {
      return null;
    } on HttpException {
      return null;
    } on FormatException {
      return null;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  static Future<PrivacyPolicyMeta?> _loadCachedMeta(
    SharedPreferences prefs,
  ) async {
    final raw = prefs.getString(_prefCachedMetaJson);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final meta = PrivacyPolicyMeta.fromJson(decoded);
        if (meta.version.isNotEmpty) return meta;
      }
    } catch (_) {}
    return null;
  }

  static Future<void> _saveCachedMeta(
    SharedPreferences prefs,
    PrivacyPolicyMeta meta,
  ) async {
    await prefs.setString(_prefCachedMetaJson, jsonEncode(meta.toJson()));
  }

  static Future<({String? version, String? acceptedAt})>
      _fetchFirebaseConsent(String uid) async {
    if (uid.trim().isEmpty) {
      return (version: null, acceptedAt: null);
    }
    try {
      final snap = await FirebaseDatabase.instance
          .ref('users/${uid.trim()}/privacyConsent')
          .get()
          .timeout(const Duration(seconds: 5));
      if (!snap.exists || snap.value is! Map) {
        return (version: null, acceptedAt: null);
      }
      final map = Map<dynamic, dynamic>.from(snap.value as Map);
      final ver = (map['version'] ?? '').toString().trim();
      final acceptedAt = map['acceptedAt']?.toString().trim();
      return (
        version: ver.isEmpty ? null : ver,
        acceptedAt: (acceptedAt == null || acceptedAt.isEmpty) ? null : acceptedAt,
      );
    } catch (_) {
      return (version: null, acceptedAt: null);
    }
  }

  /// Быстрый статус по локальному кэшу без сетевых запросов.
  static Future<PrivacyConsentStatus> getCachedConsentStatus() async {
    final prefs = await SharedPreferences.getInstance();
    final acceptedVersion = prefs.getString(_prefAcceptedVersion);
    final acceptedAtIso = prefs.getString(_prefAcceptedAt);
    final activeMeta = await _loadCachedMeta(prefs) ?? _fallbackPolicy;

    final bool hasAcceptedCurrent = acceptedVersion != null &&
        acceptedVersion.isNotEmpty &&
        acceptedVersion == activeMeta.version;

    return PrivacyConsentStatus(
      isConsentRequired: !hasAcceptedCurrent,
      acceptedVersion: acceptedVersion,
      acceptedAtIso: acceptedAtIso,
      activePolicy: activeMeta,
      isOfflineFallback: true,
    );
  }

  /// Проверяет версию на GitHub и согласие в Firebase (с локальным кэшем как fallback).
  static Future<PrivacyConsentStatus> checkConsentStatus({
    String uid = '',
  }) async {
    final prefs = await SharedPreferences.getInstance();
    String? acceptedVersion = prefs.getString(_prefAcceptedVersion);
    String? acceptedAtIso = prefs.getString(_prefAcceptedAt);

    final remoteMeta = await _fetchRemoteMeta();
    PrivacyPolicyMeta activeMeta;
    bool isOfflineFallback = false;

    if (remoteMeta != null) {
      activeMeta = remoteMeta;
      await _saveCachedMeta(prefs, remoteMeta);
    } else {
      isOfflineFallback = true;
      activeMeta = await _loadCachedMeta(prefs) ?? _fallbackPolicy;
    }

    if (uid.trim().isNotEmpty) {
      final fbConsent = await _fetchFirebaseConsent(uid);
      if (fbConsent.version != null) {
        acceptedVersion = fbConsent.version;
        await prefs.setString(_prefAcceptedVersion, fbConsent.version!);
        if (fbConsent.acceptedAt != null) {
          acceptedAtIso = fbConsent.acceptedAt;
          await prefs.setString(_prefAcceptedAt, fbConsent.acceptedAt!);
        }
      }
    }

    final bool hasAcceptedCurrent = acceptedVersion != null &&
        acceptedVersion.isNotEmpty &&
        acceptedVersion == activeMeta.version;

    return PrivacyConsentStatus(
      isConsentRequired: !hasAcceptedCurrent,
      acceptedVersion: acceptedVersion,
      acceptedAtIso: acceptedAtIso,
      activePolicy: activeMeta,
      isOfflineFallback: isOfflineFallback,
    );
  }

  /// Фиксирует согласие локально и в Firebase Realtime Database для указанного uid.
  static Future<void> acceptPolicyVersion(
    String version, {
    String uid = '',
    String policyUrl = defaultPolicyUrl,
  }) async {
    final cleanVersion = version.trim();
    if (cleanVersion.isEmpty) return;

    final nowIso = DateTime.now().toIso8601String();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefAcceptedVersion, cleanVersion);
    await prefs.setString(_prefAcceptedAt, nowIso);

    if (uid.trim().isNotEmpty) {
      try {
        await FirebaseDatabase.instance
            .ref('users/${uid.trim()}/privacyConsent')
            .update({
          'version': cleanVersion,
          'acceptedAt': nowIso,
          'acceptedAtTs': ServerValue.timestamp,
          'policyUrl': policyUrl.trim().isEmpty
              ? defaultPolicyUrl
              : policyUrl.trim(),
        });
      } catch (_) {}
    }
  }

  /// Очищает локальное согласие (для отладки).
  static Future<void> resetConsent() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefAcceptedVersion);
    await prefs.remove(_prefAcceptedAt);
  }
}
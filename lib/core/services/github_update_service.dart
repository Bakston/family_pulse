import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_theme.dart';
import 'app_log_service.dart';

enum UpdateActivityStage {
  idle,
  downloading,
  installing,
}

class UpdateActivityState {
  final UpdateActivityStage stage;
  final double? progress; // 0.0 .. 1.0, null если размер неизвестен или идёт установка

  const UpdateActivityState({
    this.stage = UpdateActivityStage.idle,
    this.progress,
  });

  static const idleState = UpdateActivityState(stage: UpdateActivityStage.idle);
}

class GithubUpdateService {
  static const String owner = 'Bakston';
  static const String repo = 'family_pulse';
  static const String githubToken =
      ''; // Оставьте пустым для публичного репозитория

  static const MethodChannel _adminChannel = MethodChannel(
    'com.example.family_pulse/device_admin',
  );

  static const String _updateFileName = 'family_pulse_update.apk';
  static const String _prefVersionKey = 'pending_update_version';
  static const String _prefTotalBytesKey = 'pending_update_total_bytes';
  static const String _prefCompletedKey = 'pending_update_completed';

  static const String _prefLastCheckMsKey = 'last_update_check_ms';
  static const String _prefLastCheckAppVerKey = 'last_update_check_app_version';
  static const String _prefRateLimitUntilMsKey = 'update_rate_limit_until_ms';

  static const Duration _autoCheckInterval = Duration(hours: 24);
  static const Duration _rateLimitBackoff = Duration(hours: 6);

  static const String _logTag = 'GithubUpdate';

  static final ValueNotifier<UpdateActivityState> activityNotifier =
      ValueNotifier<UpdateActivityState>(UpdateActivityState.idleState);

  static String? _activeDownloadVersion;
  static String? _lastPromptedInstallVersion;
  static BuildContext? _latestContext;
  static bool _isInstallSheetOpen = false;
  static Future<void>? _checkInFlight;

  static void attachContext(BuildContext context) {
    if (context.mounted) {
      _latestContext = context;
    }
  }

  static BuildContext? _currentContext() {
    final ctx = _latestContext;
    if (ctx != null && ctx.mounted) {
      return ctx;
    }
    return null;
  }

  static void _showSnackBarMessage(String message) {
    final ctx = _currentContext();
    if (ctx == null) return;
    ScaffoldMessenger.of(ctx).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  static void _setDownloading(double? progress) {
    activityNotifier.value = UpdateActivityState(
      stage: UpdateActivityStage.downloading,
      progress: progress?.clamp(0.0, 1.0),
    );
  }

  static void _setInstalling() {
    activityNotifier.value = const UpdateActivityState(
      stage: UpdateActivityStage.installing,
      progress: null,
    );
  }

  static void _resetActivity() {
    activityNotifier.value = UpdateActivityState.idleState;
  }

  /// Возвращает путь в каталоге updates external-files-path name="updates" path="updates/".
  static Future<File> _getTargetApkFile() async {
    String? baseDirPath;
    try {
      baseDirPath = await _adminChannel.invokeMethod<String>(
        'getUpdateDirectoryPath',
      );
    } catch (e, st) {
      AppLogService.error(_logTag, 'getUpdateDirectoryPath: $e', st);
    }

    final Directory dir = Directory(
      (baseDirPath != null && baseDirPath.isNotEmpty)
          ? baseDirPath
          : '${Directory.systemTemp.path}/updates',
    );
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return File('${dir.path}/$_updateFileName');
  }

  static String _formatSizeMb(int bytes) {
    if (bytes <= 0) return '';
    final double mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} МБ';
  }

  static String _formatHttpErrorMessage(int statusCode, String body) {
    if (statusCode == 403) {
      final lower = body.toLowerCase();
      if (lower.contains('rate limit')) {
        return 'Превышен лимит запросов к GitHub API (60/час). Попробуйте позже или установите APK вручную.';
      }
      return 'GitHub отклонил запрос (HTTP 403). Проверьте сеть/ограничения доступа или установите APK вручную.';
    }
    return 'Не удалось проверить обновление (HTTP $statusCode)';
  }

  static Future<bool> _shouldRunAutoCheck(
    SharedPreferences prefs,
    String currentVer,
    String roleTag,
  ) async {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final rateLimitUntil = prefs.getInt(_prefRateLimitUntilMsKey) ?? 0;
    if (nowMs < rateLimitUntil) {
      final remainingMin = ((rateLimitUntil - nowMs) / 60000).ceil();
      AppLogService.info(
        _logTag,
        '[$roleTag] Автопроверка на паузе из-за rate limit (осталось ~$remainingMin мин)',
      );
      return false;
    }

    final lastAppVer = prefs.getString(_prefLastCheckAppVerKey);
    if (lastAppVer != null && lastAppVer != currentVer) {
      AppLogService.info(
        _logTag,
        '[$roleTag] Версия приложения изменилась ($lastAppVer -> $currentVer), запускаем проверку',
      );
      return true;
    }

    final lastCheckMs = prefs.getInt(_prefLastCheckMsKey) ?? 0;
    if (lastCheckMs <= 0) return true;

    final elapsedMs = nowMs - lastCheckMs;
    if (elapsedMs < _autoCheckInterval.inMilliseconds) {
      final remainingHours =
          ((_autoCheckInterval.inMilliseconds - elapsedMs) / 3600000)
              .toStringAsFixed(1);
      AppLogService.info(
        _logTag,
        '[$roleTag] Автопроверка пропущена (раз в 24ч, до следующей ~$remainingHours ч)',
      );
      return false;
    }

    return true;
  }

  /// Автоматическая проверка раз в сутки при входе ребёнка в лаунчер.
  static Future<void> runChildAutoUpdateCheck({
    BuildContext? context,
  }) async {
    await checkForUpdates(
      context,
      silent: true,
      autoDownload: false,
      force: false,
      roleTag: 'child_launcher',
    );
  }

  /// Автоматическая проверка раз в сутки при запуске приложения родителем.
  static Future<void> runParentAutoUpdateCheck({
    BuildContext? context,
  }) async {
    await checkForUpdates(
      context,
      silent: true,
      autoDownload: false,
      force: false,
      roleTag: 'parent_app',
    );
  }

  /// Проверка обновлений с GitHub Releases.
  /// - Автопроверка: silent: true, force: false (раз в 24 часа).
  /// - Ручная проверка: silent: false, force: true (без ожидания 24 часов).
  static Future<void> checkForUpdates(
    BuildContext? context, {
    bool silent = false,
    bool autoDownload = false,
    bool force = false,
    String roleTag = 'manual',
  }) {
    if (context != null && context.mounted) {
      _latestContext = context;
    }

    final existing = _checkInFlight;
    if (existing != null) {
      AppLogService.info(
        _logTag,
        '[$roleTag] Проверка уже выполняется, ждём текущий запрос',
      );
      return existing;
    }

    final future = _checkForUpdatesInternal(
      silent: silent,
      autoDownload: autoDownload,
      force: force,
      roleTag: roleTag,
    );
    _checkInFlight = future.whenComplete(() => _checkInFlight = null);
    return future;
  }

  static Future<void> _checkForUpdatesInternal({
    required bool silent,
    required bool autoDownload,
    required bool force,
    required String roleTag,
  }) async {
    final packageInfo = await PackageInfo.fromPlatform();
    final String currentVer = packageInfo.version;
    final prefs = await SharedPreferences.getInstance();

    if (silent && !force) {
      final shouldCheck = await _shouldRunAutoCheck(prefs, currentVer, roleTag);
      if (!shouldCheck) {
        return;
      }
    }

    AppLogService.info(
      _logTag,
      '[$roleTag] ${silent && !force ? "Авто" : "Ручная"} проверка обновлений (текущая: $currentVer)',
    );

    final url = Uri.parse(
      'https://api.github.com/repos/$owner/$repo/releases/latest',
    );

    final headers = <String, String>{
      'Accept': 'application/vnd.github+json',
      'User-Agent': 'FamilyPulse/$currentVer',
      if (githubToken.isNotEmpty) 'Authorization': 'Bearer $githubToken',
    };

    try {
      final response = await http
          .get(url, headers: headers)
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final nowMs = DateTime.now().millisecondsSinceEpoch;
        await prefs.setInt(_prefLastCheckMsKey, nowMs);
        await prefs.setString(_prefLastCheckAppVerKey, currentVer);
        await prefs.remove(_prefRateLimitUntilMsKey);

        final data = jsonDecode(response.body);
        final String latestTag = data['tag_name']?.toString() ?? '';
        final String releaseNotes = (data['body']?.toString() ?? '').trim();

        final List assets = data['assets'] ?? [];
        String? downloadUrl;
        int assetSizeBytes = 0;
        for (final asset in assets) {
          final String name = asset['name']?.toString() ?? '';
          if (name.endsWith('.apk')) {
            downloadUrl = asset['browser_download_url']?.toString();
            assetSizeBytes = int.tryParse(asset['size']?.toString() ?? '0') ?? 0;
            break;
          }
        }

        final String cleanLatest = latestTag
            .replaceAll(RegExp(r'[^0-9.]'), '')
            .split('.')
            .take(3)
            .join('.');
        final String cleanCurrent = currentVer
            .replaceAll(RegExp(r'[^0-9.]'), '')
            .split('.')
            .take(3)
            .join('.');

        if (cleanLatest.isNotEmpty &&
            cleanLatest != cleanCurrent &&
            downloadUrl != null) {
          AppLogService.info(
            _logTag,
            '[$roleTag] Найдена новая версия $cleanLatest (текущая: $cleanCurrent)',
          );
          final savedVer = prefs.getString(_prefVersionKey);
          final isCompleted = prefs.getBool(_prefCompletedKey) ?? false;
          final expectedTotal = prefs.getInt(_prefTotalBytesKey) ?? 0;
          final apkFile = await _getTargetApkFile();

          if (savedVer != cleanLatest) {
            _lastPromptedInstallVersion = null;
            await prefs.setString(_prefVersionKey, cleanLatest);
            await prefs.setBool(_prefCompletedKey, false);
            await prefs.remove(_prefTotalBytesKey);
            if (await apkFile.exists()) {
              await apkFile.delete();
            }
          }

          final bool fileExists = await apkFile.exists();
          final int currentSize = fileExists ? await apkFile.length() : 0;
          final int effectiveTotal =
              expectedTotal > 0 ? expectedTotal : assetSizeBytes;
          final bool readyToInstall = isCompleted &&
              fileExists &&
              currentSize > 0 &&
              (effectiveTotal <= 0 || currentSize == effectiveTotal);

          if (readyToInstall) {
            AppLogService.info(
              _logTag,
              '[$roleTag] APK v$cleanLatest готов к установке ($currentSize Б)',
            );
            _openReadyToInstallIfMounted(
              cleanLatest,
              apkFile,
              onlyOncePerVersion: silent,
            );
          } else if (_activeDownloadVersion == cleanLatest) {
            AppLogService.info(
              _logTag,
              '[$roleTag] Версия $cleanLatest уже скачивается в фоне',
            );
            if (!silent) {
              _showSnackBarMessage(
                'Обновление $cleanLatest уже скачивается в фоне',
              );
            }
          } else if (autoDownload) {
            unawaited(
              _downloadBackground(
                cleanLatest,
                downloadUrl,
                silentErrors: silent,
              ),
            );
          } else if (!silent) {
            _openAvailableUpdateIfMounted(
              version: cleanLatest,
              sizeBytes: assetSizeBytes > 0 ? assetSizeBytes : expectedTotal,
              releaseNotes: releaseNotes,
              downloadUrl: downloadUrl,
              hasPartialFile: currentSize > 0,
            );
          }
        } else {
          _lastPromptedInstallVersion = null;
          AppLogService.info(
            _logTag,
            '[$roleTag] Установлена актуальная версия ($currentVer)',
          );
          if (!silent) {
            _showSnackBarMessage('У вас установлена самая свежая версия!');
          }
        }
      } else {
        final msg = _formatHttpErrorMessage(response.statusCode, response.body);
        AppLogService.error(
          _logTag,
          '[$roleTag] HTTP ${response.statusCode}: ${response.body}',
        );
        if (response.statusCode == 403 &&
            response.body.toLowerCase().contains('rate limit')) {
          final untilMs =
              DateTime.now().add(_rateLimitBackoff).millisecondsSinceEpoch;
          await prefs.setInt(_prefRateLimitUntilMsKey, untilMs);
        }
        if (!silent) {
          _showSnackBarMessage(msg);
        }
      }
    } catch (e, st) {
      AppLogService.error(
        _logTag,
        '[$roleTag] Ошибка проверки обновления: $e',
        st,
      );
      if (!silent) {
        _showSnackBarMessage('Ошибка проверки обновления: $e');
      }
    }
  }

  static void _openAvailableUpdateIfMounted({
    required String version,
    required int sizeBytes,
    required String releaseNotes,
    required String downloadUrl,
    required bool hasPartialFile,
  }) {
    final ctx = _currentContext();
    if (ctx == null) return;
    _showAvailableUpdateSheet(
      ctx,
      version: version,
      sizeBytes: sizeBytes,
      releaseNotes: releaseNotes,
      downloadUrl: downloadUrl,
      hasPartialFile: hasPartialFile,
    );
  }

  static void _openReadyToInstallIfMounted(
    String version,
    File apkFile, {
    required bool onlyOncePerVersion,
  }) {
    final ctx = _currentContext();
    if (ctx == null) return;
    _showReadyToInstallSheet(
      ctx,
      version,
      apkFile,
      onlyOncePerVersion: onlyOncePerVersion,
    );
  }

  static void _showAvailableUpdateSheet(
    BuildContext context, {
    required String version,
    required int sizeBytes,
    required String releaseNotes,
    required String downloadUrl,
    required bool hasPartialFile,
  }) {
    bool showDetails = false;
    final String sizeLabel = _formatSizeMb(sizeBytes);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final bool isDark = theme.brightness == Brightness.dark;
    final Color borderColor =
        isDark ? AppTheme.darkButtonBorder : AppTheme.lightButtonBorder;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: borderColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Доступно обновление',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  hasPartialFile
                      ? 'Найдена незавершённая загрузка версии $version. Продолжить скачивание в фоне? Вы сможете пользоваться приложением.'
                      : 'Чтобы использовать актуальные функции, установите последнюю версию. Во время скачивания вы по-прежнему сможете пользоваться приложением.',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: theme.textTheme.bodyMedium?.color,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: colorScheme.primary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: borderColor),
                      ),
                      child: Icon(
                        Icons.system_update_rounded,
                        color: colorScheme.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'FamilyPulse',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            sizeLabel.isNotEmpty
                                ? 'Версия $version • $sizeLabel'
                                : 'Версия $version',
                            style: TextStyle(
                              fontSize: 13,
                              color: theme.textTheme.bodyMedium?.color,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setSheetState(() => showDetails = !showDetails),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Что нового',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        Icon(
                          showDetails
                              ? Icons.keyboard_arrow_up
                              : Icons.keyboard_arrow_down,
                          color: theme.textTheme.bodyMedium?.color,
                        ),
                      ],
                    ),
                  ),
                ),
                if (showDetails) ...[
                  Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(maxHeight: 160),
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppTheme.darkSurfaceElevated
                          : AppTheme.lightButtonFill,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: borderColor),
                    ),
                    child: SingleChildScrollView(
                      child: Text(
                        releaseNotes.isNotEmpty
                            ? releaseNotes
                            : 'Улучшения стабильности, безопасности сессии и работы обновлений.',
                        style: TextStyle(
                          fontSize: 13,
                          color: theme.textTheme.bodyMedium?.color,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                        ),
                        onPressed: () {
                          setSheetState(() => showDetails = !showDetails);
                        },
                        child: Text(showDetails ? 'Скрыть' : 'Подробнее'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                        ),
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          unawaited(
                            _downloadBackground(
                              version,
                              downloadUrl,
                            ),
                          );
                        },
                        child: Text(
                          hasPartialFile ? 'Докачать' : 'Обновить',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static void _showReadyToInstallSheet(
    BuildContext context,
    String version,
    File apkFile, {
    bool onlyOncePerVersion = false,
  }) {
    if (_isInstallSheetOpen) return;
    if (onlyOncePerVersion && _lastPromptedInstallVersion == version) return;

    _isInstallSheetOpen = true;
    _lastPromptedInstallVersion = version;

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final bool isDark = theme.brightness == Brightness.dark;
    final Color borderColor =
        isDark ? AppTheme.darkButtonBorder : AppTheme.lightButtonBorder;

    showModalBottomSheet(
      context: context,
      backgroundColor: colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: borderColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Обновление загружено',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: colorScheme.onSurface,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Версия $version скачана и готова к установке. Нажмите «Установить», чтобы обновиться.',
                style: TextStyle(
                  fontSize: 15,
                  color: theme.textTheme.bodyMedium?.color,
                ),
              ),
              const SizedBox(height: 24),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                ),
                onPressed: () {
                  Navigator.pop(sheetContext);
                  unawaited(_launchInstaller(apkFile));
                },
                child: const Text(
                  'Установить',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    ).whenComplete(() {
      _isInstallSheetOpen = false;
    });
  }

  static Future<void> _downloadBackground(
    String version,
    String downloadUrl, {
    bool silentErrors = false,
  }) async {
    if (_activeDownloadVersion == version) return;
    _activeDownloadVersion = version;
    _setDownloading(null);

    final packageInfo = await PackageInfo.fromPlatform();
    final prefs = await SharedPreferences.getInstance();
    final File apkFile = await _getTargetApkFile();
    int existingBytes = await apkFile.exists() ? await apkFile.length() : 0;
    AppLogService.info(
      _logTag,
      'Старт загрузки APK v$version (уже скачано: $existingBytes Б)',
    );

    final http.Client client = http.Client();
    try {
      final request = http.Request('GET', Uri.parse(downloadUrl));
      request.headers['User-Agent'] = 'FamilyPulse/${packageInfo.version}';
      if (githubToken.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $githubToken';
      }
      if (existingBytes > 0) {
        request.headers['Range'] = 'bytes=$existingBytes-';
      }

      final streamedResponse = await client
          .send(request)
          .timeout(const Duration(seconds: 20));
      final bool isPartial =
          streamedResponse.statusCode == 206 && existingBytes > 0;

      if (!isPartial) {
        existingBytes = 0;
        if (await apkFile.exists()) {
          await apkFile.delete();
        }
      }

      if (streamedResponse.statusCode == 200 ||
          streamedResponse.statusCode == 206) {
        final int contentLength = streamedResponse.contentLength ?? -1;
        final int totalBytes =
            contentLength > 0 ? existingBytes + contentLength : -1;
        if (totalBytes > 0) {
          await prefs.setInt(_prefTotalBytesKey, totalBytes);
        }

        int receivedBytes = existingBytes;
        if (totalBytes > 0) {
          _setDownloading(receivedBytes / totalBytes);
        }

        final sink = apkFile.openWrite(
          mode: isPartial ? FileMode.append : FileMode.write,
        );

        try {
          await for (final chunk in streamedResponse.stream) {
            sink.add(chunk);
            receivedBytes += chunk.length;
            if (totalBytes > 0) {
              _setDownloading(receivedBytes / totalBytes);
            }
          }
        } finally {
          await sink.flush();
          await sink.close();
        }

        await prefs.setString(_prefVersionKey, version);
        await prefs.setBool(_prefCompletedKey, true);
        _resetActivity();
        AppLogService.info(
          _logTag,
          'APK v$version загружен ($receivedBytes Б) -> ${apkFile.path}',
        );

        _openReadyToInstallIfMounted(
          version,
          apkFile,
          onlyOncePerVersion: silentErrors,
        );
      } else {
        _resetActivity();
        AppLogService.error(
          _logTag,
          'Ошибка загрузки APK v$version: HTTP ${streamedResponse.statusCode}',
        );
        if (!silentErrors) {
          _showSnackBarMessage(
            'Ошибка при скачивании файла обновления (HTTP ${streamedResponse.statusCode})',
          );
        }
      }
    } catch (e, st) {
      _resetActivity();
      AppLogService.error(_logTag, 'Ошибка загрузки v$version: $e', st);
      if (!silentErrors) {
        _showSnackBarMessage('Ошибка загрузки: $e');
      }
    } finally {
      client.close();
      if (_activeDownloadVersion == version) {
        _activeDownloadVersion = null;
      }
    }
  }

  static Future<void> _launchInstaller(File apkFile) async {
    _setInstalling();
    AppLogService.info(_logTag, 'Запуск установщика: ${apkFile.path}');
    try {
      final bool? started = await _adminChannel.invokeMethod<bool>(
        'installOwnUpdateApk',
        {'filePath': apkFile.path},
      );
      AppLogService.info(_logTag, 'installOwnUpdateApk вернул: $started');
      if (started == false) {
        _showSnackBarMessage(
          'Разрешите установку из этого источника в открывшихся настройках и нажмите «Установить» ещё раз',
        );
      }
    } catch (e, st) {
      AppLogService.error(_logTag, 'Ошибка запуска установщика: $e', st);
      _showSnackBarMessage('Не удалось запустить установщик: $e');
    } finally {
      Future<void>.delayed(const Duration(seconds: 4), () {
        if (activityNotifier.value.stage == UpdateActivityStage.installing) {
          _resetActivity();
        }
      });
    }
  }
}
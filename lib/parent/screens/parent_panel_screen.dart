import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_theme.dart';
import '../../core/services/app_log_service.dart';
import '../../core/services/chat_notification_service.dart';
import '../../core/services/family_chat_service.dart';
import '../../core/services/github_update_service.dart';
import '../../core/services/parent_security_service.dart';
import '../../core/services/privacy_consent_service.dart';
import '../../features/auth/initial_session_wrapper.dart';
import '../../features/chat/family_chat_screen.dart';
import '../../features/widgets/family_calendar_carousel.dart';
import '../../features/widgets/family_members_card.dart';
import '../../features/widgets/family_protection_card.dart';
import '../../features/widgets/parent_info_sheets.dart';
import '../../features/widgets/privacy_consent_sheet.dart';
import '../../features/widgets/user_avatar_widget.dart';
import 'add_child_screen.dart';
import 'child_detail_screen.dart';
import 'child_qr_display_screen.dart';
import 'generate_parent_qr_screen.dart';
import 'parent_profile_screen.dart';
import 'scan_second_parent_screen.dart';

class ParentPanelScreen extends StatefulWidget {
  final int? maxChildrenOverride;

  const ParentPanelScreen({
    super.key,
    this.maxChildrenOverride,
  });

  @override
  State<ParentPanelScreen> createState() => _ParentPanelScreenState();
}

class _ParentPanelScreenState extends State<ParentPanelScreen>
    with WidgetsBindingObserver {
  String _currentUid = '';
  String _localName = 'Вы';
  String _localRole = 'Родитель';
  String _localBirthDate = '';
  String _localAvatarHash = '';
  String _activeChatListenerKey = '';
  final DateTime _selectedCalendarDate = DateTime.now();
  bool _notificationsDisabledWarning = false;
  bool _didRunSilentUpdateCheck = false;
  bool _didRunPrivacyConsentCheck = false;

  Timer? _presenceTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadLocalProfile();
    _presenceTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      _updateMyPresence(isOnline: true);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _presenceTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _updateMyPresence(isOnline: true);
      _refreshNotificationPermissionState(requestIfNeeded: false);
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _updateMyPresence(isOnline: false);
    }
  }

  void _syncSystemUi(bool isDark) {
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: [SystemUiOverlay.top],
    );
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      ),
    );
  }

  void _ensureChatNotificationsStarted({
    required String chatId,
    required String uid,
  }) {
    if (chatId.isEmpty || uid.isEmpty) return;
    final key = '$uid::$chatId';
    if (_activeChatListenerKey == key) return;
    _activeChatListenerKey = key;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ChatNotificationService.startListening(
          chatId: chatId,
          currentMemberId: uid,
        ),
      );
    });
  }

  Future<void> _refreshNotificationPermissionState({
    bool requestIfNeeded = false,
  }) async {
    final bool granted = requestIfNeeded
        ? await ChatNotificationService.requestPermission()
        : await ChatNotificationService.isPermissionGranted();
    if (mounted && _notificationsDisabledWarning != !granted) {
      setState(() {
        _notificationsDisabledWarning = !granted;
      });
    }
  }

  Future<void> _updateMyPresence({required bool isOnline}) async {
    if (_currentUid.isEmpty) return;
    try {
      await FirebaseDatabase.instance.ref('users/$_currentUid').update({
        'isOnline': isOnline,
        'lastSeen': ServerValue.timestamp,
      });
    } catch (_) {}
  }

  Future<void> _verifyPrivacyConsent({required String uid}) async {
    if (_didRunPrivacyConsentCheck || !mounted) return;
    _didRunPrivacyConsentCheck = true;

    final status = await PrivacyConsentService.checkConsentStatus(uid: uid);
    if (!mounted || !status.isConsentRequired) return;

    final accepted = await PrivacyConsentUi.showMandatoryConsentDialog(
      context,
      status,
      uid: uid,
    );
    if (!accepted && mounted) {
      _didRunPrivacyConsentCheck = false;
    }
  }

  Future<void> _loadLocalProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final uid = (prefs.getString('user_uid') ?? '').trim();
    final name = prefs.getString('user_name') ?? 'Вы';
    final role = prefs.getString('user_role') ?? 'Родитель';
    final birthDate = prefs.getString('user_birth_date') ?? '';
    final avatarHash = prefs.getString('user_avatar_hash') ?? '';

    if (uid.isNotEmpty) {
      await prefs.setBool('parent_profile_ready_$uid', true);
    }

    if (!mounted) return;
    setState(() {
      _currentUid = uid;
      _localName = name;
      _localRole = role;
      _localBirthDate = birthDate;
      _localAvatarHash = avatarHash;
    });

    _updateMyPresence(isOnline: true);
    await _refreshNotificationPermissionState(requestIfNeeded: true);

    if (mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _verifyPrivacyConsent(uid: uid);
        if (!_didRunSilentUpdateCheck) {
          _didRunSilentUpdateCheck = true;
          GithubUpdateService.checkForUpdates(context, silent: true);
        }
      });
    }
  }

  Future<void> _openMyProfile() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const ParentProfileScreen()),
    );
    _loadLocalProfile();
  }

  int? _resolveMaxChildrenByTariff(Map<dynamic, dynamic> myData) {
    if (widget.maxChildrenOverride != null) {
      return widget.maxChildrenOverride;
    }
    final direct = int.tryParse(myData['tariffMaxChildren']?.toString() ?? '');
    if (direct != null && direct > 0) return direct;

    if (myData['subscription'] is Map) {
      final sub = Map<dynamic, dynamic>.from(myData['subscription'] as Map);
      final subLimit = int.tryParse(sub['maxChildren']?.toString() ?? '');
      if (subLimit != null && subLimit > 0) return subLimit;
    }

    final plan = (myData['tariffPlan'] ?? myData['plan'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    switch (plan) {
      case 'free':
      case 'basic':
      case 'start':
        return 1;
      case 'family':
      case 'plus':
        return 3;
      case 'pro':
      case 'unlimited':
        return null;
      default:
        return null;
    }
  }

  bool _isParentOnline(Map<dynamic, dynamic> userData) {
    if (userData['isOnline'] == false) return false;
    final int lastSeen =
        int.tryParse(userData['lastSeen']?.toString() ?? '0') ?? 0;
    if (lastSeen <= 0) return false;
    return (DateTime.now().millisecondsSinceEpoch - lastSeen) <= 3 * 60 * 1000;
  }

  bool _isChildOnline(Map<dynamic, dynamic> childData) {
    final int nowMs = DateTime.now().millisecondsSinceEpoch;
    int lastActivity =
        int.tryParse(childData['lastSeen']?.toString() ?? '0') ?? 0;

    if (childData['location'] is Map) {
      final loc = Map<dynamic, dynamic>.from(childData['location'] as Map);
      final locTs = int.tryParse(loc['timestamp']?.toString() ?? '0') ?? 0;
      if (locTs > lastActivity) lastActivity = locTs;
    }

    if (lastActivity <= 0) return false;
    return (nowMs - lastActivity) <= 5 * 60 * 1000;
  }

  FamilyProtectionReport _evaluateFamilyProtection({
    required List<MapEntry<String, Map<dynamic, dynamic>>> familyChildren,
    required bool hasSecondParent,
  }) {
    final int nowMillis = DateTime.now().millisecondsSinceEpoch;
    const int thirtyMinutesMs = 30 * 60 * 1000;

    final linkedChildren = familyChildren
        .where((e) => e.value['isLinked'] == true)
        .map((e) => e.value)
        .toList();

    int linkPoints = 0;
    String linkSub = 'Добавьте ребёнка и привяжите его устройство';
    if (linkedChildren.isNotEmpty) {
      linkPoints = 30;
      linkSub = 'Привязано устройств: ${linkedChildren.length}';
    } else if (familyChildren.isNotEmpty) {
      linkPoints = 15;
      linkSub = 'Профиль создан, ожидается сканирование QR-кода';
    }

    bool hasFreshGps = false;
    for (final child in linkedChildren) {
      if (child['location'] is Map) {
        final loc = Map<dynamic, dynamic>.from(child['location'] as Map);
        final lat = loc['latitude'];
        final ts = int.tryParse(loc['timestamp']?.toString() ?? '0') ?? 0;
        if (lat != null && (nowMillis - ts) <= thirtyMinutesMs) {
          hasFreshGps = true;
          break;
        }
      }
    }
    final int gpsPoints = hasFreshGps ? 25 : 0;

    final bool hasAppControl = linkedChildren.any(
      (child) =>
          child['installedApps'] is Map &&
          (child['installedApps'] as Map).isNotEmpty,
    );
    final int appPoints = hasAppControl ? 20 : 0;

    final bool hasGeofences = linkedChildren.any(
      (child) =>
          child['geofences'] is Map &&
          (child['geofences'] as Map).isNotEmpty,
    );
    final int zonePoints = hasGeofences ? 15 : 0;

    bool allBatteriesOk = linkedChildren.isNotEmpty;
    for (final child in linkedChildren) {
      if (child['location'] is Map) {
        final loc = Map<dynamic, dynamic>.from(child['location'] as Map);
        final bat =
            int.tryParse(loc['batteryLevel']?.toString() ?? '100') ?? 100;
        if (bat <= 20) {
          allBatteriesOk = false;
          break;
        }
      }
    }
    final int extraPoints =
        (allBatteriesOk ? 5 : 0) + (hasSecondParent ? 5 : 0);

    final totalPercent =
        (linkPoints + gpsPoints + appPoints + zonePoints + extraPoints)
            .clamp(0, 100);

    String summary;
    if (familyChildren.isEmpty) {
      summary = 'Добавьте ребёнка для запуска защиты';
    } else if (linkedChildren.isEmpty) {
      summary = 'Ожидается привязка устройства ребёнка';
    } else if (!hasFreshGps) {
      summary = 'Нет свежего сигнала GPS от устройства';
    } else if (!hasGeofences) {
      summary = 'Рекомендуем добавить геозоны (Дом, Школа)';
    } else if (totalPercent >= 90) {
      summary = 'Все системы защиты активны и в норме';
    } else {
      summary = 'Нажмите для просмотра рекомендаций';
    }

    return FamilyProtectionReport(
      percent: totalPercent,
      summary: summary,
      criteria: [
        FamilyProtectionCriterion(
          title: 'Привязка устройств детей',
          subtitle: linkSub,
          earnedPoints: linkPoints,
          maxPoints: 30,
          isCompleted: linkPoints == 30,
        ),
        FamilyProtectionCriterion(
          title: 'Активная геолокация GPS',
          subtitle: hasFreshGps
              ? 'Координаты обновляются в реальном времени'
              : 'Нет свежих координат за последние 30 минут',
          earnedPoints: gpsPoints,
          maxPoints: 25,
          isCompleted: hasFreshGps,
        ),
        FamilyProtectionCriterion(
          title: 'Контроль приложений и времени',
          subtitle: hasAppControl
              ? 'Список приложений и статистика синхронизированы'
              : 'Ожидается синхронизация приложений ребёнка',
          earnedPoints: appPoints,
          maxPoints: 20,
          isCompleted: hasAppControl,
        ),
        FamilyProtectionCriterion(
          title: 'Безопасные геозоны',
          subtitle: hasGeofences
              ? 'Важные точки (Дом/Школа) настроены'
              : 'Добавьте геозоны в карточке ребёнка',
          earnedPoints: zonePoints,
          maxPoints: 15,
          isCompleted: hasGeofences,
        ),
        FamilyProtectionCriterion(
          title: 'Заряд батареи и второй родитель',
          subtitle:
              'Батарея > 20%: ${allBatteriesOk ? 'да' : 'низкий заряд'} • Второй родитель: ${hasSecondParent ? 'подключён' : 'нет'}',
          earnedPoints: extraPoints,
          maxPoints: 10,
          isCompleted: extraPoints == 10,
        ),
      ],
    );
  }

  Future<void> _handleScanButtonTap() async {
    final cameraStatus = await Permission.camera.request();
    if (!mounted) return;

    if (cameraStatus.isGranted) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const ScanSecondParentScreen()),
      );
    } else if (cameraStatus.isPermanentlyDenied) {
      showDialog(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Требуется доступ к камере'),
          content: const Text(
            'Доступ к камере заблокирован в настройках устройства. Разрешите доступ в настройках приложения для сканирования QR-кода.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Отмена'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                openAppSettings();
              },
              child: const Text('Открыть настройки'),
            ),
          ],
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Для сканирования QR-кода необходим доступ к камере.'),
        ),
      );
    }
  }

  Future<void> _performLogout() async {
    _activeChatListenerKey = '';
    await ChatNotificationService.stopListening();
    await _updateMyPresence(isOnline: false);
    await ParentSecurityService.clearPin(clearBackup: true);
    ParentSecurityService.isSessionUnlocked = false;

    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('saved_device_uid');
    await prefs.remove('user_type');
    await prefs.remove('user_uid');
    await prefs.remove('user_name');
    await prefs.remove('user_role');
    await prefs.remove('user_birth_date');
    await prefs.remove('user_avatar_hash');

    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => const InitialSessionWrapper()),
      (route) => false,
    );
  }

  String _themeModeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.system:
        return 'Система';
      case ThemeMode.light:
        return 'Светлая';
      case ThemeMode.dark:
        return 'Тёмная';
    }
  }

  Future<void> _showThemePickerSheet(BuildContext context) async {
    final theme = Theme.of(context);
    ThemeMode selectedMode = AppTheme.themeModeNotifier.value;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          Widget buildOption({
            required ThemeMode mode,
            required String title,
            required String subtitle,
            required IconData icon,
          }) {
            final bool isSelected = selectedMode == mode;
            return ListTile(
              leading: Icon(
                icon,
                color: isSelected
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
              ),
              title: Text(
                title,
                style: TextStyle(
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              subtitle: Text(subtitle),
              trailing: isSelected
                  ? Icon(
                      Icons.check_circle_rounded,
                      color: theme.colorScheme.primary,
                    )
                  : null,
              onTap: () async {
                setSheetState(() => selectedMode = mode);
                await AppTheme.setThemeMode(mode);
                if (sheetContext.mounted) {
                  Navigator.pop(sheetContext);
                }
              },
            );
          }

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: theme.dividerColor,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    child: Text(
                      'Тема оформления',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  buildOption(
                    mode: ThemeMode.system,
                    title: 'Система',
                    subtitle: 'Следовать настройкам устройства',
                    icon: Icons.brightness_auto_rounded,
                  ),
                  buildOption(
                    mode: ThemeMode.light,
                    title: 'Светлая',
                    subtitle: 'Всегда светлый интерфейс',
                    icon: Icons.light_mode_rounded,
                  ),
                  buildOption(
                    mode: ThemeMode.dark,
                    title: 'Тёмная',
                    subtitle: 'Всегда тёмный интерфейс',
                    icon: Icons.dark_mode_rounded,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showSettingsSheet(BuildContext context) async {
    final theme = Theme.of(context);
    final activeMode = AppTheme.themeModeNotifier.value;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: theme.dividerColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              ListTile(
                leading: const Icon(
                  Icons.palette_rounded,
                  color: Colors.deepPurple,
                ),
                title: const Text('Темы'),
                subtitle: Text(_themeModeLabel(activeMode)),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _showThemePickerSheet(context);
                },
              ),
              ListTile(
                leading: const Icon(Icons.bug_report_rounded, color: Colors.indigo),
                title: const Text('Логи'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  AppLogService.showLogsBottomSheet(context);
                },
              ),
              ListTile(
                leading: const Icon(Icons.privacy_tip_rounded, color: Colors.teal),
                title: const Text('Политика конфиденциальности'),
                onTap: () async {
                  Navigator.pop(sheetContext);
                  await PrivacyConsentUi.showPolicyViewerSheet(
                    context,
                    uid: _currentUid,
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.info_outline_rounded, color: Colors.blueGrey),
                title: const Text('О приложении'),
                onTap: () async {
                  Navigator.pop(sheetContext);
                  await ParentInfoSheets.showAboutApp(
                    context,
                    onCheckUpdates: () => GithubUpdateService.checkForUpdates(
                      context,
                      silent: false,
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.workspace_premium_rounded, color: Colors.amber),
                title: const Text('Тарифы'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  ParentInfoSheets.showTariffs(context);
                },
              ),
              const Divider(height: 12),
              ListTile(
                leading: const Icon(Icons.logout, color: Colors.redAccent),
                title: const Text('Выход'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _performLogout();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStreamErrorCard(ThemeData theme, String label, Object? error) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.colorScheme.error.withValues(alpha: 0.5)),
      ),
      child: Text(
        'Ошибка загрузки ($label): ${error ?? 'неизвестно'}',
        style: TextStyle(color: theme.colorScheme.error, fontSize: 13),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    _syncSystemUi(isDark);

    return StreamBuilder<DatabaseEvent>(
      stream: _currentUid.isEmpty
          ? const Stream.empty()
          : FirebaseDatabase.instance.ref('users/$_currentUid').onValue,
      builder: (context, userSnapshot) {
        if (userSnapshot.hasError) {
          AppLogService.error('PARENT_USERS_STREAM', userSnapshot.error!);
        }

        Map<dynamic, dynamic> myData = {};
        final rawUser = userSnapshot.data?.snapshot.value;
        if (rawUser is Map) {
          myData = Map<dynamic, dynamic>.from(rawUser);
        }

        final myName = myData['name']?.toString() ?? _localName;
        final myRole = myData['familyRole']?.toString() ?? _localRole;
        final myBirthDate = myData['birthDate']?.toString() ?? _localBirthDate;
        final myAvatarHash =
            myData['avatarHash']?.toString() ?? _localAvatarHash;
        final linkedParentUid = myData['linkedParent']?.toString().trim();
        final bool hasSecondParent =
            linkedParentUid != null && linkedParentUid.isNotEmpty;
        final int? maxChildrenByTariff = _resolveMaxChildrenByTariff(myData);

        return StreamBuilder<DatabaseEvent>(
          stream: FirebaseDatabase.instance.ref('children').onValue,
          builder: (context, childrenSnapshot) {
            if (childrenSnapshot.hasError) {
              AppLogService.error(
                'PARENT_CHILDREN_STREAM',
                childrenSnapshot.error!,
              );
            }

            final List<MapEntry<String, Map<dynamic, dynamic>>> familyChildren =
                [];

            final rawChildren = childrenSnapshot.data?.snapshot.value;
            if (rawChildren is Map) {
              final childrenMap = Map<dynamic, dynamic>.from(rawChildren);

              childrenMap.forEach((key, value) {
                if (value is! Map) return;
                final childData = Map<dynamic, dynamic>.from(value);
                final childParentUid = childData['parentUid']?.toString();

                final bool isFamilyChild = (childParentUid == _currentUid) ||
                    (hasSecondParent && childParentUid == linkedParentUid);

                if (isFamilyChild) {
                  familyChildren.add(MapEntry(key.toString(), childData));
                }
              });
            }

            final protectionReport = _evaluateFamilyProtection(
              familyChildren: familyChildren,
              hasSecondParent: hasSecondParent,
            );

            final String familyChatId =
                FamilyChatService.resolveFamilyChatId(
              primaryParentUid: _currentUid,
              linkedParentUid: linkedParentUid,
            );

            _ensureChatNotificationsStarted(
              chatId: familyChatId,
              uid: _currentUid,
            );

            final List<String> allMemberIds = [
              _currentUid,
              if (hasSecondParent) linkedParentUid,
              ...familyChildren.map((e) => e.key),
            ];

            return StreamBuilder<DatabaseEvent>(
              stream: familyChatId.isEmpty
                  ? const Stream.empty()
                  : FirebaseDatabase.instance
                      .ref('familyChats/$familyChatId')
                      .onValue,
              builder: (context, chatSnapshot) {
                if (chatSnapshot.hasError) {
                  AppLogService.error(
                    'PARENT_CHAT_STREAM',
                    chatSnapshot.error!,
                  );
                }

                int unreadCount = 0;
                final rawChat = chatSnapshot.data?.snapshot.value;
                if (rawChat is Map) {
                  final chatData = Map<dynamic, dynamic>.from(rawChat);
                  if (chatData['unreadBy'] is Map) {
                    final unreadMap = Map<dynamic, dynamic>.from(
                      chatData['unreadBy'] as Map,
                    );
                    unreadCount = int.tryParse(
                          unreadMap[_currentUid]?.toString() ?? '0',
                        ) ??
                        0;
                  }
                }

                return Scaffold(
                  backgroundColor: theme.scaffoldBackgroundColor,
                  appBar: AppBar(
                    centerTitle: true,
                    elevation: 0,
                    backgroundColor: theme.scaffoldBackgroundColor,
                    title: const Text(
                      'ПАНЕЛЬ РОДИТЕЛЯ',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  body: SafeArea(
                    bottom: false,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                      children: [
                        if (childrenSnapshot.hasError) ...[
                          _buildStreamErrorCard(
                            theme,
                            'дети',
                            childrenSnapshot.error,
                          ),
                          const SizedBox(height: 12),
                        ],
                        FamilyCalendarCarousel(
                          selectedDate: _selectedCalendarDate,
                          interactive: false,
                          events: const [],
                        ),
                        const SizedBox(height: 14),
                        _ParentGridSection(
                          currentUid: _currentUid,
                          myName: myName,
                          myRole: myRole,
                          myBirthDate: myBirthDate,
                          myAvatarHash: myAvatarHash,
                          linkedParentUid: linkedParentUid,
                          hasSecondParent: hasSecondParent,
                          familyChildren: familyChildren,
                          maxChildrenByTariff: maxChildrenByTariff,
                          isParentOnline: _isParentOnline,
                          isChildOnline: _isChildOnline,
                          onOpenMyProfile: _openMyProfile,
                          onMemberTap: (info) =>
                              ParentInfoSheets.showMemberInfo(context, info),
                          onAddSecondParentTap: () =>
                              ParentInfoSheets.showAddSecondMember(
                            context,
                            onGenerateQr: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const GenerateParentQrScreen(),
                              ),
                            ),
                            onScanQr: _handleScanButtonTap,
                          ),
                          onLinkedChildTap: (childId, childName) =>
                              Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ChildDetailScreen(
                                childId: childId,
                                childName: childName,
                              ),
                            ),
                          ),
                          onUnlinkedChildTap: (childId, childName) =>
                              Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ChildQrDisplayScreen(
                                childId: childId,
                                childName: childName,
                              ),
                            ),
                          ),
                          onAddChildTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const AddChildScreen(),
                            ),
                          ),
                        ),
                        if (_notificationsDisabledWarning) ...[
                          const SizedBox(height: 14),
                          _NotificationWarningBanner(
                            onOpenSettings: () => openAppSettings(),
                          ),
                        ],
                      ],
                    ),
                  ),
                  bottomNavigationBar: _ParentBottomBar(
                    unreadChatCount: unreadCount,
                    protectionPercent: protectionReport.percent,
                    onChatTap: () {
                      if (familyChatId.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Семейный чат пока недоступен'),
                          ),
                        );
                        return;
                      }
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => FamilyChatScreen(
                            chatId: familyChatId,
                            currentUserId: _currentUid,
                            currentUserName: '$myRole $myName',
                            currentUserRole: 'parent',
                            allFamilyMemberIds: allMemberIds,
                          ),
                        ),
                      );
                    },
                    onProtectionTap: () =>
                        ParentInfoSheets.showProtectionDetails(
                      context,
                      protectionReport,
                    ),
                    onSettingsTap: () => _showSettingsSheet(context),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

class _ParentGridSection extends StatelessWidget {
  final String currentUid;
  final String myName;
  final String myRole;
  final String myBirthDate;
  final String myAvatarHash;
  final String? linkedParentUid;
  final bool hasSecondParent;
  final List<MapEntry<String, Map<dynamic, dynamic>>> familyChildren;
  final int? maxChildrenByTariff;
  final bool Function(Map<dynamic, dynamic> userData) isParentOnline;
  final bool Function(Map<dynamic, dynamic> childData) isChildOnline;
  final VoidCallback onOpenMyProfile;
  final void Function(FamilyMemberInfo info) onMemberTap;
  final VoidCallback onAddSecondParentTap;
  final void Function(String childId, String childName) onLinkedChildTap;
  final void Function(String childId, String childName) onUnlinkedChildTap;
  final VoidCallback onAddChildTap;

  const _ParentGridSection({
    required this.currentUid,
    required this.myName,
    required this.myRole,
    required this.myBirthDate,
    required this.myAvatarHash,
    required this.linkedParentUid,
    required this.hasSecondParent,
    required this.familyChildren,
    required this.maxChildrenByTariff,
    required this.isParentOnline,
    required this.isChildOnline,
    required this.onOpenMyProfile,
    required this.onMemberTap,
    required this.onAddSecondParentTap,
    required this.onLinkedChildTap,
    required this.onUnlinkedChildTap,
    required this.onAddChildTap,
  });

  Widget _buildSecondParentCell(BuildContext context) {
    final partnerUid = linkedParentUid?.trim() ?? '';
    if (!hasSecondParent || partnerUid.isEmpty) {
      return _AddSlotTile(
        icon: Icons.person_add_alt_1_rounded,
        title: 'Второй родитель',
        subtitle: 'Добавить по QR',
        onTap: onAddSecondParentTap,
      );
    }

    return StreamBuilder<DatabaseEvent>(
      stream: FirebaseDatabase.instance.ref('users/$partnerUid').onValue,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _AddSlotTile(
            icon: Icons.error_outline_rounded,
            title: 'Второй родитель',
            subtitle: 'Ошибка доступа',
            onTap: onAddSecondParentTap,
          );
        }
        final raw = snapshot.data?.snapshot.value;
        if (raw is! Map) {
          return const _GridSurface(
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          );
        }
        final data = Map<dynamic, dynamic>.from(raw);
        final name = data['name']?.toString() ?? 'Родитель';
        final role = data['familyRole']?.toString() ?? 'Родитель';
        final birth = data['birthDate']?.toString() ?? '';
        final avatar = data['avatarHash']?.toString() ?? '';
        final online = isParentOnline(data);

        return _MemberGridTile(
          name: '$role $name',
          subtitle: online ? 'В сети' : 'Не в сети',
          statusColor: online ? AppTheme.successColor : Colors.redAccent,
          avatarBase64: avatar,
          fallbackIcon: Icons.person_rounded,
          onTap: () => onMemberTap(
            FamilyMemberInfo(
              name: name,
              role: role,
              birthDate: birth,
              avatarHash: avatar,
              isMe: false,
              isOnline: online,
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool canAddChild = maxChildrenByTariff == null ||
        familyChildren.length < maxChildrenByTariff!;

    final List<Widget> childTiles = <Widget>[
      ...familyChildren.map<Widget>((entry) {
        final childId = entry.key;
        final childData = entry.value;
        final name = childData['name']?.toString() ?? 'Ребёнок';
        final role = childData['familyRole']?.toString() ?? 'Ребёнок';
        final avatar = childData['avatarHash']?.toString() ?? '';
        final bool isLinked = childData['isLinked'] == true;
        final bool isOnline = isLinked && isChildOnline(childData);

        return _MemberGridTile(
          name: '$role $name',
          subtitle: !isLinked
              ? 'Ждёт привязки'
              : (isOnline ? 'В сети' : 'Офлайн'),
          statusColor: !isLinked
              ? AppTheme.warningColor
              : (isOnline ? AppTheme.successColor : Colors.redAccent),
          avatarBase64: avatar,
          fallbackIcon:
              isLinked ? Icons.child_care_rounded : Icons.hourglass_top_rounded,
          onTap: () => isLinked
              ? onLinkedChildTap(childId, name)
              : onUnlinkedChildTap(childId, name),
        );
      }),
      if (canAddChild)
        _AddSlotTile(
          icon: Icons.child_care_rounded,
          title: 'Добавить ребёнка',
          subtitle: maxChildrenByTariff != null
              ? '${familyChildren.length} из $maxChildrenByTariff'
              : 'Новый профиль',
          onTap: onAddChildTap,
        ),
    ];

    final List<Widget> childRows = <Widget>[];
    for (int i = 0; i < childTiles.length; i += 2) {
      final Widget left = childTiles[i];
      final Widget right = (i + 1 < childTiles.length)
          ? childTiles[i + 1]
          : const SizedBox.shrink();
      childRows.add(
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(
            children: [
              Expanded(child: left),
              const SizedBox(width: 12),
              Expanded(child: right),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _MemberGridTile(
                name: '$myRole $myName',
                subtitle: 'Вы • В сети',
                statusColor: AppTheme.successColor,
                avatarBase64: myAvatarHash,
                fallbackIcon: Icons.person_rounded,
                onTap: onOpenMyProfile,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: _buildSecondParentCell(context)),
          ],
        ),
        ...childRows,
      ],
    );
  }
}

class _GridSurface extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final bool dashed;

  const _GridSurface({
    required this.child,
    this.onTap,
    this.dashed = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final borderColor = isDark
        ? AppTheme.darkButtonBorder
        : AppTheme.lightButtonBorder;

    return Material(
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: borderColor,
          width: dashed ? 1.4 : 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 128,
          child: child,
        ),
      ),
    );
  }
}

class _MemberGridTile extends StatelessWidget {
  final String name;
  final String subtitle;
  final Color statusColor;
  final String avatarBase64;
  final IconData fallbackIcon;
  final VoidCallback onTap;

  const _MemberGridTile({
    required this.name,
    required this.subtitle,
    required this.statusColor,
    required this.avatarBase64,
    required this.fallbackIcon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _GridSurface(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            UserAvatarWidget(
              avatarBase64: avatarBase64,
              radius: 26,
              fallbackIcon: fallbackIcon,
              fallbackBackgroundColor:
                  theme.colorScheme.primary.withValues(alpha: 0.12),
              fallbackIconColor: theme.colorScheme.primary,
              borderWidth: 2.5,
              borderColor: statusColor,
              showShadow: false,
              updateNotifier: GithubUpdateService.activityNotifier,
            ),
            const SizedBox(height: 8),
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: statusColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddSlotTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _AddSlotTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _GridSurface(
      dashed: true,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              height: 44,
              child: Icon(
                icon,
                size: 28,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                color: theme.textTheme.bodyMedium?.color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationWarningBanner extends StatelessWidget {
  final VoidCallback onOpenSettings;

  const _NotificationWarningBanner({required this.onOpenSettings});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isDark
            ? AppTheme.warningColor.withValues(alpha: 0.14)
            : Colors.amber.shade50,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppTheme.warningColor.withValues(alpha: 0.6),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.notifications_off_rounded,
            color: AppTheme.warningColor,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Уведомления отключены — включите для запросов ребёнка',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
          TextButton(
            onPressed: onOpenSettings,
            child: const Text('Включить'),
          ),
        ],
      ),
    );
  }
}

class _ParentBottomBar extends StatelessWidget {
  final int unreadChatCount;
  final int protectionPercent;
  final VoidCallback onChatTap;
  final VoidCallback onProtectionTap;
  final VoidCallback onSettingsTap;

  const _ParentBottomBar({
    required this.unreadChatCount,
    required this.protectionPercent,
    required this.onChatTap,
    required this.onProtectionTap,
    required this.onSettingsTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final protectionColor = protectionPercent >= 80
        ? AppTheme.successColor
        : (protectionPercent >= 50 ? AppTheme.warningColor : AppTheme.errorColor);

    final barFill = isDark
        ? const Color(0xFF151922)
        : theme.colorScheme.surface;
    final barBorder = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : AppTheme.lightButtonBorder;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: Material(
          color: barFill,
          shape: StadiumBorder(
            side: BorderSide(color: barBorder, width: 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: _BottomBarButton(
                    icon: Icons.chat_bubble_rounded,
                    label: 'Чат',
                    badgeCount: unreadChatCount,
                    color: theme.colorScheme.primary,
                    onTap: onChatTap,
                  ),
                ),
                Expanded(
                  child: _BottomBarButton(
                    icon: Icons.shield_rounded,
                    label: 'Защита $protectionPercent%',
                    color: protectionColor,
                    onTap: onProtectionTap,
                  ),
                ),
                Expanded(
                  child: _BottomBarButton(
                    icon: Icons.settings_rounded,
                    label: 'Настройки',
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.85),
                    onTap: onSettingsTap,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomBarButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final int badgeCount;
  final Color color;
  final VoidCallback onTap;

  const _BottomBarButton({
    required this.icon,
    required this.label,
    this.badgeCount = 0,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(icon, size: 22, color: color),
                if (badgeCount > 0)
                  Positioned(
                    top: -5,
                    right: -9,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.errorColor,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        badgeCount > 99 ? '99+' : '$badgeCount',
                        style: const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
} 
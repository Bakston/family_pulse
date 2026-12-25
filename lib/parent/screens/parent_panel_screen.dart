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
import '../../features/widgets/about_app_sheet.dart';
import '../../features/widgets/family_calendar_carousel.dart';
import '../../features/widgets/family_member_tile.dart';
import '../../features/widgets/family_protection_card.dart';
import '../../features/widgets/parent_bottom_bar.dart';
import '../../features/widgets/parent_info_sheets.dart';
import '../../features/widgets/parent_settings_sheet.dart';
import '../../features/widgets/privacy_consent_sheet.dart';
import '../../features/widgets/privacy_policy_sheet.dart';
import '../../features/widgets/soft_surface.dart';
import '../../features/widgets/tariffs_sheet.dart';
import '../../features/widgets/theme_picker_sheet.dart';
import '../../core/models/family_member_info.dart';
import 'add_child_screen.dart';
import 'child_detail_screen.dart';
import 'child_qr_display_screen.dart';
import 'generate_parent_qr_screen.dart';
import 'parent_profile_screen.dart';
import 'scan_second_parent_screen.dart';

class ParentPanelScreen extends StatefulWidget {
  final int? maxChildrenOverride;

  const ParentPanelScreen({super.key, this.maxChildrenOverride});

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
          unawaited(
            GithubUpdateService.runParentAutoUpdateCheck(context: context),
          );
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
          child['geofences'] is Map && (child['geofences'] as Map).isNotEmpty,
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
        (linkPoints + gpsPoints + appPoints + zonePoints + extraPoints).clamp(
          0,
          100,
        );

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

  Future<void> _showSettingsSheet(
    BuildContext context, {
    String? currentPlan,
  }) async {
    final activeMode = AppTheme.themeModeNotifier.value;

    await ParentSettingsSheet.show(
      context,
      activeThemeMode: activeMode,
      onThemeTap: () {
        unawaited(ThemePickerSheet.show(context));
      },
      onLogsTap: () {
        unawaited(AppLogService.showLogsBottomSheet(context));
      },
      onPrivacyTap: () async {
        final status = _currentUid.isEmpty
            ? null
            : await PrivacyConsentService.checkConsentStatus(uid: _currentUid);
        if (!context.mounted) return;
        await PrivacyPolicySheet.show(
          context,
          consentStatus: status,
          onOpenFullPolicy: () {
            unawaited(
              PrivacyConsentUi.showPolicyViewerSheet(context, uid: _currentUid),
            );
          },
        );
      },
      onAboutTap: () async {
        await AboutAppSheet.show(
          context,
          onCheckUpdates: () => GithubUpdateService.checkForUpdates(
            context,
            silent: false,
            force: true,
            roleTag: 'about_sheet',
          ),
        );
      },
      onTariffsTap: () {
        unawaited(TariffsSheet.show(context, currentPlan: currentPlan));
      },
      onLogoutTap: _performLogout,
    );
  }

  Widget _buildStreamErrorCard(
    SoftThemeExtension soft,
    String label,
    Object? error,
  ) {
    return SoftSurface(
      radius: 18,
      borderColor: AppTheme.errorColor.withValues(alpha: 0.6),
      child: Text(
        'Ошибка загрузки ($label): ${error ?? 'неизвестно'}',
        style: const TextStyle(color: AppTheme.errorColor, fontSize: 13),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);
    _syncSystemUi(soft.isDark);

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
        final currentPlan = (myData['tariffPlan'] ?? myData['plan'])
            ?.toString();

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

                final bool isFamilyChild =
                    (childParentUid == _currentUid) ||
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

            final String familyChatId = FamilyChatService.resolveFamilyChatId(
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
                    unreadCount =
                        int.tryParse(
                          unreadMap[_currentUid]?.toString() ?? '0',
                        ) ??
                        0;
                  }
                }

                return Scaffold(
                  backgroundColor: soft.background,
                  appBar: AppBar(
                    centerTitle: true,
                    elevation: 0,
                    backgroundColor: soft.background,
                    title: Text(
                      'ПАНЕЛЬ РОДИТЕЛЯ',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: soft.textPrimary,
                      ),
                    ),
                  ),
                  body: SafeArea(
                    bottom: false,
                    child: ListView(
                      padding: const EdgeInsets.only(top: 12, bottom: 104),
                      children: [
                        if (childrenSnapshot.hasError) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: _buildStreamErrorCard(
                              soft,
                              'дети',
                              childrenSnapshot.error,
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        FamilyCalendarCarousel(
                          selectedDate: _selectedCalendarDate,
                          interactive: false,
                          events: const [],
                        ),
                        const SizedBox(height: 18),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 16, 10),
                          child: Text(
                            'ЧЛЕНЫ СЕМЬИ',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.1,
                              color: soft.textSecondary,
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: _ParentGridSection(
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
                            onMemberTap: (FamilyMemberInfo info) =>
                                ParentInfoSheets.showMemberInfo(context, info),
                            onAddSecondParentTap: () =>
                                ParentInfoSheets.showAddSecondMember(
                                  context,
                                  onGenerateQr: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          const GenerateParentQrScreen(),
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
                        ),
                        if (_notificationsDisabledWarning) ...[
                          const SizedBox(height: 14),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: _NotificationWarningBanner(
                              onOpenSettings: () => openAppSettings(),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  bottomNavigationBar: ParentBottomBar(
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
                    onSettingsTap: () =>
                        _showSettingsSheet(context, currentPlan: currentPlan),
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
      return FamilyMemberAddTile(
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
          return FamilyMemberAddTile(
            icon: Icons.error_outline_rounded,
            title: 'Второй родитель',
            subtitle: 'Ошибка доступа',
            onTap: onAddSecondParentTap,
          );
        }
        final raw = snapshot.data?.snapshot.value;
        if (raw is! Map) {
          return const SizedBox(
            height: 84,
            child: SoftSurface(
              radius: 20,
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            ),
          );
        }
        final data = Map<dynamic, dynamic>.from(raw);
        final name = data['name']?.toString() ?? 'Родитель';
        final role = data['familyRole']?.toString() ?? 'Родитель';
        final birth = data['birthDate']?.toString() ?? '';
        final avatar = data['avatarHash']?.toString() ?? '';
        final online = isParentOnline(data);

        return FamilyMemberTile(
          memberId: partnerUid,
          roleLabel: role,
          name: name,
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
    final bool canAddChild =
        maxChildrenByTariff == null ||
        familyChildren.length < maxChildrenByTariff!;

    final List<Widget> childTiles = <Widget>[
      ...familyChildren.map<Widget>((entry) {
        final childId = entry.key;
        final childData = entry.value;
        final name = childData['name']?.toString() ?? 'Ребёнок';
        final role = childData['familyRole']?.toString() ?? 'Ребёнок';
        final gender = AppTheme.resolveGenderFromRole(
          childData['gender']?.toString() ?? role,
        );
        final avatar = childData['avatarHash']?.toString() ?? '';
        final bool isLinked = childData['isLinked'] == true;
        final bool isOnline = isLinked && isChildOnline(childData);

        return FamilyMemberTile(
          memberId: childId,
          roleLabel: role,
          name: name,
          statusColor: !isLinked
              ? AppTheme.warningColor
              : (isOnline ? AppTheme.successColor : Colors.redAccent),
          avatarBase64: avatar,
          fallbackIcon: isLinked
              ? Icons.child_care_rounded
              : Icons.hourglass_top_rounded,
          role: 'child',
          gender: gender,
          onTap: () => isLinked
              ? onLinkedChildTap(childId, name)
              : onUnlinkedChildTap(childId, name),
        );
      }),
      if (canAddChild)
        FamilyMemberAddTile(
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
              child: FamilyMemberTile(
                memberId: currentUid,
                roleLabel: myRole,
                name: myName,
                statusColor: AppTheme.successColor,
                avatarBase64: myAvatarHash,
                fallbackIcon: Icons.person_rounded,
                localUpdateNotifier: GithubUpdateService.activityNotifier,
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

class _NotificationWarningBanner extends StatelessWidget {
  final VoidCallback onOpenSettings;

  const _NotificationWarningBanner({required this.onOpenSettings});

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);

    return SoftInsetBox(
      radius: 18,
      showInsetShadow: false,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                color: soft.textPrimary,
              ),
            ),
          ),
          SoftButton(
            onPressed: onOpenSettings,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: const Text('Включить', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}
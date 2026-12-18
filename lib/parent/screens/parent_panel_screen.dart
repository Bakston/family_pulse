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
import '../../features/widgets/family_members_card.dart';
import '../../features/widgets/family_protection_card.dart';
import '../../features/widgets/parent_info_sheets.dart';
import '../../features/widgets/privacy_consent_sheet.dart';
import 'add_child_screen.dart';
import 'child_detail_screen.dart';
import 'child_qr_display_screen.dart';
import 'generate_parent_qr_screen.dart';
import 'parent_profile_screen.dart';
import 'scan_second_parent_screen.dart';

class ParentPanelScreen extends StatefulWidget {
  const ParentPanelScreen({super.key});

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
  bool _notificationsDisabledWarning = false;
  bool _didRunSilentUpdateCheck = false;
  bool _didRunPrivacyConsentCheck = false;

  Timer? _presenceTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _hideBottomNavigationBar();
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
      _hideBottomNavigationBar();
      _updateMyPresence(isOnline: true);
      _refreshNotificationPermissionState(requestIfNeeded: false);
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _updateMyPresence(isOnline: false);
    }
  }

  Future<void> _refreshNotificationPermissionState({
    bool requestIfNeeded = false,
  }) async {
    final bool granted = requestIfNeeded
        ? await ChatNotificationService.requestPermission()
        : await ChatNotificationService.isPermissionGranted();
    if (mounted && _notificationsDisabledWarning == granted) {
      setState(() {
        _notificationsDisabledWarning = !granted;
      });
    }
  }

  void _hideBottomNavigationBar() {
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: [SystemUiOverlay.top],
    );
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
      ),
    );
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
    final uid = prefs.getString('user_uid') ?? '';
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
      MaterialPageRoute(
        builder: (context) => const ParentProfileScreen(),
      ),
    );
    _loadLocalProfile();
  }

  bool _isParentOnline(Map<dynamic, dynamic> userData) {
    if (userData['isOnline'] == false) return false;
    final int lastSeen =
        int.tryParse(userData['lastSeen']?.toString() ?? '0') ?? 0;
    if (lastSeen <= 0) return false;
    final int diffMs = DateTime.now().millisecondsSinceEpoch - lastSeen;
    return diffMs <= 3 * 60 * 1000;
  }

  bool _isChildOnline(Map<dynamic, dynamic> childData) {
    final int nowMs = DateTime.now().millisecondsSinceEpoch;
    int lastActivity =
        int.tryParse(childData['lastSeen']?.toString() ?? '0') ?? 0;

    if (childData['location'] is Map) {
      final loc = Map<dynamic, dynamic>.from(childData['location'] as Map);
      final locTs = int.tryParse(loc['timestamp']?.toString() ?? '0') ?? 0;
      if (locTs > lastActivity) {
        lastActivity = locTs;
      }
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

    bool hasAppControl = false;
    for (final child in linkedChildren) {
      if (child['installedApps'] is Map &&
          (child['installedApps'] as Map).isNotEmpty) {
        hasAppControl = true;
        break;
      }
    }
    final int appPoints = hasAppControl ? 20 : 0;

    bool hasGeofences = false;
    for (final child in linkedChildren) {
      if (child['geofences'] is Map &&
          (child['geofences'] as Map).isNotEmpty) {
        hasGeofences = true;
        break;
      }
    }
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
            'Доступ к камере заблокирован в настройках устройства. Пожалуйста, разрешите доступ в настройках приложения для сканирования QR-кода.',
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

  Future<void> _showSettingsSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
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
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              ListTile(
                leading: const Icon(
                  Icons.bug_report_rounded,
                  color: Colors.indigo,
                ),
                title: const Text('Логи'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  AppLogService.showLogsBottomSheet(context);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.privacy_tip_rounded,
                  color: Colors.teal,
                ),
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
                leading: const Icon(
                  Icons.info_outline_rounded,
                  color: Colors.blueGrey,
                ),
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
                leading: const Icon(
                  Icons.workspace_premium_rounded,
                  color: Colors.amber,
                ),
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

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: Image.asset(
            AppTheme.parentBackgroundAsset,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) {
              debugPrint('ОШИБКА ЗАГРУЗКИ ФОНА: $error');
              return Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.blueGrey.shade900, Colors.blue.shade900],
                  ),
                ),
              );
            },
          ),
        ),
        Positioned.fill(
          child: Container(color: Colors.black.withValues(alpha: 0.4)),
        ),
        StreamBuilder<DatabaseEvent>(
          stream: _currentUid.isEmpty
              ? const Stream.empty()
              : FirebaseDatabase.instance.ref('users/$_currentUid').onValue,
          builder: (context, userSnapshot) {
            Map<dynamic, dynamic> myData = {};
            if (userSnapshot.hasData &&
                userSnapshot.data!.snapshot.value != null) {
              myData = Map<dynamic, dynamic>.from(
                userSnapshot.data!.snapshot.value as Map,
              );
            }

            final myName = myData['name']?.toString() ?? _localName;
            final myRole = myData['familyRole']?.toString() ?? _localRole;
            final myBirthDate =
                myData['birthDate']?.toString() ?? _localBirthDate;
            final myAvatarHash =
                myData['avatarHash']?.toString() ?? _localAvatarHash;
            final linkedParentUid = myData['linkedParent']?.toString();
            final bool hasSecondParent =
                linkedParentUid != null && linkedParentUid.isNotEmpty;

            return StreamBuilder<DatabaseEvent>(
              stream: FirebaseDatabase.instance.ref('children').onValue,
              builder: (context, childrenSnapshot) {
                final List<MapEntry<String, Map<dynamic, dynamic>>>
                    familyChildren = [];

                if (childrenSnapshot.hasData &&
                    childrenSnapshot.data!.snapshot.value != null) {
                  final childrenMap = Map<dynamic, dynamic>.from(
                    childrenSnapshot.data!.snapshot.value as Map,
                  );

                  childrenMap.forEach((key, value) {
                    final childData = Map<dynamic, dynamic>.from(value);
                    final childParentUid = childData['parentUid'];

                    final bool isFamilyChild = (childParentUid == _currentUid) ||
                        (hasSecondParent &&
                            childParentUid == linkedParentUid);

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

                if (familyChatId.isNotEmpty && _currentUid.isNotEmpty) {
                  ChatNotificationService.startListening(
                    chatId: familyChatId,
                    currentMemberId: _currentUid,
                  );
                }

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
                    int unreadCount = 0;

                    if (chatSnapshot.hasData &&
                        chatSnapshot.data!.snapshot.value != null) {
                      final chatData = Map<dynamic, dynamic>.from(
                        chatSnapshot.data!.snapshot.value as Map,
                      );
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
                      backgroundColor: Colors.transparent,
                      appBar: AppBar(
                        backgroundColor: Colors.transparent,
                        elevation: 0,
                        title: const Text(
                          'Панель Родителя',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        iconTheme: const IconThemeData(color: Colors.white),
                      ),
                      body: SafeArea(
                        bottom: false,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(
                            16.0,
                            8.0,
                            16.0,
                            96.0,
                          ),
                          children: [
                            if (_notificationsDisabledWarning) ...[
                              Card(
                                elevation: 4,
                                color: Colors.amber.shade50,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  side: BorderSide(color: Colors.amber.shade700),
                                ),
                                child: ListTile(
                                  dense: true,
                                  leading: Icon(
                                    Icons.notifications_off_rounded,
                                    color: Colors.amber.shade900,
                                  ),
                                  title: const Text(
                                    'Уведомления отключены',
                                    style:
                                        TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                  subtitle: const Text(
                                    'Включите уведомления, чтобы получать запросы ребёнка со звуком',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                  trailing: TextButton(
                                    onPressed: () => openAppSettings(),
                                    child: const Text('Включить'),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                            ],
                            FamilyMembersCard(
                              currentUid: _currentUid,
                              myName: myName,
                              myRole: myRole,
                              myBirthDate: myBirthDate,
                              myAvatarHash: myAvatarHash,
                              linkedParentUid: linkedParentUid,
                              hasSecondParent: hasSecondParent,
                              familyChildren: familyChildren,
                              isParentOnline: _isParentOnline,
                              isChildOnline: _isChildOnline,
                              onOpenMyProfile: _openMyProfile,
                              onMemberTap: (info) =>
                                  ParentInfoSheets.showMemberInfo(
                                context,
                                info,
                              ),
                              onLinkedChildTap: (childId, childName) {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => ChildDetailScreen(
                                      childId: childId,
                                      childName: childName,
                                    ),
                                  ),
                                );
                              },
                              onUnlinkedChildTap: (childId, childName) {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => ChildQrDisplayScreen(
                                      childId: childId,
                                      childName: childName,
                                    ),
                                  ),
                                );
                              },
                              onAddChildTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const AddChildScreen(),
                                  ),
                                );
                              },
                              onAddSecondParentTap: () =>
                                  ParentInfoSheets.showAddSecondMember(
                                context,
                                onGenerateQr: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          const GenerateParentQrScreen(),
                                    ),
                                  );
                                },
                                onScanQr: _handleScanButtonTap,
                              ),
                            ),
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
                              builder: (context) => FamilyChatScreen(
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
        ),
      ],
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
    final protectionColor = protectionPercent >= 80
        ? Colors.green.shade700
        : (protectionPercent >= 50
            ? Colors.orange.shade800
            : Colors.redAccent);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Material(
          color: Colors.white.withValues(alpha: 0.96),
          elevation: 10,
          borderRadius: BorderRadius.circular(22),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: _BottomBarButton(
                    icon: Icons.chat_bubble_rounded,
                    label: 'Чат',
                    badgeCount: unreadChatCount,
                    color: Colors.blue.shade700,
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
                    color: const Color(0xFF334155),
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
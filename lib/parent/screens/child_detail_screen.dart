import 'package:firebase_database/firebase_database.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/models/child_companion.dart';
import '../../core/services/app_log_service.dart';
import '../../core/services/companion_service.dart';
import '../../core/services/daily_tasks_service.dart';
import '../../features/widgets/child_device_stats_card.dart';
import '../../features/widgets/child_goal_actions.dart';
import '../../features/widgets/child_goal_card.dart';
import '../../features/widgets/child_screen_time_card.dart';
import '../../features/widgets/child_telemetry_card.dart';
import '../../features/widgets/family_map_widget.dart';
import '../../features/widgets/parent_companion_card.dart';
import '../../features/widgets/user_avatar_widget.dart';
import 'child_apps_screen.dart';
import 'child_profile_edit_screen.dart';
import 'child_tasks_history_screen.dart';
import 'child_tasks_management_screen.dart';

class ChildDetailScreen extends StatefulWidget {
  final String childId;
  final String childName;

  const ChildDetailScreen({
    super.key,
    required this.childId,
    required this.childName,
  });

  @override
  State<ChildDetailScreen> createState() => _ChildDetailScreenState();
}

class _ChildDetailScreenState extends State<ChildDetailScreen> {
  DatabaseReference get _childRef =>
      FirebaseDatabase.instance.ref('children/${widget.childId}');

  late final ChildGoalActions _goalActions = ChildGoalActions(
    childId: widget.childId,
  );

  @override
  void initState() {
    super.initState();
    DailyTasksService.processDailyTasks(widget.childId);
  }

  String _formatTimestamp(dynamic timestamp) {
    if (timestamp == null) return 'Неизвестно';
    final int? millis = int.tryParse(timestamp.toString());
    if (millis == null) return 'Неизвестно';

    final date = DateTime.fromMillisecondsSinceEpoch(millis);
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inSeconds < 60) {
      return 'Только что';
    } else if (diff.inMinutes < 60) {
      return '${diff.inMinutes} мин. назад';
    } else {
      final hours = date.hour.toString().padLeft(2, '0');
      final minutes = date.minute.toString().padLeft(2, '0');
      final day = date.day.toString().padLeft(2, '0');
      final month = date.month.toString().padLeft(2, '0');
      return '$day.$month в $hours:$minutes';
    }
  }

  void _openProfileEditScreen() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChildProfileEditScreen(childId: widget.childId),
      ),
    );
  }

  void _openAppsScreen(String currentChildName) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChildAppsScreen(
          childId: widget.childId,
          childName: currentChildName,
        ),
      ),
    );
  }

  void _openTasksManagementScreen(String currentChildName) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChildTasksManagementScreen(
          childId: widget.childId,
          childName: currentChildName,
        ),
      ),
    );
  }

  void _openTasksHistoryScreen(String currentChildName) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChildTasksHistoryScreen(
          childId: widget.childId,
          childName: currentChildName,
        ),
      ),
    );
  }

  Future<void> _openCompanionExchangeSheet({
    required String currentChildName,
    required int currentStars,
    required int sparksPerStar,
    required bool exchangeEnabled,
    required Map<dynamic, dynamic> rawExchangeRequests,
  }) async {
    bool enabled = exchangeEnabled;
    final rateController = TextEditingController(text: sparksPerStar.toString());

    final pendingEntries = <MapEntry<String, Map<dynamic, dynamic>>>[];
    rawExchangeRequests.forEach((key, val) {
      if (val is Map) {
        final map = Map<dynamic, dynamic>.from(val);
        if ((map['status']?.toString() ?? 'pending') == 'pending') {
          pendingEntries.add(MapEntry(key.toString(), map));
        }
      }
    });

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final parsedRate = int.tryParse(rateController.text.trim()) ?? 0;
            final bottomInset = MediaQuery.of(context).viewInsets.bottom;

            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, 14, 20, bottomInset + 20),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade400,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Звёзды ↔ Искры • $currentChildName',
                        style: const TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Баланс ребёнка: $currentStars ★',
                        style: const TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 12),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Разрешить запросы на обмен',
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: const Text(
                          'Ребёнок запрашивает обмен, вы подтверждаете курс и перевод',
                        ),
                        value: enabled,
                        onChanged: (v) => setSheetState(() => enabled = v),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: rateController,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setSheetState(() {}),
                        decoration: InputDecoration(
                          labelText: 'Сколько % Искр начислять за 1 Звезду',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Пример: 10 ★ → +${parsedRate > 0 ? parsedRate * 10 : 0}% Искр',
                        style: const TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: () {
                          final rate = int.tryParse(rateController.text.trim());
                          if (rate == null || rate <= 0) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Укажите положительное число Искр за 1 ★',
                                ),
                              ),
                            );
                            return;
                          }
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Заглушка курса: обмен ${enabled ? 'вкл' : 'выкл'}, 1 ★ = $rate% Искр',
                              ),
                            ),
                          );
                        },
                        child: const Text('Сохранить курс (заглушка)'),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Запросы на обмен от ребёнка',
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (pendingEntries.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Text('Нет ожидающих подтверждения запросов'),
                        )
                      else
                        ...pendingEntries.map((entry) {
                          final reqId = entry.key;
                          final data = entry.value;
                          final stars = int.tryParse(
                                data['starsRequested']?.toString() ?? '0',
                              ) ??
                              0;
                          final sparks = int.tryParse(
                                data['sparksExpected']?.toString() ?? '0',
                              ) ??
                              0;

                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Запрос: $stars ★ → +$sparks% Искр',
                                    style: const TextStyle(
                                      fontFamily: AppTheme.fontFamily,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: OutlinedButton(
                                          onPressed: () {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  'Заглушка отклонения запроса $reqId',
                                                ),
                                              ),
                                            );
                                          },
                                          child: const Text('Отклонить'),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: ElevatedButton(
                                          onPressed: () {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  'Заглушка одобрения ($reqId): списать $stars ★ и выдать +$sparks% Искр',
                                                ),
                                              ),
                                            );
                                          },
                                          child: const Text('Одобрить'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    rateController.dispose();
  }

  String _resolveChildGender(Map<dynamic, dynamic> childData) {
    final familyRole = childData['familyRole']?.toString().trim();
    if (familyRole != null && familyRole.isNotEmpty) {
      return AppTheme.resolveGenderFromRole(familyRole);
    }
    final rawGender = (childData['gender'] ?? childData['sex'])?.toString();
    return ParentCompanionCard.resolveGenderPrefix(rawGender);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // 1. ФИРМЕННЫЙ ФОН
        Positioned.fill(
          child: Image.asset(
            AppTheme.parentBackgroundAsset,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) {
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

        // 2. ОСНОВНОЙ ЭКРАН С ПОДПИСКОЙ НА ПРОФИЛЬ РЕБЁНКА
        StreamBuilder<DatabaseEvent>(
          stream: _childRef.onValue,
          builder: (context, childSnapshot) {
            Map<dynamic, dynamic> childData = {};
            if (childSnapshot.hasData &&
                childSnapshot.data!.snapshot.value != null) {
              childData = Map<dynamic, dynamic>.from(
                childSnapshot.data!.snapshot.value as Map,
              );
            }

            final currentChildName =
                childData['name']?.toString() ?? widget.childName;
            final childAvatarHash = childData['avatarHash']?.toString() ?? '';
            final childGender = _resolveChildGender(childData);

            final birthDate =
                CompanionService.extractBirthDateFromChildMap(childData);
            ChildCompanion? companion;
            if (childData['companion'] is Map) {
              companion = ChildCompanion.fromMap(
                Map<dynamic, dynamic>.from(childData['companion'] as Map),
                birthDate: birthDate,
              );
            }

            final Map<dynamic, dynamic> rawExchangeRequests =
                childData['exchangeRequests'] is Map
                    ? Map<dynamic, dynamic>.from(
                        childData['exchangeRequests'] as Map,
                      )
                    : {};

            int pendingExchangeCount = 0;
            rawExchangeRequests.forEach((_, val) {
              if (val is Map &&
                  (val['status']?.toString() ?? 'pending') == 'pending') {
                pendingExchangeCount++;
              }
            });

            int sparksPerStar = 2;
            bool exchangeEnabled = true;
            if (childData['companionExchange'] is Map) {
              final exMap = Map<dynamic, dynamic>.from(
                childData['companionExchange'] as Map,
              );
              final parsedRate =
                  int.tryParse(exMap['sparksPerStar']?.toString() ?? '');
              if (parsedRate != null && parsedRate > 0) {
                sparksPerStar = parsedRate;
              }
              if (exMap['enabled'] is bool) {
                exchangeEnabled = exMap['enabled'] as bool;
              }
            }

            Map<dynamic, dynamic> locData = {};
            if (childData['location'] != null) {
              locData = Map<dynamic, dynamic>.from(
                childData['location'] as Map,
              );
            }

            final double? lat = double.tryParse(
              locData['latitude']?.toString() ?? '',
            );
            final double? lng = double.tryParse(
              locData['longitude']?.toString() ?? '',
            );
            final double accuracy =
                double.tryParse(locData['accuracy']?.toString() ?? '0') ?? 0.0;
            final double speed =
                double.tryParse(locData['speed']?.toString() ?? '0') ?? 0.0;
            final dynamic timestamp = locData['timestamp'];

            final int batteryLevel =
                int.tryParse(locData['batteryLevel']?.toString() ?? '100') ??
                100;
            final bool isCharging = locData['isCharging'] == true;

            final bool hasCoords = lat != null && lng != null;
            final LatLng childPosition = hasCoords
                ? LatLng(lat, lng)
                : const LatLng(56.8389, 60.6057);

            final double speedValueKmh = speed > 0 ? speed * 3.6 : 0.0;

            final List<GeofencePoint> geofencesList = [];
            if (childData['geofences'] is Map) {
              final rawZones = Map<dynamic, dynamic>.from(
                childData['geofences'] as Map,
              );
              rawZones.forEach((key, val) {
                if (val is Map) {
                  final zLat = double.tryParse(
                    val['latitude']?.toString() ?? '',
                  );
                  final zLng = double.tryParse(
                    val['longitude']?.toString() ?? '',
                  );
                  if (zLat != null && zLng != null) {
                    geofencesList.add(
                      GeofencePoint(
                        id: key.toString(),
                        title: val['title']?.toString() ?? 'Точка',
                        iconType: val['iconType']?.toString() ?? 'other',
                        center: LatLng(zLat, zLng),
                        radiusMeters:
                            double.tryParse(
                              val['radius']?.toString() ?? '150',
                            ) ??
                            150,
                      ),
                    );
                  }
                }
              });
            }

            final goalMap = childData['goal'] is Map
                ? Map<dynamic, dynamic>.from(childData['goal'] as Map)
                : {};
            final goalTitle = goalMap['title']?.toString() ?? '';
            final goalStatus =
                goalMap['status']?.toString() ??
                (goalTitle.isNotEmpty ? 'active' : 'none');
            final int currentPoints =
                int.tryParse(goalMap['current']?.toString() ?? '0') ?? 0;
            final int targetPoints =
                int.tryParse(goalMap['target']?.toString() ?? '0') ?? 0;

            int pendingRequestsCount = 0;
            if (childData['taskRequests'] is Map) {
              final rawReqs = Map<dynamic, dynamic>.from(
                childData['taskRequests'] as Map,
              );
              rawReqs.forEach((key, val) {
                if (val is Map && val['status']?.toString() == 'pending') {
                  pendingRequestsCount++;
                }
              });
            }

            int activeTasksCount = 0;
            int reviewTasksCount = 0;
            if (childData['tasks'] is Map) {
              final rawTasks = Map<dynamic, dynamic>.from(
                childData['tasks'] as Map,
              );
              rawTasks.forEach((key, val) {
                if (val is Map) {
                  final status = val['status']?.toString() ?? 'available';
                  if (status != 'done') {
                    activeTasksCount++;
                  }
                  if (status == 'review') {
                    reviewTasksCount++;
                  }
                }
              });
            }

            return Scaffold(
              backgroundColor: Colors.transparent,
              appBar: AppBar(
                backgroundColor: Colors.transparent,
                elevation: 0,
                iconTheme: const IconThemeData(color: Colors.white),
                title: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: _openProfileEditScreen,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4.0),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        UserAvatarWidget(
                          avatarBase64: childAvatarHash,
                          radius: 16,
                          fallbackIcon: Icons.child_care,
                          fallbackBackgroundColor: Colors.purple.shade400,
                          fallbackIconColor: Colors.white,
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            currentChildName,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.edit_rounded,
                          size: 18,
                          color: Colors.white70,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              body: SafeArea(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16.0, 8.0, 16.0, 24.0),
                  children: [
                    // 1. СТАТИСТИКА УСТРОЙСТВА (В САМОМ ВЕРХУ)
                    ChildDeviceStatsCard(
                      isOnline: hasCoords,
                      lastResponseText: _formatTimestamp(timestamp),
                      childId: widget.childId,
                      childName: currentChildName,
                    ),
                    const SizedBox(height: 10),

                    // 2. ЕДИНЫЙ ВИДЖЕТ КАРТЫ И ГЕОЛОКАЦИИ (МАРШРУТ / МЕСТА / ИСТОРИЯ)
                    FamilyMapWidget(
                      showLocationPanel: true,
                      childId: widget.childId,
                      childName: currentChildName,
                      childAvatarBase64: childAvatarHash,
                      center: childPosition,
                      markerPoint: hasCoords ? childPosition : null,
                      initialZoom: 16.0,
                      followMarker: true,
                      showDefaultMarker: false,
                      userAgentPackageName: 'com.familypulse.app',
                      tileUrlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      accuracy: accuracy,
                      speedKmh: speedValueKmh,
                      formattedTimestamp: _formatTimestamp(timestamp),
                      geofences: geofencesList,
                      onForceRefresh: () async {
                        await _childRef.child('commands').update({
                          'forceLocationAt': ServerValue.timestamp,
                        });
                      },
                      onTileError: (errorCount) {
                        AppLogService.error(
                          'MAP_TILE',
                          'Ошибок загрузки тайлов: $errorCount',
                          null,
                        );
                      },
                    ),
                    const SizedBox(height: 10),

                    // 3. ТЕЛЕМЕТРИЯ
                    ChildTelemetryCard(
                      batteryLevel: batteryLevel,
                      isCharging: isCharging,
                      speedKmh: speedValueKmh,
                      accuracyMeters: accuracy,
                    ),
                    const SizedBox(height: 10),

                    // 4. ЭКРАННОЕ ВРЕМЯ СЕГОДНЯ
                    ChildScreenTimeCard(
                      childName: currentChildName,
                      childData: childData,
                      onConfigurePressed: () =>
                          _openAppsScreen(currentChildName),
                    ),
                    const SizedBox(height: 10),

                    // 5. КОМПАНЬОН РЕБЁНКА (ЗВЁЗДЫ ↔ ИСКРЫ)
                    ParentCompanionCard(
                      companion: companion,
                      childGender: childGender,
                      currentStars: currentPoints,
                      pendingExchangeCount: pendingExchangeCount,
                      sparksPerStar: sparksPerStar,
                      onTap: () => _openCompanionExchangeSheet(
                        currentChildName: currentChildName,
                        currentStars: currentPoints,
                        sparksPerStar: sparksPerStar,
                        exchangeEnabled: exchangeEnabled,
                        rawExchangeRequests: rawExchangeRequests,
                      ),
                    ),
                    const SizedBox(height: 10),

                    // 6. ЦЕЛИ И ЗАДАНИЯ
                    ChildGoalCard(
                      goalTitle: goalTitle,
                      goalStatus: goalStatus,
                      currentPoints: currentPoints,
                      targetPoints: targetPoints,
                      activeTasksCount: activeTasksCount,
                      pendingActionsCount:
                          reviewTasksCount + pendingRequestsCount,
                      onApproveGoal: () => _goalActions.approveGoalDirectly(
                        context: context,
                        currentChildName: currentChildName,
                        goalTitle: goalTitle,
                        targetPoints: targetPoints,
                      ),
                      onEditGoal: () => _goalActions.showEditGoalDialog(
                        context: context,
                        currentChildName: currentChildName,
                        currentTitle: goalTitle,
                        currentTarget: targetPoints,
                        currentPoints: currentPoints,
                        isPendingApproval: goalStatus == 'pending',
                      ),
                      onRejectGoal: () => _goalActions.rejectGoal(
                        context: context,
                        currentChildName: currentChildName,
                        goalTitle: goalTitle,
                        targetPoints: targetPoints,
                      ),
                      onFinishGoalEarly: () => _goalActions.completeGoalEarly(
                        context: context,
                        currentChildName: currentChildName,
                        goalTitle: goalTitle,
                        currentPoints: currentPoints,
                        targetPoints: targetPoints,
                      ),
                      onOpenTasksPressed: () =>
                          _openTasksManagementScreen(currentChildName),
                      onOpenHistoryPressed: () =>
                          _openTasksHistoryScreen(currentChildName),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
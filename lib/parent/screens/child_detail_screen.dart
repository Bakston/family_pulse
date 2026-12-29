import 'package:firebase_database/firebase_database.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/models/child_companion.dart';
import '../../core/services/app_control_service.dart';
import '../../core/services/companion_service.dart';
import '../../core/services/daily_tasks_service.dart';
import '../../core/services/exchange_service.dart';
import '../../features/widgets/child_device_stats_card.dart';
import '../../features/widgets/child_goal_actions.dart';
import '../../features/widgets/child_goal_card.dart';
import '../../features/widgets/child_location_folder_card.dart';
import '../../features/widgets/child_screen_time_card.dart';
import '../../features/widgets/family_map_widget.dart';
import '../../features/widgets/parent_companion_card.dart';
import '../../features/widgets/user_avatar_widget.dart';
import 'child_apps_screen.dart';
import 'child_overview_view.dart';
import 'child_profile_edit_screen.dart';
import 'child_tasks_history_screen.dart';
import 'child_tasks_management_screen.dart';

class ChildDetailScreen extends StatefulWidget {
  final String childId;
  final String childName;

  /// Поставить true, чтобы вернуть прежний экран с «папками».
  static bool useOldLayout = false;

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
    bool busy = false;
    final stars = currentStars;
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

            Future<void> resolve(
              MapEntry<String, Map<dynamic, dynamic>> entry,
              bool approve,
            ) async {
              final messenger = ScaffoldMessenger.of(this.context);
              final navigator = Navigator.of(sheetContext);
              final requested = int.tryParse(
                    entry.value['starsRequested']?.toString() ?? '0',
                  ) ??
                  0;
              final expected = int.tryParse(
                    entry.value['sparksExpected']?.toString() ?? '0',
                  ) ??
                  0;
              // Курс берётся из запроса: ребёнок соглашался именно на него.
              final rate = int.tryParse(
                    entry.value['sparksPerStar']?.toString() ?? '',
                  ) ??
                  sparksPerStar;

              setSheetState(() => busy = true);
              String message;
              try {
                if (approve) {
                  final error = await ExchangeService.approve(
                    widget.childId,
                    entry.key,
                    stars: requested,
                    expectedSparks: expected,
                    sparksPerStar: rate > 0 ? rate : 1,
                  );
                  message = error ?? 'Обмен выполнен';
                } else {
                  final done = await ExchangeService.reject(
                    widget.childId,
                    entry.key,
                  );
                  message = done ? 'Запрос отклонён' : 'Запрос уже обработан';
                }
              } catch (e) {
                message = 'Не получилось: $e';
              }
              if (navigator.mounted && sheetContext.mounted) navigator.pop();
              messenger.showSnackBar(SnackBar(content: Text(message)));
            }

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
                        'Баланс ребёнка: $stars ★',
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
                          labelText: 'Сколько искр давать за 1 звезду',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Пример: 10 ★ → ${ExchangeService.sparks(parsedRate > 0 ? parsedRate * 10 : 0)}',
                        style: const TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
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
                          final messenger = ScaffoldMessenger.of(this.context);
                          final navigator = Navigator.of(sheetContext);
                          ExchangeService.saveSettings(
                            widget.childId,
                            sparksPerStar: rate,
                            enabled: enabled,
                          ).then((_) {
                            navigator.pop();
                            messenger.showSnackBar(
                              const SnackBar(content: Text('Курс сохранён')),
                            );
                          }).catchError((Object e) {
                            messenger.showSnackBar(
                              SnackBar(content: Text('Не сохранено: $e')),
                            );
                          });
                        },
                        child: const Text('Сохранить курс'),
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
                          final data = entry.value;
                          final requested = int.tryParse(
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
                                    'Запрос: $requested ★ → ${ExchangeService.sparks(sparks)}',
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
                                          onPressed: busy
                                              ? null
                                              : () => resolve(entry, false),
                                          child: const Text('Отклонить'),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: FilledButton(
                                          onPressed: busy
                                              ? null
                                              : () => resolve(entry, true),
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

  /// Нижняя панель, которая обновляется вместе с данными ребёнка.
  void _openLiveSheet(
    Map<dynamic, dynamic> initialData,
    Widget Function(Map<dynamic, dynamic> data) builder,
  ) {
    final stream = _childRef.onValue;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppTheme.softOf(context).background,
      builder: (_) => StreamBuilder<DatabaseEvent>(
        stream: stream,
        builder: (_, snapshot) {
          final value = snapshot.data?.snapshot.value;
          final data =
              value is Map ? Map<dynamic, dynamic>.from(value) : initialData;
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: builder(data),
          );
        },
      ),
    );
  }

  ({
    String title,
    String status,
    int current,
    int target,
    int activeTasks,
    int pendingActions,
  }) _readGoal(Map<dynamic, dynamic> childData) {
    final goalMap = childData['goal'] is Map
        ? Map<dynamic, dynamic>.from(childData['goal'] as Map)
        : {};
    final title = goalMap['title']?.toString() ?? '';

    int pendingActions = 0;
    if (childData['taskRequests'] is Map) {
      for (final val in (childData['taskRequests'] as Map).values) {
        if (val is Map && val['status']?.toString() == 'pending') {
          pendingActions++;
        }
      }
    }

    int activeTasks = 0;
    if (childData['tasks'] is Map) {
      for (final val in (childData['tasks'] as Map).values) {
        if (val is Map) {
          final status = val['status']?.toString() ?? 'available';
          if (status != 'done') activeTasks++;
          if (status == 'review') pendingActions++;
        }
      }
    }

    return (
      title: title,
      status: goalMap['status']?.toString() ??
          (title.isNotEmpty ? 'active' : 'none'),
      current: int.tryParse(goalMap['current']?.toString() ?? '0') ?? 0,
      target: int.tryParse(goalMap['target']?.toString() ?? '0') ?? 0,
      activeTasks: activeTasks,
      pendingActions: pendingActions,
    );
  }

  Widget _buildStatsCard(
    Map<dynamic, dynamic> childData, {
    bool expanded = false,
  }) {
    final loc = childData['location'] is Map
        ? Map<dynamic, dynamic>.from(childData['location'] as Map)
        : {};
    return ChildDeviceStatsCard(
      isOnline: double.tryParse(loc['latitude']?.toString() ?? '') != null &&
          double.tryParse(loc['longitude']?.toString() ?? '') != null,
      lastResponseText: _formatTimestamp(loc['timestamp']),
      batteryLevel:
          int.tryParse(loc['batteryLevel']?.toString() ?? '100') ?? 100,
      isCharging: loc['isCharging'] == true,
      initiallyExpanded: expanded,
      onForceRefresh: () async {
        await _childRef.child('commands').update({
          'forceLocationAt': ServerValue.timestamp,
        });
      },
      childId: widget.childId,
      childName: childData['name']?.toString() ?? widget.childName,
    );
  }

  Widget _buildGoalCard(
    Map<dynamic, dynamic> childData,
    String currentChildName, {
    bool expanded = false,
  }) {
    final goal = _readGoal(childData);
    return ChildGoalCard(
      goalTitle: goal.title,
      goalStatus: goal.status,
      currentPoints: goal.current,
      targetPoints: goal.target,
      activeTasksCount: goal.activeTasks,
      pendingActionsCount: goal.pendingActions,
      flat: expanded,
      onApproveGoal: () => _goalActions.approveGoalDirectly(
        context: context,
        currentChildName: currentChildName,
        goalTitle: goal.title,
        targetPoints: goal.target,
      ),
      onEditGoal: () => _goalActions.showEditGoalDialog(
        context: context,
        currentChildName: currentChildName,
        currentTitle: goal.title,
        currentTarget: goal.target,
        currentPoints: goal.current,
        isPendingApproval: goal.status == 'pending',
      ),
      onRejectGoal: () => _goalActions.rejectGoal(
        context: context,
        currentChildName: currentChildName,
        goalTitle: goal.title,
        targetPoints: goal.target,
      ),
      onFinishGoalEarly: () => _goalActions.completeGoalEarly(
        context: context,
        currentChildName: currentChildName,
        goalTitle: goal.title,
        currentPoints: goal.current,
        targetPoints: goal.target,
      ),
      onOpenTasksPressed: () => _openTasksManagementScreen(currentChildName),
      onOpenHistoryPressed: () => _openTasksHistoryScreen(currentChildName),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark ? AppTheme.darkBackground : AppTheme.parentBackground;
    final textPrimary =
        isDark ? AppTheme.darkTextPrimary : AppTheme.parentTextPrimary;
    final textSecondary =
        isDark ? AppTheme.darkTextSecondary : AppTheme.parentTextSecondary;

    return StreamBuilder<DatabaseEvent>(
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
                    radiusMeters: double.tryParse(
                          val['radius']?.toString() ?? '150',
                        ) ??
                        150,
                  ),
                );
              }
            }
          });
        }

        final goal = _readGoal(childData);
        final int currentPoints = goal.current;

        if (!ChildDetailScreen.useOldLayout) {
          return ChildOverviewView(
            childId: widget.childId,
            childName: currentChildName,
            avatarBase64: childAvatarHash,
            lat: lat,
            lng: lng,
            accuracyMeters: accuracy,
            speedKmh: speedValueKmh,
            updatedText: _formatTimestamp(timestamp),
            batteryLevel: int.tryParse(
              locData['batteryLevel']?.toString() ?? '',
            ),
            isCharging: locData['isCharging'] == true,
            geofences: geofencesList,
            onRefreshLocation: () => _childRef.child('commands').update({
              'forceLocationAt': ServerValue.timestamp,
            }),
            buildTiles: () {
              final todayMinutes = AppControlService.calculateCategoryMinutes(
                    childData,
                  )['total'] ??
                  0;
              final pet = companion;
              return [
                ChildOverviewTile(
                  icon: Icons.person_rounded,
                  title: childData['name']?.toString() ?? 'Профиль',
                  subtitle: 'Карточка ребёнка',
                  onTap: _openProfileEditScreen,
                ),
                ChildOverviewTile(
                  icon: Icons.pets_rounded,
                  title: 'Компаньон',
                  subtitle: pet == null
                      ? 'Ещё не выбран'
                      : '${pet.name} · уровень ${pet.level}',
                  badge: pendingExchangeCount,
                  onTap: () => _openCompanionExchangeSheet(
                    currentChildName: currentChildName,
                    currentStars: currentPoints,
                    sparksPerStar: sparksPerStar,
                    exchangeEnabled: exchangeEnabled,
                    rawExchangeRequests: rawExchangeRequests,
                  ),
                ),
                ChildOverviewTile(
                  icon: Icons.apps_rounded,
                  title: 'Приложения',
                  subtitle: 'Лимиты и расписание',
                  onTap: () => _openAppsScreen(currentChildName),
                ),
                ChildOverviewTile(
                  icon: Icons.language_rounded,
                  title: 'Интернет',
                  subtitle: 'Фильтр сайтов',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ChildAppsScreen(
                        childId: widget.childId,
                        childName: currentChildName,
                        webFilterOnly: true,
                      ),
                    ),
                  ),
                ),
                ChildOverviewTile(
                  icon: Icons.schedule_rounded,
                  title: 'Экранное время',
                  subtitle:
                      'Сегодня ${AppControlService.formatTotalDuration(todayMinutes)}',
                  onTap: () => _openLiveSheet(
                    childData,
                    (data) => ChildScreenTimeCard(
                      childName: currentChildName,
                      childData: data,
                      flat: true,
                      onConfigurePressed: () =>
                          _openAppsScreen(currentChildName),
                    ),
                  ),
                ),
                ChildOverviewTile(
                  icon: Icons.star_rounded,
                  title: 'Задания и цели',
                  subtitle: goal.target > 0
                      ? '${goal.current} из ${goal.target} ★'
                      : 'Цель не задана',
                  badge: goal.pendingActions,
                  onTap: () => _openLiveSheet(
                    childData,
                    (data) => _buildGoalCard(
                      data,
                      currentChildName,
                      expanded: true,
                    ),
                  ),
                ),
              ];
            },
          );
        }

        return Scaffold(
          backgroundColor: bgColor,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            iconTheme: IconThemeData(color: textPrimary),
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
                      fallbackBackgroundColor: theme.colorScheme.primary,
                      fallbackIconColor: theme.colorScheme.onPrimary,
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        currentChildName,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: textPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      Icons.edit_rounded,
                      size: 18,
                      color: textSecondary,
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
                _buildStatsCard(childData),
                const SizedBox(height: 10),
                ChildLocationFolderCard(
                  childId: widget.childId,
                  childName: currentChildName,
                  childAvatarBase64: childAvatarHash,
                  lat: lat,
                  lng: lng,
                  accuracyMeters: accuracy,
                  speedKmh: speedValueKmh,
                  formattedTimestamp: _formatTimestamp(timestamp),
                  geofences: geofencesList,
                ),
                const SizedBox(height: 10),
                ChildScreenTimeCard(
                  childName: currentChildName,
                  childData: childData,
                  onConfigurePressed: () => _openAppsScreen(currentChildName),
                ),
                const SizedBox(height: 10),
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
                _buildGoalCard(childData, currentChildName),
              ],
            ),
          ),
        );
      },
    );
  }
}
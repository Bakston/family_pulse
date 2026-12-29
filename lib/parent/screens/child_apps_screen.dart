import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:firebase_database/firebase_database.dart';

import '../../core/app_theme.dart';
import '../../core/services/app_control_service.dart';
import '../../core/services/web_filter_service.dart';
import '../../features/widgets/soft_action_button.dart';
import '../../features/widgets/soft_surface.dart';
import 'child_apps_sheets.dart';

enum _LockState { open, schedule, blocked }

class ChildAppsScreen extends StatefulWidget {
  final String childId;
  final String childName;
  final String? initialPackageName;

  /// Показывать только фильтр сайтов (плитка «Интернет»).
  final bool webFilterOnly;

  const ChildAppsScreen({
    super.key,
    required this.childId,
    required this.childName,
    this.initialPackageName,
    this.webFilterOnly = false,
  });

  @override
  State<ChildAppsScreen> createState() => _ChildAppsScreenState();
}

class _ChildAppsScreenState extends State<ChildAppsScreen> {
  bool _initialAppOpened = false;

  final TextEditingController _domainController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _expanded = <String>{};
  String _query = '';

  /// Поток создаётся один раз, чтобы ввод в поиске не перезагружал список.
  late final Stream<DatabaseEvent> _childStream = _childRef.onValue;

  /// Замки зависят от расписания, поэтому периодически перерисовываемся.
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    if (!widget.webFilterOnly) {
      _clock = Timer.periodic(const Duration(seconds: 30), (_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _clock?.cancel();
    _domainController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  DatabaseReference get _childRef =>
      FirebaseDatabase.instance.ref('children/${widget.childId}');

  /// Настройка фильтрации сайтов (DNS-VPN)
  Widget _buildWebFilter() {
    return StreamBuilder<DatabaseEvent>(
        stream: _childRef.child('webFilter').onValue,
        builder: (modalContext, snapshot) {
          final filterMap =
              (snapshot.hasData && snapshot.data!.snapshot.value is Map)
                  ? Map<dynamic, dynamic>.from(
                      snapshot.data!.snapshot.value as Map,
                    )
                  : <dynamic, dynamic>{};

          final bool enabled = filterMap['enabled'] != false;
          final String mode = filterMap['mode']?.toString() == 'whitelist'
              ? 'whitelist'
              : 'blacklist';
          final bool blockAdult = filterMap['blockAdult'] != false;
          final String activeListKey =
              mode == 'whitelist' ? 'allowedDomains' : 'blockedDomains';
          final List<String> domains =
              WebFilterService.extractDomains(filterMap[activeListKey]);

          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Включить веб-фильтр на устройстве',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'Работает во всех браузерах и приложениях через локальный DNS-фильтр',
                      style: TextStyle(fontSize: 12),
                    ),
                    value: enabled,
                    activeThumbColor: Colors.teal,
                    onChanged: (val) => WebFilterService.updateFilterSettings(
                      childId: widget.childId,
                      enabled: val,
                      mode: mode,
                      blockAdult: blockAdult,
                    ),
                  ),
                  if (enabled) ...[
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Блокировать сайты 18+ и SafeSearch',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        'Отсекает взрослый контент, казино и включает безопасный поиск в Google/Яндекс/YouTube',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: blockAdult,
                      activeThumbColor: Colors.teal,
                      onChanged: (val) => WebFilterService.updateFilterSettings(
                        childId: widget.childId,
                        enabled: enabled,
                        mode: mode,
                        blockAdult: val,
                      ),
                    ),
                    const Divider(height: 20),
                    const Text(
                      'Режим фильтрации сайтов:',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(
                          value: 'blacklist',
                          label: Text(
                            'Чёрный список',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                        ButtonSegment(
                          value: 'whitelist',
                          label: Text(
                            'Только разрешённые',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                      selected: {mode},
                      onSelectionChanged: (newSet) =>
                          WebFilterService.updateFilterSettings(
                        childId: widget.childId,
                        enabled: enabled,
                        mode: newSet.first,
                        blockAdult: blockAdult,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      mode == 'whitelist'
                          ? 'Разрешённые сайты (остальные будут заблокированы):'
                          : 'Заблокированные сайты (дополнительно к 18+):',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _domainController,
                            keyboardType: TextInputType.url,
                            decoration: InputDecoration(
                              hintText: mode == 'whitelist'
                                  ? 'Например: uchi.ru'
                                  : 'Например: tiktok.com',
                              isDense: true,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.teal.shade700,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 13,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () async {
                            final text = _domainController.text.trim();
                            if (text.isEmpty) return;
                            await WebFilterService.addDomain(
                              childId: widget.childId,
                              listType: activeListKey,
                              rawDomain: text,
                            );
                            _domainController.clear();
                          },
                          child: const Text('Добавить'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (domains.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          mode == 'whitelist'
                              ? 'Список пуст — добавьте учебные и разрешённые сайты (например, uchi.ru, wikipedia.org).'
                              : 'Дополнительных сайтов в чёрном списке пока нет.',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.black54,
                          ),
                        ),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: domains
                            .map(
                              (domain) => Chip(
                                label: Text(domain),
                                deleteIcon: const Icon(Icons.close, size: 16),
                                onDeleted: () => WebFilterService.removeDomain(
                                  childId: widget.childId,
                                  listType: activeListKey,
                                  domain: domain,
                                ),
                              ),
                            )
                            .toList(),
                      ),
                  ],
                ],
              ),
            ),
          );
        },
      );
  }

  String _normalize(String value) =>
      value.toLowerCase().replaceAll('ё', 'е').trim();

  String _categorySummary(Map<dynamic, dynamic> catData) {
    if (catData['isBlocked'] == true) return 'Заблокировано полностью';

    final rules = AppControlService.extractCategoryRules(catData);
    if (rules.isEmpty) return 'Без ограничений';

    return rules.map((r) => formatAccessRule(r as Map)).join(' | ');
  }

  void _openApp(
    String appKey,
    Map<dynamic, dynamic> appData,
    List allCategories,
  ) {
    FocusScope.of(context).unfocus();
    showAppSheet(
      context,
      childRef: _childRef,
      childId: widget.childId,
      appKey: appKey,
      appData: appData,
      allCategories: allCategories,
    );
  }

  Widget _buildSearch() {
    final soft = AppTheme.softOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: SoftInsetBox(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: TextField(
          controller: _searchController,
          onChanged: (value) => setState(() => _query = value),
          textInputAction: TextInputAction.search,
          style: TextStyle(color: soft.textPrimary),
          decoration: InputDecoration(
            hintText: 'Найти приложение',
            hintStyle: TextStyle(color: soft.textSecondary),
            border: InputBorder.none,
            icon: Icon(Icons.search_rounded, color: soft.textSecondary),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Очистить',
                    icon: Icon(Icons.close_rounded, color: soft.textSecondary),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _query = '');
                    },
                  ),
          ),
        ),
      ),
    );
  }

  /// Замок: зелёный открытый — доступно; жёлтый закрытый — сейчас закрыто по
  /// расписанию или лимиту; красный закрытый — заблокировано полностью.
  Widget _buildLock({
    required _LockState state,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(
        state == _LockState.open
            ? Icons.lock_open_rounded
            : Icons.lock_rounded,
        color: switch (state) {
          _LockState.open => AppTheme.successColor,
          _LockState.schedule => AppTheme.warningColor,
          _LockState.blocked => AppTheme.errorColor,
        },
      ),
    );
  }

  _LockState _appLockState(
    Map<dynamic, dynamic> appData,
    Map<dynamic, dynamic> catData,
    Set<String> blocked,
  ) {
    final pkg = appData['packageName']?.toString() ?? '';
    if (!blocked.contains(pkg)) return _LockState.open;

    if (AppControlService.restrictedSystemPackages.contains(pkg)) {
      return _LockState.blocked;
    }

    final ruleMode = appData['ruleMode']?.toString() ?? 'inherit';
    final full = ruleMode == 'custom'
        ? appData['isBlocked'] == true
        : appData['isBlocked'] == true || catData['isBlocked'] == true;
    return full ? _LockState.blocked : _LockState.schedule;
  }

  Widget _buildAppRow({
    required String appKey,
    required Map<dynamic, dynamic> appData,
    required List allCategories,
    required _LockState lock,
  }) {
    final soft = AppTheme.softOf(context);
    final ruleMode = appData['ruleMode']?.toString() ?? 'inherit';
    final tempUntil =
        int.tryParse(appData['tempAllowUntil']?.toString() ?? '0') ?? 0;

    String? badge;
    if (tempUntil > DateTime.now().millisecondsSinceEpoch) {
      badge = 'Временный доступ';
    } else if (ruleMode == 'always_allowed') {
      badge = 'Всегда разрешено';
    } else if (ruleMode == 'custom') {
      badge = 'Своё правило';
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _openApp(appKey, appData, allCategories),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    appData['appName']?.toString() ?? 'Приложение',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: soft.textPrimary,
                    ),
                  ),
                  if (badge != null)
                    Text(
                      badge,
                      style: TextStyle(
                        fontSize: 11,
                        color: soft.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            _buildLock(
              state: lock,
              tooltip: 'Настроить приложение',
              onPressed: () => _openApp(appKey, appData, allCategories),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategories(Map<dynamic, dynamic> childData) {
    final soft = AppTheme.softOf(context);
    final appsMap = Map<dynamic, dynamic>.from(
      childData['installedApps'] as Map,
    );
    final allCategories = AppControlService.getOrderedCategories(childData);
    final validIds = allCategories.map((c) => c['id'].toString()).toSet();

    final grouped = <String, List<MapEntry<String, Map<dynamic, dynamic>>>>{
      for (final id in validIds) id: [],
    };

    appsMap.forEach((key, val) {
      if (key.toString().startsWith('_') || val is! Map) return;
      final rawCat = val['category']?.toString() ?? 'other';
      final cat = validIds.contains(rawCat) ? rawCat : 'other';
      grouped[cat]!.add(
        MapEntry(key.toString(), Map<dynamic, dynamic>.from(val)),
      );
    });

    for (final list in grouped.values) {
      list.sort(
        (a, b) => (a.value['appName']?.toString() ?? '')
            .toLowerCase()
            .compareTo((b.value['appName']?.toString() ?? '').toLowerCase()),
      );
    }

    // Автооткрытие шторки запрошенного приложения при переходе из семейного чата
    final targetPkg = widget.initialPackageName;
    if (!_initialAppOpened && targetPkg != null && targetPkg.isNotEmpty) {
      _initialAppOpened = true;
      final safeKey = targetPkg.replaceAll('.', '_');
      for (final group in grouped.entries) {
        for (final app in group.value) {
          if (app.key == safeKey ||
              app.value['packageName']?.toString() == targetPkg) {
            _expanded.add(group.key);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _openApp(app.key, app.value, allCategories);
            });
          }
        }
      }
    }

    final now = DateTime.now();
    final blocked =
        AppControlService.evaluateBlockedPackages(childData, nowOverride: now)
            .toSet();
    final minutes = AppControlService.calculateCategoryMinutes(childData);
    final query = _normalize(_query);
    final searching = query.isNotEmpty;

    final cards = <Widget>[];
    for (final cat in allCategories) {
      final catId = cat['id'].toString();
      final catTitle = cat['title'].toString();
      final catData = cat['data'] is Map
          ? Map<dynamic, dynamic>.from(cat['data'] as Map)
          : <dynamic, dynamic>{};
      final all = grouped[catId]!;
      final shown = searching
          ? all.where((app) {
              return _normalize(app.value['appName']?.toString() ?? '')
                      .contains(query) ||
                  _normalize(app.value['packageName']?.toString() ?? '')
                      .contains(query);
            }).toList()
          : all;
      if (searching && shown.isEmpty) continue;

      final open = searching || _expanded.contains(catId);
      final catAllowed = AppControlService.isCategoryAllowedNow(
        catData: catData,
        spentMinutesToday: minutes[catId] ?? 0,
        now: now,
      );
      final catLock = catData['isBlocked'] == true
          ? _LockState.blocked
          : (catAllowed ? _LockState.open : _LockState.schedule);

      cards.add(
        SoftSurface(
          key: ValueKey(catId),
          margin: const EdgeInsets.only(bottom: 14),
          padding: EdgeInsets.zero,
          shadowStrength: 0.8,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: searching
                    ? null
                    : () => setState(() {
                          if (!_expanded.remove(catId)) _expanded.add(catId);
                        }),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                  child: Row(
                    children: [
                      Icon(
                        open
                            ? Icons.keyboard_arrow_down_rounded
                            : Icons.keyboard_arrow_right_rounded,
                        color: soft.textSecondary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$catTitle (${shown.length})',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: soft.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _categorySummary(catData),
                              style: TextStyle(
                                fontSize: 12,
                                color: soft.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _buildLock(
                        state: catLock,
                        tooltip: 'Настроить категорию',
                        onPressed: () {
                          FocusScope.of(context).unfocus();
                          showCategorySheet(
                            context,
                            childRef: _childRef,
                            categoryId: catId,
                            title: catTitle,
                            isDefault: cat['isDefault'] == true,
                            data: catData,
                            appsMap: appsMap,
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
              if (open) ...[
                Divider(height: 1, color: soft.border),
                if (shown.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'Нет приложений в этой категории',
                      style: TextStyle(
                        fontSize: 13,
                        color: soft.textSecondary,
                      ),
                    ),
                  )
                else ...[
                  const SizedBox(height: 4),
                  for (final app in shown)
                    _buildAppRow(
                      appKey: app.key,
                      appData: app.value,
                      allCategories: allCategories,
                      lock: _appLockState(app.value, catData, blocked),
                    ),
                  const SizedBox(height: 4),
                ],
              ],
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        if (searching && cards.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Text(
              'Ничего не найдено',
              textAlign: TextAlign.center,
              style: TextStyle(color: soft.textSecondary),
            ),
          ),
        ...cards,
        if (!searching)
          SoftActionButton(
            onPressed: () => showAddCategorySheet(context, childRef: _childRef),
            child: const Text('Добавить категорию'),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.webFilterOnly) {
      return Scaffold(
        appBar: AppBar(title: Text('Интернет: ${widget.childName}')),
        body: _buildWebFilter(),
      );
    }

    final soft = AppTheme.softOf(context);
    return Scaffold(
      appBar: AppBar(title: Text('Приложения: ${widget.childName}')),
      body: Column(
        children: [
          _buildSearch(),
          Expanded(
            child: StreamBuilder<DatabaseEvent>(
              stream: _childStream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final value = snapshot.data?.snapshot.value;
                if (value is! Map || value['installedApps'] is! Map) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Список приложений ещё не синхронизирован с устройством ребёнка.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: soft.textSecondary),
                      ),
                    ),
                  );
                }

                return _buildCategories(Map<dynamic, dynamic>.from(value));
              },
            ),
          ),
        ],
      ),
    );
  }
}
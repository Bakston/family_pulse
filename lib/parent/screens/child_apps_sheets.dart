import 'package:material_ui/material_ui.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_theme.dart';
import '../../core/services/app_control_service.dart';
import '../../core/services/family_chat_service.dart';
import '../../features/widgets/soft_action_button.dart';
import '../../features/widgets/soft_surface.dart';

// Шторки экрана «Приложения»: категории, приложения, правила доступа.

const List<String> _dayLabels = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];

String _formatTime(int totalMinutes) {
  final h = (totalMinutes ~/ 60).toString().padLeft(2, '0');
  final m = (totalMinutes % 60).toString().padLeft(2, '0');
  return '$h:$m';
}

int _readInt(Object? value, int fallback) =>
    int.tryParse(value?.toString() ?? '') ?? fallback;

Set<int> _readDays(Object? raw) {
  if (raw is List) {
    final parsed = raw
        .map((e) => int.tryParse(e.toString()) ?? 0)
        .where((d) => d >= 1 && d <= 7)
        .toSet();
    if (parsed.isNotEmpty) return parsed;
  }
  return {1, 2, 3, 4, 5, 6, 7};
}

/// Краткое описание одного правила: «Пн, Вт • 19:00–20:00 • лимит 60 мин».
String formatAccessRule(Map<dynamic, dynamic> rule) {
  final parts = <String>[];

  final days = _readDays(rule['allowedDays']).toList()..sort();
  parts.add(
    days.length == 7 ? 'Пн–Вс' : days.map((d) => _dayLabels[d - 1]).join(', '),
  );

  if (rule['useTimeWindow'] == true) {
    final start = _readInt(rule['startMinutes'], 0);
    final end = _readInt(rule['endMinutes'], 1439);
    parts.add('${_formatTime(start)}–${_formatTime(end)}');
  }

  final limit = _readInt(rule['dailyLimitMinutes'], 0);
  if (limit > 0) parts.add('лимит $limit мин');

  return parts.join(' • ');
}

/// Единый вид всех шторок этого раздела.
Future<T?> _openSheet<T>(BuildContext context, Widget child) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: AppTheme.softOf(context).background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: child,
      ),
    ),
  );
}

Future<void> showAddCategorySheet(
  BuildContext context, {
  required DatabaseReference childRef,
}) {
  return _openSheet<void>(context, _AddCategorySheet(childRef: childRef));
}

Future<void> showCategorySheet(
  BuildContext context, {
  required DatabaseReference childRef,
  required String categoryId,
  required String title,
  required bool isDefault,
  required Map<dynamic, dynamic> data,
  required Map<dynamic, dynamic> appsMap,
}) {
  return _openSheet<void>(
    context,
    _CategorySheet(
      childRef: childRef,
      categoryId: categoryId,
      title: title,
      isDefault: isDefault,
      data: data,
      appsMap: appsMap,
    ),
  );
}

Future<void> showAppSheet(
  BuildContext context, {
  required DatabaseReference childRef,
  required String childId,
  required String appKey,
  required Map<dynamic, dynamic> appData,
  required List allCategories,
}) {
  return _openSheet<void>(
    context,
    _AppSheet(
      childRef: childRef,
      childId: childId,
      appKey: appKey,
      appData: appData,
      allCategories: allCategories,
      messenger: ScaffoldMessenger.of(context),
    ),
  );
}

// ──────────────────────────── Общие элементы ────────────────────────────

class _SheetTitle extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const _SheetTitle(this.title, {this.subtitle, this.trailing});

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: soft.textPrimary,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: TextStyle(fontSize: 12, color: soft.textSecondary),
                  ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;

  const _Label(this.text);

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: soft.textPrimary,
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final String? suffix;
  final bool autofocus;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;

  const _Field({
    required this.controller,
    required this.hint,
    this.suffix,
    this.autofocus = false,
    this.keyboardType,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);
    return SoftInsetBox(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: TextField(
        controller: controller,
        autofocus: autofocus,
        keyboardType: keyboardType,
        onChanged: onChanged,
        style: TextStyle(color: soft.textPrimary),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: soft.textSecondary),
          suffixText: suffix,
          border: InputBorder.none,
        ),
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final double horizontal;

  const _Choice({
    required this.label,
    required this.selected,
    required this.onTap,
    this.horizontal = 14,
  });

  @override
  Widget build(BuildContext context) {
    return SoftButton(
      filled: selected,
      onPressed: onTap,
      padding: EdgeInsets.symmetric(horizontal: horizontal, vertical: 10),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SwitchRow({
    required this.title,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);
    return SoftSurface(
      padding: const EdgeInsets.fromLTRB(16, 6, 10, 6),
      radius: 16,
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: soft.textPrimary,
              ),
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _DaysPicker extends StatelessWidget {
  final Set<int> selected;
  final VoidCallback onChanged;

  const _DaysPicker({required this.selected, required this.onChanged});

  void _preset(List<int> days) {
    selected
      ..clear()
      ..addAll(days);
    onChanged();
  }

  bool _is(List<int> days) =>
      selected.length == days.length && selected.containsAll(days);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: List.generate(7, (idx) {
            final day = idx + 1;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: idx == 6 ? 0 : 6),
                child: _Choice(
                  label: _dayLabels[idx],
                  horizontal: 0,
                  selected: selected.contains(day),
                  onTap: () {
                    if (!selected.contains(day)) {
                      selected.add(day);
                    } else if (selected.length > 1) {
                      selected.remove(day);
                    }
                    onChanged();
                  },
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _Choice(
              label: 'Будни',
              selected: _is([1, 2, 3, 4, 5]),
              onTap: () => _preset([1, 2, 3, 4, 5]),
            ),
            _Choice(
              label: 'Выходные',
              selected: _is([6, 7]),
              onTap: () => _preset([6, 7]),
            ),
            _Choice(
              label: 'Каждый день',
              selected: _is([1, 2, 3, 4, 5, 6, 7]),
              onTap: () => _preset([1, 2, 3, 4, 5, 6, 7]),
            ),
          ],
        ),
      ],
    );
  }
}

class _TimeRange extends StatelessWidget {
  final int start;
  final int end;
  final ValueChanged<int> onStart;
  final ValueChanged<int> onEnd;

  const _TimeRange({
    required this.start,
    required this.end,
    required this.onStart,
    required this.onEnd,
  });

  Future<void> _pick(
    BuildContext context,
    String title,
    int current,
    ValueChanged<int> onPicked,
  ) async {
    final soft = AppTheme.softOf(context);
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
      helpText: title,
      cancelText: 'Отмена',
      confirmText: 'Готово',
      hourLabelText: 'Часы',
      minuteLabelText: 'Минуты',
      builder: (pickerContext, child) => Theme(
        data: Theme.of(pickerContext).copyWith(
          timePickerTheme: TimePickerThemeData(
            backgroundColor: soft.background,
            dialBackgroundColor: soft.panelSurface,
          ),
        ),
        child: MediaQuery(
          data: MediaQuery.of(pickerContext)
              .copyWith(alwaysUse24HourFormat: true),
          child: child!,
        ),
      ),
    );
    if (picked != null) onPicked(picked.hour * 60 + picked.minute);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: SoftActionButton(
            onPressed: () => _pick(context, 'Начало доступа', start, onStart),
            child: Text('С ${_formatTime(start)}'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: SoftActionButton(
            onPressed: () => _pick(context, 'Конец доступа', end, onEnd),
            child: Text('До ${_formatTime(end)}'),
          ),
        ),
      ],
    );
  }
}

class _LimitPicker extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onChanged;

  const _LimitPicker({required this.controller, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final current = int.tryParse(controller.text.trim()) ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Field(
          controller: controller,
          hint: '0 — без лимита',
          suffix: 'мин',
          keyboardType: TextInputType.number,
          onChanged: (_) => onChanged(),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [0, 30, 60, 120, 180].map((m) {
            return _Choice(
              label: m == 0
                  ? 'Без лимита'
                  : (m < 60 ? '$m мин' : '${m ~/ 60} ч'),
              selected: current == m,
              onTap: () {
                controller.text = '$m';
                onChanged();
              },
            );
          }).toList(),
        ),
      ],
    );
  }
}

// ──────────────────────────── Новая категория ────────────────────────────

class _AddCategorySheet extends StatefulWidget {
  final DatabaseReference childRef;

  const _AddCategorySheet({required this.childRef});

  @override
  State<_AddCategorySheet> createState() => _AddCategorySheetState();
}

class _AddCategorySheetState extends State<_AddCategorySheet> {
  final TextEditingController _name = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final title = _name.text.trim();
    if (title.isEmpty) return;
    setState(() => _busy = true);

    final catId = 'cat_${DateTime.now().millisecondsSinceEpoch}';
    await widget.childRef.child('appCategories/$catId').set({
      'title': title,
      'isBlocked': false,
      'rules': [],
      'createdAt': ServerValue.timestamp,
    });

    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SheetTitle('Новая категория'),
        _Field(
          controller: _name,
          hint: 'Например: Видео, Мессенджеры',
          autofocus: true,
        ),
        const SizedBox(height: 20),
        SoftActionButton(
          variant: SoftActionButtonVariant.primary,
          onPressed: _busy ? null : _create,
          child: const Text('Создать'),
        ),
      ],
    );
  }
}

// ──────────────────────────── Категория ────────────────────────────

class _CategorySheet extends StatefulWidget {
  final DatabaseReference childRef;
  final String categoryId;
  final String title;
  final bool isDefault;
  final Map<dynamic, dynamic> data;
  final Map<dynamic, dynamic> appsMap;

  const _CategorySheet({
    required this.childRef,
    required this.categoryId,
    required this.title,
    required this.isDefault,
    required this.data,
    required this.appsMap,
  });

  @override
  State<_CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends State<_CategorySheet> {
  late final TextEditingController _title =
      TextEditingController(text: widget.title);
  late bool _isBlocked = widget.data['isBlocked'] == true;
  late final List _rules =
      List.of(AppControlService.extractCategoryRules(widget.data));

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _editRule([int? index]) async {
    FocusScope.of(context).unfocus();
    final result = await _openSheet<Map<String, dynamic>>(
      context,
      _RuleSheet(
        rule: index == null ? null : _rules[index] as Map<dynamic, dynamic>,
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      if (index == null) {
        _rules.add(result);
      } else {
        _rules[index] = result;
      }
    });
  }

  Future<void> _delete() async {
    final confirmed = await _openSheet<bool>(
      context,
      _ConfirmDeleteSheet(title: widget.title),
    );
    if (confirmed != true) return;

    final updates = <String, dynamic>{};
    widget.appsMap.forEach((k, v) {
      if (!k.toString().startsWith('_') &&
          v is Map &&
          v['category']?.toString() == widget.categoryId) {
        updates['installedApps/$k/category'] = 'other';
      }
    });
    updates['appCategories/${widget.categoryId}'] = null;
    await widget.childRef.update(updates);

    if (mounted) Navigator.pop(context);
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    await widget.childRef.child('appCategories/${widget.categoryId}').update({
      'title': title.isEmpty ? widget.title : title,
      'isBlocked': _isBlocked,
      'rules': _rules,
      'allowedDays': null,
      'useTimeWindow': null,
      'startMinutes': null,
      'endMinutes': null,
      'dailyLimitMinutes': null,
      'updatedAt': ServerValue.timestamp,
    });
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetTitle(
          'Настройка категории',
          trailing: widget.isDefault
              ? null
              : IconButton(
                  tooltip: 'Удалить категорию',
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: AppTheme.errorColor,
                  ),
                  onPressed: _delete,
                ),
        ),
        _Field(controller: _title, hint: 'Название категории'),
        const SizedBox(height: 12),
        _SwitchRow(
          title: 'Заблокировать категорию полностью',
          value: _isBlocked,
          onChanged: (v) => setState(() => _isBlocked = v),
        ),
        if (!_isBlocked) ...[
          const _Label('Правила доступа'),
          if (_rules.isEmpty)
            Text(
              'Правил нет — категория доступна в любое время без лимитов.',
              style: TextStyle(fontSize: 12, color: soft.textSecondary),
            ),
          ...List.generate(_rules.length, (idx) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SoftSurface(
                radius: 16,
                padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
                onTap: () => _editRule(idx),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        formatAccessRule(_rules[idx] as Map),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: soft.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Удалить правило',
                      icon: Icon(
                        Icons.close_rounded,
                        size: 19,
                        color: soft.textSecondary,
                      ),
                      onPressed: () => setState(() => _rules.removeAt(idx)),
                    ),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 10),
          SoftActionButton(
            onPressed: () => _editRule(),
            child: const Text('Добавить правило'),
          ),
        ],
        const SizedBox(height: 20),
        SoftActionButton(
          variant: SoftActionButtonVariant.primary,
          onPressed: _save,
          child: const Text('Сохранить'),
        ),
      ],
    );
  }
}

class _ConfirmDeleteSheet extends StatelessWidget {
  final String title;

  const _ConfirmDeleteSheet({required this.title});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetTitle(
          'Удалить «$title»?',
          subtitle: 'Приложения из неё переместятся в категорию «Прочее».',
        ),
        SoftActionButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text(
            'Удалить',
            style: TextStyle(color: AppTheme.errorColor),
          ),
        ),
        const SizedBox(height: 10),
        SoftActionButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Отмена'),
        ),
      ],
    );
  }
}

// ──────────────────────────── Правило доступа ────────────────────────────

class _RuleSheet extends StatefulWidget {
  final Map<dynamic, dynamic>? rule;

  const _RuleSheet({this.rule});

  @override
  State<_RuleSheet> createState() => _RuleSheetState();
}

class _RuleSheetState extends State<_RuleSheet> {
  late final Set<int> _days = _readDays(widget.rule?['allowedDays']);
  late bool _useTime = widget.rule?['useTimeWindow'] == true;
  late int _start = _readInt(widget.rule?['startMinutes'], 1140);
  late int _end = _readInt(widget.rule?['endMinutes'], 1200);
  late final TextEditingController _limit = TextEditingController(
    text: '${_readInt(widget.rule?['dailyLimitMinutes'], 0)}',
  );

  @override
  void dispose() {
    _limit.dispose();
    super.dispose();
  }

  void _done() {
    final limit = int.tryParse(_limit.text.trim()) ?? 0;
    Navigator.pop<Map<String, dynamic>>(context, {
      'allowedDays': _days.toList()..sort(),
      'useTimeWindow': _useTime,
      'startMinutes': _start,
      'endMinutes': _end,
      'dailyLimitMinutes': limit < 0 ? 0 : limit,
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetTitle(widget.rule == null ? 'Новое правило' : 'Правило доступа'),
        _DaysPicker(selected: _days, onChanged: () => setState(() {})),
        const SizedBox(height: 14),
        _SwitchRow(
          title: 'Ограничить по часам',
          value: _useTime,
          onChanged: (v) => setState(() => _useTime = v),
        ),
        if (_useTime) ...[
          const SizedBox(height: 12),
          _TimeRange(
            start: _start,
            end: _end,
            onStart: (v) => setState(() => _start = v),
            onEnd: (v) => setState(() => _end = v),
          ),
        ],
        const _Label('Лимит времени в день'),
        _LimitPicker(controller: _limit, onChanged: () => setState(() {})),
        const SizedBox(height: 20),
        SoftActionButton(
          variant: SoftActionButtonVariant.primary,
          onPressed: _done,
          child: const Text('Готово'),
        ),
      ],
    );
  }
}

// ──────────────────────────── Приложение ────────────────────────────

class _AppSheet extends StatefulWidget {
  final DatabaseReference childRef;
  final String childId;
  final String appKey;
  final Map<dynamic, dynamic> appData;
  final List allCategories;
  final ScaffoldMessengerState messenger;

  const _AppSheet({
    required this.childRef,
    required this.childId,
    required this.appKey,
    required this.appData,
    required this.allCategories,
    required this.messenger,
  });

  @override
  State<_AppSheet> createState() => _AppSheetState();
}

class _AppSheetState extends State<_AppSheet> {
  late String _category;
  late String _ruleMode = widget.appData['ruleMode']?.toString() ?? 'inherit';
  late bool _isBlocked = widget.appData['isBlocked'] == true;
  late final Set<int> _days = _readDays(widget.appData['allowedDays']);
  late bool _useTime = widget.appData['useTimeWindow'] == true;
  late int _start = _readInt(widget.appData['startMinutes'], 1140);
  late int _end = _readInt(widget.appData['endMinutes'], 1260);
  late final TextEditingController _limit = TextEditingController(
    text: '${_readInt(widget.appData['dailyLimitMinutes'], 0)}',
  );
  bool _busy = false;

  String get _appName =>
      widget.appData['appName']?.toString() ?? 'Приложение';

  DatabaseReference get _appRef =>
      widget.childRef.child('installedApps/${widget.appKey}');

  @override
  void initState() {
    super.initState();
    final validIds =
        widget.allCategories.map((c) => c['id'].toString()).toSet();
    final raw = widget.appData['category']?.toString() ?? 'other';
    _category = validIds.contains(raw) ? raw : 'other';
  }

  @override
  void dispose() {
    _limit.dispose();
    super.dispose();
  }

  /// Временный доступ срабатывает сразу и сообщается в семейный чат.
  Future<void> _setTempAccess(String action, {int minutes = 0}) async {
    setState(() => _busy = true);
    final until = minutes > 0
        ? DateTime.now()
            .add(Duration(minutes: minutes))
            .millisecondsSinceEpoch
        : 0;
    await _appRef.update({'tempAllowUntil': until});
    await _notifyChat(action, minutes);

    if (mounted) Navigator.pop(context);
    final message = switch (action) {
      'granted' => '«$_appName» разрешено на $minutes мин',
      'rejected' => 'Запрос по «$_appName» отклонён',
      _ => 'Временный доступ к «$_appName» отменён',
    };
    if (widget.messenger.mounted) {
      widget.messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _notifyChat(String action, int minutes) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final actorUid = prefs.getString('user_uid') ?? '';

      final parentSnap = await widget.childRef.child('parentUid').get();
      final parentUid = parentSnap.value?.toString() ?? '';
      if (parentUid.isEmpty) return;

      final chatId = await FamilyChatService.resolveChatIdForChild(parentUid);
      if (chatId.isEmpty) return;

      final memberIds = await FamilyChatService.resolveAllFamilyMemberIds(
        primaryParentUid: parentUid,
      );

      final text = switch (action) {
        'granted' => '🔓 Приложение «$_appName» разблокировано на $minutes мин.',
        'rejected' => '❌ Запрос на доступ к приложению «$_appName» отклонён',
        _ => '🔒 Временный доступ к приложению «$_appName» отменён',
      };

      await FamilyChatService.sendSystemEvent(
        chatId: chatId,
        text: text,
        notifyMemberIds: [...memberIds, widget.childId],
        excludeMemberId: actorUid.isNotEmpty ? actorUid : parentUid,
      );
    } catch (e) {
      debugPrint('[ChildAppsSheet] Ошибка отправки уведомления в чат: $e');
    }
  }

  Future<void> _save() async {
    final limit = int.tryParse(_limit.text.trim()) ?? 0;
    await _appRef.update({
      'category': _category,
      'ruleMode': _ruleMode,
      'isBlocked': _ruleMode == 'custom' ? _isBlocked : false,
      'allowedDays': _days.toList()..sort(),
      'useTimeWindow': _useTime,
      'startMinutes': _start,
      'endMinutes': _end,
      'dailyLimitMinutes': limit < 0 ? 0 : limit,
    });
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);
    final packageName = widget.appData['packageName']?.toString() ?? '';
    final spent = widget.appData['timeSpentMinutes'] ?? 0;
    final tempUntil = _readInt(widget.appData['tempAllowUntil'], 0);
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final tempActive = tempUntil > nowMs;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetTitle(_appName, subtitle: '$packageName • Сегодня: $spent мин'),
        const _Label('Разрешить прямо сейчас'),
        if (tempActive)
          SoftSurface(
            radius: 16,
            padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Разрешено ещё ${((tempUntil - nowMs) / 60000).ceil()} мин',
                    style: const TextStyle(
                      color: AppTheme.successColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton(
                  onPressed:
                      _busy ? null : () => _setTempAccess('cancelled'),
                  child: const Text(
                    'Отменить',
                    style: TextStyle(color: AppTheme.errorColor),
                  ),
                ),
              ],
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ...[15, 30, 60].map(
                (m) => _Choice(
                  label: '$m мин',
                  selected: false,
                  onTap: () {
                    if (!_busy) _setTempAccess('granted', minutes: m);
                  },
                ),
              ),
              _Choice(
                label: 'Отклонить',
                selected: false,
                onTap: () {
                  if (!_busy) _setTempAccess('rejected');
                },
              ),
            ],
          ),
        const _Label('Категория'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: widget.allCategories.map((cat) {
            final id = cat['id'].toString();
            return _Choice(
              label: cat['title'].toString(),
              selected: _category == id,
              onTap: () => setState(() => _category = id),
            );
          }).toList(),
        ),
        const _Label('Постоянный доступ'),
        Row(
          children: [
            for (final mode in const [
              ('inherit', 'Как категория'),
              ('custom', 'Своё правило'),
              ('always_allowed', 'Всегда'),
            ]) ...[
              if (mode.$1 != 'inherit') const SizedBox(width: 8),
              Expanded(
                child: _Choice(
                  label: mode.$2,
                  horizontal: 4,
                  selected: _ruleMode == mode.$1,
                  onTap: () => setState(() => _ruleMode = mode.$1),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Text(
          switch (_ruleMode) {
            'custom' => 'Для приложения действуют свои настройки.',
            'always_allowed' => 'Приложение доступно без ограничений.',
            _ => 'Действуют правила выбранной категории.',
          },
          style: TextStyle(fontSize: 12, color: soft.textSecondary),
        ),
        if (_ruleMode == 'custom') ...[
          const SizedBox(height: 14),
          _SwitchRow(
            title: 'Заблокировать это приложение',
            value: _isBlocked,
            onChanged: (v) => setState(() => _isBlocked = v),
          ),
          if (!_isBlocked) ...[
            const _Label('Дни недели'),
            _DaysPicker(selected: _days, onChanged: () => setState(() {})),
            const SizedBox(height: 14),
            _SwitchRow(
              title: 'Ограничить по часам',
              value: _useTime,
              onChanged: (v) => setState(() => _useTime = v),
            ),
            if (_useTime) ...[
              const SizedBox(height: 12),
              _TimeRange(
                start: _start,
                end: _end,
                onStart: (v) => setState(() => _start = v),
                onEnd: (v) => setState(() => _end = v),
              ),
            ],
            const _Label('Лимит времени в день'),
            _LimitPicker(controller: _limit, onChanged: () => setState(() {})),
          ],
        ],
        const SizedBox(height: 20),
        SoftActionButton(
          variant: SoftActionButtonVariant.primary,
          onPressed: _busy ? null : _save,
          child: const Text('Сохранить'),
        ),
      ],
    );
  }
}
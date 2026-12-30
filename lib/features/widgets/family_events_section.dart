import 'dart:async';

import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_theme.dart';
import '../../core/services/companion_service.dart';
import '../../core/services/family_events_service.dart';
import 'family_calendar_carousel.dart';
import 'family_calendar_widget.dart';
import 'soft_action_button.dart';
import 'soft_form.dart';
import 'soft_surface.dart';

const int _holidayColor = 0xFFC48A3A;
const int _birthdayColor = 0xFFB05E57;

const List<int> _eventColors = [
  0xFF3D6A8E,
  0xFF2F6F5E,
  0xFF3E7C59,
  0xFFB84A4A,
  0xFF7B5EA7,
  0xFFD9713C,
];

String _formatDate(DateTime d) {
  const months = [
    'января',
    'февраля',
    'марта',
    'апреля',
    'мая',
    'июня',
    'июля',
    'августа',
    'сентября',
    'октября',
    'ноября',
    'декабря',
  ];
  return '${d.day} ${months[d.month - 1]}';
}

/// Всё, что попадает в календарь семьи.
class _Calendar extends ChangeNotifier {
  final Map<String, List<FamilyEvent>> _custom = {};
  final List<StreamSubscription<DatabaseEvent>> _subscriptions = [];
  List<HolidayRule> _holidays = FamilyEventsService.defaultHolidays;
  List<FamilyEvent> birthdays = const [];
  bool showHolidays = true;
  String chatId = '';
  bool _disposed = false;

  static const _showHolidaysKey = 'family_show_holidays';

  Future<void> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    showHolidays = prefs.getBool(_showHolidaysKey) ?? true;
    _holidays = await FamilyEventsService.cachedHolidays();
    _changed();
    final fresh = await FamilyEventsService.refreshHolidays();
    if (fresh != null) {
      _holidays = fresh;
      _changed();
    }
  }

  Future<void> setShowHolidays(bool value) async {
    showHolidays = value;
    _changed();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_showHolidaysKey, value);
  }

  /// Читаем узлы обоих родителей: после привязки второго ID чата мог смениться.
  void listen(String familyChatId, List<String> parentIds) {
    chatId = familyChatId;
    for (final s in _subscriptions) {
      s.cancel();
    }
    _subscriptions.clear();
    _custom.clear();
    for (final id in {familyChatId, ...parentIds}) {
      if (id.isEmpty) continue;
      _subscriptions.add(
        FamilyEventsService.eventsRef(id).onValue.listen((event) {
          _custom[id] =
              FamilyEventsService.parseEvents(id, event.snapshot.value);
          _changed();
        }, onError: (_) {}),
      );
    }
  }

  List<FamilyEvent> forDay(DateTime day) {
    return [
      for (final list in _custom.values) ...list.where((e) => e.occursOn(day)),
      ...birthdays.where((e) => e.occursOn(day)),
      if (showHolidays)
        for (final rule in _holidays)
          if (rule.dateFor(day.year) == DateTime(day.year, day.month, day.day))
            FamilyEvent(
              id: 'holiday_${rule.title}',
              title: rule.title,
              date: rule.dateFor(day.year),
              colorValue: _holidayColor,
              kind: FamilyEventKind.holiday,
            ),
    ];
  }

  /// Точки для календаря выбора даты: прошлый, текущий и следующий годы.
  Map<DateTime, List<Color>> markers() {
    final result = <DateTime, List<Color>>{};
    final year = DateTime.now().year;
    var day = DateTime(year - 1, 1, 1);
    while (day.year <= year + 1) {
      final events = forDay(day);
      if (events.isNotEmpty) {
        result[day] = [for (final e in events) Color(e.colorValue)];
      }
      day = DateTime(day.year, day.month, day.day + 1);
    }
    return result;
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final s in _subscriptions) {
      s.cancel();
    }
    super.dispose();
  }
}

/// Карусель календаря на панели родителя вместе с событиями семьи.
class FamilyEventsSection extends StatefulWidget {
  final String familyChatId;
  final String currentUid;
  final String linkedParentUid;
  final String myName;
  final String myBirthDate;
  final Map<String, Map<dynamic, dynamic>> children;

  const FamilyEventsSection({
    super.key,
    required this.familyChatId,
    required this.currentUid,
    required this.linkedParentUid,
    required this.myName,
    required this.myBirthDate,
    required this.children,
  });

  @override
  State<FamilyEventsSection> createState() => _FamilyEventsSectionState();
}

class _FamilyEventsSectionState extends State<FamilyEventsSection> {
  final _Calendar _calendar = _Calendar();
  StreamSubscription<DatabaseEvent>? _partnerSubscription;
  Map<dynamic, dynamic> _partner = const {};

  @override
  void initState() {
    super.initState();
    _calendar.loadSettings();
    _subscribe();
  }

  @override
  void didUpdateWidget(covariant FamilyEventsSection old) {
    super.didUpdateWidget(old);
    if (old.familyChatId != widget.familyChatId ||
        old.linkedParentUid != widget.linkedParentUid) {
      _subscribe();
    }
  }

  void _subscribe() {
    _calendar.listen(widget.familyChatId, [
      widget.currentUid,
      widget.linkedParentUid,
    ]);
    _partnerSubscription?.cancel();
    _partner = const {};
    if (widget.linkedParentUid.isEmpty) return;
    _partnerSubscription = FirebaseDatabase.instance
        .ref('users/${widget.linkedParentUid}')
        .onValue
        .listen((event) {
      final value = event.snapshot.value;
      if (mounted && value is Map) {
        setState(() => _partner = value);
      }
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _partnerSubscription?.cancel();
    _calendar.dispose();
    super.dispose();
  }

  List<FamilyEvent> _birthdays() {
    final result = <FamilyEvent>[];
    void add(String id, String name, Map<dynamic, dynamic> data) {
      final date = CompanionService.extractBirthDateFromChildMap(data);
      if (date == null) return;
      result.add(
        FamilyEvent(
          id: 'birthday_$id',
          title: 'День рождения: $name',
          date: date,
          colorValue: _birthdayColor,
          yearly: true,
          kind: FamilyEventKind.birthday,
        ),
      );
    }

    add(widget.currentUid, widget.myName, {'birthDate': widget.myBirthDate});
    if (_partner.isNotEmpty) {
      add(
        widget.linkedParentUid,
        _partner['name']?.toString() ?? 'Родитель',
        _partner,
      );
    }
    widget.children.forEach(
      (id, data) => add(id, data['name']?.toString() ?? 'Ребёнок', data),
    );
    return result;
  }

  @override
  Widget build(BuildContext context) {
    _calendar.birthdays = _birthdays();

    return ListenableBuilder(
      listenable: _calendar,
      builder: (context, _) => FamilyCalendarCarousel(
        eventsFor: (day) => [
          for (final e in _calendar.forDay(day))
            FamilyCalendarEvent(
              id: e.id,
              title: e.title,
              date: day,
              color: Color(e.colorValue),
            ),
        ],
        onOpenDay: (day) => showSoftSheet<void>(
          context,
          _DaySheet(calendar: _calendar, initialDay: day),
        ),
      ),
    );
  }
}

class _DaySheet extends StatefulWidget {
  final _Calendar calendar;
  final DateTime initialDay;

  const _DaySheet({required this.calendar, required this.initialDay});

  @override
  State<_DaySheet> createState() => _DaySheetState();
}

class _DaySheetState extends State<_DaySheet> {
  late DateTime _day = widget.initialDay;

  Future<void> _pickDay() async {
    final picked = await FamilyCalendarWidget.showPickerDialog(
      context: context,
      initialDate: _day,
      title: 'Календарь семьи',
      eventMarkers: widget.calendar.markers(),
    );
    if (picked != null && mounted) setState(() => _day = picked);
  }

  Future<void> _edit([FamilyEvent? event]) {
    return showSoftSheet<void>(
      context,
      _EventForm(
        chatId: widget.calendar.chatId,
        event: event,
        day: event?.date ?? _day,
      ),
    );
  }

  Widget _row(FamilyEvent event, {DateTime? day}) {
    final soft = AppTheme.softOf(context);
    final editable = event.kind == FamilyEventKind.custom;
    final details = [
      if (day != null) _formatDate(day),
      if (event.kind == FamilyEventKind.holiday) 'Праздник',
      if (event.kind == FamilyEventKind.custom && event.yearly) 'Каждый год',
    ].join(' • ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SoftSurface(
        radius: 16,
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        onTap: editable ? () => _edit(event) : null,
        child: Row(
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: Color(event.colorValue),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.title,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: soft.textPrimary,
                    ),
                  ),
                  if (details.isNotEmpty)
                    Text(
                      details,
                      style: TextStyle(
                        fontSize: 12,
                        color: soft.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            if (editable)
              Icon(Icons.edit_outlined, size: 18, color: soft.textSecondary),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);
    return ListenableBuilder(
      listenable: widget.calendar,
      builder: (context, _) {
        final events = widget.calendar.forDay(_day);

        // Ближайшие события на месяц вперёд после выбранного дня.
        final upcoming = <(DateTime, FamilyEvent)>[];
        for (var i = 1; i <= 30 && upcoming.length < 5; i++) {
          final day = DateTime(_day.year, _day.month, _day.day + i);
          for (final e in widget.calendar.forDay(day)) {
            if (upcoming.length < 5) upcoming.add((day, e));
          }
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SoftSheetTitle(
              _formatDate(_day),
              subtitle: '${_day.year}',
              trailing: IconButton(
                tooltip: 'Открыть календарь',
                icon: Icon(Icons.calendar_month_rounded, color: soft.accent),
                onPressed: _pickDay,
              ),
            ),
            if (events.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  'На этот день событий нет',
                  style: TextStyle(color: soft.textSecondary),
                ),
              ),
            for (final event in events) _row(event),
            SoftActionButton(
              variant: SoftActionButtonVariant.primary,
              onPressed: () => _edit(),
              child: const Text('Добавить событие'),
            ),
            if (upcoming.isNotEmpty) ...[
              const SoftLabel('Ближайшие'),
              for (final (day, event) in upcoming) _row(event, day: day),
            ],
            const SizedBox(height: 6),
            SoftSwitchRow(
              title: 'Показывать праздники',
              value: widget.calendar.showHolidays,
              onChanged: widget.calendar.setShowHolidays,
            ),
          ],
        );
      },
    );
  }
}

class _EventForm extends StatefulWidget {
  final String chatId;
  final FamilyEvent? event;
  final DateTime day;

  const _EventForm({required this.chatId, required this.day, this.event});

  @override
  State<_EventForm> createState() => _EventFormState();
}

class _EventFormState extends State<_EventForm> {
  late final TextEditingController _title =
      TextEditingController(text: widget.event?.title ?? '');
  late DateTime _date = widget.day;
  late int _color = widget.event?.colorValue ?? _eventColors.first;
  late bool _yearly = widget.event?.yearly ?? false;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await FamilyCalendarWidget.showPickerDialog(
      context: context,
      initialDate: _date,
      title: 'Дата события',
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Введите название события');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await FamilyEventsService.save(
        chatId: widget.chatId,
        existing: widget.event,
        title: title,
        date: _date,
        colorValue: _color,
        yearly: _yearly,
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Не удалось сохранить: $e';
        });
      }
    }
  }

  Future<void> _delete() async {
    final event = widget.event!;
    final confirmed = await confirmSoftSheet(
      context,
      title: 'Удалить событие?',
      message: '«${event.title}» пропадёт из календаря семьи.',
      confirmLabel: 'Удалить',
      danger: true,
    );
    if (!confirmed) return;
    await FamilyEventsService.delete(event);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SoftSheetTitle(
          widget.event == null ? 'Новое событие' : 'Событие',
          trailing: widget.event == null
              ? null
              : IconButton(
                  tooltip: 'Удалить событие',
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: AppTheme.errorColor,
                  ),
                  onPressed: _delete,
                ),
        ),
        SoftField(
          controller: _title,
          hint: 'Например: Соревнования',
          autofocus: widget.event == null,
        ),
        const SoftLabel('Дата'),
        SoftActionButton(
          onPressed: _pickDate,
          child: Text('${_formatDate(_date)} ${_date.year}'),
        ),
        const SoftLabel('Цвет'),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final value in _eventColors)
              GestureDetector(
                onTap: () => setState(() => _color = value),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Color(value),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: _color == value
                          ? soft.textPrimary
                          : Colors.transparent,
                      width: 3,
                    ),
                  ),
                  child: _color == value
                      ? const Icon(
                          Icons.check_rounded,
                          size: 18,
                          color: Colors.white,
                        )
                      : null,
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        SoftSwitchRow(
          title: 'Повторять каждый год',
          value: _yearly,
          onChanged: (v) => setState(() => _yearly = v),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _error!,
              style: const TextStyle(fontSize: 12, color: AppTheme.errorColor),
            ),
          ),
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

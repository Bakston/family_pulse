import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import 'soft_surface.dart';

class FamilyCalendarWidget extends StatefulWidget {
  final DateTime selectedDate;
  final DateTime? firstDate;
  final DateTime? lastDate;
  final ValueChanged<DateTime> onDateSelected;

  /// Задел под будущий календарь событий: дата (без времени) -> список цветов точек
  final Map<DateTime, List<Color>>? eventMarkers;

  /// Необязательная палитра (оставлена для обратной совместимости; приоритет у AppTheme.softOf)
  final AppPalette? palette;

  final String role;
  final String gender;

  /// Показывать ли кнопку быстрого перехода на «Сегодня»
  final bool showTodayButton;

  const FamilyCalendarWidget({
    super.key,
    required this.selectedDate,
    required this.onDateSelected,
    this.firstDate,
    this.lastDate,
    this.eventMarkers,
    this.palette,
    this.role = 'parent',
    this.gender = 'boy',
    this.showTodayButton = true,
  });

  /// Удобный статический вызов диалога выбора даты (замена стандартного showDatePicker)
  static Future<DateTime?> showPickerDialog({
    required BuildContext context,
    required DateTime initialDate,
    DateTime? firstDate,
    DateTime? lastDate,
    String title = 'Выберите дату',
    AppPalette? palette,
    String role = 'parent',
    String gender = 'boy',
    Map<DateTime, List<Color>>? eventMarkers,
  }) {
    DateTime tempSelected = DateTime(
      initialDate.year,
      initialDate.month,
      initialDate.day,
    );

    final soft = AppTheme.softOf(context, role: role, gender: gender);
    final accentColor = palette?.primaryAccent ?? soft.accent;
    final titleColor = palette?.textPrimary ?? soft.textPrimary;
    final secondaryColor = palette?.textSecondary ?? soft.textSecondary;

    return showDialog<DateTime>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (builderContext, setDialogState) => AlertDialog(
          backgroundColor: soft.background,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 24,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(
              color: accentColor.withValues(alpha: soft.isDark ? 0.4 : 0.25),
              width: 1.2,
            ),
          ),
          titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
          contentPadding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
          title: Row(
            children: [
              SoftSurface(
                radius: 12,
                padding: const EdgeInsets.all(7),
                role: role,
                gender: gender,
                child: Icon(
                  Icons.calendar_month_rounded,
                  color: accentColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: titleColor,
                  ),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: MediaQuery.of(context).size.width,
            child: FamilyCalendarWidget(
              selectedDate: tempSelected,
              firstDate: firstDate,
              lastDate: lastDate,
              palette: palette,
              role: role,
              gender: gender,
              eventMarkers: eventMarkers,
              onDateSelected: (date) {
                setDialogState(() => tempSelected = date);
              },
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(
                'Отмена',
                style: TextStyle(
                  color: secondaryColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            SoftButton(
              filled: true,
              radius: 14,
              role: role,
              gender: gender,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              onPressed: () => Navigator.pop(dialogContext, tempSelected),
              child: const Text('Выбрать'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  State<FamilyCalendarWidget> createState() => _FamilyCalendarWidgetState();
}

class _FamilyCalendarWidgetState extends State<FamilyCalendarWidget> {
  static const List<String> _monthNames = [
    'Январь',
    'Февраль',
    'Март',
    'Апрель',
    'Май',
    'Июнь',
    'Июль',
    'Август',
    'Сентябрь',
    'Октябрь',
    'Ноябрь',
    'Декабрь',
  ];

  static const List<String> _weekdayShort = [
    'Пн',
    'Вт',
    'Ср',
    'Чт',
    'Пт',
    'Сб',
    'Вс',
  ];

  late DateTime _displayedMonth;
  bool _isYearPickerOpen = false;
  late ScrollController _yearScrollController;

  DateTime get _minDate {
    final d = widget.firstDate ?? DateTime(1950, 1, 1);
    return DateTime(d.year, d.month, d.day);
  }

  DateTime get _maxDate {
    final d = widget.lastDate ?? DateTime(2035, 12, 31);
    return DateTime(d.year, d.month, d.day);
  }

  @override
  void initState() {
    super.initState();
    _displayedMonth = DateTime(
      widget.selectedDate.year,
      widget.selectedDate.month,
      1,
    );
    _yearScrollController = ScrollController();
  }

  @override
  void didUpdateWidget(covariant FamilyCalendarWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isSameDay(oldWidget.selectedDate, widget.selectedDate)) {
      _displayedMonth = DateTime(
        widget.selectedDate.year,
        widget.selectedDate.month,
        1,
      );
    }
  }

  @override
  void dispose() {
    _yearScrollController.dispose();
    super.dispose();
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool _isDateDisabled(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    return normalized.isBefore(_minDate) || normalized.isAfter(_maxDate);
  }

  bool get _canGoPrevMonth {
    final prevLastDay = DateTime(_displayedMonth.year, _displayedMonth.month, 0);
    return !prevLastDay.isBefore(_minDate);
  }

  bool get _canGoNextMonth {
    final nextFirstDay =
        DateTime(_displayedMonth.year, _displayedMonth.month + 1, 1);
    return !nextFirstDay.isAfter(_maxDate);
  }

  void _changeMonth(int delta) {
    final target = DateTime(
      _displayedMonth.year,
      _displayedMonth.month + delta,
      1,
    );
    if (delta < 0 && !_canGoPrevMonth) return;
    if (delta > 0 && !_canGoNextMonth) return;

    setState(() => _displayedMonth = target);
  }

  void _jumpToToday() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (_isDateDisabled(today)) return;

    setState(() {
      _isYearPickerOpen = false;
      _displayedMonth = DateTime(today.year, today.month, 1);
    });
    widget.onDateSelected(today);
  }

  List<Color> _getMarkersForDate(DateTime date) {
    if (widget.eventMarkers == null || widget.eventMarkers!.isEmpty) {
      return const [];
    }
    final key = DateTime(date.year, date.month, date.day);
    return widget.eventMarkers![key] ?? const [];
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(
      context,
      role: widget.role,
      gender: widget.gender,
    );
    final p = widget.palette;

    final Color primaryText = p?.textPrimary ?? soft.textPrimary;
    final Color secondaryText = p?.textSecondary ?? soft.textSecondary;
    final Color accentColor = p?.primaryAccent ?? soft.accent;
    final Color selectedTextColor = soft.onAccent;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final bool canSelectToday = !_isDateDisabled(today);

    return SoftSurface(
      radius: 20,
      padding: const EdgeInsets.all(12),
      role: widget.role,
      gender: widget.gender,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ШАПКА: МЕСЯЦ/ГОД + ПЕРЕКЛЮЧЕНИЕ + «СЕГОДНЯ»
          Row(
            children: [
              Flexible(
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () =>
                      setState(() => _isYearPickerOpen = !_isYearPickerOpen),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            '${_monthNames[_displayedMonth.month - 1]} ${_displayedMonth.year}',
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: primaryText,
                            ),
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          _isYearPickerOpen
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          color: accentColor,
                          size: 20,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (widget.showTodayButton &&
                  canSelectToday &&
                  !_isSameDay(widget.selectedDate, today))
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: SoftSurface(
                    radius: 12,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    role: widget.role,
                    gender: widget.gender,
                    onTap: _jumpToToday,
                    child: Text(
                      'Сегодня',
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: accentColor,
                      ),
                    ),
                  ),
                ),
              if (!_isYearPickerOpen) ...[
                _NavIconButton(
                  tooltip: 'Предыдущий месяц',
                  icon: Icons.chevron_left_rounded,
                  enabled: _canGoPrevMonth,
                  accentColor: primaryText,
                  disabledColor: secondaryText.withValues(alpha: 0.3),
                  onTap: () => _changeMonth(-1),
                ),
                const SizedBox(width: 4),
                _NavIconButton(
                  tooltip: 'Следующий месяц',
                  icon: Icons.chevron_right_rounded,
                  enabled: _canGoNextMonth,
                  accentColor: primaryText,
                  disabledColor: secondaryText.withValues(alpha: 0.3),
                  onTap: () => _changeMonth(1),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          if (_isYearPickerOpen)
            _buildYearMonthSelector(
              soft: soft,
              primaryText: primaryText,
              secondaryText: secondaryText,
              accentColor: accentColor,
              selectedTextColor: selectedTextColor,
            )
          else
            GestureDetector(
              onHorizontalDragEnd: (details) {
                final v = details.primaryVelocity ?? 0;
                if (v < -250) {
                  _changeMonth(1);
                } else if (v > 250) {
                  _changeMonth(-1);
                }
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // ДНИ НЕДЕЛИ (ПН - ВС)
                  Row(
                    children: List.generate(7, (idx) {
                      final isWeekend = idx >= 5;
                      return Expanded(
                        child: Center(
                          child: Text(
                            _weekdayShort[idx],
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: isWeekend
                                  ? AppTheme.errorColor.withValues(alpha: 0.85)
                                  : secondaryText,
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 8),
                  // СЕТКА ЧИСЕЛ МЕСЯЦА
                  _buildDaysGrid(
                    soft: soft,
                    today: today,
                    primaryText: primaryText,
                    secondaryText: secondaryText,
                    accentColor: accentColor,
                    selectedTextColor: selectedTextColor,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildYearMonthSelector({
    required SoftThemeExtension soft,
    required Color primaryText,
    required Color secondaryText,
    required Color accentColor,
    required Color selectedTextColor,
  }) {
    final int startYear = _minDate.year;
    final int endYear = _maxDate.year;
    final int yearsCount = (endYear - startYear + 1).clamp(1, 150);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SoftInsetBox(
          radius: 16,
          padding: const EdgeInsets.all(8),
          role: widget.role,
          gender: widget.gender,
          child: SizedBox(
            height: 150,
            child: GridView.builder(
              controller: _yearScrollController,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                childAspectRatio: 2.1,
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
              ),
              itemCount: yearsCount,
              itemBuilder: (context, index) {
                final year = endYear - index;
                final isSelected = year == _displayedMonth.year;
                return InkWell(
                  borderRadius: BorderRadius.circular(11),
                  onTap: () {
                    int targetMonth = _displayedMonth.month;
                    if (year == _minDate.year &&
                        targetMonth < _minDate.month) {
                      targetMonth = _minDate.month;
                    }
                    if (year == _maxDate.year &&
                        targetMonth > _maxDate.month) {
                      targetMonth = _maxDate.month;
                    }
                    setState(() {
                      _displayedMonth = DateTime(year, targetMonth, 1);
                      _isYearPickerOpen = false;
                    });
                  },
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? accentColor
                          : soft.surfaceElevated.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: isSelected ? accentColor : soft.border,
                      ),
                    ),
                    child: Text(
                      '$year',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight:
                            isSelected ? FontWeight.w800 : FontWeight.w600,
                        color: isSelected ? selectedTextColor : primaryText,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: List.generate(12, (idx) {
            final monthNum = idx + 1;
            final candidate = DateTime(_displayedMonth.year, monthNum, 1);
            final candidateEnd =
                DateTime(_displayedMonth.year, monthNum + 1, 0);
            final disabled = candidateEnd.isBefore(_minDate) ||
                candidate.isAfter(_maxDate);
            final isSelected = monthNum == _displayedMonth.month;

            return InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: disabled
                  ? null
                  : () {
                      setState(() {
                        _displayedMonth =
                            DateTime(_displayedMonth.year, monthNum, 1);
                        _isYearPickerOpen = false;
                      });
                    },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: isSelected
                      ? accentColor
                      : soft.surfaceElevated
                          .withValues(alpha: disabled ? 0.3 : 0.85),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected ? accentColor : soft.border,
                  ),
                ),
                child: Text(
                  _monthNames[idx].substring(0, 3),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                    color: disabled
                        ? secondaryText.withValues(alpha: 0.35)
                        : (isSelected ? selectedTextColor : primaryText),
                  ),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildDaysGrid({
    required SoftThemeExtension soft,
    required DateTime today,
    required Color primaryText,
    required Color secondaryText,
    required Color accentColor,
    required Color selectedTextColor,
  }) {
    final firstDayOfMonth =
        DateTime(_displayedMonth.year, _displayedMonth.month, 1);
    final int leadingEmptyCells = firstDayOfMonth.weekday - 1;
    final int daysInMonth =
        DateTime(_displayedMonth.year, _displayedMonth.month + 1, 0).day;
    final int totalCells = ((leadingEmptyCells + daysInMonth + 6) ~/ 7) * 7;

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        childAspectRatio: 1.0,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
      ),
      itemCount: totalCells,
      itemBuilder: (context, index) {
        final dayNumber = index - leadingEmptyCells + 1;
        if (dayNumber < 1 || dayNumber > daysInMonth) {
          return const SizedBox.shrink();
        }

        final cellDate =
            DateTime(_displayedMonth.year, _displayedMonth.month, dayNumber);
        final bool isDisabled = _isDateDisabled(cellDate);
        final bool isSelected = _isSameDay(cellDate, widget.selectedDate);
        final bool isToday = _isSameDay(cellDate, today);
        final bool isWeekend = cellDate.weekday >= 6;
        final markers = _getMarkersForDate(cellDate);

        Color textColor;
        if (isDisabled) {
          textColor = secondaryText.withValues(alpha: 0.35);
        } else if (isSelected) {
          textColor = selectedTextColor;
        } else if (isToday) {
          textColor = accentColor;
        } else if (isWeekend) {
          textColor = AppTheme.errorColor;
        } else {
          textColor = primaryText;
        }

        final bool highlightTile = isSelected || isToday;

        return InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: isDisabled ? null : () => widget.onDateSelected(cellDate),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              color: isSelected ? accentColor : soft.surfaceElevated,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: highlightTile
                    ? accentColor.withValues(alpha: isSelected ? 1.0 : 0.72)
                    : soft.border,
                width: highlightTile ? 1.6 : 1.0,
              ),
              boxShadow: isToday
                  ? soft.accentGlowShadows(blur: 12)
                  : (isDisabled
                      ? null
                      : soft.outsetShadows(
                          blur: 8,
                          offset: 3,
                          strength: isSelected ? 0.95 : 0.55,
                        )),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$dayNumber',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: (isSelected || isToday)
                        ? FontWeight.w800
                        : FontWeight.w600,
                    color: textColor,
                    height: 1.05,
                  ),
                ),
                const SizedBox(height: 3),
                if (markers.isNotEmpty)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: markers
                        .take(3)
                        .map(
                          (c) => Container(
                            width: 4.5,
                            height: 4.5,
                            margin: const EdgeInsets.symmetric(horizontal: 1),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isSelected ? selectedTextColor : c,
                            ),
                          ),
                        )
                        .toList(),
                  )
                else
                  Container(
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: (isSelected
                              ? selectedTextColor
                              : (isToday ? accentColor : secondaryText))
                          .withValues(alpha: isSelected ? 0.85 : 0.3),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _NavIconButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final bool enabled;
  final Color accentColor;
  final Color disabledColor;
  final VoidCallback onTap;

  const _NavIconButton({
    required this.tooltip,
    required this.icon,
    required this.enabled,
    required this.accentColor,
    required this.disabledColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: enabled ? onTap : null,
        child: Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            color: AppTheme.softOf(context).surfaceElevated,
          ),
          child: Icon(
            icon,
            size: 20,
            color: enabled ? accentColor : disabledColor,
          ),
        ),
      ),
    );
  }
}
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';

class FamilyCalendarEvent {
  final String id;
  final String title;
  final DateTime date;
  final Color? color;

  const FamilyCalendarEvent({
    required this.id,
    required this.title,
    required this.date,
    this.color,
  });
}

class FamilyCalendarCarousel extends StatefulWidget {
  final DateTime selectedDate;
  final ValueChanged<DateTime>? onDateSelected;
  final List<FamilyCalendarEvent> events;
  final int daysBefore;
  final int daysAfter;

  /// Заглушка кликабельности: по умолчанию false, чтобы тапы не триггерили действия.
  final bool interactive;

  /// Заглушка панели событий над каруселью.
  final String? eventsPlaceholderText;

  const FamilyCalendarCarousel({
    super.key,
    required this.selectedDate,
    this.onDateSelected,
    this.events = const [],
    this.daysBefore = 14,
    this.daysAfter = 21,
    this.interactive = false,
    this.eventsPlaceholderText,
  });

  @override
  State<FamilyCalendarCarousel> createState() => _FamilyCalendarCarouselState();
}

class _FamilyCalendarCarouselState extends State<FamilyCalendarCarousel> {
  static const List<String> _weekdaysRu = [
    'Пн',
    'Вт',
    'Ср',
    'Чт',
    'Пт',
    'Сб',
    'Вс',
  ];

  static const double _itemSize = 48;
  static const double _todaySize = 56;
  static const double _itemSpacing = 6;

  late final ScrollController _scrollController;
  late final DateTime _anchorDate;
  late final List<DateTime> _days;
  late final int _todayIndex;
  late int _centeredIndex;

  double _viewportWidth = 0;
  bool _hasCenteredOnce = false;
  bool _isSnapping = false;
  Timer? _snapDebounce;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _anchorDate = DateTime(now.year, now.month, now.day);
    final totalDays = widget.daysBefore + widget.daysAfter + 1;
    _days = List.generate(
      totalDays,
      (i) => _anchorDate.add(Duration(days: i - widget.daysBefore)),
    );

    _todayIndex = widget.daysBefore.clamp(0, _days.length - 1);
    _centeredIndex = _todayIndex;
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _snapDebounce?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  double _widthForIndex(int index) =>
      index == _todayIndex ? _todaySize : _itemSize;

  double _slotExtentForIndex(int index) => _widthForIndex(index) + _itemSpacing;

  double _sidePadding() {
    if (_viewportWidth <= 0) return 0;
    return (_viewportWidth / 2).clamp(0.0, double.infinity);
  }

  /// Центр [index]-й плитки в координатах содержимого ListView (с учётом sidePadding).
  double _centerOfItemInContent(int index) {
    double cursor = _sidePadding();
    for (int i = 0; i < index; i++) {
      cursor += _slotExtentForIndex(i);
    }
    return cursor + _widthForIndex(index) / 2;
  }

  double _offsetForCenteredIndex(int index) {
    if (!_scrollController.hasClients || _viewportWidth <= 0) return 0;
    final pos = _scrollController.position;
    final target = _centerOfItemInContent(index) - _viewportWidth / 2;
    return target.clamp(pos.minScrollExtent, pos.maxScrollExtent);
  }

  int _indexClosestToViewportCenter(double scrollPixels) {
    if (_viewportWidth <= 0) return _todayIndex;
    final centerInContent = scrollPixels + _viewportWidth / 2;
    int bestIndex = 0;
    double bestDist = double.infinity;

    for (int i = 0; i < _days.length; i++) {
      final dist = (_centerOfItemInContent(i) - centerInContent).abs();
      if (dist < bestDist) {
        bestDist = dist;
        bestIndex = i;
      }
    }
    return bestIndex;
  }

  void _ensureInitialCenter() {
    if (_hasCenteredOnce || !_scrollController.hasClients || _viewportWidth <= 0) {
      return;
    }
    final target = _offsetForCenteredIndex(_todayIndex);
    _scrollController.jumpTo(target);
    _hasCenteredOnce = true;
    if (_centeredIndex != _todayIndex && mounted) {
      setState(() => _centeredIndex = _todayIndex);
    }
  }

  void _centerOnIndex(int index, {required bool animate}) {
    if (!mounted || !_scrollController.hasClients || _viewportWidth <= 0) {
      return;
    }
    final clamped = index.clamp(0, _days.length - 1);
    final target = _offsetForCenteredIndex(clamped);

    if (!animate) {
      _scrollController.jumpTo(target);
      if (_centeredIndex != clamped) {
        setState(() => _centeredIndex = clamped);
      }
      return;
    }

    _isSnapping = true;
    _scrollController
        .animateTo(
          target,
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOutCubic,
        )
        .whenComplete(() {
      _isSnapping = false;
      if (mounted && widget.interactive) {
        widget.onDateSelected?.call(_days[clamped]);
      }
    });
  }

  void _scheduleMagneticSnap() {
    if (_isSnapping || !_scrollController.hasClients || _viewportWidth <= 0) {
      return;
    }
    _snapDebounce?.cancel();
    _snapDebounce = Timer(const Duration(milliseconds: 60), () {
      if (!mounted || !_scrollController.hasClients || _isSnapping) return;
      final current = _scrollController.offset;
      final nearest = _indexClosestToViewportCenter(current);
      final target = _offsetForCenteredIndex(nearest);
      final distance = (target - current).abs();

      if (distance > 0.8 && distance <= _slotExtentForIndex(nearest) * 0.85) {
        _centerOnIndex(nearest, animate: true);
      }
    });
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  List<FamilyCalendarEvent> _eventsForDay(DateTime day) {
    if (widget.events.isEmpty) return const [];
    return widget.events.where((e) => _isSameDay(e.date, day)).toList();
  }

  String _formatShortDate(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    return '$d.$m';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;

    final panelSurface =
        isDark ? const Color(0xFF151922) : theme.colorScheme.surface;
    final tileSurface =
        isDark ? AppTheme.darkSurfaceElevated : theme.colorScheme.surface;
    final borderColor =
        isDark ? AppTheme.darkButtonBorder : AppTheme.lightButtonBorder;
    final textPrimary =
        isDark ? AppTheme.darkTextPrimary : AppTheme.parentTextPrimary;
    final textSecondary =
        isDark ? AppTheme.darkTextSecondary : AppTheme.parentTextSecondary;

    final activeDate = widget.interactive
        ? widget.selectedDate
        : _days[_centeredIndex.clamp(0, _days.length - 1)];

    final placeholderText = widget.eventsPlaceholderText ??
        'События на ${_formatShortDate(activeDate)} появятся позже';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          margin: const EdgeInsets.only(bottom: 6),
          decoration: BoxDecoration(
            color: panelSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              Icon(
                Icons.event_note_rounded,
                size: 16,
                color: primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  placeholderText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: isDark ? 0.22 : 0.12),
                  borderRadius: AppTheme.pillRadius,
                ),
                child: Text(
                  'Скоро',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: isDark ? textPrimary : primary,
                  ),
                ),
              ),
            ],
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final newWidth = constraints.maxWidth;
            if (newWidth > 0 && (newWidth - _viewportWidth).abs() > 0.5) {
              _viewportWidth = newWidth;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                _ensureInitialCenter();
              });
            }

            final sidePad = _sidePadding();

            return SizedBox(
              height: 88,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  NotificationListener<ScrollNotification>(
                    onNotification: (notification) {
                      if (notification is ScrollMetricsNotification &&
                          !_hasCenteredOnce) {
                        _ensureInitialCenter();
                        return false;
                      }
                      if (notification is ScrollUpdateNotification ||
                          notification is ScrollEndNotification) {
                        final idx = _indexClosestToViewportCenter(
                          notification.metrics.pixels,
                        );
                        if (idx != _centeredIndex && mounted) {
                          setState(() => _centeredIndex = idx);
                        }
                        _scheduleMagneticSnap();
                      }
                      return false;
                    },
                    child: ListView.builder(
                      controller: _scrollController,
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      padding: EdgeInsets.symmetric(horizontal: sidePad),
                      itemCount: _days.length,
                      itemBuilder: (context, index) {
                        final day = _days[index];
                        final isToday = index == _todayIndex;
                        final isCentered = index == _centeredIndex;
                        final dayEvents = _eventsForDay(day);

                        final size = _widthForIndex(index);
                        final bgColor = isToday ? primary : tileSurface;
                        final fgColor =
                            isToday ? theme.colorScheme.onPrimary : textPrimary;
                        final weekdayColor = isToday
                            ? theme.colorScheme.onPrimary.withValues(alpha: 0.88)
                            : textSecondary;

                        return Padding(
                          padding: EdgeInsets.only(
                            right: index == _days.length - 1 ? 0 : _itemSpacing,
                          ),
                          child: Center(
                            child: GestureDetector(
                              onTap: widget.interactive
                                  ? () => _centerOnIndex(index, animate: true)
                                  : null,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 140),
                                curve: Curves.easeOutCubic,
                                width: size,
                                height: size,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                  horizontal: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: bgColor,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: isCentered
                                        ? AppTheme.successColor
                                        : borderColor,
                                    width: isCentered ? 2.0 : 1.0,
                                  ),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      _weekdaysRu[day.weekday - 1],
                                      style: TextStyle(
                                        fontSize: isToday ? 10 : 9.5,
                                        fontWeight: isToday
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: weekdayColor,
                                        height: 1.0,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${day.day}',
                                      style: TextStyle(
                                        fontSize: isToday ? 16 : 14,
                                        fontWeight: FontWeight.w700,
                                        color: fgColor,
                                        height: 1.05,
                                      ),
                                    ),
                                    if (dayEvents.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children:
                                            dayEvents.take(3).map((ev) {
                                          final dotColor = isToday
                                              ? theme.colorScheme.onPrimary
                                              : (ev.color ??
                                                  AppTheme.warningColor);
                                          return Container(
                                            width: 4,
                                            height: 4,
                                            margin: const EdgeInsets.symmetric(
                                              horizontal: 1,
                                            ),
                                            decoration: BoxDecoration(
                                              color: dotColor,
                                              shape: BoxShape.circle,
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const Positioned(
                    top: 0,
                    child: IgnorePointer(
                      child: Icon(
                        Icons.arrow_drop_down_rounded,
                        size: 18,
                        color: AppTheme.successColor,
                      ),
                    ),
                  ),
                  const Positioned(
                    bottom: 0,
                    child: IgnorePointer(
                      child: Icon(
                        Icons.arrow_drop_up_rounded,
                        size: 18,
                        color: AppTheme.successColor,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
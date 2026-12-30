import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import 'soft_surface.dart';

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
  /// События конкретного дня.
  final List<FamilyCalendarEvent> Function(DateTime day) eventsFor;

  /// Открыть события дня: нажатие на центральную дату или на панель.
  final ValueChanged<DateTime> onOpenDay;
  final int daysBefore;
  final int daysAfter;
  final String role;
  final String gender;

  const FamilyCalendarCarousel({
    super.key,
    required this.eventsFor,
    required this.onOpenDay,
    this.daysBefore = 14,
    this.daysAfter = 21,
    this.role = 'parent',
    this.gender = 'boy',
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
        .whenComplete(() => _isSnapping = false);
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

  String _formatShortDate(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    return '$d.$m';
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(
      context,
      role: widget.role,
      gender: widget.gender,
    );
    final primary = soft.accent;

    final activeDate = _days[_centeredIndex.clamp(0, _days.length - 1)];
    final activeEvents = widget.eventsFor(activeDate);
    final bannerText = activeEvents.isEmpty
        ? 'События на ${_formatShortDate(activeDate)}'
        : activeEvents.map((e) => e.title).join(', ');

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SoftSurface(
            radius: 20,
            role: widget.role,
            gender: widget.gender,
            margin: const EdgeInsets.only(bottom: 8),
            onTap: () => widget.onOpenDay(activeDate),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: soft.isDark ? 0.2 : 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.event_note_rounded,
                    size: 16,
                    color: primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    bannerText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: soft.textPrimary.withValues(alpha: 0.85),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (activeEvents.length > 1)
                  Text(
                    '${activeEvents.length}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: primary,
                    ),
                  ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: soft.textSecondary,
                ),
              ],
            ),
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
              height: 94,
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
                        final dayEvents = widget.eventsFor(day);

                        final size = _widthForIndex(index);
                        final highlightTile = isToday || isCentered;
                        final bgColor = soft.surfaceElevated;
                        final fgColor = isToday ? primary : soft.textPrimary;
                        final weekdayColor = isToday
                            ? primary.withValues(alpha: 0.9)
                            : soft.textSecondary;

                        return Padding(
                          padding: EdgeInsets.only(
                            right: index == _days.length - 1 ? 0 : _itemSpacing,
                          ),
                          child: Center(
                            child: GestureDetector(
                              onTap: () => isCentered
                                  ? widget.onOpenDay(day)
                                  : _centerOnIndex(index, animate: true),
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
                                    color: highlightTile
                                        ? primary.withValues(alpha: 0.72)
                                        : soft.border,
                                    width: highlightTile ? 1.8 : 1.0,
                                  ),
                                  boxShadow: isToday
                                      ? soft.accentGlowShadows(blur: 14)
                                      : soft.outsetShadows(
                                          blur: 10,
                                          offset: 4,
                                          strength: isCentered ? 0.95 : 0.75,
                                        ),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      _weekdaysRu[day.weekday - 1],
                                      style: TextStyle(
                                        fontSize: isToday ? 10.5 : 9.5,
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
                                        fontSize: isToday ? 17 : 14.5,
                                        fontWeight: FontWeight.w800,
                                        color: fgColor,
                                        height: 1.05,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    if (dayEvents.isNotEmpty)
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children:
                                            dayEvents.take(3).map((ev) {
                                          final dotColor =
                                              ev.color ?? AppTheme.warningColor;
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
                                      )
                                    else
                                      Container(
                                        width: 4,
                                        height: 4,
                                        decoration: BoxDecoration(
                                          color: (isToday
                                                  ? primary
                                                  : soft.textSecondary)
                                              .withValues(alpha: 0.35),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Positioned(
                    top: 0,
                    child: IgnorePointer(
                      child: Icon(
                        Icons.arrow_drop_down_rounded,
                        size: 16,
                        color: primary.withValues(alpha: 0.75),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 0,
                    child: IgnorePointer(
                      child: Icon(
                        Icons.arrow_drop_up_rounded,
                        size: 16,
                        color: primary.withValues(alpha: 0.75),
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
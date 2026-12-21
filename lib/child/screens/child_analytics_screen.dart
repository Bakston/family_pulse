import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/models/analytics_models.dart';
import '../../core/services/analytics_service.dart';
import '../../features/widgets/family_calendar_widget.dart';

class ChildAnalyticsScreen extends StatefulWidget {
  final String childId;
  final String childName;
  final AnalyticsService? analyticsService;

  const ChildAnalyticsScreen({
    super.key,
    required this.childId,
    required this.childName,
    this.analyticsService,
  });

  @override
  State<ChildAnalyticsScreen> createState() => _ChildAnalyticsScreenState();
}

class _ChildAnalyticsScreenState extends State<ChildAnalyticsScreen> {
  late final AnalyticsService _analyticsService;

  AnalyticsPeriodPreset _selectedPreset = AnalyticsPeriodPreset.week;
  bool _isCustomRange = false;
  late DateTime _startDate;
  late DateTime _endDate;

  bool _isLoading = true;
  ChildAnalyticsReport? _report;

  @override
  void initState() {
    super.initState();
    _analyticsService = widget.analyticsService ?? AnalyticsService();
    _applyPreset(AnalyticsPeriodPreset.week, reload: false);
    _loadReport();
  }

  void _applyPreset(AnalyticsPeriodPreset preset, {bool reload = true}) {
    final now = DateTime.now();
    final end = DateTime(now.year, now.month, now.day);
    final start = end.subtract(Duration(days: preset.days - 1));

    setState(() {
      _selectedPreset = preset;
      _isCustomRange = false;
      _startDate = start;
      _endDate = end;
    });

    if (reload) {
      _loadReport();
    }
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final pickedStart = await FamilyCalendarWidget.showPickerDialog(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2024, 1, 1),
      lastDate: today,
      title: 'Начало периода',
    );
    if (pickedStart == null || !mounted) return;

    final minEnd = pickedStart;
    final initialEnd = _endDate.isBefore(minEnd) ? minEnd : _endDate;

    final pickedEnd = await FamilyCalendarWidget.showPickerDialog(
      context: context,
      initialDate: initialEnd,
      firstDate: minEnd,
      lastDate: today,
      title: 'Конец периода',
    );
    if (pickedEnd == null || !mounted) return;

    setState(() {
      _isCustomRange = true;
      _startDate = pickedStart;
      _endDate = pickedEnd;
    });

    await _loadReport();
  }

  Future<void> _loadReport() async {
    setState(() => _isLoading = true);
    final report = await _analyticsService.buildReportForRange(
      childId: widget.childId,
      start: _startDate,
      end: _endDate,
    );
    if (!mounted) return;
    setState(() {
      _report = report;
      _isLoading = false;
    });
  }

  String _formatDate(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d.$m.${dt.year}';
  }

  String _formatDurationSec(int seconds) {
    final totalMinutes = (seconds / 60).round();
    final hours = totalMinutes ~/ 60;
    final mins = totalMinutes % 60;
    if (hours > 0) {
      return '$hours ч ${mins.toString().padLeft(2, '0')} мин';
    }
    return '$mins мин';
  }

  String _formatDistance(int meters) {
    if (meters >= 1000) {
      final km = (meters / 1000).toStringAsFixed(1);
      return '$km км';
    }
    return '$meters м';
  }

  String _formatDelta(double? delta) {
    if (delta == null) return 'Нет данных за прошлый период';
    final rounded = delta.round();
    if (rounded > 0) return '+$rounded% к прошлому периоду';
    if (rounded < 0) return '$rounded% к прошлому периоду';
    return 'Без изменений к прошлому периоду';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final colorScheme = theme.colorScheme;

    final titleText = widget.childName.trim().isNotEmpty
        ? 'Аналитика • ${widget.childName}'
        : 'Аналитика';

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: colorScheme.onSurface),
        title: Text(
          titleText,
          style: TextStyle(
            fontFamily: AppTheme.fontFamily,
            color: colorScheme.onSurface,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Выбрать даты',
            onPressed: _isLoading ? null : _pickCustomRange,
            icon: const Icon(Icons.calendar_month_rounded),
          ),
          IconButton(
            tooltip: 'Обновить',
            onPressed: _isLoading ? null : _loadReport,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            _buildPeriodBar(context, isDark),
            Expanded(
              child: _isLoading
                  ? Center(
                      child: CircularProgressIndicator(
                        color: colorScheme.primary,
                      ),
                    )
                  : _report == null
                      ? _buildEmptyState(context, isDark)
                      : _buildReportContent(_report!, isDark),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPeriodBar(BuildContext context, bool isDark) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final borderColor =
        isDark ? AppTheme.darkButtonBorder : AppTheme.lightButtonBorder;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderColor, width: 1),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('7 дней')),
                    selected: !_isCustomRange &&
                        _selectedPreset == AnalyticsPeriodPreset.week,
                    onSelected: (_) =>
                        _applyPreset(AnalyticsPeriodPreset.week),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('30 дней')),
                    selected: !_isCustomRange &&
                        _selectedPreset == AnalyticsPeriodPreset.month,
                    onSelected: (_) =>
                        _applyPreset(AnalyticsPeriodPreset.month),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('Период')),
                    selected: _isCustomRange,
                    onSelected: (_) => _pickCustomRange(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: _pickCustomRange,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.date_range_rounded,
                      size: 16,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${_formatDate(_startDate)} — ${_formatDate(_endDate)}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, bool isDark) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final borderColor =
        isDark ? AppTheme.darkButtonBorder : AppTheme.lightButtonBorder;

    return Center(
      child: Container(
        margin: const EdgeInsets.all(24),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderColor, width: 1),
        ),
        child: Text(
          'За выбранный период данных пока нет',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 15, color: colorScheme.onSurface),
        ),
      ),
    );
  }

  Widget _buildReportContent(ChildAnalyticsReport report, bool isDark) {
    final st = report.screenTime;
    final tasks = report.tasks;
    final sched = report.schedules;
    final geo = report.geofences;

    final blueAccent =
        isDark ? AppTheme.darkPrimaryAccent : const Color(0xFF2563EB);
    final greenAccent = isDark ? const Color(0xFF4ADE80) : AppTheme.successColor;
    final indigoAccent =
        isDark ? const Color(0xFF818CF8) : const Color(0xFF4F46E5);
    final tealAccent =
        isDark ? const Color(0xFF2DD4BF) : const Color(0xFF0F766E);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
      children: [
        _SectionCard(
          icon: Icons.hourglass_bottom_rounded,
          iconColor: blueAccent,
          title: 'Экранное время и приложения',
          subtitle: _formatDelta(st.deltaPercentVsPrevious),
          rows: [
            _MetricLine(
              label: 'Всего за период',
              value: _formatDurationSec(st.totalDurationSec),
            ),
            _MetricLine(
              label: 'Среднее в день',
              value: _formatDurationSec(st.avgDailyDurationSec.round()),
            ),
            _MetricLine(
              label: 'Запросы на доступ',
              value:
                  '${st.unlockRequestsApproved} из ${st.unlockRequestsTotal} одобрено',
            ),
            if (st.topApps.isNotEmpty)
              _MetricLine(
                label: 'Лидер',
                value:
                    '${st.topApps.first.appName} (${_formatDurationSec(st.topApps.first.durationSec)})',
              ),
          ],
        ),
        const SizedBox(height: 12),
        _SectionCard(
          icon: Icons.task_alt_rounded,
          iconColor: greenAccent,
          title: 'Поручения',
          subtitle: tasks.deltaRateVsPrevious == null
              ? 'Выполнение: ${tasks.completionRatePercent.round()}%'
              : 'Выполнение: ${tasks.completionRatePercent.round()}% (${tasks.deltaRateVsPrevious! >= 0 ? '+' : ''}${tasks.deltaRateVsPrevious!.round()} п.п.)',
          rows: [
            _MetricLine(
              label: 'В срок',
              value: '${tasks.completedOnTime} из ${tasks.totalTasks}',
            ),
            _MetricLine(
              label: 'С опозданием',
              value: '${tasks.completedLate}',
            ),
            _MetricLine(
              label: 'Просрочено / отклонено',
              value: '${tasks.overdueOrFailed}',
            ),
          ],
        ),
        const SizedBox(height: 12),
        _SectionCard(
          icon: Icons.schedule_rounded,
          iconColor: indigoAccent,
          title: 'Расписания и сценарии',
          subtitle: 'Соблюдение режима: ${sched.compliancePercent.round()}%',
          rows: [
            _MetricLine(
              label: 'Запуски сценариев/пресетов',
              value: '${sched.presetActivations}',
            ),
            _MetricLine(
              label: 'Нарушения лимитов',
              value: '${sched.scheduleViolations}',
            ),
            _MetricLine(
              label: 'Попытки обхода защиты',
              value: '${sched.bypassAttempts}',
            ),
          ],
        ),
        const SizedBox(height: 12),
        _SectionCard(
          icon: Icons.location_on_rounded,
          iconColor: tealAccent,
          title: 'Геозоны и перемещения',
          subtitle:
              'Пройдено за период: ${_formatDistance(geo.totalDistanceMeters)}',
          rows: [
            _MetricLine(
              label: 'Время в геозонах',
              value: _formatDurationSec(geo.timeInZonesSec),
            ),
            _MetricLine(
              label: 'Событий вход / выход',
              value: '${geo.zoneEventsCount}',
            ),
          ],
        ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final List<_MetricLine> rows;

  const _SectionCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.rows,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final colorScheme = theme.colorScheme;
    final borderColor =
        isDark ? AppTheme.darkButtonBorder : AppTheme.lightButtonBorder;
    final subtitleColor =
        isDark ? AppTheme.darkTextSecondary : AppTheme.parentTextSecondary;

    return Card(
      elevation: 0,
      color: colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: borderColor, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: iconColor, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: subtitleColor,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Divider(height: 18, color: theme.dividerColor),
            ...rows.map(
              (r) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        r.label,
                        style: TextStyle(
                          fontSize: 14,
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      r.value,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricLine {
  final String label;
  final String value;

  const _MetricLine({required this.label, required this.value});
}
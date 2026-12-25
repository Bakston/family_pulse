import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/app_theme.dart';
import '../../core/services/privacy_consent_service.dart';
import '../../core/models/family_member_info.dart';
import 'family_protection_card.dart';
import 'soft_action_button.dart';
import 'soft_surface.dart';
import 'user_avatar_widget.dart';

class ParentInfoSheets {
  static Widget _dragHandle(BuildContext context) {
    final soft = AppTheme.softOf(context);
    return Center(
      child: Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: soft.border,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  static void showProtectionDetails(
    BuildContext context,
    FamilyProtectionReport report,
  ) {
    final soft = AppTheme.softOf(context);
    final percentColor = report.percent >= 80
        ? AppTheme.successColor
        : (report.percent >= 50
            ? AppTheme.warningColor
            : AppTheme.errorColor);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: soft.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        final mediaQuery = MediaQuery.of(sheetContext);
        final maxHeight = mediaQuery.size.height * 0.86;

        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                mediaQuery.padding.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _dragHandle(sheetContext),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Защита семьи',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: soft.textPrimary,
                        ),
                      ),
                      Text(
                        '${report.percent}%',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: percentColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Показатель рассчитывается автоматически по состоянию привязанных устройств:',
                    style: TextStyle(fontSize: 12, color: soft.textSecondary),
                  ),
                  const SizedBox(height: 14),
                  SoftSurface(
                    radius: 20,
                    shadowStrength: 1.0,
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
                    child: Column(
                      children: report.criteria
                          .map(
                            (c) => Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    c.isCompleted
                                        ? Icons.check_circle_rounded
                                        : Icons.radio_button_unchecked_rounded,
                                    color: c.isCompleted
                                        ? AppTheme.successColor
                                        : AppTheme.warningColor,
                                    size: 22,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          c.title,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 14,
                                            color: soft.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          c.subtitle,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: soft.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '${c.earnedPoints}/${c.maxPoints}%',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: c.isCompleted
                                          ? AppTheme.successColor
                                          : soft.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Шторка настроек темы в стиле эскиза: 3 иконки без подписей + желобок с бегунком.
  static void showThemeSettings(
    BuildContext context, {
    required ThemeMode currentMode,
    required ValueChanged<ThemeMode> onModeSelected,
  }) {
    ThemeMode selected = currentMode;

    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.softOf(context).background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final soft = AppTheme.softOf(context);
          final activeIndex = switch (selected) {
            ThemeMode.light => 0,
            ThemeMode.system => 1,
            ThemeMode.dark => 2,
          };

          void pickMode(ThemeMode mode) {
            setSheetState(() => selected = mode);
            onModeSelected(mode);
          }

          Widget iconSlot({
            required int index,
            required ThemeMode mode,
            required Widget icon,
          }) {
            final isActive = activeIndex == index;
            return Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => pickMode(mode),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Center(
                    child: AnimatedScale(
                      scale: isActive ? 1.08 : 1.0,
                      duration: const Duration(milliseconds: 160),
                      child: icon,
                    ),
                  ),
                ),
              ),
            );
          }

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _dragHandle(context),
                  const SizedBox(height: 14),
                  Text(
                    'Тема оформления',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: soft.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      iconSlot(
                        index: 0,
                        mode: ThemeMode.light,
                        icon: Icon(
                          Icons.wb_sunny_rounded,
                          size: 28,
                          color: activeIndex == 0
                              ? soft.accent
                              : soft.textSecondary,
                        ),
                      ),
                      iconSlot(
                        index: 1,
                        mode: ThemeMode.system,
                        icon: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: activeIndex == 1
                                ? soft.accent
                                : soft.panelSurface,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: activeIndex == 1
                                  ? soft.accentGlow
                                  : soft.border,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'A',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: activeIndex == 1
                                  ? soft.onAccent
                                  : soft.textSecondary,
                            ),
                          ),
                        ),
                      ),
                      iconSlot(
                        index: 2,
                        mode: ThemeMode.dark,
                        icon: Icon(
                          Icons.nightlight_round,
                          size: 26,
                          color: activeIndex == 2
                              ? soft.accent
                              : soft.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SoftInsetBox(
                    radius: 999,
                    padding: const EdgeInsets.all(5),
                    showInsetShadow: false,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final slotWidth = constraints.maxWidth / 3;
                        return SizedBox(
                          height: 36,
                          child: Stack(
                            children: [
                              AnimatedPositioned(
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOutCubic,
                                left: activeIndex * slotWidth,
                                top: 0,
                                bottom: 0,
                                width: slotWidth,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: soft.accent,
                                    borderRadius: BorderRadius.circular(999),
                                    boxShadow: soft.accentGlowShadows(blur: 10),
                                  ),
                                ),
                              ),
                              Row(
                                children: [
                                  Expanded(
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () => pickMode(ThemeMode.light),
                                      child: const SizedBox.expand(),
                                    ),
                                  ),
                                  Expanded(
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () => pickMode(ThemeMode.system),
                                      child: const SizedBox.expand(),
                                    ),
                                  ),
                                  Expanded(
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () => pickMode(ThemeMode.dark),
                                      child: const SizedBox.expand(),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// Адаптивная шторка логов: высота под содержимое, каждый лог в бабле.
  static void showSystemLogsSheet(
    BuildContext context, {
    required List<String> logs,
    VoidCallback? onClear,
  }) {
    final soft = AppTheme.softOf(context);
    final bool isEmpty = logs.isEmpty;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: soft.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        final mediaQuery = MediaQuery.of(sheetContext);
        final maxHeight = mediaQuery.size.height * 0.65;

        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                mediaQuery.padding.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _dragHandle(sheetContext),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _SheetIconBadge(
                        icon: Icons.terminal_rounded,
                        color: soft.accent,
                        size: 22,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Системные логи',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: soft.textPrimary,
                          ),
                        ),
                      ),
                      if (!isEmpty && onClear != null)
                        TextButton(
                          onPressed: () {
                            Navigator.pop(sheetContext);
                            onClear();
                          },
                          child: const Text('Очистить'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (isEmpty)
                    SoftSurface(
                      radius: 16,
                      shadowStrength: 0.85,
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'Записей пока нет.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: soft.textSecondary),
                      ),
                    )
                  else
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: const EdgeInsets.only(bottom: 8),
                        itemCount: logs.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final line = logs[i];
                          final lower = line.toLowerCase();
                          final isError = lower.contains('error') ||
                              lower.contains('err') ||
                              lower.contains('fail');
                          final isWarn = !isError &&
                              (lower.contains('warn') ||
                                  lower.contains('timeout'));

                          final borderColor = isError
                              ? AppTheme.errorColor.withValues(alpha: 0.65)
                              : (isWarn
                                  ? AppTheme.warningColor.withValues(alpha: 0.65)
                                  : null);
                          final textColor = isError
                              ? AppTheme.errorColor
                              : (isWarn
                                  ? AppTheme.warningColor
                                  : soft.textPrimary);

                          return SoftSurface(
                            radius: 16,
                            shadowStrength: 0.85,
                            borderColor: borderColor,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            child: Text(
                              line,
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.35,
                                color: textColor,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  static String? _formatAcceptedDate(String? iso) {
    if (iso == null || iso.trim().isEmpty) return null;
    final dt = DateTime.tryParse(iso.trim())?.toLocal();
    if (dt == null) return null;
    final dd = dt.day.toString().padLeft(2, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$dd.$mm.${dt.year} в $hh:$min';
  }

  static void showPrivacyPolicy(
    BuildContext context, {
    PrivacyConsentStatus? consentStatus,
    Future<void> Function(String url)? onOpenPolicyUrl,
    VoidCallback? onOpenFullPolicy,
  }) {
    final soft = AppTheme.softOf(context);
    final policy = consentStatus?.activePolicy;
    final version = (policy?.version.isNotEmpty ?? false)
        ? policy!.version
        : '1.0.0';
    final updatedAt = policy?.updatedAt.trim() ?? '';
    final summary = (policy?.summary.isNotEmpty ?? false)
        ? policy!.summary
        : 'Уточнены разделы об обработке геолокации, истории перемещений и хранении данных.';
    final policyUrl = (policy?.policyUrl.isNotEmpty ?? false)
        ? policy!.policyUrl
        : PrivacyConsentService.defaultPolicyUrl;

    final isAccepted =
        consentStatus != null && !consentStatus.isConsentRequired;
    final statusText = consentStatus == null
        ? 'Статус уточняется'
        : (isAccepted ? 'Согласие подписано' : 'Требуется подтверждение');
    final statusColor = consentStatus == null
        ? soft.textSecondary
        : (isAccepted ? AppTheme.successColor : AppTheme.warningColor);
    final acceptedDateText = _formatAcceptedDate(consentStatus?.acceptedAtIso);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: soft.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        final mediaQuery = MediaQuery.of(sheetContext);

        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              14,
              20,
              mediaQuery.padding.bottom + 22,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _dragHandle(sheetContext),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _SheetIconBadge(
                      icon: Icons.privacy_tip_rounded,
                      color: soft.accent,
                      size: 28,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Политика конфиденциальности',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: soft.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SoftSurface(
                  radius: 18,
                  shadowStrength: 1.0,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        updatedAt.isNotEmpty
                            ? 'Актуальная версия: $version ($updatedAt)'
                            : 'Актуальная версия: $version',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: soft.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        acceptedDateText != null
                            ? '$statusText • $acceptedDateText'
                            : statusText,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: statusColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        summary,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: soft.textSecondary,
                        ),
                      ),
                      if (consentStatus?.isOfflineFallback == true) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Показаны кэшированные данные без проверки сети',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: soft.textSecondary.withValues(alpha: 0.85),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SoftActionButton(
                  variant: SoftActionButtonVariant.secondary,
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    if (onOpenPolicyUrl != null) {
                      unawaited(onOpenPolicyUrl(policyUrl));
                    } else {
                      onOpenFullPolicy?.call();
                    }
                  },
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.open_in_new_rounded, size: 18),
                      SizedBox(width: 8),
                      Text('Ознакомиться'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static Future<void> showAboutApp(
    BuildContext context, {
    required VoidCallback onCheckUpdates,
  }) async {
    String versionText = '—';
    try {
      final info = await PackageInfo.fromPlatform();
      versionText = '${info.version} (сборка ${info.buildNumber})';
    } catch (_) {}

    if (!context.mounted) return;
    final soft = AppTheme.softOf(context);

    showModalBottomSheet(
      context: context,
      backgroundColor: soft.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _dragHandle(sheetContext),
              const SizedBox(height: 14),
              Row(
                children: [
                  _SheetIconBadge(
                    icon: Icons.shield_moon_rounded,
                    color: soft.accent,
                    size: 28,
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'FamilyPulse',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                          color: soft.textPrimary,
                        ),
                      ),
                      Text(
                        'Версия: $versionText',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: soft.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                'Семейный лаунчер, геолокация, контроль экранного времени и система мотивации для детей и родителей.',
                style: TextStyle(
                  fontSize: 13.5,
                  color: soft.textPrimary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16),
              SoftActionButton(
                variant: SoftActionButtonVariant.secondary,
                onPressed: () {
                  Navigator.pop(sheetContext);
                  onCheckUpdates();
                },
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.system_update_rounded, size: 18),
                    SizedBox(width: 8),
                    Text('Проверить обновления на GitHub'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static void showTariffs(BuildContext context) {
    final soft = AppTheme.softOf(context);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: soft.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _dragHandle(sheetContext),
              const SizedBox(height: 14),
              Row(
                children: [
                  Icon(
                    Icons.workspace_premium_rounded,
                    color: AppTheme.warningColor,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Тарифы FamilyPulse',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: soft.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SoftSurface(
                radius: 18,
                shadowStrength: 1.0,
                borderColor: AppTheme.successColor.withValues(alpha: 0.75),
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Базовый (Активен)',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: soft.textPrimary,
                          ),
                        ),
                        const Text(
                          '0 ₽ / мес',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppTheme.successColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '• Геолокация в реальном времени и геозоны\n'
                      '• Детский лаунчер и лимиты приложений\n'
                      '• Задания, баллы, цели и семейный чат',
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        color: soft.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: soft.panelSurface
                      .withValues(alpha: soft.isDark ? 0.72 : 0.88),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: soft.shadowDark.withValues(
                      alpha: soft.isDark ? 0.5 : 0.25,
                    ),
                  ),
                  boxShadow: soft.outsetShadows(
                    blur: 10,
                    offset: 4,
                    strength: 0.65,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Семейный Plus (Скоро)',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: soft.textSecondary,
                            ),
                          ),
                          Text(
                            'В разработке',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                              color: soft.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '• Расширенная история маршрутов до 30 дней\n'
                        '• Недельные отчёты по экранному времени\n'
                        '• Эксклюзивные образы для игрового компаньона',
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          color: soft.textSecondary.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static void showAddSecondMember(
    BuildContext context, {
    required VoidCallback onGenerateQr,
    required VoidCallback onScanQr,
  }) {
    final soft = AppTheme.softOf(context);

    showModalBottomSheet(
      context: context,
      backgroundColor: soft.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _dragHandle(sheetContext),
              const SizedBox(height: 12),
              Text(
                'Добавить второго члена семьи',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: soft.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              SoftActionButton(
                variant: SoftActionButtonVariant.primary,
                radius: 999,
                padding: const EdgeInsets.symmetric(vertical: 16),
                onPressed: () {
                  Navigator.pop(sheetContext);
                  onGenerateQr();
                },
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.qr_code),
                    SizedBox(width: 8),
                    Text('ДЛЯ ПОДКЛЮЧЕНИЯ'),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SoftActionButton(
                variant: SoftActionButtonVariant.secondary,
                radius: 999,
                padding: const EdgeInsets.symmetric(vertical: 16),
                onPressed: () {
                  Navigator.pop(sheetContext);
                  onScanQr();
                },
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.qr_code_scanner),
                    SizedBox(width: 8),
                    Text('ДЛЯ ВСТУПЛЕНИЯ'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static void showMemberInfo(BuildContext context, FamilyMemberInfo info) {
    final soft = AppTheme.softOf(context);
    final accent = info.isMe ? soft.accent : AppTheme.successColor;
    final statusColor =
        info.isOnline ? AppTheme.successColor : AppTheme.errorColor;

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: soft.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: soft.border),
        ),
        title: Row(
          children: [
            UserAvatarWidget(
              avatarBase64: info.avatarHash,
              radius: 20,
              fallbackIcon: Icons.person,
              fallbackBackgroundColor: accent.withValues(alpha: 0.14),
              fallbackIconColor: accent,
              borderWidth: 2.5,
              borderColor: statusColor,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '${info.role} ${info.name}',
                style: TextStyle(color: soft.textPrimary),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Статус: ${info.isMe ? "Ваш профиль (В сети)" : (info.isOnline ? "В сети" : "Не в сети")}',
              style: TextStyle(color: soft.textPrimary),
            ),
            const SizedBox(height: 8),
            Text(
              'Дата рождения: ${info.birthDate.isNotEmpty ? info.birthDate : "Не указана"}',
              style: TextStyle(color: soft.textSecondary),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('Закрыть', style: TextStyle(color: soft.accent)),
          ),
        ],
      ),
    );
  }
}

class _SheetIconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;

  const _SheetIconBadge({
    required this.icon,
    required this.color,
    this.size = 24,
  });

  @override
  Widget build(BuildContext context) {
    return SoftSurface(
      radius: 14,
      shadowStrength: 0.9,
      padding: const EdgeInsets.all(10),
      child: Icon(icon, color: color, size: size),
    );
  }
}
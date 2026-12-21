import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/app_theme.dart';
import 'family_members_card.dart';
import 'family_protection_card.dart';
import 'user_avatar_widget.dart';

class ParentInfoSheets {
  static Widget _dragHandle(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: theme.dividerColor,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  static void showProtectionDetails(
    BuildContext context,
    FamilyProtectionReport report,
  ) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final textSecondary =
        isDark ? AppTheme.darkTextSecondary : AppTheme.parentTextSecondary;
    final percentColor = report.percent >= 80
        ? AppTheme.successColor
        : AppTheme.warningColor;

    showModalBottomSheet(
      context: context,
      backgroundColor: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _dragHandle(context),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Защита семьи',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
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
                style: TextStyle(fontSize: 12, color: textSecondary),
              ),
              const Divider(height: 20),
              ...report.criteria.map(
                (c) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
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
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              c.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                            Text(
                              c.subtitle,
                              style: TextStyle(
                                fontSize: 12,
                                color: textSecondary,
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
                              : textSecondary,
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

  static void showPrivacyPolicy(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bodyColor =
        isDark ? AppTheme.darkTextPrimary : AppTheme.parentTextPrimary;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => DraggableScrollableSheet(
        initialChildSize: 0.72,
        minChildSize: 0.45,
        maxChildSize: 0.92,
        expand: false,
        builder: (context, scrollController) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _dragHandle(context),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    Icons.privacy_tip_rounded,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Политика конфиденциальности',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const Divider(height: 20),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  children: [
                    const Text(
                      '1. Какие данные обрабатывает FamilyPulse',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Приложение обрабатывает только данные, необходимые для семейной безопасности и родительского контроля: координаты устройства ребёнка (включая фоновый режим), список установленных приложений и время их использования, уровень заряда батареи, а также имена, роли и аватары членов семьи.',
                      style: TextStyle(
                        fontSize: 13,
                        color: bodyColor,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      '2. Доступ и защита информации',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Все данные привязаны исключительно к вашей семейной группе и передаются по защищённому протоколу. Информация не передаётся третьим лицам и не используется в рекламных целях.',
                      style: TextStyle(
                        fontSize: 13,
                        color: bodyColor,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      '3. Удаление данных и управление',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'История маршрутов автоматически очищается через 14 дней. Родитель может в любой момент отвязать устройство ребёнка или удалить данные профиля в настройках.',
                      style: TextStyle(
                        fontSize: 13,
                        color: bodyColor,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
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
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final textSecondary =
        isDark ? AppTheme.darkTextSecondary : AppTheme.parentTextSecondary;
    final bodyColor =
        isDark ? AppTheme.darkTextPrimary : AppTheme.parentTextPrimary;

    showModalBottomSheet(
      context: context,
      backgroundColor: theme.colorScheme.surface,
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
              _dragHandle(context),
              const SizedBox(height: 14),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.shield_moon_rounded,
                      color: theme.colorScheme.primary,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'FamilyPulse',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Версия: $versionText',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: textSecondary,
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
                  color: bodyColor,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.system_update_rounded, size: 18),
                  label: const Text('Проверить обновления на GitHub'),
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    onCheckUpdates();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static void showTariffs(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final elevatedSurface =
        isDark ? AppTheme.darkSurfaceElevated : theme.colorScheme.surface;
    final borderColor =
        isDark ? AppTheme.darkButtonBorder : AppTheme.lightButtonBorder;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: theme.colorScheme.surface,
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
              _dragHandle(context),
              const SizedBox(height: 14),
              Row(
                children: [
                  Icon(
                    Icons.workspace_premium_rounded,
                    color: AppTheme.warningColor,
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Тарифы FamilyPulse',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.successColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppTheme.successColor.withValues(alpha: 0.55),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Базовый (Активен)',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        Text(
                          '0 ₽ / мес',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppTheme.successColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      '• Геолокация в реальном времени и геозоны\n'
                      '• Детский лаунчер и лимиты приложений\n'
                      '• Задания, баллы, цели и семейный чат',
                      style: TextStyle(fontSize: 12.5, height: 1.4),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: elevatedSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Семейный Plus (Скоро)',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        Text(
                          'В разработке',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      '• Расширенная история маршрутов до 30 дней\n'
                      '• Недельные отчёты по экранному времени\n'
                      '• Эксклюзивные образы для игрового компаньона',
                      style: TextStyle(fontSize: 12.5, height: 1.4),
                    ),
                  ],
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
    final theme = Theme.of(context);

    showModalBottomSheet(
      context: context,
      backgroundColor: theme.colorScheme.surface,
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
              _dragHandle(context),
              const SizedBox(height: 12),
              const Text(
                'Добавить второго члена семьи',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                  shape: const RoundedRectangleBorder(
                    borderRadius: AppTheme.pillRadius,
                  ),
                ),
                icon: const Icon(Icons.qr_code),
                label: const Text('ДЛЯ ПОДКЛЮЧЕНИЯ'),
                onPressed: () {
                  Navigator.pop(sheetContext);
                  onGenerateQr();
                },
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                  shape: const RoundedRectangleBorder(
                    borderRadius: AppTheme.pillRadius,
                  ),
                ),
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('ДЛЯ ВСТУПЛЕНИЯ'),
                onPressed: () {
                  Navigator.pop(sheetContext);
                  onScanQr();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  static void showMemberInfo(BuildContext context, FamilyMemberInfo info) {
    final theme = Theme.of(context);
    final accent = info.isMe ? theme.colorScheme.primary : AppTheme.successColor;
    final statusColor = info.isOnline ? AppTheme.successColor : AppTheme.errorColor;

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: theme.colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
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
            Expanded(child: Text('${info.role} ${info.name}')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Статус: ${info.isMe ? "Ваш профиль (В сети)" : (info.isOnline ? "В сети" : "Не в сети")}',
            ),
            const SizedBox(height: 8),
            Text(
              'Дата рождения: ${info.birthDate.isNotEmpty ? info.birthDate : "Не указана"}',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Закрыть'),
          ),
        ],
      ),
    );
  }
}
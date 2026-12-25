import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import 'soft_action_button.dart';
import 'soft_surface.dart';

class TariffsSheet extends StatelessWidget {
  final String? currentPlan;
  final ValueChanged<String>? onSelectPlan;

  const TariffsSheet({
    super.key,
    this.currentPlan,
    this.onSelectPlan,
  });

  static Future<void> show(
    BuildContext context, {
    String? currentPlan,
    ValueChanged<String>? onSelectPlan,
  }) {
    final soft = AppTheme.softOf(context);
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: soft.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => TariffsSheet(
        currentPlan: currentPlan,
        onSelectPlan: onSelectPlan,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);
    final mediaQuery = MediaQuery.of(context);
    final normalizedPlan = (currentPlan ?? '').trim().toLowerCase();

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: mediaQuery.size.height * 0.78),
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
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: soft.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  SoftSurface(
                    radius: 14,
                    shadowStrength: 0.9,
                    padding: const EdgeInsets.all(10),
                    child: Icon(
                      Icons.workspace_premium_rounded,
                      color: soft.accent,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Тарифы',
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
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    _TariffCard(
                      id: 'free',
                      title: 'Базовый',
                      badge: 'До 1 ребёнка',
                      description:
                          'GPS, базовый контроль приложений и семейный чат.',
                      isCurrent: normalizedPlan == 'free' ||
                          normalizedPlan == 'basic' ||
                          normalizedPlan == 'start',
                      onTap: onSelectPlan == null
                          ? null
                          : () {
                              Navigator.pop(context);
                              onSelectPlan!('free');
                            },
                    ),
                    const SizedBox(height: 10),
                    _TariffCard(
                      id: 'family',
                      title: 'Семейный',
                      badge: 'До 3 детей',
                      description:
                          'История перемещений, геозоны, расширенная аналитика и задачи.',
                      isCurrent: normalizedPlan == 'family' ||
                          normalizedPlan == 'plus',
                      onTap: onSelectPlan == null
                          ? null
                          : () {
                              Navigator.pop(context);
                              onSelectPlan!('family');
                            },
                    ),
                    const SizedBox(height: 10),
                    _TariffCard(
                      id: 'pro',
                      title: 'Безлимит',
                      badge: 'Без ограничений',
                      description:
                          'Максимум профилей детей, приоритетная синхронизация и все функции.',
                      isCurrent: normalizedPlan == 'pro' ||
                          normalizedPlan == 'unlimited',
                      onTap: onSelectPlan == null
                          ? null
                          : () {
                              Navigator.pop(context);
                              onSelectPlan!('pro');
                            },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SoftActionButton(
                variant: SoftActionButtonVariant.secondary,
                onPressed: () => Navigator.pop(context),
                child: const Text('Закрыть'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TariffCard extends StatelessWidget {
  final String id;
  final String title;
  final String badge;
  final String description;
  final bool isCurrent;
  final VoidCallback? onTap;

  const _TariffCard({
    required this.id,
    required this.title,
    required this.badge,
    required this.description,
    required this.isCurrent,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);

    return SoftSurface(
      radius: 18,
      shadowStrength: 0.95,
      borderColor: isCurrent ? soft.accent.withValues(alpha: 0.75) : null,
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: soft.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isCurrent
                      ? soft.accent.withValues(alpha: 0.16)
                      : soft.panelSurface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: isCurrent
                        ? soft.accent.withValues(alpha: 0.5)
                        : soft.border,
                  ),
                ),
                child: Text(
                  isCurrent ? 'Активен • $badge' : badge,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: isCurrent ? soft.accent : soft.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            description,
            style: TextStyle(
              fontSize: 13,
              height: 1.35,
              color: soft.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
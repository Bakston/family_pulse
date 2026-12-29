import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import 'folder_card_shell.dart';
import 'soft_action_button.dart';
import 'soft_form.dart';
import 'soft_surface.dart';

class ChildGoalCard extends StatelessWidget {
  final String goalTitle;
  final String goalStatus; // 'none', 'pending', 'active', 'review', 'completed', 'rejected'
  final int currentPoints;
  final int targetPoints;
  final int activeTasksCount;
  final int pendingActionsCount; // Задания на проверке + входящие запросы

  final VoidCallback onApproveGoal;
  final VoidCallback onEditGoal;
  final VoidCallback onRejectGoal;
  final VoidCallback onFinishGoalEarly;
  final VoidCallback onOpenTasksPressed;
  final VoidCallback onOpenHistoryPressed;

  final bool initiallyExpanded;

  /// Простая панель без «папки» — для нижнего листа.
  final bool flat;
  final bool initiallyLocked;
  final ValueChanged<bool>? onLockChanged;
  final GlobalKey<FolderCardShellState>? shellKey;

  const ChildGoalCard({
    super.key,
    required this.goalTitle,
    required this.goalStatus,
    required this.currentPoints,
    required this.targetPoints,
    required this.activeTasksCount,
    required this.pendingActionsCount,
    required this.onApproveGoal,
    required this.onEditGoal,
    required this.onRejectGoal,
    required this.onFinishGoalEarly,
    required this.onOpenTasksPressed,
    required this.onOpenHistoryPressed,
    this.initiallyExpanded = false,
    this.flat = false,
    this.initiallyLocked = false,
    this.onLockChanged,
    this.shellKey,
  });

  static const double _cutoutRadius = 24.0;
  static const Color _textPrimary = Color(0xFF1F2937);
  static const Color _buttonSurface = Color(0xFFF9FAFB);
  static const Color _buttonBorder = Color(0xFFE5E7EB);

  @override
  Widget build(BuildContext context) {
    final bool isGoalReached = goalStatus == 'active' &&
        targetPoints > 0 &&
        currentPoints >= targetPoints;
    final String effectiveStatus =
        (goalStatus == 'review' || isGoalReached) ? 'review' : goalStatus;

    final double progress = targetPoints > 0
        ? (currentPoints / targetPoints).clamp(0.0, 1.0)
        : 0.0;

    if (flat) return _buildFlat(context, effectiveStatus, progress);

    return FolderCardShell(
      key: shellKey,
      initiallyExpanded: initiallyExpanded,
      initiallyLocked: initiallyLocked,
      onLockChanged: onLockChanged,
      cutoutRadius: _cutoutRadius,
      navTopPadding: 10.0,
      navBottomPadding: 6.0,
      handleHeight: 34.0,
      header: _buildHeader(),
      body: _buildBody(effectiveStatus, progress),
      footer: _buildFooter(),
      nav: _buildNav(effectiveStatus),
    );
  }

  /// Вид для нижнего листа в общем стиле приложения.
  Widget _buildFlat(BuildContext context, String status, double progress) {
    final soft = AppTheme.softOf(context);
    final hasGoal = goalTitle.isNotEmpty &&
        (status == 'pending' || status == 'active' || status == 'review');

    final (String statusText, Color statusColor) = switch (status) {
      'pending' => ('Ждёт подтверждения', AppTheme.warningColor),
      'review' => ('Выполнено', AppTheme.successColor),
      _ => ('Выполняется', soft.accent),
    };

    Widget action(String label, VoidCallback onPressed, {Color? color}) {
      return Expanded(
        child: SoftActionButton(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
          onPressed: onPressed,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: color),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SoftSheetTitle('Цели и задания', subtitle: 'Баланс: $currentPoints ★'),
        SoftSurface(
          padding: const EdgeInsets.all(16),
          child: !hasGoal
              ? Text(
                  'Активной цели нет. Ребёнок может предложить цель, или задайте её сами.',
                  style: TextStyle(fontSize: 13, color: soft.textSecondary),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      statusText,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: statusColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      goalTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: soft.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (status != 'pending') ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 8,
                          backgroundColor: soft.panelSurface,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(statusColor),
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                    Text(
                      status == 'pending'
                          ? 'Стоимость: $targetPoints ★'
                          : '$currentPoints из $targetPoints ★ (${(progress * 100).round()}%)',
                      style: TextStyle(
                        fontSize: 12,
                        color: soft.textSecondary,
                      ),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 16),
        if (!hasGoal)
          SoftActionButton(
            variant: SoftActionButtonVariant.primary,
            onPressed: onEditGoal,
            child: const Text('Задать цель'),
          )
        else
          Row(
            children: [
              action('Изменить', onEditGoal),
              const SizedBox(width: 8),
              if (status == 'pending')
                action('Принять', onApproveGoal,
                    color: AppTheme.successColor)
              else
                action(
                  status == 'review' ? 'Подтвердить' : 'Закончить',
                  onFinishGoalEarly,
                  color: AppTheme.successColor,
                ),
              const SizedBox(width: 8),
              action('Отклонить', onRejectGoal, color: AppTheme.errorColor),
            ],
          ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: SoftActionButton(
                onPressed: onOpenTasksPressed,
                child: Text(
                  pendingActionsCount > 0
                      ? 'Задания ($activeTasksCount) • $pendingActionsCount новых'
                      : 'Задания ($activeTasksCount)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SoftActionButton(
                onPressed: onOpenHistoryPressed,
                child: const Text('История', style: TextStyle(fontSize: 12)),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildHeader() {
    return const Padding(
      padding: EdgeInsets.fromLTRB(18, 14, 18, 8),
      child: Text(
        'Цели и задания',
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: _textPrimary,
        ),
      ),
    );
  }

  Widget _buildBody(String effectiveStatus, double progress) {
    Widget content;
    if (effectiveStatus == 'pending' && goalTitle.isNotEmpty) {
      content = _buildPendingProgress();
    } else if (effectiveStatus == 'review' && goalTitle.isNotEmpty) {
      content = _buildReviewProgress(progress);
    } else if (effectiveStatus == 'active' && goalTitle.isNotEmpty) {
      content = _buildActiveProgress(progress);
    } else {
      content = _buildEmptyProgress();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: content,
    );
  }

  Widget _buildFooter() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
      child: Row(
        children: [
          const Expanded(child: SizedBox.shrink()),
          const SizedBox(width: _cutoutRadius * 2 + 16),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.star_rounded,
                  size: 17,
                  color: Color(0xFFD97706),
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    '$currentPoints',
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1F2937),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPendingProgress() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.amber.shade50,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.amber.shade600, width: 1.3),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.hourglass_top_rounded,
                size: 16,
                color: Colors.deepOrange.shade700,
              ),
              const SizedBox(width: 6),
              Text(
                'Статус: Подтвердить',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Colors.deepOrange.shade700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '$goalTitle — $targetPoints ★',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveProgress(double progress) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.blue.shade50.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.blue.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Статус: Выполняется',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Colors.blue.shade800,
                ),
              ),
              Text(
                '$currentPoints / $targetPoints ★ (${(progress * 100).round()}%)',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.blue.shade900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            goalTitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: Colors.blue.shade100,
              valueColor: AlwaysStoppedAnimation<Color>(Colors.blue.shade700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewProgress(double progress) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.green.shade500, width: 1.3),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.verified_rounded,
                    size: 16,
                    color: Colors.green.shade700,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Статус: Выполнено',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Colors.green.shade800,
                    ),
                  ),
                ],
              ),
              Text(
                '$currentPoints / $targetPoints ★',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.green.shade900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            goalTitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: Colors.green.shade100,
              valueColor: AlwaysStoppedAnimation<Color>(Colors.green.shade600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyProgress() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Text(
        'Активной цели нет. Ребёнок может предложить цель, или вы можете задать её в меню ниже.',
        style: TextStyle(fontSize: 13, color: Colors.black54),
      ),
    );
  }

  Widget _buildNav(String effectiveStatus) {
    final List<Widget> goalActions = [];

    if (effectiveStatus == 'pending' && goalTitle.isNotEmpty) {
      goalActions.add(
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                style: _secondaryButtonStyle(),
                onPressed: onEditGoal,
                child: const Text('Изменить', style: TextStyle(fontSize: 12)),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: ElevatedButton(
                style: _primaryButtonStyle(Colors.green),
                onPressed: onApproveGoal,
                child: const Text('Принять', style: TextStyle(fontSize: 12)),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: OutlinedButton(
                style: _dangerButtonStyle(),
                onPressed: onRejectGoal,
                child: const Text('Отклонить', style: TextStyle(fontSize: 12)),
              ),
            ),
          ],
        ),
      );
    } else if (effectiveStatus == 'active' && goalTitle.isNotEmpty) {
      goalActions.add(
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                style: _secondaryButtonStyle(),
                onPressed: onEditGoal,
                child: const Text('Изменить', style: TextStyle(fontSize: 12)),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: ElevatedButton(
                style: _primaryButtonStyle(Colors.green),
                onPressed: onFinishGoalEarly,
                child: const Text('Закончить', style: TextStyle(fontSize: 12)),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: OutlinedButton(
                style: _dangerButtonStyle(),
                onPressed: onRejectGoal,
                child: const Text('Отклонить', style: TextStyle(fontSize: 12)),
              ),
            ),
          ],
        ),
      );
    } else if (effectiveStatus == 'review' && goalTitle.isNotEmpty) {
      goalActions.add(
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                style: _secondaryButtonStyle(),
                onPressed: onEditGoal,
                child: const Text('Изменить', style: TextStyle(fontSize: 12)),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: ElevatedButton(
                style: _primaryButtonStyle(Colors.green.shade700),
                onPressed: onFinishGoalEarly,
                child:
                    const Text('Подтвердить', style: TextStyle(fontSize: 12)),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: OutlinedButton(
                style: _dangerButtonStyle(),
                onPressed: onRejectGoal,
                child: const Text('Отклонить', style: TextStyle(fontSize: 12)),
              ),
            ),
          ],
        ),
      );
    } else {
      goalActions.add(
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            style: _secondaryButtonStyle(),
            onPressed: onEditGoal,
            icon: const Icon(Icons.flag_rounded, size: 18),
            label: const Text('Задать цель'),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ...goalActions,
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _GoalBottomChip(
                icon: Icons.assignment_turned_in_rounded,
                label: 'Задания ($activeTasksCount)',
                badgeCount: pendingActionsCount,
                color: Colors.blue.shade700,
                onTap: onOpenTasksPressed,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _GoalBottomChip(
                icon: Icons.history_rounded,
                label: 'История',
                color: Colors.indigo.shade700,
                onTap: onOpenHistoryPressed,
              ),
            ),
          ],
        ),
      ],
    );
  }

  ButtonStyle _secondaryButtonStyle() {
    return OutlinedButton.styleFrom(
      backgroundColor: _buttonSurface,
      foregroundColor: _textPrimary,
      side: const BorderSide(color: _buttonBorder, width: 1.2),
      padding: const EdgeInsets.symmetric(vertical: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    );
  }

  ButtonStyle _primaryButtonStyle(Color color) {
    return ElevatedButton.styleFrom(
      backgroundColor: color,
      foregroundColor: Colors.white,
      elevation: 0,
      padding: const EdgeInsets.symmetric(vertical: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    );
  }

  ButtonStyle _dangerButtonStyle() {
    return OutlinedButton.styleFrom(
      backgroundColor: _buttonSurface,
      foregroundColor: Colors.redAccent,
      side: const BorderSide(color: Colors.redAccent, width: 1.2),
      padding: const EdgeInsets.symmetric(vertical: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    );
  }
}

class _GoalBottomChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final int badgeCount;
  final VoidCallback onTap;

  const _GoalBottomChip({
    required this.icon,
    required this.label,
    required this.color,
    this.badgeCount = 0,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.09),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
              if (badgeCount > 0) ...[
                const SizedBox(width: 5),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: Colors.deepOrange,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$badgeCount',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
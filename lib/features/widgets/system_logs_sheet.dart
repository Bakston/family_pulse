import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/services/app_log_service.dart';
import 'soft_surface.dart';

class SystemLogsSheet extends StatelessWidget {
  final ValueNotifier<List<AppLogEntry>> entriesNotifier;
  final VoidCallback? onClear;
  final Future<void> Function()? onCopyAll;

  const SystemLogsSheet({
    super.key,
    required this.entriesNotifier,
    this.onClear,
    this.onCopyAll,
  });

  static Future<void> show(
    BuildContext context, {
    required ValueNotifier<List<AppLogEntry>> entriesNotifier,
    VoidCallback? onClear,
    Future<void> Function()? onCopyAll,
  }) {
    final soft = AppTheme.softOf(context);
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: soft.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SystemLogsSheet(
        entriesNotifier: entriesNotifier,
        onClear: onClear,
        onCopyAll: onCopyAll,
      ),
    );
  }

  String _formatEntries(List<AppLogEntry> logs) {
    if (logs.isEmpty) return 'Логи пусты';
    return logs
        .map((e) => '[${e.formattedTime}] [${e.tag}] ${e.message}')
        .join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);
    final mediaQuery = MediaQuery.of(context);
    final maxHeight = mediaQuery.size.height * 0.72;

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
          child: ValueListenableBuilder<List<AppLogEntry>>(
            valueListenable: entriesNotifier,
            builder: (context, logs, _) {
              final bool isEmpty = logs.isEmpty;

              return Column(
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
                          Icons.terminal_rounded,
                          color: soft.accent,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Системные логи (${logs.length})',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: soft.textPrimary,
                          ),
                        ),
                      ),
                      if (!isEmpty)
                        IconButton(
                          tooltip: 'Скопировать всё',
                          icon: Icon(
                            Icons.copy_rounded,
                            size: 20,
                            color: soft.textSecondary,
                          ),
                          onPressed: () async {
                            if (onCopyAll != null) {
                              await onCopyAll!();
                            } else {
                              await Clipboard.setData(
                                ClipboardData(text: _formatEntries(logs)),
                              );
                            }
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Логи скопированы')),
                              );
                            }
                          },
                        ),
                      if (!isEmpty && onClear != null)
                        IconButton(
                          tooltip: 'Очистить',
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 21,
                            color: AppTheme.errorColor,
                          ),
                          onPressed: onClear,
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
                        'Ошибок и событий пока не зафиксировано.',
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
                          final item = logs[i];
                          final lowerMsg = item.message.toLowerCase();
                          final isWarn = !item.isError &&
                              (lowerMsg.contains('warn') ||
                                  lowerMsg.contains('timeout') ||
                                  lowerMsg.contains('rate limit'));

                          final badgeBg = item.isError
                              ? AppTheme.errorColor.withValues(alpha: 0.14)
                              : (isWarn
                                  ? AppTheme.warningColor.withValues(alpha: 0.16)
                                  : soft.accent.withValues(alpha: 0.14));
                          final badgeFg = item.isError
                              ? AppTheme.errorColor
                              : (isWarn ? AppTheme.warningColor : soft.accent);
                          final borderColor = item.isError
                              ? AppTheme.errorColor.withValues(alpha: 0.65)
                              : (isWarn
                                  ? AppTheme.warningColor.withValues(alpha: 0.65)
                                  : null);
                          final textColor = item.isError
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
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: badgeBg,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        item.tag,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: badgeFg,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      item.formattedTime,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: soft.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                SelectableText(
                                  item.message,
                                  style: TextStyle(
                                    fontSize: 12,
                                    height: 1.35,
                                    color: textColor,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
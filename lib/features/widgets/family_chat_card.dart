import 'package:material_ui/material_ui.dart';

class FamilyChatCard extends StatelessWidget {
  final int unreadCount;
  final String lastMessage;
  final String lastSenderName;
  final VoidCallback onOpenChat;

  const FamilyChatCard({
    super.key,
    required this.unreadCount,
    required this.lastMessage,
    required this.lastSenderName,
    required this.onOpenChat,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final isDark = theme.brightness == Brightness.dark;

    final bool hasUnread = unreadCount > 0;
    final Color surfaceColor = isDark
        ? colorScheme.surface.withValues(alpha: 0.94)
        : colorScheme.surface.withValues(alpha: 0.96);
    final Color borderColor = hasUnread
        ? colorScheme.primary
        : (isDark ? theme.dividerColor.withValues(alpha: 0.6) : theme.dividerColor);
    final Color badgeBgColor = hasUnread
        ? colorScheme.primaryContainer
        : colorScheme.surfaceContainerHighest;
    final Color badgeIconColor = hasUnread
        ? colorScheme.onPrimaryContainer
        : colorScheme.onSurfaceVariant;
    final Color statusTextColor = hasUnread
        ? colorScheme.primary
        : colorScheme.onSurfaceVariant;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onOpenChat,
        child: Card(
          elevation: isDark ? 2 : 5,
          color: surfaceColor,
          surfaceTintColor: colorScheme.surfaceTint,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: borderColor,
              width: hasUnread ? 1.5 : 1.0,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14.0),
            child: Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: badgeBgColor,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.forum_rounded,
                        size: 26,
                        color: badgeIconColor,
                      ),
                    ),
                    if (hasUnread)
                      Positioned(
                        top: -2,
                        right: -2,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.error,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            unreadCount > 99 ? '99+' : '$unreadCount',
                            style: TextStyle(
                              color: colorScheme.onError,
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Семейный чат',
                        style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: colorScheme.onSurface,
                            ) ??
                            TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: colorScheme.onSurface,
                            ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        hasUnread
                            ? (unreadCount == 1
                                ? 'Новое уведомление'
                                : 'Новые уведомления ($unreadCount)')
                            : 'Уведомлений нет',
                        style: textTheme.bodyMedium?.copyWith(
                              fontSize: 12.5,
                              fontWeight:
                                  hasUnread ? FontWeight.w700 : FontWeight.w500,
                              color: statusTextColor,
                            ) ??
                            TextStyle(
                              fontSize: 12.5,
                              fontWeight:
                                  hasUnread ? FontWeight.w700 : FontWeight.w500,
                              color: statusTextColor,
                            ),
                      ),
                      if (lastMessage.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          lastSenderName.isNotEmpty
                              ? '$lastSenderName: $lastMessage'
                              : lastMessage,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                                fontSize: 11.5,
                                color: colorScheme.onSurfaceVariant,
                              ) ??
                              TextStyle(
                                fontSize: 11.5,
                                color: colorScheme.onSurfaceVariant,
                              ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: hasUnread
                        ? colorScheme.primary
                        : colorScheme.secondaryContainer,
                    foregroundColor: hasUnread
                        ? colorScheme.onPrimary
                        : colorScheme.onSecondaryContainer,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: onOpenChat,
                  child: const Text(
                    'Перейти',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import 'soft_surface.dart';

class FamilyChatCard extends StatelessWidget {
  final int unreadCount;
  final String lastMessage;
  final String lastSenderName;
  final VoidCallback onOpenChat;
  final String role;
  final String gender;

  const FamilyChatCard({
    super.key,
    required this.unreadCount,
    required this.lastMessage,
    required this.lastSenderName,
    required this.onOpenChat,
    this.role = 'parent',
    this.gender = 'boy',
  });

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context, role: role, gender: gender);
    final bool hasUnread = unreadCount > 0;

    final Color badgeBgColor = hasUnread
        ? soft.accent.withValues(alpha: soft.isDark ? 0.22 : 0.16)
        : soft.panelSurface;
    final Color badgeIconColor = hasUnread ? soft.accent : soft.textSecondary;
    final Color statusTextColor = hasUnread ? soft.accent : soft.textSecondary;

    return SoftSurface(
      radius: 20,
      padding: const EdgeInsets.all(14),
      borderColor: hasUnread ? soft.accentGlow : null,
      role: role,
      gender: gender,
      onTap: onOpenChat,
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
                  border: Border.all(
                    color: hasUnread ? soft.accent : soft.border,
                    width: hasUnread ? 1.4 : 1.0,
                  ),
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
                      color: AppTheme.errorColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      unreadCount > 99 ? '99+' : '$unreadCount',
                      style: const TextStyle(
                        color: Colors.white,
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
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: soft.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  hasUnread
                      ? (unreadCount == 1
                          ? 'Новое уведомление'
                          : 'Новые уведомления ($unreadCount)')
                      : 'Уведомлений нет',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: hasUnread ? FontWeight.w700 : FontWeight.w500,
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
                    style: TextStyle(
                      fontSize: 11.5,
                      color: soft.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          SoftButton(
            filled: hasUnread,
            radius: 12,
            role: role,
            gender: gender,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            onPressed: onOpenChat,
            child: const Text(
              'Перейти',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import 'soft_surface.dart';

class ParentBottomBar extends StatelessWidget {
  final int unreadChatCount;
  final int protectionPercent;
  final VoidCallback onChatTap;
  final VoidCallback onProtectionTap;
  final VoidCallback onSettingsTap;

  const ParentBottomBar({
    super.key,
    required this.unreadChatCount,
    required this.protectionPercent,
    required this.onChatTap,
    required this.onProtectionTap,
    required this.onSettingsTap,
  });

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);
    final protectionColor = protectionPercent >= 80
        ? AppTheme.successColor
        : (protectionPercent >= 50
              ? AppTheme.warningColor
              : AppTheme.errorColor);
    final neutralColor = soft.textPrimary.withValues(alpha: 0.85);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: SoftSurface(
          radius: 999,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: _BottomBarButton(
                  icon: Icons.chat_bubble_rounded,
                  label: 'Чат',
                  badgeCount: unreadChatCount,
                  iconColor: neutralColor,
                  labelColor: neutralColor,
                  onTap: onChatTap,
                ),
              ),
              Expanded(
                child: _BottomBarButton(
                  icon: Icons.shield_rounded,
                  label: 'Защита $protectionPercent%',
                  iconColor: protectionColor,
                  labelColor: neutralColor,
                  onTap: onProtectionTap,
                ),
              ),
              Expanded(
                child: _BottomBarButton(
                  icon: Icons.settings_rounded,
                  label: 'Настройки',
                  iconColor: neutralColor,
                  labelColor: neutralColor,
                  onTap: onSettingsTap,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomBarButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final int badgeCount;
  final Color iconColor;
  final Color labelColor;
  final VoidCallback onTap;

  const _BottomBarButton({
    required this.icon,
    required this.label,
    this.badgeCount = 0,
    required this.iconColor,
    required this.labelColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(icon, size: 22, color: iconColor),
                if (badgeCount > 0)
                  Positioned(
                    top: -5,
                    right: -9,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.errorColor,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        badgeCount > 99 ? '99+' : '$badgeCount',
                        style: const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: labelColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
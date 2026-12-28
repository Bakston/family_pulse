import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/services/github_update_service.dart';
import 'soft_surface.dart';
import 'user_avatar_widget.dart';

/// Состояние обновления конкретного участника семьи.
/// Если [activeMemberId] совпадает с [memberId], на аватарке отображается
/// статус скачивания/установки — остальные карточки остаются нетронутыми.
class MemberUpdateState {
  final String? activeMemberId;
  final bool isActive;
  final String? label;

  const MemberUpdateState({
    this.activeMemberId,
    this.isActive = false,
    this.label,
  });

  bool isUpdating(String memberId) =>
      isActive && activeMemberId != null && activeMemberId == memberId;
}

class FamilyMemberTile extends StatelessWidget {
  final String memberId;
  final String roleLabel;
  final String name;
  final Color statusColor;
  final String avatarBase64;
  final IconData fallbackIcon;
  final VoidCallback onTap;
  final String role;
  final String gender;

  /// Локальный нотификатор обновления только для текущего пользователя.
  final ValueNotifier<UpdateActivityState>? localUpdateNotifier;

  /// Состояние обновления из RTDB / общего контроллера с привязкой к memberId.
  final MemberUpdateState? remoteUpdateState;

  const FamilyMemberTile({
    super.key,
    required this.memberId,
    required this.roleLabel,
    required this.name,
    required this.statusColor,
    required this.avatarBase64,
    required this.fallbackIcon,
    required this.onTap,
    this.role = 'parent',
    this.gender = 'boy',
    this.localUpdateNotifier,
    this.remoteUpdateState,
  });

  Widget _buildAvatar(
    SoftThemeExtension soft, {
    ValueNotifier<UpdateActivityState>? notifier,
  }) {
    return UserAvatarWidget(
      avatarBase64: avatarBase64,
      radius: 24,
      fallbackIcon: fallbackIcon,
      fallbackBackgroundColor: soft.accent.withValues(alpha: 0.14),
      fallbackIconColor: soft.accent,
      borderWidth: 2.2,
      borderColor: statusColor,
      showShadow: false,
      updateNotifier: notifier,
    );
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context, role: role, gender: gender);
    final bool isRemoteUpdating =
        remoteUpdateState?.isUpdating(memberId) ?? false;

    return SizedBox(
      height: 84,
      child: SoftSurface(
        radius: 20,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        role: role,
        gender: gender,
        onTap: onTap,
        child: Row(
          children: [
            if (localUpdateNotifier != null)
              ValueListenableBuilder<UpdateActivityState>(
                valueListenable: localUpdateNotifier!,
                builder: (context, activityState, _) {
                  final showBadge = activityState.isActive || isRemoteUpdating;
                  return _AvatarWithUpdateBadge(
                    showBadge: showBadge,
                    accent: soft.accent,
                    surface: soft.surface,
                    child: _buildAvatar(soft, notifier: localUpdateNotifier),
                  );
                },
              )
            else
              _AvatarWithUpdateBadge(
                showBadge: isRemoteUpdating,
                accent: soft.accent,
                surface: soft.surface,
                child: _buildAvatar(soft, notifier: null),
              ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    roleLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: soft.textSecondary,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: soft.textPrimary,
                      height: 1.15,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AvatarWithUpdateBadge extends StatelessWidget {
  final Widget child;
  final bool showBadge;
  final Color accent;
  final Color surface;

  const _AvatarWithUpdateBadge({
    required this.child,
    required this.showBadge,
    required this.accent,
    required this.surface,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        if (showBadge)
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: surface,
                shape: BoxShape.circle,
                border: Border.all(color: accent, width: 1.5),
              ),
              padding: const EdgeInsets.all(2.5),
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(accent),
              ),
            ),
          ),
      ],
    );
  }
}

/// Плитка-слот для добавления участника (пунктирная рамка, та же высота 84).
class FamilyMemberAddTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const FamilyMemberAddTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);
    return SizedBox(
      height: 84,
      child: SoftDashedCard(
        radius: 20,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        onTap: onTap,
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: soft.accent.withValues(alpha: 0.14),
              ),
              child: Icon(icon, size: 22, color: soft.accent),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: soft.textPrimary,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: soft.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
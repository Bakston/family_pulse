import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import 'soft_surface.dart';

class ParentSettingsSheet extends StatelessWidget {
  final ThemeMode activeThemeMode;
  final VoidCallback onThemeTap;
  final VoidCallback onLogsTap;
  final VoidCallback onPrivacyTap;
  final VoidCallback onAboutTap;
  final VoidCallback onTariffsTap;
  final VoidCallback onLogoutTap;

  const ParentSettingsSheet({
    super.key,
    required this.activeThemeMode,
    required this.onThemeTap,
    required this.onLogsTap,
    required this.onPrivacyTap,
    required this.onAboutTap,
    required this.onTariffsTap,
    required this.onLogoutTap,
  });

  static Future<void> show(
    BuildContext context, {
    required ThemeMode activeThemeMode,
    required VoidCallback onThemeTap,
    required VoidCallback onLogsTap,
    required VoidCallback onPrivacyTap,
    required VoidCallback onAboutTap,
    required VoidCallback onTariffsTap,
    required VoidCallback onLogoutTap,
  }) {
    final soft = AppTheme.softOf(context);
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: soft.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => ParentSettingsSheet(
        activeThemeMode: activeThemeMode,
        onThemeTap: onThemeTap,
        onLogsTap: onLogsTap,
        onPrivacyTap: onPrivacyTap,
        onAboutTap: onAboutTap,
        onTariffsTap: onTariffsTap,
        onLogoutTap: onLogoutTap,
      ),
    );
  }

  String _themeModeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.system:
        return 'Система';
      case ThemeMode.light:
        return 'Светлая';
      case ThemeMode.dark:
        return 'Тёмная';
    }
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: soft.textSecondary.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            SoftSurface(
              radius: 20,
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    leading: Icon(Icons.palette_rounded, color: soft.accent),
                    title: Text(
                      'Темы',
                      style: TextStyle(color: soft.textPrimary),
                    ),
                    subtitle: Text(
                      _themeModeLabel(activeThemeMode),
                      style: TextStyle(color: soft.textSecondary),
                    ),
                    trailing: Icon(
                      Icons.chevron_right_rounded,
                      color: soft.textSecondary,
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      onThemeTap();
                    },
                  ),
                  ListTile(
                    leading: const Icon(
                      Icons.bug_report_rounded,
                      color: Colors.indigo,
                    ),
                    title: Text(
                      'Логи',
                      style: TextStyle(color: soft.textPrimary),
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      onLogsTap();
                    },
                  ),
                  ListTile(
                    leading: const Icon(
                      Icons.privacy_tip_rounded,
                      color: Colors.teal,
                    ),
                    title: Text(
                      'Политика конфиденциальности',
                      style: TextStyle(color: soft.textPrimary),
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      onPrivacyTap();
                    },
                  ),
                  ListTile(
                    leading: const Icon(
                      Icons.info_outline_rounded,
                      color: Colors.blueGrey,
                    ),
                    title: Text(
                      'О приложении',
                      style: TextStyle(color: soft.textPrimary),
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      onAboutTap();
                    },
                  ),
                  ListTile(
                    leading: const Icon(
                      Icons.workspace_premium_rounded,
                      color: Colors.amber,
                    ),
                    title: Text(
                      'Тарифы',
                      style: TextStyle(color: soft.textPrimary),
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      onTariffsTap();
                    },
                  ),
                  Divider(
                    height: 12,
                    color: soft.textSecondary.withValues(alpha: 0.25),
                  ),
                  ListTile(
                    leading: const Icon(Icons.logout, color: Colors.redAccent),
                    title: const Text(
                      'Выход',
                      style: TextStyle(color: Colors.redAccent),
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      onLogoutTap();
                    },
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
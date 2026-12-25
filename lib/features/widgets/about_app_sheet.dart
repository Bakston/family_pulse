import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/app_theme.dart';
import 'soft_action_button.dart';
import 'soft_surface.dart';

class AboutAppSheet extends StatefulWidget {
  final VoidCallback onCheckUpdates;

  const AboutAppSheet({
    super.key,
    required this.onCheckUpdates,
  });

  static Future<void> show(
    BuildContext context, {
    required VoidCallback onCheckUpdates,
  }) {
    final soft = AppTheme.softOf(context);
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: soft.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => AboutAppSheet(onCheckUpdates: onCheckUpdates),
    );
  }

  @override
  State<AboutAppSheet> createState() => _AboutAppSheetState();
}

class _AboutAppSheetState extends State<AboutAppSheet> {
  String _versionText = '—';

  @override
  void initState() {
    super.initState();
    _loadPackageInfo();
  }

  Future<void> _loadPackageInfo() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() {
        _versionText = '${info.version} (сборка ${info.buildNumber})';
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);
    final mediaQuery = MediaQuery.of(context);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          mediaQuery.padding.bottom + 24,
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
                    Icons.shield_moon_rounded,
                    color: soft.accent,
                    size: 28,
                  ),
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
                      'Версия: $_versionText',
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
            SoftSurface(
              radius: 18,
              shadowStrength: 0.85,
              padding: const EdgeInsets.all(14),
              child: Text(
                'Семейный лаунчер, геолокация, контроль экранного времени и система мотивации для детей и родителей.',
                style: TextStyle(
                  fontSize: 13.5,
                  color: soft.textPrimary,
                  height: 1.4,
                ),
              ),
            ),
            const SizedBox(height: 16),
            SoftActionButton(
              variant: SoftActionButtonVariant.secondary,
              onPressed: () {
                Navigator.pop(context);
                widget.onCheckUpdates();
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
    );
  }
}
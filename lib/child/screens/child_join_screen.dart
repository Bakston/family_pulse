import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'child_qr_scanner_screen.dart';

import '../../core/app_theme.dart';

class ChildJoinScreen extends StatelessWidget {
  const ChildJoinScreen({super.key});

  /// Проверка и запрос доступа к камере перед открытием сканера
  Future<void> _handleScanButtonTap(BuildContext context) async {
    final cameraStatus = await Permission.camera.request();

    if (!context.mounted) return;

    if (cameraStatus.isGranted) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const ChildQrScannerScreen()),
      );
    } else if (cameraStatus.isPermanentlyDenied) {
      _showSettingsDialog(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Для сканирования QR-кода необходим доступ к камере.'),
        ),
      );
    }
  }

  /// Диалог перехода в системные настройки при блокировке разрешений
  void _showSettingsDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Требуется доступ к камере'),
        content: const Text(
          'Доступ к камере заблокирован в настройках устройства. Пожалуйста, разрешите доступ в настройках приложения для сканирования QR-кода родителя.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              openAppSettings();
            },
            child: const Text('Открыть настройки'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final colorScheme = theme.colorScheme;
    final textPrimary = colorScheme.onSurface;
    final textSecondary =
        isDark ? AppTheme.darkTextSecondary : AppTheme.parentTextSecondary;
    final borderColor =
        isDark ? AppTheme.darkButtonBorder : AppTheme.lightButtonBorder;
    final badgeFill = isDark
        ? AppTheme.darkSurfaceElevated
        : colorScheme.primary.withValues(alpha: 0.10);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: textPrimary),
        title: Text(
          'Вход для ребёнка',
          style: TextStyle(
            fontFamily: AppTheme.fontFamily,
            color: textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24.0, 24.0, 24.0, 36.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),
              Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: badgeFill,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: borderColor,
                        width: 1.5,
                      ),
                    ),
                    child: Icon(
                      Icons.qr_code_scanner_rounded,
                      size: 76,
                      color: colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Отсканируйте QR-код с телефона родителя, чтобы привязать устройство',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 17,
                      fontWeight: FontWeight.w500,
                      color: textPrimary,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Подойдёт временный код из профиля родителя в FamilyPulse',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 13.5,
                      color: textSecondary,
                    ),
                  ),
                ],
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                  shape: const RoundedRectangleBorder(
                    borderRadius: AppTheme.pillRadius,
                  ),
                ),
                icon: const Icon(Icons.camera_alt_rounded, size: 22),
                label: const Text(
                  'СКАНИРОВАТЬ QR-КОД',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                  ),
                ),
                onPressed: () => _handleScanButtonTap(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
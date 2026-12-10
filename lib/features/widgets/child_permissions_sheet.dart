import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/app_theme.dart';
import '../../core/services/app_log_service.dart';
import '../../core/services/chat_notification_service.dart';
import '../../core/services/web_filter_service.dart';

class ChildPermissionsSheet extends StatefulWidget {
  final String childName;
  final VoidCallback? onCompleted;
  final bool markSetupCompletedOnFinish;

  const ChildPermissionsSheet({
    super.key,
    required this.childName,
    this.onCompleted,
    this.markSetupCompletedOnFinish = false,
  });

  static Future<void> show({
    required BuildContext context,
    required String childName,
    VoidCallback? onCompleted,
    bool markSetupCompletedOnFinish = false,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => ChildPermissionsSheet(
        childName: childName,
        onCompleted: onCompleted,
        markSetupCompletedOnFinish: markSetupCompletedOnFinish,
      ),
    );
  }

  @override
  State<ChildPermissionsSheet> createState() => _ChildPermissionsSheetState();
}

class _ChildPermissionsSheetState extends State<ChildPermissionsSheet>
    with WidgetsBindingObserver {
  bool _locationAlwaysGranted = false;
  bool _notificationsGranted = false;
  bool _usageStatsGranted = false;
  bool _overlayGranted = false;
  bool _batteryGranted = false;
  bool _deviceAdminGranted = false;
  bool _accessibilityGranted = false;
  bool _vpnGranted = false;
  bool _vpnActive = false;
  bool _isChecking = false;
  bool _isFinishing = false;
  bool _showManualGuide = true;

  static const String _logTag = 'PermissionsSheet';

  static const _usageChannel =
      MethodChannel('com.example.family_pulse/usage_stats');
  static const _adminChannel =
      MethodChannel('com.example.family_pulse/device_admin');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppLogService.info(_logTag, 'Открытие настройки защиты для ${widget.childName}');
    _runFullSystemCheck(syncServicesIfNeeded: true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      AppLogService.info(_logTag, 'Возврат в приложение — повторная проверка прав');
      _runFullSystemCheck(syncServicesIfNeeded: true);
    }
  }

  Future<void> _runFullSystemCheck({bool syncServicesIfNeeded = false}) async {
    if (_isChecking) return;
    if (mounted) {
      setState(() => _isChecking = true);
    }

    try {
      final locAlways = await Permission.locationAlways.isGranted;
      final notifications = await Permission.notification.isGranted;
      final overlay = await Permission.systemAlertWindow.isGranted;
      final vpnPerm = await WebFilterService.checkVpnPermission();
      bool vpnActive = await WebFilterService.isVpnActive();

      bool battery = await Permission.ignoreBatteryOptimizations.isGranted;
      bool usage = false;
      bool admin = false;
      bool access = false;

      try {
        battery = await _adminChannel.invokeMethod<bool>(
              'checkBatteryOptimizationExempt',
            ) ??
            battery;
      } catch (e, st) {
        AppLogService.error(_logTag, 'checkBatteryOptimizationExempt: $e', st);
      }

      try {
        usage = await _usageChannel.invokeMethod<bool>('checkUsagePermission') ??
            false;
      } catch (e, st) {
        AppLogService.error(_logTag, 'checkUsagePermission: $e', st);
      }

      try {
        admin =
            await _adminChannel.invokeMethod<bool>('checkDeviceAdmin') ?? false;
      } catch (e, st) {
        AppLogService.error(_logTag, 'checkDeviceAdmin: $e', st);
      }

      try {
        access =
            await _adminChannel.invokeMethod<bool>('checkAccessibility') ?? false;
      } catch (e, st) {
        AppLogService.error(_logTag, 'checkAccessibility: $e', st);
      }

      if (syncServicesIfNeeded && vpnPerm && !vpnActive) {
        final isChild = await WebFilterService.isChildMode();
        if (isChild) {
          try {
            AppLogService.info(
              _logTag,
              'Разрешение VPN выдано, но VPN не активен — запускаем правила по умолчанию',
            );
            await _adminChannel.invokeMethod('updateWebFilterRules', {
              'enabled': true,
              'mode': 'blacklist',
              'blockAdult': true,
              'blockedDomains': <String>[],
              'allowedDomains': <String>[],
            });
            vpnActive = await WebFilterService.isVpnActive();
            AppLogService.info(_logTag, 'Состояние VPN после запуска: $vpnActive');
          } catch (e, st) {
            AppLogService.error(_logTag, 'Автозапуск VPN при проверке: $e', st);
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _locationAlwaysGranted = locAlways;
        _notificationsGranted = notifications;
        _usageStatsGranted = usage;
        _overlayGranted = overlay;
        _batteryGranted = battery;
        _deviceAdminGranted = admin;
        _accessibilityGranted = access;
        _vpnGranted = vpnPerm;
        _vpnActive = vpnActive;
      });

      AppLogService.info(
        _logTag,
        'Проверка завершена: $_grantedCount/8 (loc=$locAlways, notif=$notifications, bat=$battery, usage=$usage, ovl=$overlay, adm=$admin, acc=$access, vpn=$vpnPerm/active=$vpnActive)',
      );
    } finally {
      if (mounted) {
        setState(() => _isChecking = false);
      }
    }
  }

  Future<void> _requestPermissionSafely(
    MethodChannel channel,
    String method,
  ) async {
    AppLogService.info(_logTag, 'Запрос метода $method');
    try {
      await channel.invokeMethod(method);
    } catch (e, st) {
      AppLogService.error(_logTag, 'Ошибка вызова $method: $e', st);
      await openAppSettings();
    }
    await _runFullSystemCheck(syncServicesIfNeeded: true);
  }

  Future<void> _openAppDetailsSettings() async {
    AppLogService.info(_logTag, 'Открытие экрана «О приложении»');
    try {
      final opened =
          await _adminChannel.invokeMethod<bool>('openAppInfo') ?? false;
      if (!opened) {
        await openAppSettings();
      }
    } catch (e, st) {
      AppLogService.error(_logTag, 'openAppInfo: $e', st);
      await openAppSettings();
    }
  }

  Future<void> _openLauncherSettings() async {
    AppLogService.info(_logTag, 'Открытие настроек лаунчера по умолчанию');
    try {
      await _adminChannel.invokeMethod('requestDefaultLauncher');
    } catch (e, st) {
      AppLogService.error(_logTag, 'requestDefaultLauncher: $e', st);
      await _openAppDetailsSettings();
    }
  }

  Future<void> _requestLocation() async {
    AppLogService.info(_logTag, 'Запрос геолокации (включая фоновую)');
    try {
      final status = await Permission.location.request();
      if (status.isGranted) {
        await Permission.locationAlways.request();
      } else if (status.isPermanentlyDenied) {
        await openAppSettings();
      }
    } catch (e, st) {
      AppLogService.error(_logTag, 'Ошибка запроса геолокации: $e', st);
    }
    await _runFullSystemCheck(syncServicesIfNeeded: true);
  }

  Future<void> _requestNotifications() async {
    AppLogService.info(_logTag, 'Запрос разрешения уведомлений');
    try {
      final granted = await ChatNotificationService.requestPermission();
      if (!granted && await Permission.notification.isPermanentlyDenied) {
        await openAppSettings();
      }
    } catch (e, st) {
      AppLogService.error(_logTag, 'Ошибка запроса уведомлений: $e', st);
    }
    await _runFullSystemCheck(syncServicesIfNeeded: true);
  }

  Future<void> _requestBattery() async {
    AppLogService.info(_logTag, 'Запрос снятия оптимизации батареи');
    try {
      await _adminChannel.invokeMethod('requestBatteryOptimizationExempt');
    } catch (_) {
      try {
        await Permission.ignoreBatteryOptimizations.request();
      } catch (e, st) {
        AppLogService.error(_logTag, 'Ошибка запроса батареи: $e', st);
        await openAppSettings();
      }
    }
    await _runFullSystemCheck(syncServicesIfNeeded: true);
  }

  Future<void> _requestOverlay() async {
    await _requestPermissionSafely(_adminChannel, 'requestOverlayPermission');
  }

  Future<void> _requestVpn() async {
    AppLogService.info(_logTag, 'Нажата кнопка включения VPN-фильтра');
    await WebFilterService.requestVpnPermission();
    await _runFullSystemCheck(syncServicesIfNeeded: true);
  }

  bool get _allRequiredGranted =>
      _locationAlwaysGranted &&
      _notificationsGranted &&
      _usageStatsGranted &&
      _overlayGranted &&
      _batteryGranted &&
      _deviceAdminGranted &&
      _accessibilityGranted &&
      _vpnGranted;

  int get _grantedCount => [
        _locationAlwaysGranted,
        _notificationsGranted,
        _usageStatsGranted,
        _overlayGranted,
        _batteryGranted,
        _deviceAdminGranted,
        _accessibilityGranted,
        _vpnGranted,
      ].where((g) => g).length;

  Future<void> _handleFinish() async {
    if (_isFinishing) return;

    await _runFullSystemCheck(syncServicesIfNeeded: true);
    if (!mounted) return;

    if (!_allRequiredGranted) {
      AppLogService.error(
        _logTag,
        'Попытка завершить настройку при $_grantedCount/8 правах',
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Активируйте все 8 пунктов защиты перед продолжением'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isFinishing = true);
    try {
      if (widget.markSetupCompletedOnFinish) {
        AppLogService.info(_logTag, 'Вызываем setSetupCompleted(completed: true)');
        await _adminChannel.invokeMethod('setSetupCompleted', {'completed': true});
        AppLogService.info(_logTag, 'Флаг setup_completed успешно установлен');
      }
      widget.onCompleted?.call();
      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e, st) {
      AppLogService.error(_logTag, 'Ошибка завершения настройки: $e', st);
    } finally {
      if (mounted) {
        setState(() => _isFinishing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.88;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Настройка защиты',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Проверить систему',
                    onPressed: _isChecking
                        ? null
                        : () => _runFullSystemCheck(syncServicesIfNeeded: true),
                    icon: _isChecking
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh_rounded, color: Colors.black54),
                  ),
                  Text(
                    '$_grantedCount из 8',
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _allRequiredGranted
                          ? Colors.green.shade700
                          : Colors.blue.shade700,
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: 'Закрыть',
                    onPressed: _isFinishing ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, color: Colors.black54),
                  ),
                ],
              ),
              const Text(
                'Для защиты от удаления и контроля приложений активируйте все права:',
                style: TextStyle(fontSize: 13, color: Colors.black54),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    _buildPermCard(
                      granted: _locationAlwaysGranted,
                      icon: Icons.location_on,
                      color: Colors.orange,
                      title: 'Геолокация (Всегда)',
                      subtitle: 'Фоновое отслеживание координат',
                      onTap: _requestLocation,
                    ),
                    _buildPermCard(
                      granted: _notificationsGranted,
                      icon: Icons.notifications_active_rounded,
                      color: Colors.amber.shade700,
                      title: 'Уведомления семейного чата',
                      subtitle: 'Сообщения и новые задания от родителей',
                      onTap: _requestNotifications,
                    ),
                    _buildPermCard(
                      granted: _batteryGranted,
                      icon: Icons.battery_saver,
                      color: Colors.teal,
                      title: 'Работа без ограничений',
                      subtitle: 'Исключить из оптимизации батареи',
                      onTap: _requestBattery,
                    ),
                    _buildPermCard(
                      granted: _usageStatsGranted,
                      icon: Icons.bar_chart,
                      color: Colors.indigo,
                      title: 'Статистика использования',
                      subtitle: 'Контроль экранного времени',
                      onTap: () => _requestPermissionSafely(
                        _usageChannel,
                        'requestUsagePermission',
                      ),
                    ),
                    _buildPermCard(
                      granted: _overlayGranted,
                      icon: Icons.layers,
                      color: Colors.purple,
                      title: 'Поверх других окон',
                      subtitle: 'Экран блокировки при лимитах',
                      onTap: _requestOverlay,
                    ),
                    _buildPermCard(
                      granted: _deviceAdminGranted,
                      icon: Icons.admin_panel_settings,
                      color: Colors.redAccent,
                      title: 'Администратор устройства',
                      subtitle: 'Запрет на удаление приложения',
                      onTap: () => _requestPermissionSafely(
                        _adminChannel,
                        'requestDeviceAdmin',
                      ),
                    ),
                    _buildPermCard(
                      granted: _accessibilityGranted,
                      icon: Icons.accessibility_new,
                      color: Colors.blue,
                      title: 'Служба доступности',
                      subtitle: 'Защита настроек от отключения',
                      onTap: () => _requestPermissionSafely(
                        _adminChannel,
                        'requestAccessibility',
                      ),
                    ),
                    _buildPermCard(
                      granted: _vpnGranted,
                      icon: Icons.vpn_lock_rounded,
                      color: Colors.cyan.shade700,
                      title: 'Защита интернета (VPN-фильтр)',
                      subtitle: _vpnGranted && !_vpnActive
                          ? 'Разрешение выдано, запускаем фильтр...'
                          : 'Блокировка сайтов 18+ и безопасный поиск',
                      onTap: _requestVpn,
                    ),
                    const SizedBox(height: 4),
                    _buildManualSystemGuideCard(),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  backgroundColor: _allRequiredGranted
                      ? Colors.green.shade600
                      : Colors.blue.shade700,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                onPressed: _isFinishing ? null : _handleFinish,
                child: Text(
                  _allRequiredGranted
                      ? 'ЗАВЕРШИТЬ НАСТРОЙКУ ЗАЩИТЫ'
                      : 'ПРОВЕРИТЬ / ЗАВЕРШИТЬ ($_grantedCount/8)',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildManualSystemGuideCard() {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFF3D08A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => setState(() => _showManualGuide = !_showManualGuide),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              child: Row(
                children: [
                  Icon(
                    Icons.tune_rounded,
                    color: Colors.amber.shade900,
                    size: 24,
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ручные настройки Android / MIUI',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: Colors.black87,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Рекомендуется включить для стабильной работы после перезагрузки',
                          style: TextStyle(fontSize: 11.5, color: Colors.black54),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    _showManualGuide
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: Colors.black54,
                  ),
                ],
              ),
            ),
          ),
          if (_showManualGuide) ...[
            const Divider(height: 1, color: Color(0xFFF3D08A)),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildManualStepRow(
                    number: '1',
                    title: 'Автозапуск в фоне',
                    description:
                        'О приложении → Автозапуск → Включить, чтобы защита запускалась после перезагрузки.',
                  ),
                  const SizedBox(height: 8),
                  _buildManualStepRow(
                    number: '2',
                    title: 'Контроль активности (батарея)',
                    description:
                        'О приложении → Контроль активности → Нет ограничений.',
                  ),
                  const SizedBox(height: 8),
                  _buildManualStepRow(
                    number: '3',
                    title: 'Другие разрешения MIUI',
                    description:
                        'О приложении → Другие разрешения → разрешить «Экран блокировки», «Всплывающие окна» и «Всплывающие окна в фоне».',
                  ),
                  const SizedBox(height: 8),
                  _buildManualStepRow(
                    number: '4',
                    title: 'Рабочий стол по умолчанию',
                    description:
                        'Настройки → Приложения по умолчанию → Рабочий стол → выбрать FamilyPulse.',
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.amber.shade900,
                            side: BorderSide(color: Colors.amber.shade700),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 10,
                            ),
                          ),
                          onPressed: _openAppDetailsSettings,
                          icon: const Icon(Icons.settings_applications, size: 18),
                          label: const Text(
                            'О приложении',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.amber.shade900,
                            side: BorderSide(color: Colors.amber.shade700),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 10,
                            ),
                          ),
                          onPressed: _openLauncherSettings,
                          icon: const Icon(Icons.home_rounded, size: 18),
                          label: const Text(
                            'Рабочий стол',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildManualStepRow({
    required String number,
    required String title,
    required String description,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 20,
          height: 20,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.amber.shade800,
            shape: BoxShape.circle,
          ),
          child: Text(
            number,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                description,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: Colors.black87,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPermCard({
    required bool granted,
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      color: const Color(0xFFF5F7FA),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ListTile(
        leading: Icon(
          granted ? Icons.check_circle : icon,
          color: granted ? Colors.green : color,
          size: 28,
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
        ),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
        trailing: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor:
                granted ? Colors.green.shade50 : Colors.blue.shade700,
            foregroundColor: granted ? Colors.green.shade700 : Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
          ),
          onPressed: onTap,
          child: Text(granted ? 'Готово' : 'Включить'),
        ),
      ),
    );
  }
}
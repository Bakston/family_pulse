import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/services/app_log_service.dart';

class ChildParentOptionsSheet extends StatefulWidget {
  final String childName;
  final bool initialIsDefaultLauncher;
  final bool initialBypassActive;
  final Future<bool> Function() onRefreshDefaultLauncher;
  final Future<void> Function() onRequestDefaultLauncher;
  final Future<void> Function() onOpenPermissions;
  final Future<void> Function() onEnable5MinBypass;
  final Future<void> Function() onCheckUpdates;
  final Future<void> Function() onUnlinkChild;
  final VoidCallback? onBypassStateChanged;

  const ChildParentOptionsSheet({
    super.key,
    required this.childName,
    required this.initialIsDefaultLauncher,
    required this.initialBypassActive,
    required this.onRefreshDefaultLauncher,
    required this.onRequestDefaultLauncher,
    required this.onOpenPermissions,
    required this.onEnable5MinBypass,
    required this.onCheckUpdates,
    required this.onUnlinkChild,
    this.onBypassStateChanged,
  });

  static Future<void> show({
    required BuildContext context,
    required String childName,
    required bool initialIsDefaultLauncher,
    required bool initialBypassActive,
    required Future<bool> Function() onRefreshDefaultLauncher,
    required Future<void> Function() onRequestDefaultLauncher,
    required Future<void> Function() onOpenPermissions,
    required Future<void> Function() onEnable5MinBypass,
    required Future<void> Function() onCheckUpdates,
    required Future<void> Function() onUnlinkChild,
    VoidCallback? onBypassStateChanged,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => ChildParentOptionsSheet(
        childName: childName,
        initialIsDefaultLauncher: initialIsDefaultLauncher,
        initialBypassActive: initialBypassActive,
        onRefreshDefaultLauncher: onRefreshDefaultLauncher,
        onRequestDefaultLauncher: onRequestDefaultLauncher,
        onOpenPermissions: onOpenPermissions,
        onEnable5MinBypass: onEnable5MinBypass,
        onCheckUpdates: onCheckUpdates,
        onUnlinkChild: onUnlinkChild,
        onBypassStateChanged: onBypassStateChanged,
      ),
    );
  }

  @override
  State<ChildParentOptionsSheet> createState() =>
      _ChildParentOptionsSheetState();
}

class _ChildParentOptionsSheetState extends State<ChildParentOptionsSheet> {
  late bool _isDefaultLauncher;
  late bool _bypassActive;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _isDefaultLauncher = widget.initialIsDefaultLauncher;
    _bypassActive = widget.initialBypassActive;
  }

  Future<void> _refreshLauncherStatus() async {
    final updated = await widget.onRefreshDefaultLauncher();
    if (!mounted) return;
    setState(() => _isDefaultLauncher = updated);
  }

  Future<void> _handleRequestLauncher() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      await widget.onRequestDefaultLauncher();
      await _refreshLauncherStatus();
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _handleOpenPermissions() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      await widget.onOpenPermissions();
      await _refreshLauncherStatus();
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _handleEnable5MinBypass() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      await widget.onEnable5MinBypass();
      if (!mounted) return;
      setState(() => _bypassActive = true);
      widget.onBypassStateChanged?.call();

      Future.delayed(const Duration(minutes: 5), () {
        if (!mounted) return;
        setState(() => _bypassActive = false);
        widget.onBypassStateChanged?.call();
      });
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _handleCheckUpdates() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      await widget.onCheckUpdates();
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _handleOpenLogs() {
    if (_isBusy) return;
    AppLogService.showLogsBottomSheet(context);
  }

  Future<void> _handleUnlink() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      Navigator.pop(context);
      await widget.onUnlinkChild();
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final logCount = AppLogService.entries.length;

    return PopScope(
      canPop: false,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Text(
                'Настройки устройства ребёнка',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              ListTile(
                dense: true,
                enabled: !_isBusy,
                leading: const Icon(Icons.home_filled, color: Colors.deepPurple),
                title: const Text(
                  'Рабочий экран по умолчанию',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  _isDefaultLauncher
                      ? 'Сейчас активен лаунчер'
                      : 'Выберите лаунчер по умолчанию в настройках',
                ),
                onTap: _handleRequestLauncher,
              ),
              ListTile(
                dense: true,
                enabled: !_isBusy,
                leading: const Icon(Icons.verified_user, color: Colors.blue),
                title: const Text(
                  'Проверить системные разрешения',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: _handleOpenPermissions,
              ),
              ListTile(
                dense: true,
                enabled: !_isBusy,
                leading: const Icon(Icons.lock_open, color: Colors.orange),
                title: const Text(
                  'Разблокировать настройки на 5 минут',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  _bypassActive
                      ? 'Доступ к настройкам открыт на 5 минут'
                      : 'Нажмите для активации режима обхода',
                ),
                onTap: _handleEnable5MinBypass,
              ),
              ListTile(
                dense: true,
                enabled: !_isBusy,
                leading: const Icon(Icons.system_update, color: Colors.green),
                title: const Text(
                  'Проверить обновления приложения',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: _handleCheckUpdates,
              ),
              ListTile(
                dense: true,
                enabled: !_isBusy,
                leading: const Icon(Icons.bug_report_rounded, color: Colors.indigo),
                title: const Text(
                  'Системные логи',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  logCount > 0
                      ? 'Записей: $logCount • Нажмите для просмотра'
                      : 'Журнал событий и ошибок',
                ),
                onTap: _handleOpenLogs,
              ),
              ListTile(
                dense: true,
                enabled: !_isBusy,
                leading: const Icon(Icons.link_off, color: Colors.red),
                title: const Text(
                  'Отвязать устройство ребёнка',
                  style: TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: _handleUnlink,
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isBusy ? null : () => Navigator.pop(context),
                  child: const Text('Закрыть'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
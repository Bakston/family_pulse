import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_theme.dart';
import '../../core/services/app_log_service.dart';
import '../../core/services/privacy_consent_service.dart';
import '../widgets/soft_surface.dart';

class PrivacyConsentUi {
  PrivacyConsentUi._();

  static Future<void> openPolicyUrl(
    BuildContext context,
    String url,
  ) async {
    final targetUrl = url.trim().isNotEmpty
        ? url.trim()
        : PrivacyConsentService.defaultPolicyUrl;
    final uri = Uri.tryParse(targetUrl);
    if (uri == null) return;

    try {
      final launched =
          await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Не удалось открыть ссылку на политику конфиденциальности',
            ),
          ),
        );
      }
    } catch (e, st) {
      AppLogService.error('PRIVACY_URL', 'Ошибка открытия ссылки: $e', st);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ошибка при открытии политики в браузере'),
          ),
        );
      }
    }
  }

  /// Обязательный экран согласия (при первом входе или смене версии на GitHub).
  /// Возвращает true, если пользователь принял актуальную версию.
  static Future<bool> showMandatoryConsentDialog(
    BuildContext context,
    PrivacyConsentStatus status, {
    String uid = '',
  }) async {
    final bool isVersionUpdate = status.acceptedVersion != null &&
        status.acceptedVersion!.isNotEmpty &&
        status.acceptedVersion != status.activePolicy.version;

    final soft = AppTheme.softOf(context);

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        bool isChecked = false;
        bool isSaving = false;

        return StatefulBuilder(
          builder: (stateContext, setDialogState) {
            return PopScope(
              canPop: false,
              child: AlertDialog(
                backgroundColor: soft.background,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                  side: BorderSide(
                    color: soft.shadowDark.withValues(
                      alpha: soft.isDark ? 0.5 : 0.25,
                    ),
                  ),
                ),
                title: Row(
                  children: [
                    SoftSurface(
                      radius: 14,
                      padding: const EdgeInsets.all(8),
                      child: Icon(
                        Icons.privacy_tip_rounded,
                        color: soft.accent,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        isVersionUpdate
                            ? 'Обновилась политика'
                            : 'Политика конфиденциальности',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: soft.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        isVersionUpdate
                            ? 'Документ был обновлён. Для продолжения работы в приложении необходимо ознакомиться с актуальной редакцией и подтвердить согласие.'
                            : 'Для работы с Family Pulse необходимо ознакомиться с политикой конфиденциальности и принять её условия.',
                        style: TextStyle(
                          fontSize: 13.5,
                          color: soft.textPrimary,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 12),
                      SoftInsetBox(
                        radius: 16,
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Версия: ${status.activePolicy.version}'
                              '${status.activePolicy.updatedAt.isNotEmpty ? ' • от ${status.activePolicy.updatedAt}' : ''}',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: soft.textPrimary,
                              ),
                            ),
                            if (isVersionUpdate) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Ранее принятая версия: ${status.acceptedVersion}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: soft.textSecondary,
                                ),
                              ),
                            ],
                            if (status.activePolicy.summary.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                status.activePolicy.summary,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: soft.textPrimary,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      SoftButton(
                        radius: 16,
                        onPressed: () => unawaited(
                          openPolicyUrl(
                            stateContext,
                            status.activePolicy.policyUrl,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.open_in_new_rounded,
                              size: 18,
                              color: soft.accent,
                            ),
                            const SizedBox(width: 8),
                            const Flexible(
                              child: Text('Открыть политику конфиденциальности'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      SoftSurface(
                        radius: 16,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        child: CheckboxListTile(
                          value: isChecked,
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          activeColor: soft.accent,
                          onChanged: isSaving
                              ? null
                              : (val) => setDialogState(
                                    () => isChecked = val ?? false,
                                  ),
                          title: Text(
                            'Я ознакомился с политикой конфиденциальности и принимаю её условия',
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.3,
                              color: soft.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  SoftButton(
                    filled: true,
                    radius: 18,
                    onPressed: (!isChecked || isSaving)
                        ? null
                        : () async {
                            setDialogState(() => isSaving = true);
                            await PrivacyConsentService.acceptPolicyVersion(
                              status.activePolicy.version,
                              uid: uid,
                              policyUrl: status.activePolicy.policyUrl,
                            );
                            if (dialogContext.mounted) {
                              Navigator.of(dialogContext).pop(true);
                            }
                          },
                    child: Center(
                      child: isSaving
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: soft.onAccent,
                              ),
                            )
                          : const Text('Принять и продолжить'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    return result == true;
  }

  /// Просмотрщик политики из настроек (шестерёнка) с отображением версии и статуса согласия.
  static Future<void> showPolicyViewerSheet(
    BuildContext context, {
    String uid = '',
  }) async {
    final cachedStatus = await PrivacyConsentService.getCachedConsentStatus();
    if (!context.mounted) return;

    final soft = AppTheme.softOf(context);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: soft.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) {
        return _PolicyViewerSheetBody(
          initialStatus: cachedStatus,
          uid: uid,
        );
      },
    );
  }

  static String _formatAcceptedAt(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    final dt = DateTime.tryParse(iso);
    if (dt == null) return '';
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$d.$m.${dt.year} в $hh:$mm';
  }
}

class _PolicyViewerSheetBody extends StatefulWidget {
  final PrivacyConsentStatus initialStatus;
  final String uid;

  const _PolicyViewerSheetBody({
    required this.initialStatus,
    required this.uid,
  });

  @override
  State<_PolicyViewerSheetBody> createState() => _PolicyViewerSheetBodyState();
}

class _PolicyViewerSheetBodyState extends State<_PolicyViewerSheetBody> {
  late PrivacyConsentStatus _currentStatus;
  bool _isCheckingRemote = true;

  @override
  void initState() {
    super.initState();
    _currentStatus = widget.initialStatus;
    unawaited(_refreshStatus());
  }

  Future<void> _refreshStatus() async {
    final fresh = await PrivacyConsentService.checkConsentStatus(
      uid: widget.uid,
    );
    if (!mounted) return;
    setState(() {
      _currentStatus = fresh;
      _isCheckingRemote = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);
    final policy = _currentStatus.activePolicy;
    final acceptedVer = _currentStatus.acceptedVersion;
    final isUpToDate = acceptedVer != null &&
        acceptedVer.isNotEmpty &&
        acceptedVer == policy.version;

    final formattedDate =
        PrivacyConsentUi._formatAcceptedAt(_currentStatus.acceptedAtIso);
    final versionDateLabel =
        formattedDate.isNotEmpty ? formattedDate : policy.updatedAt;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: soft.textSecondary.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                SoftSurface(
                  radius: 14,
                  padding: const EdgeInsets.all(10),
                  child: Icon(
                    Icons.privacy_tip_rounded,
                    color: soft.accent,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Политика конфиденциальности',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: soft.textPrimary,
                    ),
                  ),
                ),
                if (_isCheckingRemote)
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: soft.accent,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            SoftInsetBox(
              radius: 18,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Актуальная версия: ${policy.version}'
                    '${versionDateLabel.isNotEmpty ? ' ($versionDateLabel)' : ''}',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                      color: soft.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isUpToDate
                        ? 'Согласие подписано'
                        : 'Требуется подтверждение актуальной версии',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: isUpToDate
                          ? AppTheme.successColor
                          : AppTheme.warningColor,
                    ),
                  ),
                  if (policy.summary.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      policy.summary,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: soft.textSecondary,
                        height: 1.35,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            SoftButton(
              filled: true,
              radius: 18,
              onPressed: () {
                Navigator.pop(context);
                unawaited(
                  PrivacyConsentUi.openPolicyUrl(context, policy.policyUrl),
                );
              },
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.open_in_new_rounded, size: 19),
                  SizedBox(width: 8),
                  Text('Ознакомиться'),
                ],
              ),
            ),
            if (!isUpToDate) ...[
              const SizedBox(height: 10),
              SoftButton(
                radius: 18,
                onPressed: () {
                  final statusSnapshot = _currentStatus;
                  Navigator.pop(context);
                  unawaited(
                    PrivacyConsentUi.showMandatoryConsentDialog(
                      context,
                      statusSnapshot,
                      uid: widget.uid,
                    ),
                  );
                },
                child: const Center(child: Text('Подписать актуальную версию')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_theme.dart';
import '../../core/services/app_log_service.dart';
import '../../core/services/privacy_consent_service.dart';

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

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary =
        isDark ? AppTheme.darkTextPrimary : AppTheme.parentTextPrimary;
    final textSecondary =
        isDark ? AppTheme.darkTextSecondary : AppTheme.parentTextSecondary;
    final cardSurface =
        isDark ? AppTheme.darkSurfaceElevated : AppTheme.parentBackground;
    final borderColor =
        isDark ? AppTheme.darkButtonBorder : AppTheme.lightButtonBorder;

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
                backgroundColor: theme.colorScheme.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(color: borderColor),
                ),
                title: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: primary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.privacy_tip_rounded,
                        color: primary,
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
                          fontWeight: FontWeight.bold,
                          color: textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isVersionUpdate
                            ? 'Документ был обновлён. Для продолжения работы в приложении необходимо ознакомиться с актуальной редакцией и подтвердить согласие.'
                            : 'Для работы с Family Pulse необходимо ознакомиться с политикой конфиденциальности и принять её условия.',
                        style: TextStyle(
                          fontSize: 13.5,
                          color: textPrimary,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: cardSurface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Версия: ${status.activePolicy.version}'
                              '${status.activePolicy.updatedAt.isNotEmpty ? ' • от ${status.activePolicy.updatedAt}' : ''}',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: textPrimary,
                              ),
                            ),
                            if (isVersionUpdate) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Ранее принятая версия: ${status.acceptedVersion}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: textSecondary,
                                ),
                              ),
                            ],
                            if (status.activePolicy.summary.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                status.activePolicy.summary,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: textPrimary,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => openPolicyUrl(
                            stateContext,
                            status.activePolicy.policyUrl,
                          ),
                          icon: const Icon(Icons.open_in_new_rounded, size: 18),
                          label: const Text('Открыть политику конфиденциальности'),
                        ),
                      ),
                      const SizedBox(height: 8),
                      CheckboxListTile(
                        value: isChecked,
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        activeColor: primary,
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
                            color: textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: const RoundedRectangleBorder(
                          borderRadius: AppTheme.pillRadius,
                        ),
                      ),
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
                      child: isSaving
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: theme.colorScheme.onPrimary,
                              ),
                            )
                          : const Text(
                              'Принять и продолжить',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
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

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary =
        isDark ? AppTheme.darkTextPrimary : AppTheme.parentTextPrimary;
    final textSecondary =
        isDark ? AppTheme.darkTextSecondary : AppTheme.parentTextSecondary;
    final cardSurface =
        isDark ? AppTheme.darkSurfaceElevated : AppTheme.parentBackground;
    final borderColor =
        isDark ? AppTheme.darkButtonBorder : AppTheme.lightButtonBorder;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        PrivacyConsentStatus currentStatus = cachedStatus;
        bool isCheckingRemote = true;
        bool didStartCheck = false;

        return StatefulBuilder(
          builder: (modalContext, setSheetState) {
            if (!didStartCheck) {
              didStartCheck = true;
              Future.microtask(() async {
                final fresh = await PrivacyConsentService.checkConsentStatus(
                  uid: uid,
                );
                if (!modalContext.mounted) return;
                setSheetState(() {
                  currentStatus = fresh;
                  isCheckingRemote = false;
                });
              });
            }

            final policy = currentStatus.activePolicy;
            final acceptedVer = currentStatus.acceptedVersion;
            final isUpToDate = acceptedVer != null &&
                acceptedVer.isNotEmpty &&
                acceptedVer == policy.version;

            String formattedDate = '';
            if (currentStatus.acceptedAtIso != null &&
                currentStatus.acceptedAtIso!.isNotEmpty) {
              final dt = DateTime.tryParse(currentStatus.acceptedAtIso!);
              if (dt != null) {
                final d = dt.day.toString().padLeft(2, '0');
                final m = dt.month.toString().padLeft(2, '0');
                final hh = dt.hour.toString().padLeft(2, '0');
                final mm = dt.minute.toString().padLeft(2, '0');
                formattedDate = '$d.$m.${dt.year} в $hh:$mm';
              }
            }

            final versionDateLabel =
                formattedDate.isNotEmpty ? formattedDate : policy.updatedAt;

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: theme.dividerColor,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: primary.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.privacy_tip_rounded,
                            color: primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Политика конфиденциальности',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: textPrimary,
                            ),
                          ),
                        ),
                        if (isCheckingRemote)
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: primary,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: cardSurface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Актуальная версия: ${policy.version}'
                            '${versionDateLabel.isNotEmpty ? ' ($versionDateLabel)' : ''}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                              color: textPrimary,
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
                                color: textSecondary,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            vertical: 13,
                            horizontal: 14,
                          ),
                          shape: const RoundedRectangleBorder(
                            borderRadius: AppTheme.pillRadius,
                          ),
                        ),
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          openPolicyUrl(context, policy.policyUrl);
                        },
                        icon: const Icon(Icons.open_in_new_rounded, size: 19),
                        label: const Flexible(
                          child: Text(
                            'Ознакомиться',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (!isUpToDate) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            shape: const RoundedRectangleBorder(
                              borderRadius: AppTheme.pillRadius,
                            ),
                          ),
                          onPressed: () {
                            Navigator.pop(sheetContext);
                            showMandatoryConsentDialog(
                              context,
                              currentStatus,
                              uid: uid,
                            );
                          },
                          child: const Text('Подписать актуальную версию'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
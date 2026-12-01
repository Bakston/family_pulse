import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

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
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                title: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.teal.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.privacy_tip_rounded,
                        color: Colors.teal.shade700,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        isVersionUpdate
                            ? 'Обновилась политика'
                            : 'Политика конфиденциальности',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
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
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: Colors.black87,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5F7FA),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Версия: ${status.activePolicy.version}'
                              '${status.activePolicy.updatedAt.isNotEmpty ? ' • от ${status.activePolicy.updatedAt}' : ''}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                            if (isVersionUpdate) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Ранее принятая версия: ${status.acceptedVersion}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                            ],
                            if (status.activePolicy.summary.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                status.activePolicy.summary,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: Colors.black87,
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
                        activeColor: Colors.teal.shade700,
                        onChanged: isSaving
                            ? null
                            : (val) => setDialogState(
                                  () => isChecked = val ?? false,
                                ),
                        title: const Text(
                          'Я ознакомился с политикой конфиденциальности и принимаю её условия',
                          style: TextStyle(fontSize: 12.5, height: 1.3),
                        ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.teal.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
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
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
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

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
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
                          color: Colors.grey.shade300,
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
                            color: Colors.teal.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.privacy_tip_rounded,
                            color: Colors.teal.shade700,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'Политика конфиденциальности',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        if (isCheckingRemote)
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF5F7FA),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Актуальная версия: ${policy.version}'
                            '${policy.updatedAt.isNotEmpty ? ' (${policy.updatedAt})' : ''}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            isUpToDate
                                ? 'Согласие подписано: версия $acceptedVer'
                                    '${formattedDate.isNotEmpty ? ' • $formattedDate' : ''}'
                                : 'Требуется подтверждение актуальной версии',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: isUpToDate
                                  ? Colors.teal.shade700
                                  : Colors.orange.shade800,
                            ),
                          ),
                          if (policy.summary.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              policy.summary,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: Colors.black87,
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
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.teal.shade700,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            vertical: 13,
                            horizontal: 14,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          openPolicyUrl(context, policy.policyUrl);
                        },
                        icon: const Icon(Icons.open_in_new_rounded, size: 19),
                        label: const Flexible(
                          child: Text(
                            'Открыть политику конфиденциальности',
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
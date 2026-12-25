import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/services/privacy_consent_service.dart';
import 'soft_action_button.dart';
import 'soft_surface.dart';

class PrivacyPolicySheet extends StatelessWidget {
  final PrivacyConsentStatus? consentStatus;
  final Future<void> Function(String url)? onOpenPolicyUrl;
  final VoidCallback? onOpenFullPolicy;

  const PrivacyPolicySheet({
    super.key,
    this.consentStatus,
    this.onOpenPolicyUrl,
    this.onOpenFullPolicy,
  });

  static Future<void> show(
    BuildContext context, {
    PrivacyConsentStatus? consentStatus,
    Future<void> Function(String url)? onOpenPolicyUrl,
    VoidCallback? onOpenFullPolicy,
  }) {
    final soft = AppTheme.softOf(context);
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: soft.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => PrivacyPolicySheet(
        consentStatus: consentStatus,
        onOpenPolicyUrl: onOpenPolicyUrl,
        onOpenFullPolicy: onOpenFullPolicy,
      ),
    );
  }

  static String? _formatAcceptedDate(String? iso) {
    if (iso == null || iso.trim().isEmpty) return null;
    final dt = DateTime.tryParse(iso.trim())?.toLocal();
    if (dt == null) return null;
    final dd = dt.day.toString().padLeft(2, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$dd.$mm.${dt.year} в $hh:$min';
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);
    final mediaQuery = MediaQuery.of(context);

    final policy = consentStatus?.activePolicy;
    final version = (policy?.version.isNotEmpty ?? false)
        ? policy!.version
        : '1.0.0';
    final updatedAt = policy?.updatedAt.trim() ?? '';
    final summary = (policy?.summary.isNotEmpty ?? false)
        ? policy!.summary
        : 'Уточнены разделы об обработке геолокации, истории перемещений и хранении данных.';
    final policyUrl = (policy?.policyUrl.isNotEmpty ?? false)
        ? policy!.policyUrl
        : PrivacyConsentService.defaultPolicyUrl;

    final isAccepted =
        consentStatus != null && !consentStatus!.isConsentRequired;
    final statusText = consentStatus == null
        ? 'Статус уточняется'
        : (isAccepted ? 'Согласие подписано' : 'Требуется подтверждение');
    final statusColor = consentStatus == null
        ? soft.textSecondary
        : (isAccepted ? AppTheme.successColor : AppTheme.warningColor);
    final acceptedDateText = _formatAcceptedDate(consentStatus?.acceptedAtIso);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          mediaQuery.padding.bottom + 22,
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
                    Icons.privacy_tip_rounded,
                    color: soft.accent,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Политика конфиденциальности',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: soft.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SoftSurface(
              radius: 18,
              shadowStrength: 1.0,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    updatedAt.isNotEmpty
                        ? 'Актуальная версия: $version ($updatedAt)'
                        : 'Актуальная версия: $version',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: soft.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    acceptedDateText != null
                        ? '$statusText • $acceptedDateText'
                        : statusText,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: statusColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    summary,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: soft.textSecondary,
                    ),
                  ),
                  if (consentStatus?.isOfflineFallback == true) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Показаны кэшированные данные без проверки сети',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: soft.textSecondary.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            SoftActionButton(
              variant: SoftActionButtonVariant.secondary,
              onPressed: () {
                Navigator.pop(context);
                if (onOpenPolicyUrl != null) {
                  unawaited(onOpenPolicyUrl!(policyUrl));
                } else {
                  onOpenFullPolicy?.call();
                }
              },
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.open_in_new_rounded, size: 18),
                  SizedBox(width: 8),
                  Text('Ознакомиться'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/services/exchange_service.dart';
import '../../features/widgets/soft_action_button.dart';
import '../../features/widgets/soft_form.dart';
import '../../features/widgets/soft_surface.dart';

/// Шторка плитки «Компаньон»: балансы, курс обмена и запросы ребёнка.
Future<void> showParentExchangeSheet(
  BuildContext context, {
  required String childId,
  required String childName,
  required String? companionLabel,
  required int stars,
  required int sparkBalance,
  required int sparksPerStar,
  required bool exchangeEnabled,
  required Map<dynamic, dynamic> rawRequests,
}) {
  final pending = <MapEntry<String, Map<dynamic, dynamic>>>[];
  rawRequests.forEach((key, val) {
    if (val is Map) {
      final map = Map<dynamic, dynamic>.from(val);
      if ((map['status']?.toString() ?? 'pending') == 'pending') {
        pending.add(MapEntry(key.toString(), map));
      }
    }
  });

  return showSoftSheet<void>(
    context,
    _ExchangeSheet(
      childId: childId,
      childName: childName,
      companionLabel: companionLabel,
      stars: stars,
      sparkBalance: sparkBalance,
      sparksPerStar: sparksPerStar,
      exchangeEnabled: exchangeEnabled,
      pending: pending,
      messenger: ScaffoldMessenger.of(context),
    ),
  );
}

class _ExchangeSheet extends StatefulWidget {
  final String childId;
  final String childName;
  final String? companionLabel;
  final int stars;
  final int sparkBalance;
  final int sparksPerStar;
  final bool exchangeEnabled;
  final List<MapEntry<String, Map<dynamic, dynamic>>> pending;
  final ScaffoldMessengerState messenger;

  const _ExchangeSheet({
    required this.childId,
    required this.childName,
    required this.companionLabel,
    required this.stars,
    required this.sparkBalance,
    required this.sparksPerStar,
    required this.exchangeEnabled,
    required this.pending,
    required this.messenger,
  });

  @override
  State<_ExchangeSheet> createState() => _ExchangeSheetState();
}

class _ExchangeSheetState extends State<_ExchangeSheet> {
  late final TextEditingController _rate =
      TextEditingController(text: '${widget.sparksPerStar}');
  late bool _enabled = widget.exchangeEnabled;
  bool _busy = false;
  String? _rateError;

  @override
  void dispose() {
    _rate.dispose();
    super.dispose();
  }

  void _show(String message) {
    if (widget.messenger.mounted) {
      widget.messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _saveRate() async {
    final rate = int.tryParse(_rate.text.trim());
    if (rate == null || rate <= 0) {
      setState(() => _rateError = 'Укажите целое число больше нуля');
      return;
    }
    setState(() {
      _busy = true;
      _rateError = null;
    });
    try {
      await ExchangeService.saveSettings(
        widget.childId,
        sparksPerStar: rate,
        enabled: _enabled,
      );
      if (mounted) Navigator.pop(context);
      _show('Настройки обмена сохранены');
    } catch (e) {
      if (mounted) setState(() => _busy = false);
      _show('Не сохранено: $e');
    }
  }

  Future<void> _resolve(
    MapEntry<String, Map<dynamic, dynamic>> entry, {
    required bool approve,
    required int stars,
    required int sparks,
  }) async {
    setState(() => _busy = true);
    String message;
    try {
      if (approve) {
        final error = await ExchangeService.approve(
          widget.childId,
          entry.key,
          stars: stars,
          sparks: sparks,
        );
        message = error ?? 'Обмен выполнен';
      } else {
        final done = await ExchangeService.reject(widget.childId, entry.key);
        message = done ? 'Запрос отклонён' : 'Запрос уже обработан';
      }
    } catch (e) {
      message = 'Не получилось: $e';
    }
    if (mounted) Navigator.pop(context);
    _show(message);
  }

  Widget _balance(IconData icon, Color color, String label, int value) {
    final soft = AppTheme.softOf(context);
    return Expanded(
      child: SoftSurface(
        radius: 18,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Icon(icon, color: color, size: 26),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$value',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: soft.textPrimary,
                    ),
                  ),
                  Text(
                    label,
                    style: TextStyle(fontSize: 12, color: soft.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);
    final rate = int.tryParse(_rate.text.trim()) ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SoftSheetTitle(
          'Компаньон • ${widget.childName}',
          subtitle: widget.companionLabel ?? 'Ещё не выбран',
        ),
        Row(
          children: [
            _balance(
              Icons.star_rounded,
              AppTheme.warningColor,
              'Звёзды',
              widget.stars,
            ),
            const SizedBox(width: 12),
            _balance(
              Icons.auto_awesome_rounded,
              soft.accent,
              'Искры',
              widget.sparkBalance,
            ),
          ],
        ),
        const SoftLabel('Запросы на обмен'),
        if (widget.pending.isEmpty)
          Text(
            'Нет запросов, ожидающих подтверждения',
            style: TextStyle(fontSize: 13, color: soft.textSecondary),
          ),
        ...widget.pending.map((entry) {
          final stars = int.tryParse(
                entry.value['starsRequested']?.toString() ?? '0',
              ) ??
              0;
          final sparks = int.tryParse(
                entry.value['sparksExpected']?.toString() ?? '0',
              ) ??
              0;

          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SoftSurface(
              radius: 18,
              borderColor: AppTheme.warningColor,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '$stars ★ → ${ExchangeService.sparks(sparks)}',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: soft.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: SoftActionButton(
                          variant: SoftActionButtonVariant.primary,
                          onPressed: _busy
                              ? null
                              : () => _resolve(
                                    entry,
                                    approve: true,
                                    stars: stars,
                                    sparks: sparks,
                                  ),
                          child: const Text('Одобрить'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SoftActionButton(
                          onPressed: _busy
                              ? null
                              : () => _resolve(
                                    entry,
                                    approve: false,
                                    stars: stars,
                                    sparks: sparks,
                                  ),
                          child: const Text('Отклонить'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
        const SoftLabel('Настройки обмена'),
        SoftSwitchRow(
          title: 'Разрешить запросы на обмен',
          subtitle: 'Ребёнок просит, вы подтверждаете',
          value: _enabled,
          onChanged: (v) => setState(() => _enabled = v),
        ),
        const SoftLabel('Сколько искр давать за 1 звезду'),
        SoftField(
          controller: _rate,
          hint: '2',
          keyboardType: TextInputType.number,
          onChanged: (_) => setState(() => _rateError = null),
        ),
        const SizedBox(height: 6),
        Text(
          _rateError ??
              'Пример: 10 ★ → ${ExchangeService.sparks(rate > 0 ? rate * 10 : 0)}',
          style: TextStyle(
            fontSize: 12,
            color: _rateError != null
                ? AppTheme.errorColor
                : soft.textSecondary,
          ),
        ),
        const SizedBox(height: 20),
        SoftActionButton(
          onPressed: _busy ? null : _saveRate,
          child: const Text('Сохранить'),
        ),
      ],
    );
  }
}

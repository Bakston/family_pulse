import 'package:material_ui/material_ui.dart';
import 'package:firebase_database/firebase_database.dart';

import '../../core/app_theme.dart';
import '../../core/services/web_filter_service.dart';
import '../../features/widgets/soft_action_button.dart';
import '../../features/widgets/soft_form.dart';
import '../../features/widgets/soft_surface.dart';

/// Настройка фильтрации сайтов (DNS-VPN) — плитка «Интернет».
class ChildWebFilterView extends StatefulWidget {
  final String childId;

  const ChildWebFilterView({super.key, required this.childId});

  @override
  State<ChildWebFilterView> createState() => _ChildWebFilterViewState();
}

class _ChildWebFilterViewState extends State<ChildWebFilterView> {
  final TextEditingController _domain = TextEditingController();

  /// Поток создаётся один раз, чтобы ввод адреса не перезагружал экран.
  late final Stream<DatabaseEvent> _stream = FirebaseDatabase.instance
      .ref('children/${widget.childId}/webFilter')
      .onValue;

  @override
  void dispose() {
    _domain.dispose();
    super.dispose();
  }

  Future<void> _addDomain(String listKey) async {
    final text = _domain.text.trim();
    if (text.isEmpty) return;
    await WebFilterService.addDomain(
      childId: widget.childId,
      listType: listKey,
      rawDomain: text,
    );
    _domain.clear();
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);

    return StreamBuilder<DatabaseEvent>(
      stream: _stream,
      builder: (context, snapshot) {
        final value = snapshot.data?.snapshot.value;
        final filter = value is Map
            ? Map<dynamic, dynamic>.from(value)
            : <dynamic, dynamic>{};

        final enabled = filter['enabled'] != false;
        final mode = filter['mode']?.toString() == 'whitelist'
            ? 'whitelist'
            : 'blacklist';
        final blockAdult = filter['blockAdult'] != false;
        final listKey =
            mode == 'whitelist' ? 'allowedDomains' : 'blockedDomains';
        final domains = WebFilterService.extractDomains(filter[listKey]);

        void save({bool? on, String? newMode, bool? adult}) {
          WebFilterService.updateFilterSettings(
            childId: widget.childId,
            enabled: on ?? enabled,
            mode: newMode ?? mode,
            blockAdult: adult ?? blockAdult,
          );
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            SoftSwitchRow(
              title: 'Веб-фильтр',
              subtitle: 'Действует во всех браузерах и приложениях',
              value: enabled,
              onChanged: (v) => save(on: v),
            ),
            if (enabled) ...[
              const SizedBox(height: 14),
              SoftSwitchRow(
                title: 'Блокировать сайты 18+',
                subtitle: 'Взрослый контент, казино и безопасный поиск',
                value: blockAdult,
                onChanged: (v) => save(adult: v),
              ),
              const SoftLabel('Режим фильтрации'),
              Row(
                children: [
                  Expanded(
                    child: SoftChoice(
                      label: 'Чёрный список',
                      selected: mode == 'blacklist',
                      onTap: () => save(newMode: 'blacklist'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SoftChoice(
                      label: 'Только разрешённые',
                      horizontal: 6,
                      selected: mode == 'whitelist',
                      onTap: () => save(newMode: 'whitelist'),
                    ),
                  ),
                ],
              ),
              SoftLabel(
                mode == 'whitelist'
                    ? 'Разрешённые сайты'
                    : 'Заблокированные сайты',
              ),
              SoftField(
                controller: _domain,
                hint: mode == 'whitelist'
                    ? 'Например: uchi.ru'
                    : 'Например: tiktok.com',
                keyboardType: TextInputType.url,
              ),
              const SizedBox(height: 12),
              SoftActionButton(
                onPressed: () => _addDomain(listKey),
                child: const Text('Добавить сайт'),
              ),
              const SizedBox(height: 16),
              if (domains.isEmpty)
                Text(
                  mode == 'whitelist'
                      ? 'Список пуст. Все остальные сайты будут заблокированы, добавьте нужные.'
                      : 'Своих сайтов в списке пока нет.',
                  style: TextStyle(fontSize: 12, color: soft.textSecondary),
                ),
              for (final domain in domains)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SoftSurface(
                    radius: 16,
                    padding: const EdgeInsets.fromLTRB(16, 2, 4, 2),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            domain,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: soft.textPrimary,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Убрать из списка',
                          icon: Icon(
                            Icons.close_rounded,
                            size: 19,
                            color: soft.textSecondary,
                          ),
                          onPressed: () => WebFilterService.removeDomain(
                            childId: widget.childId,
                            listType: listKey,
                            domain: domain,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}

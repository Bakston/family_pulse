import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/models/child_companion.dart';
import '../../core/services/companion_service.dart';
import 'companion_home_widget.dart';

class CompanionOnboardingSheet extends StatefulWidget {
  final String childId;
  final String childName;
  final String childGender;
  final DateTime? initialBirthDate;

  const CompanionOnboardingSheet({
    super.key,
    required this.childId,
    required this.childName,
    this.childGender = 'boy',
    this.initialBirthDate,
  });

  static Future<bool> show({
    required BuildContext context,
    required String childId,
    required String childName,
    String childGender = 'boy',
    DateTime? initialBirthDate,
  }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => CompanionOnboardingSheet(
        childId: childId,
        childName: childName,
        childGender: childGender,
        initialBirthDate: initialBirthDate,
      ),
    );
    return result == true;
  }

  @override
  State<CompanionOnboardingSheet> createState() =>
      _CompanionOnboardingSheetState();
}

class _CompanionOnboardingSheetState extends State<CompanionOnboardingSheet> {
  final TextEditingController _nameController = TextEditingController();
  DateTime? _birthDate;
  bool _isLoadingBirthDate = true;
  bool _isSaving = false;
  bool _nameEditedManually = false;

  @override
  void initState() {
    super.initState();
    _birthDate = widget.initialBirthDate;
    if (_birthDate != null) {
      _isLoadingBirthDate = false;
      _applyDefaultNameForSign(ZodiacSign.fromBirthDate(_birthDate!));
    } else {
      _loadBirthDateFromProfile();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _loadBirthDateFromProfile() async {
    final resolved = await CompanionService.resolveChildBirthDate(widget.childId);
    if (!mounted) return;
    setState(() {
      _birthDate = resolved;
      _isLoadingBirthDate = false;
    });
    if (resolved != null) {
      _applyDefaultNameForSign(ZodiacSign.fromBirthDate(resolved));
    }
  }

  void _applyDefaultNameForSign(ZodiacSign sign) {
    if (_nameEditedManually) return;
    _nameController.text = sign.title;
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final initial = _birthDate ?? DateTime(now.year - 10, 6, 15);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 20, 1, 1),
      lastDate: now,
      helpText: 'Дата рождения ребёнка',
      confirmText: 'Выбрать',
      cancelText: 'Отмена',
    );
    if (picked == null || !mounted) return;

    final sign = ZodiacSign.fromBirthDate(picked);
    setState(() {
      _birthDate = picked;
      _applyDefaultNameForSign(sign);
    });
  }

  Future<void> _handleCreate() async {
    if (_isSaving || _birthDate == null) return;
    setState(() => _isSaving = true);

    final sign = ZodiacSign.fromBirthDate(_birthDate!);
    final rawName = _nameController.text.trim();
    final finalName = rawName.isNotEmpty ? rawName : sign.title;

    final created = await CompanionService.createCompanion(
      childId: widget.childId,
      birthDate: _birthDate!,
      name: finalName,
    );

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (created) {
      Navigator.pop(context, true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Не удалось создать компаньона. Проверьте сеть.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  String _formatRuDate(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year.toString().padLeft(4, '0');
    return '$d.$m.$y';
  }

  Color _elementAccentColor(ZodiacElement element) {
    switch (element) {
      case ZodiacElement.fire:
        return const Color(0xFFFF6B3D);
      case ZodiacElement.earth:
        return const Color(0xFF2E9E6B);
      case ZodiacElement.air:
        return const Color(0xFF3A8DFF);
      case ZodiacElement.water:
        return const Color(0xFF26A69A);
    }
  }

  IconData _elementIcon(ZodiacElement element) {
    switch (element) {
      case ZodiacElement.fire:
        return Icons.local_fire_department_rounded;
      case ZodiacElement.earth:
        return Icons.terrain_rounded;
      case ZodiacElement.air:
        return Icons.air_rounded;
      case ZodiacElement.water:
        return Icons.water_drop_rounded;
    }
  }

  Widget _buildSignPreviewSprite(ZodiacSign sign, Color accentColor) {
    final assetPath = CompanionHomeWidget.spriteAssetPath(
      sign,
      gender: widget.childGender,
    );

    return Container(
      width: 76,
      height: 76,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: accentColor.withValues(alpha: 0.4),
          width: 1.2,
        ),
      ),
      alignment: Alignment.center,
      child: Image.asset(
        assetPath,
        fit: BoxFit.contain,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => Icon(
          _elementIcon(sign.element),
          size: 38,
          color: accentColor,
        ),
      ),
    );
  }

  List<String> _nameSuggestions(ZodiacSign sign) {
    switch (sign.element) {
      case ZodiacElement.fire:
        return [sign.title, 'Искра', 'Феникс', 'Солярис'];
      case ZodiacElement.earth:
        return [sign.title, 'Терра', 'Гранит', 'Росток'];
      case ZodiacElement.air:
        return [sign.title, 'Зефир', 'Скай', 'Эхо'];
      case ZodiacElement.water:
        return [sign.title, 'Аква', 'Капля', 'Шторм'];
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final sign =
        _birthDate != null ? ZodiacSign.fromBirthDate(_birthDate!) : null;
    final accentColor = sign != null
        ? _elementAccentColor(sign.element)
        : const Color(0xFF4A7DFF);

    return Container(
      padding: EdgeInsets.fromLTRB(20, 14, 20, bottomInset + 20),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: _isLoadingBirthDate
            ? const SizedBox(
                height: 220,
                child: Center(child: CircularProgressIndicator()),
              )
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 14),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Твой звёздный компаньон',
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: _isSaving
                              ? null
                              : () => Navigator.pop(context, false),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Знак зодиака определяется по дате рождения и растёт вместе с твоими успехами.',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 13,
                        color: Colors.black54,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Шаг 1: Дата рождения (если не заполнена в профиле или если нужно указать)
                    if (widget.initialBirthDate == null) ...[
                      InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: _pickBirthDate,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF4F6FA),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: _birthDate == null
                                  ? Colors.blue.shade300
                                  : Colors.grey.shade300,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.cake_rounded,
                                color: accentColor,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Дата рождения',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.black54,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _birthDate != null
                                          ? _formatRuDate(_birthDate!)
                                          : 'Нажмите, чтобы указать дату',
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.black87,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.edit_calendar_rounded,
                                color: Colors.black45,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Карточка вычисленного знака зодиака и стихии
                    if (sign != null) ...[
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              accentColor.withValues(alpha: 0.14),
                              accentColor.withValues(alpha: 0.05),
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: accentColor.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Column(
                          children: [
                            _buildSignPreviewSprite(sign, accentColor),
                            const SizedBox(height: 10),
                            Text(
                              sign.title,
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: accentColor.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                'Стихия: ${sign.element.title} • ${sign.traitHint}',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: accentColor,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            // Дорожная карта 4 стадий эволюции
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: CompanionStage.values.map((st) {
                                final isFirst = st == CompanionStage.baby;
                                return Expanded(
                                  child: Container(
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 3,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 6,
                                      horizontal: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isFirst
                                          ? accentColor
                                          : Colors.white.withValues(alpha: 0.8),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Column(
                                      children: [
                                        Text(
                                          st.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: isFirst
                                                ? Colors.white
                                                : Colors.black87,
                                          ),
                                        ),
                                        Text(
                                          'ур. ${st.minLevel}+',
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: isFirst
                                                ? Colors.white70
                                                : Colors.black45,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Имя персонажа
                      TextField(
                        controller: _nameController,
                        textCapitalization: TextCapitalization.words,
                        maxLength: 20,
                        onChanged: (_) => _nameEditedManually = true,
                        decoration: InputDecoration(
                          labelText: 'Имя компаньона',
                          counterText: '',
                          prefixIcon: Icon(
                            Icons.auto_awesome_rounded,
                            color: accentColor,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: _nameSuggestions(sign).map((suggestion) {
                          return ActionChip(
                            label: Text(
                              suggestion,
                              style: const TextStyle(fontSize: 12),
                            ),
                            onPressed: () {
                              setState(() {
                                _nameEditedManually = true;
                                _nameController.text = suggestion;
                              });
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 18),
                    ],

                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        backgroundColor: accentColor,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: (_birthDate == null || _isSaving)
                          ? null
                          : _handleCreate,
                      child: _isSaving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Пробудить компаньона',
                              style: TextStyle(
                                fontSize: 15,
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
}
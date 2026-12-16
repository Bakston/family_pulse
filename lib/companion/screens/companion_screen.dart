import 'dart:async';

import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/models/child_companion.dart';
import '../../core/models/companion_dialogue.dart';
import '../../core/services/companion_service.dart';
import '../../core/services/companion_sound_service.dart';

class CompanionScreen extends StatefulWidget {
  final String childId;

  const CompanionScreen({
    super.key,
    required this.childId,
  });

  @override
  State<CompanionScreen> createState() => _CompanionScreenState();
}

class _CompanionScreenState extends State<CompanionScreen> {
  static const int _careEnergyCost = 15;
  static const int _careXpGain = 25;
  static const int _exchangePointsStep = 10;
  static const int _energyPerPoint = 2;

  bool _isBusy = false;
  bool _soundEnabled = true;
  String? _currentDialogue;
  CompanionDialogueContext? _lastContext;

  static const List<({String id, String title, String slot})>
      _catalogItems = [
    (id: 'default', title: 'Базовый образ', slot: 'skin'),
    (id: 'starlight_skin', title: 'Звёздный облик', slot: 'skin'),
    (id: 'none', title: 'Без аксессуара', slot: 'accessory'),
    (id: 'star_crest', title: 'Знак созвездия', slot: 'accessory'),
    (id: 'guardian_badge', title: 'Знак хранителя', slot: 'accessory'),
    (id: 'base', title: 'Тихий космос', slot: 'background'),
    (id: 'nebula_bg', title: 'Туманность', slot: 'background'),
  ];

  @override
  void initState() {
    super.initState();
    CompanionSoundService.isSoundEnabled().then((value) {
      if (mounted) {
        setState(() => _soundEnabled = value);
      }
    });
  }

  Future<void> _toggleSound() async {
    final next = !_soundEnabled;
    await CompanionSoundService.setSoundEnabled(next);
    if (!mounted) return;
    setState(() => _soundEnabled = next);
  }

  void _notifyBlocked(String message) {
    unawaited(CompanionSoundService.play(CompanionSoundEffect.blocked));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _refreshDialogue(
    ChildCompanion companion, {
    CompanionDialogueContext? forcedContext,
  }) {
    final nextContext =
        forcedContext ?? CompanionDialogue.resolveContext(companion);
    setState(() {
      _lastContext = nextContext;
      _currentDialogue = CompanionDialogue.getPhrase(
        companion: companion,
        forcedContext: nextContext,
        excludePhrase: _currentDialogue,
      );
    });
  }

  void _onCharacterTap(ChildCompanion companion) {
    unawaited(CompanionSoundService.play(CompanionSoundEffect.tap));
    _refreshDialogue(
      companion,
      forcedContext: companion.isSleeping
          ? CompanionDialogueContext.sleepy
          : CompanionDialogueContext.greeting,
    );
  }

  String _resolveDisplayedDialogue(ChildCompanion companion) {
    final autoContext = CompanionDialogue.resolveContext(companion);
    if (_currentDialogue == null ||
        (_lastContext != CompanionDialogueContext.careAction &&
            _lastContext != CompanionDialogueContext.levelUp &&
            _lastContext != autoContext)) {
      _lastContext = autoContext;
      _currentDialogue = CompanionDialogue.getPhrase(
        companion: companion,
        forcedContext: autoContext,
      );
    }
    return _currentDialogue!;
  }

  Color _elementColor(ZodiacElement element, bool isDark) {
    switch (element) {
      case ZodiacElement.fire:
        return isDark ? const Color(0xFFFF8559) : const Color(0xFFD84315);
      case ZodiacElement.earth:
        return isDark ? const Color(0xFF56C596) : const Color(0xFF1E7E54);
      case ZodiacElement.air:
        return isDark ? const Color(0xFF74B0FF) : const Color(0xFF1967D2);
      case ZodiacElement.water:
        return isDark ? const Color(0xFF5CD6C9) : const Color(0xFF00796B);
    }
  }

  List<Color> _elementBackgroundGradient(ZodiacElement element, bool isDark) {
    switch (element) {
      case ZodiacElement.fire:
        return isDark
            ? const [Color(0xFF2C1510), Color(0xFF14161B)]
            : const [Color(0xFFFFEFE9), Color(0xFFF8FAFC)];
      case ZodiacElement.earth:
        return isDark
            ? const [Color(0xFF11261D), Color(0xFF14161B)]
            : const [Color(0xFFEAF7F0), Color(0xFFF8FAFC)];
      case ZodiacElement.air:
        return isDark
            ? const [Color(0xFF122136), Color(0xFF14161B)]
            : const [Color(0xFFECF4FF), Color(0xFFF8FAFC)];
      case ZodiacElement.water:
        return isDark
            ? const [Color(0xFF102629), Color(0xFF14161B)]
            : const [Color(0xFFE7F7F5), Color(0xFFF8FAFC)];
    }
  }

  String _zodiacGlyph(ZodiacSign sign) {
    switch (sign) {
      case ZodiacSign.aries:
        return '♈';
      case ZodiacSign.taurus:
        return '♉';
      case ZodiacSign.gemini:
        return '♊';
      case ZodiacSign.cancer:
        return '♋';
      case ZodiacSign.leo:
        return '♌';
      case ZodiacSign.virgo:
        return '♍';
      case ZodiacSign.libra:
        return '♎';
      case ZodiacSign.scorpio:
        return '♏';
      case ZodiacSign.sagittarius:
        return '♐';
      case ZodiacSign.capricorn:
        return '♑';
      case ZodiacSign.aquarius:
        return '♒';
      case ZodiacSign.pisces:
        return '♓';
    }
  }

  Widget _buildCompanionSprite(ZodiacSign sign, Color primaryText) {
    final glyph = _zodiacGlyph(sign);
    final assetPath = 'assets/companions/${sign.id}.png';

    return Padding(
      padding: const EdgeInsets.all(4),
      child: Image.asset(
        assetPath,
        fit: BoxFit.contain,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => Text(
          glyph,
          style: TextStyle(
            fontSize: 34,
            height: 1.0,
            color: primaryText,
          ),
        ),
      ),
    );
  }

  String _itemTitle(String itemId) {
    for (final item in _catalogItems) {
      if (item.id == itemId) return item.title;
    }
    return itemId;
  }

  String _itemSlot(String itemId) {
    for (final item in _catalogItems) {
      if (item.id == itemId) return item.slot;
    }
    return 'accessory';
  }

  Future<void> _handleCareAction(ChildCompanion companion) async {
    if (_isBusy) return;
    if (companion.energy < _careEnergyCost) {
      _refreshDialogue(
        companion,
        forcedContext: CompanionDialogueContext.lowEnergy,
      );
      _notifyBlocked(
        'Недостаточно энергии заботы. Выполняйте задания или соблюдайте лимит экрана.',
      );
      return;
    }

    final bool willLevelUp =
        (companion.xp + _careXpGain) >= companion.xpForNextLevel;

    setState(() => _isBusy = true);
    final ok = await CompanionService.performCareAction(
      childId: widget.childId,
      energyCost: _careEnergyCost,
      xpGain: _careXpGain,
    );
    if (!mounted) return;
    setState(() => _isBusy = false);

    if (ok) {
      unawaited(
        CompanionSoundService.play(
          willLevelUp
              ? CompanionSoundEffect.levelUp
              : CompanionSoundEffect.care,
        ),
      );
      _refreshDialogue(
        companion,
        forcedContext: willLevelUp
            ? CompanionDialogueContext.levelUp
            : CompanionDialogueContext.careAction,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${companion.careActionLabel}: -$_careEnergyCost энергии, +$_careXpGain XP',
          ),
        ),
      );
    } else {
      _notifyBlocked('Не удалось выполнить действие ухода');
    }
  }

  Future<void> _openExchangeSheet({
    required ChildCompanion companion,
    required int currentGoalPoints,
    required String goalTitle,
    required Color accent,
  }) async {
    if (_isBusy) return;

    final roomInTank = ChildCompanion.maxEnergy - companion.energy;
    if (roomInTank <= 0) {
      _notifyBlocked(
        'Бак энергии уже полон (${ChildCompanion.maxEnergy}%). Сначала потратьте энергию на прокачку.',
      );
      return;
    }
    if (currentGoalPoints <= 0) {
      _notifyBlocked('На балансе цели пока 0 баллов.');
      return;
    }

    final maxSpendableByTank = (roomInTank / _energyPerPoint).ceil();
    final maxAllowedPoints =
        currentGoalPoints < maxSpendableByTank ? currentGoalPoints : maxSpendableByTank;
    final defaultPoints =
        maxAllowedPoints >= _exchangePointsStep ? _exchangePointsStep : maxAllowedPoints;

    final controller = TextEditingController(
      text: defaultPoints > 0 ? defaultPoints.toString() : '',
    );
    String? validationError;

    final pointsToSpend = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final parsed = int.tryParse(controller.text.trim()) ?? 0;
            final previewEnergy =
                (parsed * _energyPerPoint).clamp(0, roomInTank);

            void updatePoints(int value) {
              final clamped = value.clamp(1, maxAllowedPoints);
              controller.text = clamped.toString();
              setSheetState(() {
                validationError = null;
              });
            }

            void submit() {
              final amount = int.tryParse(controller.text.trim()) ?? 0;
              if (amount <= 0) {
                unawaited(
                  CompanionSoundService.play(CompanionSoundEffect.blocked),
                );
                setSheetState(() {
                  validationError = 'Введите количество баллов больше 0';
                });
                return;
              }
              if (amount > currentGoalPoints) {
                unawaited(
                  CompanionSoundService.play(CompanionSoundEffect.blocked),
                );
                setSheetState(() {
                  validationError =
                      'Недостаточно баллов цели (доступно: $currentGoalPoints)';
                });
                return;
              }
              if (amount * _energyPerPoint > roomInTank) {
                unawaited(
                  CompanionSoundService.play(CompanionSoundEffect.blocked),
                );
                setSheetState(() {
                  validationError =
                      'Слишком много для бака энергии (свободно: $roomInTank%, макс. списание: $maxSpendableByTank бал.)';
                });
                return;
              }
              Navigator.pop(sheetContext, amount);
            }

            final bottomInset = MediaQuery.of(context).viewInsets.bottom;
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, 14, 20, bottomInset + 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade400,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Обмен баллов на энергию',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.28),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Энергия компаньона: ${companion.energy}/${ChildCompanion.maxEnergy}%',
                            style: const TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Баллы цели («$goalTitle»): $currentGoalPoints',
                            style: const TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Курс обмена: 1 балл = $_energyPerPoint% энергии (шаг $_exchangePointsStep баллов)',
                            style: const TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: controller,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Сколько баллов обменять',
                        errorText: validationError,
                        helperText: parsed > 0
                            ? 'Получите: +$previewEnergy% энергии (остаток баллов: ${(currentGoalPoints - parsed).clamp(0, currentGoalPoints)})'
                            : null,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onChanged: (_) {
                        if (validationError != null) {
                          setSheetState(() => validationError = null);
                        } else {
                          setSheetState(() {});
                        }
                      },
                    ),
                    if (maxAllowedPoints > 0) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: [
                          if (maxAllowedPoints >= 5)
                            ActionChip(
                              label: const Text('5 бал.'),
                              onPressed: () => updatePoints(5),
                            ),
                          if (maxAllowedPoints >= _exchangePointsStep)
                            ActionChip(
                              label: Text('$_exchangePointsStep бал.'),
                              onPressed: () => updatePoints(_exchangePointsStep),
                            ),
                          ActionChip(
                            label: Text('Макс ($maxAllowedPoints бал.)'),
                            onPressed: () => updatePoints(maxAllowedPoints),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        backgroundColor: accent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: submit,
                      icon: const Icon(Icons.swap_horiz_rounded),
                      label: Text(
                        parsed > 0
                            ? 'Обменять $parsed бал. на +$previewEnergy% ⚡'
                            : 'Обменять баллы',
                        style: const TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    controller.dispose();
    if (pointsToSpend == null || pointsToSpend <= 0 || !mounted) return;

    final actualEnergyGain =
        (pointsToSpend * _energyPerPoint).clamp(0, roomInTank);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Подтвердить обмен?',
          style: TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          'Спишется $pointsToSpend баллов с цели «$goalTitle» '
          '($currentGoalPoints → ${currentGoalPoints - pointsToSpend}).\n\n'
          'Компаньон получит +$actualEnergyGain% энергии заботы.',
          style: const TextStyle(fontFamily: AppTheme.fontFamily, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Обменять'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isBusy = true);
    final ok = await CompanionService.exchangeGoalPointsToEnergy(
      childId: widget.childId,
      pointsToSpend: pointsToSpend,
      energyPerPoint: _energyPerPoint,
    );
    if (!mounted) return;
    setState(() => _isBusy = false);

    if (ok) {
      unawaited(CompanionSoundService.play(CompanionSoundEffect.exchange));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Обменяно $pointsToSpend баллов → +$actualEnergyGain% энергии',
          ),
        ),
      );
    } else {
      _notifyBlocked('Не удалось завершить обмен баллов');
    }
  }

  Future<void> _openSettingsSheet({
    required ChildCompanion companion,
    required int currentGoalPoints,
    required String goalTitle,
    required Color accent,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade400,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Настройки компаньона',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      secondary: Icon(
                        _soundEnabled
                            ? Icons.volume_up_rounded
                            : Icons.volume_off_rounded,
                        color: accent,
                      ),
                      title: const Text(
                        'Звуковые эффекты',
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      value: _soundEnabled,
                      onChanged: (_) async {
                        await _toggleSound();
                        setSheetState(() {});
                      },
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.edit_rounded, color: accent),
                      title: const Text(
                        'Изменить имя компаньона',
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(companion.name),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        Navigator.pop(sheetContext);
                        _handleRename(companion);
                      },
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.swap_horiz_rounded, color: accent),
                      title: const Text(
                        'Обмен баллов на энергию',
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        'Энергия: ${companion.energy}% • Баллы: $currentGoalPoints (1 бал. = $_energyPerPoint% ⚡)',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        Navigator.pop(sheetContext);
                        _openExchangeSheet(
                          companion: companion,
                          currentGoalPoints: currentGoalPoints,
                          goalTitle: goalTitle,
                          accent: accent,
                        );
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _handleRename(ChildCompanion companion) async {
    final controller = TextEditingController(text: companion.name);
    final newName = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Имя компаньона',
          style: TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 20,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: 'Введите имя',
            counterText: '',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (newName == null || newName.isEmpty || newName == companion.name) {
      return;
    }

    try {
      await FirebaseDatabase.instance
          .ref('children/${widget.childId}/companion/name')
          .set(newName);
    } catch (_) {
      _notifyBlocked('Не удалось сохранить новое имя');
    }
  }

  Future<void> _handleEquip(String itemId) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    final ok = await CompanionService.equipItem(
      childId: widget.childId,
      slot: _itemSlot(itemId),
      itemId: itemId,
    );
    if (!mounted) return;
    setState(() => _isBusy = false);

    if (ok) {
      unawaited(CompanionSoundService.play(CompanionSoundEffect.tap));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Надето: ${_itemTitle(itemId)}')),
      );
    } else {
      _notifyBlocked('Не удалось надеть предмет');
    }
  }

  @override
  Widget build(BuildContext context) {
    final brightness = MediaQuery.platformBrightnessOf(context);
    final isDark = brightness == Brightness.dark;
    final primaryText = isDark ? Colors.white : const Color(0xFF181A1F);
    final secondaryText = isDark ? Colors.white70 : const Color(0xFF525866);
    final cardSurface =
        isDark ? const Color(0xD91B1E24) : const Color(0xEBFFFFFF);

    return StreamBuilder<DatabaseEvent>(
      stream: widget.childId.isEmpty
          ? const Stream.empty()
          : FirebaseDatabase.instance.ref('children/${widget.childId}').onValue,
      builder: (context, snapshot) {
        Map<dynamic, dynamic> childMap = {};
        if (snapshot.hasData && snapshot.data!.snapshot.value is Map) {
          childMap =
              Map<dynamic, dynamic>.from(snapshot.data!.snapshot.value as Map);
        }

        final birthDate =
            CompanionService.extractBirthDateFromChildMap(childMap);
        ChildCompanion? companion;
        if (childMap['companion'] is Map) {
          companion = ChildCompanion.fromMap(
            Map<dynamic, dynamic>.from(childMap['companion'] as Map),
            birthDate: birthDate,
          );
        }

        int goalCurrent = 0;
        String goalTitle = 'Главная цель';
        if (childMap['goal'] is Map) {
          final goalMap =
              Map<dynamic, dynamic>.from(childMap['goal'] as Map);
          goalCurrent =
              int.tryParse(goalMap['current']?.toString() ?? '0') ?? 0;
          final rawTitle = goalMap['title']?.toString().trim() ?? '';
          if (rawTitle.isNotEmpty) goalTitle = rawTitle;
        }

        final element = companion?.element ?? ZodiacElement.fire;
        final accent = _elementColor(element, isDark);
        final bgGradient = _elementBackgroundGradient(element, isDark);

        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            foregroundColor: primaryText,
            title: Text(
              'Компаньон',
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontWeight: FontWeight.bold,
                color: primaryText,
              ),
            ),
            actions: [
              if (companion != null)
                IconButton(
                  tooltip: 'Настройки',
                  onPressed: () => _openSettingsSheet(
                    companion: companion!,
                    currentGoalPoints: goalCurrent,
                    goalTitle: goalTitle,
                    accent: accent,
                  ),
                  icon: const Icon(Icons.settings_rounded),
                ),
            ],
          ),
          body: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: bgGradient,
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
            child: companion == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Компаньон ещё не создан. Откройте виджет на рабочем столе, чтобы пробудить его.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          color: secondaryText,
                        ),
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                    children: [
                      // Главная карточка персонажа
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: cardSurface,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                GestureDetector(
                                  onTap: () => _onCharacterTap(companion!),
                                  child: Container(
                                    width: 68,
                                    height: 68,
                                    decoration: BoxDecoration(
                                      color: accent.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(
                                        color: accent.withValues(alpha: 0.45),
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: _buildCompanionSprite(
                                      companion.zodiacSign,
                                      primaryText,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        companion.stage.title.toUpperCase(),
                                        style: TextStyle(
                                          fontFamily: AppTheme.fontFamily,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.6,
                                          color: accent,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        companion.name,
                                        style: TextStyle(
                                          fontFamily: AppTheme.fontFamily,
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                          color: primaryText,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${companion.zodiacSign.traitHint} • ${companion.mood.label}'
                                        '${companion.streakDays > 0 ? ' • 🔥 ${companion.streakDays} дн.' : ''}',
                                        style: TextStyle(
                                          fontFamily: AppTheme.fontFamily,
                                          fontSize: 12,
                                          color: secondaryText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 12),

                            // Текстовое облачко реплики компаньона
                            GestureDetector(
                              onTap: () => _onCharacterTap(companion!),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.11),
                                  borderRadius: const BorderRadius.only(
                                    topLeft: Radius.circular(6),
                                    topRight: Radius.circular(16),
                                    bottomLeft: Radius.circular(16),
                                    bottomRight: Radius.circular(16),
                                  ),
                                  border: Border.all(
                                    color: accent.withValues(alpha: 0.28),
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      Icons.chat_bubble_outline_rounded,
                                      size: 16,
                                      color: accent,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _resolveDisplayedDialogue(companion),
                                        style: TextStyle(
                                          fontFamily: AppTheme.fontFamily,
                                          fontSize: 13,
                                          height: 1.3,
                                          fontWeight: FontWeight.w500,
                                          color: primaryText,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            const SizedBox(height: 14),
                            _StatBar(
                              title: 'Уровень ${companion.level}',
                              subtitle:
                                  'Опыт ${companion.xp} / ${companion.xpForNextLevel} XP',
                              value: companion.levelProgress,
                              color: accent,
                              textColor: primaryText,
                              subColor: secondaryText,
                            ),
                            const SizedBox(height: 12),
                            _StatBar(
                              title:
                                  'Энергия заботы (${companion.energy}/${ChildCompanion.maxEnergy})',
                              subtitle: companion.isSleeping
                                  ? 'Персонаж спит без штрафов — разбудите его уходом'
                                  : 'Потолок 100: тратьте энергию на прокачку, чтобы освободить место',
                              value: companion.energyProgress,
                              color: companion.isSleeping
                                  ? secondaryText
                                  : const Color(0xFF2E9E6B),
                              textColor: primaryText,
                              subColor: secondaryText,
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              height: 48,
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: accent,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                onPressed: _isBusy
                                    ? null
                                    : () => _handleCareAction(companion!),
                                icon: const Icon(Icons.bolt_rounded),
                                label: Text(
                                  '${companion.careActionLabel} (-$_careEnergyCost ⚡ → +$_careXpGain XP)',
                                  style: const TextStyle(
                                    fontFamily: AppTheme.fontFamily,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 14),

                      // Стадии эволюции
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: cardSurface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: primaryText.withValues(alpha: 0.1),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Стадии эволюции',
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: primaryText,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: CompanionStage.values.map((st) {
                                final reached = companion!.level >= st.minLevel;
                                final isCurrent = companion.stage == st;
                                return Expanded(
                                  child: Container(
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 3,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                      horizontal: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isCurrent
                                          ? accent
                                          : reached
                                              ? accent.withValues(alpha: 0.15)
                                              : primaryText
                                                  .withValues(alpha: 0.05),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Column(
                                      children: [
                                        Text(
                                          st.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontFamily: AppTheme.fontFamily,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: isCurrent
                                                ? Colors.white
                                                : primaryText,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'ур. ${st.minLevel}+',
                                          style: TextStyle(
                                            fontFamily: AppTheme.fontFamily,
                                            fontSize: 10,
                                            color: isCurrent
                                                ? Colors.white70
                                                : secondaryText,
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

                      const SizedBox(height: 14),

                      // Кастомизация
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: cardSurface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: primaryText.withValues(alpha: 0.1),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Предметы и образ',
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: primaryText,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: companion.unlockedItems.map((itemId) {
                                final slot = _itemSlot(itemId);
                                final isEquipped =
                                    companion!.equippedItems[slot] == itemId;
                                return ChoiceChip(
                                  label: Text(_itemTitle(itemId)),
                                  selected: isEquipped,
                                  selectedColor: accent.withValues(alpha: 0.22),
                                  onSelected: (_) => _handleEquip(itemId),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }
}

class _StatBar extends StatelessWidget {
  final String title;
  final String subtitle;
  final double value;
  final Color color;
  final Color textColor;
  final Color subColor;

  const _StatBar({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.color,
    required this.textColor,
    required this.subColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            Text(
              '${(value.clamp(0.0, 1.0) * 100).round()}%',
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: subColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: value.clamp(0.0, 1.0),
            minHeight: 8,
            backgroundColor: color.withValues(alpha: 0.16),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: 11.5,
            color: subColor,
          ),
        ),
      ],
    );
  }
}
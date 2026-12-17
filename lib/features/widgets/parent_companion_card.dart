import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/models/child_companion.dart';

class ParentCompanionCard extends StatelessWidget {
  final ChildCompanion? companion;
  final String childGender;
  final int currentStars;
  final int pendingExchangeCount;
  final int sparksPerStar;
  final VoidCallback onTap;

  const ParentCompanionCard({
    super.key,
    required this.companion,
    this.childGender = 'boy',
    this.currentStars = 0,
    this.pendingExchangeCount = 0,
    this.sparksPerStar = 2,
    required this.onTap,
  });

  static String resolveGenderPrefix(String? gender) {
    final normalized = (gender ?? '').trim().toLowerCase();
    if (normalized == 'girl' ||
        normalized == 'female' ||
        normalized == 'daughter' ||
        normalized.startsWith('дев') ||
        normalized.startsWith('доч')) {
      return 'girl';
    }
    return 'boy';
  }

  static String spriteAssetPath(ZodiacSign sign, {String? gender}) {
    final prefix = resolveGenderPrefix(gender);
    return 'assets/companions/zodiac_${prefix}_${sign.id}.png';
  }

  Color _elementAccent(ZodiacElement element) {
    switch (element) {
      case ZodiacElement.fire:
        return const Color(0xFFFF7A45);
      case ZodiacElement.earth:
        return const Color(0xFF43B581);
      case ZodiacElement.air:
        return const Color(0xFF5B9BFF);
      case ZodiacElement.water:
        return const Color(0xFF38C6B8);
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

  double _levelBarValue(ChildCompanion item) {
    const int stageSpan = 5;
    final int baseLevel = item.stage.minLevel;
    return ((item.level - baseLevel + 1) / stageSpan).clamp(0.08, 1.0);
  }

  Widget _buildSprite(ZodiacSign sign, Color accent) {
    final path = spriteAssetPath(sign, gender: childGender);
    return Padding(
      padding: const EdgeInsets.all(6),
      child: Image.asset(
        path,
        fit: BoxFit.contain,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => Text(
          _zodiacGlyph(sign),
          style: TextStyle(
            fontSize: 30,
            height: 1.0,
            color: accent,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const cardSurface = Color(0xD9181C24);
    const borderColor = Color(0x33FFFFFF);

    final item = companion;
    if (item == null) {
      return Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardSurface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    color: Colors.amberAccent,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Компаньон ещё не создан',
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Звёзды: $currentStars ★ • Курс: 1 ★ = $sparksPerStar% Искр',
                        style: const TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 12,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Colors.white70,
                ),
              ],
            ),
          ),
        ),
      );
    }

    final accent = _elementAccent(item.element);

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cardSurface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: pendingExchangeCount > 0
                  ? Colors.amberAccent.withValues(alpha: 0.7)
                  : accent.withValues(alpha: 0.45),
              width: 1.3,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 68,
                    height: 76,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.45),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: _buildSprite(item.zodiacSign, accent),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${item.stage.title} ${item.name}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: AppTheme.fontFamily,
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            if (pendingExchangeCount > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.amberAccent,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  'Запросов: $pendingExchangeCount',
                                  style: const TextStyle(
                                    fontFamily: AppTheme.fontFamily,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.black87,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Стихия: ${item.element.title} • ${item.mood.label}'
                          '${item.streakDays > 0 ? ' • ${item.streakDays} дн.' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 11.5,
                            color: Colors.white70,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            _CurrencyPill(
                              label: 'Звёзды: $currentStars ★',
                              color: Colors.amberAccent,
                            ),
                            _CurrencyPill(
                              label: 'Курс: 1 ★ = $sparksPerStar% Искр',
                              color: accent,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _ParentMetricBar(
                label: 'Уровень ${item.level}',
                value: _levelBarValue(item),
                color: accent,
              ),
              const SizedBox(height: 8),
              _ParentMetricBar(
                label: 'Опыт ${item.xp} / ${item.xpForNextLevel}',
                value: item.levelProgress,
                color: accent.withValues(alpha: 0.85),
              ),
              const SizedBox(height: 8),
              _ParentMetricBar(
                label: 'Искры ${item.energy}%',
                value: item.energyProgress,
                color: item.isSleeping
                    ? Colors.white54
                    : const Color(0xFF43B581),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CurrencyPill extends StatelessWidget {
  final String label;
  final Color color;

  const _CurrencyPill({
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: AppTheme.fontFamily,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _ParentMetricBar extends StatelessWidget {
  final String label;
  final double value;
  final Color color;

  const _ParentMetricBar({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 3),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: value.clamp(0.0, 1.0),
            minHeight: 7,
            backgroundColor: Colors.white.withValues(alpha: 0.14),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}
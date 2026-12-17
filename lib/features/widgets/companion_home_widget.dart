import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/models/child_companion.dart';

class CompanionHomeWidget extends StatelessWidget {
  final ChildCompanion? companion;
  final String childGender;
  final VoidCallback onTap;

  const CompanionHomeWidget({
    super.key,
    required this.companion,
    this.childGender = 'boy',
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

  List<Color> _elementGradient(ZodiacElement element, bool isDark) {
    switch (element) {
      case ZodiacElement.fire:
        return isDark
            ? const [Color(0xD94A1C12), Color(0xCC2A1418)]
            : const [Color(0xF0FFE7DE), Color(0xF0FFF5F0)];
      case ZodiacElement.earth:
        return isDark
            ? const [Color(0xD9153829), Color(0xCC132620)]
            : const [Color(0xF0E2F5EB), Color(0xF0F1FAF5)];
      case ZodiacElement.air:
        return isDark
            ? const [Color(0xD9162D4A), Color(0xCC142033)]
            : const [Color(0xF0E3EFFF), Color(0xF0F2F7FF)];
      case ZodiacElement.water:
        return isDark
            ? const [Color(0xD913393D), Color(0xCC12242B)]
            : const [Color(0xF0E0F6F4), Color(0xF0F0FBF9)];
    }
  }

  Color _elementAccent(ZodiacElement element, bool isDark) {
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

  String _headerText(ChildCompanion item) {
    return '${item.stage.title} ${item.name}. Стихия: ${item.element.title}';
  }

  String _moodText(ChildCompanion item) {
    final baseMood =
        item.isSleeping ? '${item.mood.label} (💤)' : item.mood.label;
    if (item.streakDays > 0) {
      return '$baseMood - ${item.streakDays} дн.';
    }
    return baseMood;
  }

  Widget _buildCompanionSprite(
    ZodiacSign sign,
    Color primaryText,
  ) {
    final glyph = _zodiacGlyph(sign);
    final assetPath = spriteAssetPath(sign, gender: childGender);

    return Padding(
      padding: const EdgeInsets.all(6),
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

  @override
  Widget build(BuildContext context) {
    final brightness = MediaQuery.platformBrightnessOf(context);
    final isDark = brightness == Brightness.dark;

    final primaryText = isDark ? Colors.white : const Color(0xFF181A1F);
    final secondaryText =
        isDark ? Colors.white70 : const Color(0xFF4F5666);

    final item = companion;
    if (item == null) {
      final fallbackSurface =
          isDark ? const Color(0xCC1B1E24) : const Color(0xD9FFFFFF);
      final fallbackBorder = isDark
          ? Colors.white.withValues(alpha: 0.14)
          : Colors.black.withValues(alpha: 0.08);
      return Material(
        color: fallbackSurface,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: fallbackBorder),
            ),
            child: Row(
              children: [
                const Icon(Icons.auto_awesome_rounded, size: 24),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Компаньон по знаку зодиака — нажмите, чтобы создать',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: primaryText,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: secondaryText),
              ],
            ),
          ),
        ),
      );
    }

    final gradientColors = _elementGradient(item.element, isDark);
    final accent = _elementAccent(item.element, isDark);

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: gradientColors,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: accent.withValues(alpha: 0.45), width: 1.4),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 96,
                height: 112,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.5),
                    width: 1.4,
                  ),
                ),
                alignment: Alignment.center,
                child: _buildCompanionSprite(
                  item.zodiacSign,
                  primaryText,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _headerText(item),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: primaryText,
                      ),
                    ),
                    const SizedBox(height: 5),
                    _MetricBarRow(
                      label: 'Уровень ${item.level}',
                      value: _levelBarValue(item),
                      barColor: accent,
                      trackColor: accent.withValues(alpha: 0.16),
                      borderColor: accent.withValues(alpha: 0.45),
                      textColor: primaryText,
                    ),
                    const SizedBox(height: 5),
                    _MetricBarRow(
                      label: 'Опыт ${item.xp}/${item.xpForNextLevel}',
                      value: item.levelProgress,
                      barColor: accent.withValues(alpha: 0.85),
                      trackColor: accent.withValues(alpha: 0.16),
                      borderColor: accent.withValues(alpha: 0.45),
                      textColor: primaryText,
                    ),
                    const SizedBox(height: 5),
                    _MetricBarRow(
                      label: 'Энергия ${item.energy}%',
                      value: item.energyProgress,
                      barColor: item.isSleeping
                          ? secondaryText
                          : const Color(0xFF2E9E6B),
                      trackColor: accent.withValues(alpha: 0.16),
                      borderColor: accent.withValues(alpha: 0.45),
                      textColor: primaryText,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _moodText(item),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: secondaryText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetricBarRow extends StatelessWidget {
  final String label;
  final double value;
  final Color barColor;
  final Color trackColor;
  final Color borderColor;
  final Color textColor;

  const _MetricBarRow({
    required this.label,
    required this.value,
    required this.barColor,
    required this.trackColor,
    required this.borderColor,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: textColor,
          ),
        ),
        const SizedBox(height: 3),
        Container(
          height: 11,
          decoration: BoxDecoration(
            color: trackColor,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: borderColor, width: 1.2),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: value.clamp(0.0, 1.0),
                child: Container(color: barColor),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
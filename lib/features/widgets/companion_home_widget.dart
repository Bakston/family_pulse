import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/models/child_companion.dart';

class CompanionHomeWidget extends StatelessWidget {
  final ChildCompanion? companion;
  final VoidCallback onTap;

  const CompanionHomeWidget({
    super.key,
    required this.companion,
    required this.onTap,
  });

  static String spriteAssetPath(ZodiacSign sign) {
    return 'assets/companions/${sign.id}.png';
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
    // Показываем продвижение внутри текущей стадии (5 уровней на стадию)
    const int stageSpan = 5;
    final int baseLevel = item.stage.minLevel;
    return ((item.level - baseLevel + 1) / stageSpan).clamp(0.08, 1.0);
  }

  String _moodText(ChildCompanion item) {
    final streakPart = item.streakDays > 0 ? ' • 🔥 ${item.streakDays} дн.' : '';
    if (item.isSleeping) {
      return '${item.mood.label} (💤)$streakPart';
    }
    return '${item.mood.label}$streakPart';
  }

  Widget _buildCompanionSprite(
    ZodiacSign sign,
    Color primaryText,
  ) {
    final glyph = _zodiacGlyph(sign);
    final assetPath = spriteAssetPath(sign);

    return Padding(
      padding: const EdgeInsets.all(3),
      child: Image.asset(
        assetPath,
        fit: BoxFit.contain,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => Text(
          glyph,
          style: TextStyle(
            fontSize: 24,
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
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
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
    final dividerColor = accent.withValues(alpha: 0.35);

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: gradientColors,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: accent.withValues(alpha: 0.42), width: 1.2),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Левая часть: STAGE -> спрайт знака зодиака -> NAME
                SizedBox(
                  width: 104,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        item.stage.title.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                          color: accent,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.45),
                            width: 1.2,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: _buildCompanionSprite(
                          item.zodiacSign,
                          primaryText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: primaryText,
                        ),
                      ),
                    ],
                  ),
                ),

                // Вертикальный разделитель как на схеме
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: VerticalDivider(
                    width: 1,
                    thickness: 1.2,
                    color: dividerColor,
                  ),
                ),

                // Правая часть: LEVEL, XP, ENERGY, mood
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _MetricBarRow(
                        label: 'LEVEL ${item.level}',
                        value: _levelBarValue(item),
                        barColor: accent,
                        trackColor: accent.withValues(alpha: 0.18),
                        textColor: primaryText,
                      ),
                      const SizedBox(height: 5),
                      _MetricBarRow(
                        label: 'XP ${item.xp}/${item.xpForNextLevel}',
                        value: item.levelProgress,
                        barColor: accent.withValues(alpha: 0.82),
                        trackColor: accent.withValues(alpha: 0.18),
                        textColor: primaryText,
                      ),
                      const SizedBox(height: 5),
                      _MetricBarRow(
                        label: 'ENERGY ${item.energy}%',
                        value: item.energyProgress,
                        barColor: item.isSleeping
                            ? secondaryText
                            : const Color(0xFF2E9E6B),
                        trackColor: accent.withValues(alpha: 0.18),
                        textColor: primaryText,
                      ),
                      const SizedBox(height: 5),
                      Text(
                        _moodText(item),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 11.5,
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
      ),
    );
  }
}

class _MetricBarRow extends StatelessWidget {
  final String label;
  final double value;
  final Color barColor;
  final Color trackColor;
  final Color textColor;

  const _MetricBarRow({
    required this.label,
    required this.value,
    required this.barColor,
    required this.trackColor,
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
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: textColor,
          ),
        ),
        const SizedBox(height: 2),
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: LinearProgressIndicator(
            value: value.clamp(0.0, 1.0),
            minHeight: 6,
            backgroundColor: trackColor,
            valueColor: AlwaysStoppedAnimation<Color>(barColor),
          ),
        ),
      ],
    );
  }
}
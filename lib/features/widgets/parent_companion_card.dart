import 'package:material_ui/material_ui.dart';

import '../../core/services/exchange_service.dart';
import '../../core/app_theme.dart';
import '../../core/models/child_companion.dart';
import 'folder_card_shell.dart';

class ParentCompanionCard extends StatelessWidget {
  final ChildCompanion? companion;
  final String childGender;
  final int currentStars;
  final int sparkBalance;
  final int pendingExchangeCount;
  final int sparksPerStar;
  final VoidCallback onTap;
  final bool initiallyExpanded;
  final bool initiallyLocked;
  final ValueChanged<bool>? onLockChanged;
  final GlobalKey<FolderCardShellState>? shellKey;

  const ParentCompanionCard({
    super.key,
    required this.companion,
    this.childGender = 'boy',
    this.currentStars = 0,
    this.sparkBalance = 0,
    this.pendingExchangeCount = 0,
    this.sparksPerStar = 2,
    required this.onTap,
    this.initiallyExpanded = false,
    this.initiallyLocked = false,
    this.onLockChanged,
    this.shellKey,
  });

  static const double _cutoutRadius = 24.0;
  static const Color _buttonSurface = Color(0xFFF9FAFB);
  static const Color _buttonBorder = Color(0xFFE5E7EB);
  static const Color _folderDivider = Color(0xFFE8CE96);
  static const Color _textPrimary = Color(0xFF1F2937);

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
            fontSize: 32,
            height: 1.0,
            color: accent,
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(ChildCompanion? item) {
    final title = item == null
        ? 'Компаньон ещё не создан'
        : '${item.stage.title} ${item.name}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
      child: SizedBox(
        width: double.infinity,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 36),
              child: Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: _textPrimary,
                ),
              ),
            ),
            if (pendingExchangeCount > 0)
              Positioned(
                right: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF59E0B),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$pendingExchangeCount',
                    style: const TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(ChildCompanion? item) {
    if (item == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
        child: Row(
          children: [
            Container(
              width: 72,
              height: 82,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _folderDivider),
              ),
              child: const Icon(
                Icons.auto_awesome_rounded,
                size: 34,
                color: Color(0xFFD97706),
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Раскройте лист ниже, чтобы создать компаньона и открыть обменник.',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 13,
                  color: Color(0xFF475569),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final accent = _elementAccent(item.element);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 78,
            height: 98,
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
                Text(
                  'Стихия: ${item.element.title} • ${item.mood.label}'
                  '${item.streakDays > 0 ? ' • ${item.streakDays} дн.' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF475569),
                  ),
                ),
                const SizedBox(height: 8),
                _CompanionMetricBar(
                  label: 'Уровень ${item.level}',
                  value: _levelBarValue(item),
                  color: accent,
                ),
                const SizedBox(height: 8),
                _CompanionMetricBar(
                  label: 'Опыт ${item.xp} / ${item.xpForNextLevel}',
                  value: item.levelProgress,
                  color: accent.withValues(alpha: 0.85),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFooter(ChildCompanion? item) {
    final accent =
        item == null ? const Color(0xFFD97706) : _elementAccent(item.element);
    final sparksValue = '$sparkBalance';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
      child: Row(
        children: [
          Expanded(
            child: _CompanionTelemetryItem(
              icon: Icons.star_rounded,
              color: const Color(0xFFD97706),
              text: '$currentStars',
            ),
          ),
          const SizedBox(width: _cutoutRadius * 2 + 16),
          Expanded(
            child: _CompanionTelemetryItem(
              icon: Icons.auto_awesome_rounded,
              color: accent,
              text: sparksValue,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNav(ChildCompanion? item) {
    final actionLabel =
        item == null ? 'Создать компаньона' : 'Обменник компаньона';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        OutlinedButton.icon(
          onPressed: onTap,
          icon: const Icon(Icons.swap_horiz_rounded, size: 18),
          label: Text(actionLabel),
          style: OutlinedButton.styleFrom(
            backgroundColor: _buttonSurface,
            padding: const EdgeInsets.symmetric(vertical: 12),
            side: const BorderSide(color: _buttonBorder, width: 1.2),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            foregroundColor: _textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Курс обмена: 1 ★ = ${ExchangeService.sparks(sparksPerStar)}',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: Color(0xFF64748B),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = companion;
    return FolderCardShell(
      key: shellKey,
      initiallyExpanded: initiallyExpanded,
      initiallyLocked: initiallyLocked,
      onLockChanged: onLockChanged,
      cutoutRadius: _cutoutRadius,
      header: _buildHeader(item),
      body: _buildBody(item),
      footer: _buildFooter(item),
      nav: _buildNav(item),
    );
  }
}

class _CompanionMetricBar extends StatelessWidget {
  final String label;
  final double value;
  final Color color;

  const _CompanionMetricBar({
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
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1F2937),
          ),
        ),
        const SizedBox(height: 3),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: value.clamp(0.0, 1.0),
            minHeight: 7,
            backgroundColor: const Color(0xFFE8CE96).withValues(alpha: 0.45),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}

class _CompanionTelemetryItem extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;

  const _CompanionTelemetryItem({
    required this.icon,
    required this.color,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1F2937),
            ),
          ),
        ),
      ],
    );
  }
}
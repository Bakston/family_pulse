import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import 'soft_surface.dart';

class ThemePickerSheet extends StatelessWidget {
  final ValueChanged<ThemeMode>? onModeSelected;

  const ThemePickerSheet({super.key, this.onModeSelected});

  static Future<void> show(
    BuildContext context, {
    ValueChanged<ThemeMode>? onModeSelected,
  }) {
    final soft = AppTheme.softOf(context);
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: soft.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => ThemePickerSheet(onModeSelected: onModeSelected),
    );
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);

    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppTheme.themeModeNotifier,
      builder: (context, selectedMode, _) {
        final activeIndex = switch (selectedMode) {
          ThemeMode.light => 0,
          ThemeMode.system => 1,
          ThemeMode.dark => 2,
        };

        Future<void> pickMode(ThemeMode mode) async {
          await AppTheme.setThemeMode(mode);
          onModeSelected?.call(mode);
        }

        Widget iconSlot({
          required int index,
          required ThemeMode mode,
          required Widget icon,
        }) {
          final isActive = activeIndex == index;
          return Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => pickMode(mode),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Center(
                  child: AnimatedScale(
                    scale: isActive ? 1.08 : 1.0,
                    duration: const Duration(milliseconds: 160),
                    child: icon,
                  ),
                ),
              ),
            ),
          );
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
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
                Text(
                  'Тема оформления',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: soft.textPrimary,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    iconSlot(
                      index: 0,
                      mode: ThemeMode.light,
                      icon: Icon(
                        Icons.wb_sunny_rounded,
                        size: 28,
                        color: activeIndex == 0
                            ? soft.accent
                            : soft.textSecondary,
                      ),
                    ),
                    iconSlot(
                      index: 1,
                      mode: ThemeMode.system,
                      icon: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: activeIndex == 1
                              ? soft.accent
                              : soft.panelSurface,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: activeIndex == 1
                                ? soft.accentGlow
                                : soft.border,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'A',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: activeIndex == 1
                                ? soft.onAccent
                                : soft.textSecondary,
                          ),
                        ),
                      ),
                    ),
                    iconSlot(
                      index: 2,
                      mode: ThemeMode.dark,
                      icon: Icon(
                        Icons.nightlight_round,
                        size: 26,
                        color: activeIndex == 2
                            ? soft.accent
                            : soft.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SoftInsetBox(
                  radius: 999,
                  padding: const EdgeInsets.all(5),
                  showInsetShadow: false,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final slotWidth = constraints.maxWidth / 3;
                      return SizedBox(
                        height: 36,
                        child: Stack(
                          children: [
                            AnimatedPositioned(
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOutCubic,
                              left: activeIndex * slotWidth,
                              top: 0,
                              bottom: 0,
                              width: slotWidth,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: soft.accent,
                                  borderRadius: BorderRadius.circular(999),
                                  boxShadow: soft.accentGlowShadows(blur: 10),
                                ),
                              ),
                            ),
                            Row(
                              children: [
                                Expanded(
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => pickMode(ThemeMode.light),
                                    child: const SizedBox.expand(),
                                  ),
                                ),
                                Expanded(
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => pickMode(ThemeMode.system),
                                    child: const SizedBox.expand(),
                                  ),
                                ),
                                Expanded(
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => pickMode(ThemeMode.dark),
                                    child: const SizedBox.expand(),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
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
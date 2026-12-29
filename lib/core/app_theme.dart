import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Токены мягкого неоморфного стиля (эталон родительской панели + гендерные акценты).
@immutable
class SoftThemeExtension extends ThemeExtension<SoftThemeExtension> {
  final bool isDark;
  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color panelSurface;
  final Color accent;
  final Color onAccent;
  final Color accentGlow;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color shadowLight;
  final Color shadowDark;

  const SoftThemeExtension({
    required this.isDark,
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.panelSurface,
    required this.accent,
    required this.onAccent,
    required this.accentGlow,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.shadowLight,
    required this.shadowDark,
  });

  @override
  SoftThemeExtension copyWith({
    bool? isDark,
    Color? background,
    Color? surface,
    Color? surfaceElevated,
    Color? panelSurface,
    Color? accent,
    Color? onAccent,
    Color? accentGlow,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? shadowLight,
    Color? shadowDark,
  }) {
    return SoftThemeExtension(
      isDark: isDark ?? this.isDark,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      panelSurface: panelSurface ?? this.panelSurface,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      accentGlow: accentGlow ?? this.accentGlow,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      shadowLight: shadowLight ?? this.shadowLight,
      shadowDark: shadowDark ?? this.shadowDark,
    );
  }

  @override
  SoftThemeExtension lerp(
    covariant ThemeExtension<SoftThemeExtension>? other,
    double t,
  ) {
    if (other is! SoftThemeExtension) return this;
    return SoftThemeExtension(
      isDark: t < 0.5 ? isDark : other.isDark,
      background: Color.lerp(background, other.background, t) ?? background,
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t) ??
          surfaceElevated,
      panelSurface:
          Color.lerp(panelSurface, other.panelSurface, t) ?? panelSurface,
      accent: Color.lerp(accent, other.accent, t) ?? accent,
      onAccent: Color.lerp(onAccent, other.onAccent, t) ?? onAccent,
      accentGlow: Color.lerp(accentGlow, other.accentGlow, t) ?? accentGlow,
      border: Color.lerp(border, other.border, t) ?? border,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t) ?? textPrimary,
      textSecondary:
          Color.lerp(textSecondary, other.textSecondary, t) ?? textSecondary,
      shadowLight: Color.lerp(shadowLight, other.shadowLight, t) ?? shadowLight,
      shadowDark: Color.lerp(shadowDark, other.shadowDark, t) ?? shadowDark,
    );
  }

  List<BoxShadow> outsetShadows({
    double blur = 12,
    double offset = 4.5,
    double strength = 1.0,
  }) {
    final darkAlpha = (isDark ? 0.50 : 0.42) * strength;
    final lightAlpha = (isDark ? 0.34 : 0.42) * strength;
    return [
      BoxShadow(
        color: shadowDark.withValues(alpha: darkAlpha.clamp(0.0, 1.0)),
        blurRadius: blur * 1.15,
        offset: Offset(offset, offset * 1.05),
      ),
      BoxShadow(
        color: shadowLight.withValues(alpha: lightAlpha.clamp(0.0, 1.0)),
        blurRadius: blur,
        offset: Offset(-offset * 0.65, -offset * 0.65),
      ),
    ];
  }

  List<BoxShadow> accentGlowShadows({double blur = 10}) {
    return [
      BoxShadow(
        color: accentGlow.withValues(alpha: isDark ? 0.50 : 0.24),
        blurRadius: isDark ? blur * 0.65 : blur,
        spreadRadius: isDark ? 0.0 : 0.4,
      ),
      BoxShadow(
        color: accent.withValues(alpha: isDark ? 0.32 : 0.14),
        blurRadius: isDark ? blur * 1.15 : blur * 1.25,
        spreadRadius: -1,
      ),
      ...outsetShadows(blur: 8, offset: 3, strength: isDark ? 0.52 : 0.65),
    ];
  }

  BoxDecoration cardDecoration({
    double radius = 20,
    bool pressed = false,
    bool activeAccent = false,
    Color? borderOverride,
  }) {
    return BoxDecoration(
      color: activeAccent ? accent : (pressed ? background : surface),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: borderOverride ?? (activeAccent ? accentGlow : border),
        width: activeAccent || borderOverride != null ? 1.5 : 1.0,
      ),
      boxShadow: pressed
          ? [
              BoxShadow(
                color: shadowDark.withValues(alpha: 0.32),
                blurRadius: 6,
                offset: const Offset(2, 2),
              ),
            ]
          : (activeAccent ? accentGlowShadows() : outsetShadows()),
    );
  }
}

class AppTheme {
  static const String fontFamily = 'Inter';
  static const String _themeModePrefKey = 'app_theme_mode';

  static final ValueNotifier<ThemeMode> themeModeNotifier =
      ValueNotifier<ThemeMode>(ThemeMode.system);

  static Future<ThemeMode> loadThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_themeModePrefKey);
    final mode = switch (raw) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    themeModeNotifier.value = mode;
    return mode;
  }

  static Future<void> setThemeMode(ThemeMode mode) async {
    themeModeNotifier.value = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themeModePrefKey, mode.name);
  }

  // ====================================================
  // ЭТАЛОННЫЙ МЯГКИЙ НЕОМОРФИЗМ (БАЗА BONE + ГЕНДЕРНЫЕ АКЦЕНТЫ)
  // ====================================================
  static const Color softLightBg = Color(0xFFEAE5DA);
  static const Color softLightSurface = Color(0xFFEFECE3);
  static const Color softLightElevated = Color(0xFFF6F3EC);
  static const Color softLightPanel = Color(0xFFE1DCD0);
  static const Color softLightShadowLight = Color(0xFFF6F3EC);
  static const Color softLightShadowDark = Color(0xFFAFA695);

  static const Color softDarkBg = Color(0xFF171B22);
  static const Color softDarkSurface = Color(0xFF1E232C);
  static const Color softDarkElevated = Color(0xFF262D38);
  static const Color softDarkPanel = Color(0xFF12161C);
  static const Color softDarkShadowLight = Color(0xFF303847);
  static const Color softDarkShadowDark = Color(0xFF0A0D12);

  // Акценты: родитель/нейтрально — шалфей (светлая) / мята (тёмная),
  // мальчик — пыльный деним / синий, девочка — терракота / розовый
  static const Color mintAccent = Color(0xFF2F6F5E);
  static const Color mintAccentDark = Color(0xFF5ECFB1);
  static const Color mintGlow = Color(0xFF7FA89B);
  static const Color mintGlowDark = Color(0xFF9BE5C8);
  static const Color boyAccentLight = Color(0xFF3D6A8E);
  static const Color boyAccentDark = Color(0xFF60A5FA);
  static const Color girlAccentLight = Color(0xFFB05E57);
  static const Color girlAccentDark = Color(0xFFF472B6);

  // ====================================================
  // УСТАРЕВШИЕ ТОКЕНЫ (сохранены для обратной совместимости)
  // ====================================================
  @Deprecated('Используйте softDarkBg и гендерные акценты SoftThemeExtension')
  static const Color boyBackground = Color(0xFF0A0E17);
  @Deprecated('Используйте SoftThemeExtension')
  static const Color boyGlassPanel = Color(0x99121A2B);
  @Deprecated('Используйте boyAccentDark / boyAccentLight')
  static const Color boyPrimaryAccent = Color(0xFF00F0FF);
  @Deprecated('Используйте SoftThemeExtension')
  static const Color boySecondaryAccent = Color(0xFF3B82F6);
  @Deprecated('Используйте darkTextPrimary')
  static const Color boyTextPrimary = Color(0xFFFFFFFF);
  @Deprecated('Используйте darkTextSecondary')
  static const Color boyTextSecondary = Color(0xFF8A99AD);

  @Deprecated('Используйте softDarkBg и гендерные акценты SoftThemeExtension')
  static const Color girlBackground = Color(0xFF100A14);
  @Deprecated('Используйте SoftThemeExtension')
  static const Color girlGlassPanel = Color(0x991B1221);
  @Deprecated('Используйте girlAccentDark / girlAccentLight')
  static const Color girlPrimaryAccent = Color(0xFFFF2A85);
  @Deprecated('Используйте SoftThemeExtension')
  static const Color girlSecondaryAccent = Color(0xFFB83280);
  @Deprecated('Используйте darkTextPrimary')
  static const Color girlTextPrimary = Color(0xFFFFF5F7);
  @Deprecated('Используйте darkTextSecondary')
  static const Color girlTextSecondary = Color(0xFFA08C9D);

  // ====================================================
  // РОДИТЕЛЬСКАЯ СВЕТЛАЯ (Soft Tactile Bone)
  // ====================================================
  static const Color parentBackground = softLightBg;
  static const Color parentSurface = softLightSurface;
  static const Color parentGlassPanel = Color(0x99E1DCD0);
  static const Color parentPrimaryAccent = mintAccent;
  static const Color parentSecondaryAccent = Color(0xFF68645B);
  static const Color parentTextPrimary = Color(0xFF2B2A27);
  static const Color parentTextSecondary = Color(0xFF68645B);

  static const Color lightButtonFill = softLightElevated;
  static const Color lightButtonBorder = Color(0xFFD5CFC1);
  static const Color lightButtonText = Color(0xFF2B2A27);

  // ====================================================
  // РОДИТЕЛЬСКАЯ ТЁМНАЯ (Soft Dark Mint)
  // ====================================================
  static const Color darkBackground = softDarkBg;
  static const Color darkSurface = softDarkSurface;
  static const Color darkSurfaceElevated = softDarkElevated;
  static const Color darkPrimaryAccent = mintAccentDark;
  static const Color darkSecondaryAccent = Color(0xFF94A3B8);
  static const Color darkTextPrimary = Color(0xFFF1F5F9);
  static const Color darkTextSecondary = Color(0xFF94A3B8);

  static const Color darkButtonFill = softDarkElevated;
  static const Color darkButtonBorder = Color(0xFF2B364B);
  static const Color darkButtonText = Color(0xFFE2E8F0);

  // Общие статусные цвета (гармонизированные с Bone)
  static const Color successColor = Color(0xFF3E7C59);
  static const Color warningColor = Color(0xFFC48A3A);
  static const Color errorColor = Color(0xFFB84A4A);

  static const BorderRadius pillRadius = BorderRadius.all(Radius.circular(999));

  static SoftThemeExtension softExtension({
    required bool isDark,
    String role = 'parent',
    String gender = 'boy',
  }) {
    final Color accent;
    final Color glow;
    final Color onAccent;

    if (role == 'child') {
      final isGirl = resolveGenderFromRole(gender) == 'girl';
      if (isGirl) {
        accent = isDark ? girlAccentDark : girlAccentLight;
        glow = isDark ? const Color(0xFFF9A8D4) : const Color(0xFFD39A94);
        onAccent = isDark ? const Color(0xFF2A0919) : softLightElevated;
      } else {
        accent = isDark ? boyAccentDark : boyAccentLight;
        glow = isDark ? const Color(0xFF93C5FD) : const Color(0xFF8AA8C0);
        onAccent = isDark ? const Color(0xFF0A192F) : softLightElevated;
      }
    } else {
      accent = isDark ? mintAccentDark : mintAccent;
      glow = isDark ? mintGlowDark : mintGlow;
      onAccent = isDark ? const Color(0xFF0C1A16) : softLightElevated;
    }

    if (isDark) {
      return SoftThemeExtension(
        isDark: true,
        background: softDarkBg,
        surface: softDarkSurface,
        surfaceElevated: softDarkElevated,
        panelSurface: softDarkPanel,
        accent: accent,
        onAccent: onAccent,
        accentGlow: glow,
        border: const Color(0x26FFFFFF),
        textPrimary: darkTextPrimary,
        textSecondary: darkTextSecondary,
        shadowLight: softDarkShadowLight,
        shadowDark: softDarkShadowDark,
      );
    }

    return SoftThemeExtension(
      isDark: false,
      background: softLightBg,
      surface: softLightSurface,
      surfaceElevated: softLightElevated,
      panelSurface: softLightPanel,
      accent: accent,
      onAccent: onAccent,
      accentGlow: glow,
      border: const Color(0x289E9482),
      textPrimary: parentTextPrimary,
      textSecondary: parentTextSecondary,
      shadowLight: softLightShadowLight,
      shadowDark: softLightShadowDark,
    );
  }

  static SoftThemeExtension softOf(
    BuildContext context, {
    String role = 'parent',
    String gender = 'boy',
  }) {
    final ext = Theme.of(context).extension<SoftThemeExtension>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (ext != null && role == 'parent') {
      return ext;
    }
    return softExtension(isDark: isDark, role: role, gender: gender);
  }

  static OutlinedButtonThemeData _pillOutlinedTheme({
    required Color fill,
    required Color border,
    required Color foreground,
  }) {
    return OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: fill,
        foregroundColor: foreground,
        side: BorderSide(color: border, width: 1.2),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        minimumSize: const Size(0, 40),
        shape: const RoundedRectangleBorder(borderRadius: pillRadius),
        textStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  static ElevatedButtonThemeData _pillElevatedTheme({
    required Color fill,
    required Color border,
    required Color foreground,
  }) {
    return ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: fill,
        foregroundColor: foreground,
        elevation: 0,
        shadowColor: Colors.transparent,
        side: BorderSide(color: border, width: 1.2),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        minimumSize: const Size(0, 40),
        shape: const RoundedRectangleBorder(borderRadius: pillRadius),
        textStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  static FilledButtonThemeData _pillFilledTheme({
    required Color fill,
    required Color foreground,
  }) {
    return FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: fill,
        foregroundColor: foreground,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        minimumSize: const Size(0, 40),
        shape: const RoundedRectangleBorder(borderRadius: pillRadius),
        textStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  static ThemeData get lightTheme {
    final soft = softExtension(isDark: false, role: 'parent');
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: soft.background,
      extensions: [soft],
      colorScheme: ColorScheme.fromSeed(
        seedColor: soft.accent,
        brightness: Brightness.light,
        primary: soft.accent,
        onPrimary: soft.onAccent,
        secondary: parentSecondaryAccent,
        surface: soft.surface,
        onSurface: soft.textPrimary,
      ),
      dividerColor: lightButtonBorder,
      textTheme: const TextTheme(
        bodyLarge: TextStyle(color: parentTextPrimary),
        bodyMedium: TextStyle(color: parentTextSecondary),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: softLightBg,
        foregroundColor: parentTextPrimary,
        elevation: 0,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: parentTextPrimary,
        ),
      ),
      outlinedButtonTheme: _pillOutlinedTheme(
        fill: lightButtonFill,
        border: lightButtonBorder,
        foreground: lightButtonText,
      ),
      elevatedButtonTheme: _pillElevatedTheme(
        fill: lightButtonFill,
        border: lightButtonBorder,
        foreground: lightButtonText,
      ),
      filledButtonTheme: _pillFilledTheme(
        fill: soft.accent,
        foreground: soft.onAccent,
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: lightButtonText,
          shape: const RoundedRectangleBorder(borderRadius: pillRadius),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  static ThemeData get darkTheme {
    final soft = softExtension(isDark: true, role: 'parent');
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: soft.background,
      extensions: [soft],
      colorScheme: ColorScheme.fromSeed(
        seedColor: soft.accent,
        brightness: Brightness.dark,
        primary: soft.accent,
        onPrimary: soft.onAccent,
        secondary: darkSecondaryAccent,
        surface: soft.surface,
        onSurface: soft.textPrimary,
      ),
      dividerColor: darkButtonBorder,
      textTheme: const TextTheme(
        bodyLarge: TextStyle(color: darkTextPrimary),
        bodyMedium: TextStyle(color: darkTextSecondary),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: softDarkBg,
        foregroundColor: darkTextPrimary,
        elevation: 0,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: darkTextPrimary,
        ),
      ),
      outlinedButtonTheme: _pillOutlinedTheme(
        fill: darkButtonFill,
        border: darkButtonBorder,
        foreground: darkButtonText,
      ),
      elevatedButtonTheme: _pillElevatedTheme(
        fill: darkButtonFill,
        border: darkButtonBorder,
        foreground: darkButtonText,
      ),
      filledButtonTheme: _pillFilledTheme(
        fill: soft.accent,
        foreground: soft.onAccent,
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: darkButtonText,
          shape: const RoundedRectangleBorder(borderRadius: pillRadius),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  static String resolveGenderFromRole(String? familyRole) {
    final role = (familyRole ?? '').trim().toLowerCase();
    if (role == 'дочь' ||
        role == 'девочка' ||
        role == 'girl' ||
        role == 'female') {
      return 'girl';
    }
    return 'boy';
  }

  static AppPalette getPalette(
    String role, {
    String gender = 'boy',
    bool isDark = false,
  }) {
    final soft = softExtension(isDark: isDark, role: role, gender: gender);
    return AppPalette(
      background: soft.background,
      glassPanel: soft.panelSurface,
      primaryAccent: soft.accent,
      secondaryAccent: isDark ? darkSecondaryAccent : parentSecondaryAccent,
      textPrimary: soft.textPrimary,
      textSecondary: soft.textSecondary,
    );
  }
}

class AppPalette {
  final Color background;
  final Color glassPanel;
  final Color primaryAccent;
  final Color secondaryAccent;
  final Color textPrimary;
  final Color textSecondary;

  AppPalette({
    required this.background,
    required this.glassPanel,
    required this.primaryAccent,
    required this.secondaryAccent,
    required this.textPrimary,
    required this.textSecondary,
  });
}
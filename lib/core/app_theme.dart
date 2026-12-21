import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  // 1. МАЛЬЧИКОВАЯ ВЕРСИЯ («Кибер-Неон»)
  // ====================================================
  static const Color boyBackground = Color(0xFF0A0E17);
  static const Color boyGlassPanel = Color(0x99121A2B);
  static const Color boyPrimaryAccent = Color(0xFF00F0FF);
  static const Color boySecondaryAccent = Color(0xFF3B82F6);
  static const Color boyTextPrimary = Color(0xFFFFFFFF);
  static const Color boyTextSecondary = Color(0xFF8A99AD);

  // ====================================================
  // 2. ДЕВОЧКОВАЯ ВЕРСИЯ («Кибер-Розовый»)
  // ====================================================
  static const Color girlBackground = Color(0xFF100A14);
  static const Color girlGlassPanel = Color(0x991B1221);
  static const Color girlPrimaryAccent = Color(0xFFFF2A85);
  static const Color girlSecondaryAccent = Color(0xFFB83280);
  static const Color girlTextPrimary = Color(0xFFFFF5F7);
  static const Color girlTextSecondary = Color(0xFFA08C9D);

  // ====================================================
  // 3. РОДИТЕЛЬСКАЯ СВЕТЛАЯ (Bento Tactile Slate)
  // ====================================================
  static const Color parentBackground = Color(0xFFF4F6F9);
  static const Color parentSurface = Color(0xFFFFFFFF);
  static const Color parentGlassPanel = Color(0x99E8ECE9);
  static const Color parentPrimaryAccent = Color(0xFF2563EB);
  static const Color parentSecondaryAccent = Color(0xFF64748B);
  static const Color parentTextPrimary = Color(0xFF1F2937);
  static const Color parentTextSecondary = Color(0xFF64748B);

  static const Color lightButtonFill = Color(0xFFF9FAFB);
  static const Color lightButtonBorder = Color(0xFFE5E7EB);
  static const Color lightButtonText = Color(0xFF1F2937);

  // ====================================================
  // 4. РОДИТЕЛЬСКАЯ ТЁМНАЯ (Dark Glass Telemetry)
  // ====================================================
  static const Color darkBackground = Color(0xFF0B0E14);
  static const Color darkSurface = Color(0xFF131822);
  static const Color darkSurfaceElevated = Color(0xFF1A2130);
  static const Color darkPrimaryAccent = Color(0xFF60A5FA);
  static const Color darkSecondaryAccent = Color(0xFF94A3B8);
  static const Color darkTextPrimary = Color(0xFFF1F5F9);
  static const Color darkTextSecondary = Color(0xFF94A3B8);

  static const Color darkButtonFill = Color(0xFF1A2130);
  static const Color darkButtonBorder = Color(0xFF2B364B);
  static const Color darkButtonText = Color(0xFFE2E8F0);

  // Общие статусные цвета
  static const Color successColor = Color(0xFF10B981);
  static const Color warningColor = Color(0xFFF59E0B);
  static const Color errorColor = Color(0xFFEF4444);

  static const BorderRadius pillRadius = BorderRadius.all(Radius.circular(999));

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
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: parentBackground,
      colorScheme: ColorScheme.fromSeed(
        seedColor: parentPrimaryAccent,
        brightness: Brightness.light,
        primary: parentPrimaryAccent,
        secondary: parentSecondaryAccent,
        surface: parentSurface,
        onSurface: parentTextPrimary,
      ),
      dividerColor: lightButtonBorder,
      textTheme: const TextTheme(
        bodyLarge: TextStyle(color: parentTextPrimary),
        bodyMedium: TextStyle(color: parentTextSecondary),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: parentBackground,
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
        fill: parentTextPrimary,
        foreground: Colors.white,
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
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: darkBackground,
      colorScheme: ColorScheme.fromSeed(
        seedColor: darkPrimaryAccent,
        brightness: Brightness.dark,
        primary: darkPrimaryAccent,
        secondary: darkSecondaryAccent,
        surface: darkSurface,
        onSurface: darkTextPrimary,
      ),
      dividerColor: darkButtonBorder,
      textTheme: const TextTheme(
        bodyLarge: TextStyle(color: darkTextPrimary),
        bodyMedium: TextStyle(color: darkTextSecondary),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: darkBackground,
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
        fill: darkPrimaryAccent,
        foreground: darkBackground,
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
    if (role == 'parent') {
      if (isDark) {
        return AppPalette(
          background: darkBackground,
          glassPanel: darkSurfaceElevated,
          primaryAccent: darkPrimaryAccent,
          secondaryAccent: darkSecondaryAccent,
          textPrimary: darkTextPrimary,
          textSecondary: darkTextSecondary,
        );
      }
      return AppPalette(
        background: parentBackground,
        glassPanel: parentGlassPanel,
        primaryAccent: parentPrimaryAccent,
        secondaryAccent: parentSecondaryAccent,
        textPrimary: parentTextPrimary,
        textSecondary: parentTextSecondary,
      );
    }

    if (gender == 'girl') {
      return AppPalette(
        background: girlBackground,
        glassPanel: girlGlassPanel,
        primaryAccent: girlPrimaryAccent,
        secondaryAccent: girlSecondaryAccent,
        textPrimary: girlTextPrimary,
        textSecondary: girlTextSecondary,
      );
    }

    return AppPalette(
      background: boyBackground,
      glassPanel: boyGlassPanel,
      primaryAccent: boyPrimaryAccent,
      secondaryAccent: boySecondaryAccent,
      textPrimary: boyTextPrimary,
      textSecondary: boyTextSecondary,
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
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  // Modern Luxury Nimantran Palette — Royal Wine, Champagne Gold & Warm Pearl
  static const Color primaryMaroon = Color(0xFF5B142A);
  static const Color primaryMaroonDark = Color(0xFF330916);
  static const Color primaryMaroonLight = Color(0xFF7D2240);
  static const Color primaryMaroonSoft = Color(0xFFF7ECEF);
  static const Color accentGold = Color(0xFFC6973B);
  static const Color accentGoldLight = Color(0xFFE5C67A);
  static const Color accentGoldSoft = Color(0xFFFBF5E7);
  static const Color softIvory = Color(0xFFF7F4EF);
  static const Color cardSurface = Color(0xFFFFFFFF);
  static const Color softBorder = Color(0xFFEAE4DC);
  static const Color inputBorder = Color(0xFFD8CFC4);
  static const Color textPrimary = Color(0xFF1F1619);
  static const Color textMuted = Color(0xFF6F6367);
  static const Color successGreen = Color(0xFF0F766E);
  static const Color successGreenSoft = Color(0xFFE6F6F4);
  static const Color infoBlue = Color(0xFF1D4ED8);
  static const Color infoBlueSoft = Color(0xFFEFF4FF);
  static const Color neutralPill = Color(0xFFF1ECE5);

  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF3B0B1B),
      Color(0xFF5B142A),
      Color(0xFF741F39),
    ],
  );

  static const LinearGradient goldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFD8AA4E),
      Color(0xFFB8862B),
    ],
  );

  static List<BoxShadow> softShadow({Color? color, double opacity = 0.06}) => [
        BoxShadow(
          color: (color ?? const Color(0xFF2B121A)).withValues(alpha: opacity),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
        BoxShadow(
          color: (color ?? const Color(0xFF2B121A)).withValues(alpha: opacity * 0.4),
          blurRadius: 4,
          offset: const Offset(0, 2),
        ),
      ];

  static const SystemUiOverlayStyle darkStatusIcons = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
  );

  static const SystemUiOverlayStyle lightStatusIcons = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
  );

  static ThemeData light() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: primaryMaroon,
      onPrimary: Colors.white,
      primaryContainer: primaryMaroonSoft,
      onPrimaryContainer: primaryMaroonDark,
      secondary: accentGold,
      onSecondary: Colors.white,
      secondaryContainer: accentGoldSoft,
      onSecondaryContainer: Color(0xFF1E293B),
      tertiary: infoBlue,
      onTertiary: Colors.white,
      tertiaryContainer: infoBlueSoft,
      onTertiaryContainer: Color(0xFF1D4ED8),
      error: Color(0xFFDC2626),
      onError: Colors.white,
      errorContainer: Color(0xFFFEF2F2),
      onErrorContainer: Color(0xFF991B1B),
      surface: cardSurface,
      onSurface: textPrimary,
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: Color(0xFFFAFAFB),
      surfaceContainer: Color(0xFFF5F6F8),
      surfaceContainerHigh: Color(0xFFEEEFF2),
      surfaceContainerHighest: Color(0xFFE5E7EB),
      onSurfaceVariant: textMuted,
      outline: inputBorder,
      outlineVariant: softBorder,
    );

    final baseFont = GoogleFonts.hindVadodara();
    final gujaratiTextTheme = GoogleFonts.hindVadodaraTextTheme(
      const TextTheme(
        bodyLarge: TextStyle(color: textPrimary, height: 1.38),
        bodyMedium: TextStyle(color: textPrimary, height: 1.36),
        bodySmall: TextStyle(color: textMuted, height: 1.34),
        titleLarge: TextStyle(
          color: textPrimary,
          fontWeight: FontWeight.w700,
          height: 1.32,
        ),
        titleMedium: TextStyle(
          color: textPrimary,
          fontWeight: FontWeight.w600,
          height: 1.32,
        ),
        titleSmall: TextStyle(
          color: textPrimary,
          fontWeight: FontWeight.w600,
          height: 1.3,
        ),
      ),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: baseFont.fontFamily,
      scaffoldBackgroundColor: softIvory,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: darkStatusIcons,
        shape: const Border(bottom: BorderSide(color: softBorder)),
        titleTextStyle: GoogleFonts.hindVadodara(
          color: textPrimary,
          fontSize: 19,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
          height: 1.3,
        ),
      ),
      textTheme: gujaratiTextTheme,
      cardTheme: CardThemeData(
        color: cardSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: softBorder),
        ),
        margin: EdgeInsets.zero,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: Colors.white,
        showDragHandle: false,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 10,
        shadowColor: const Color(0xFF2B121A).withValues(alpha: 0.16),
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        titleTextStyle: GoogleFonts.hindVadodara(
          color: textPrimary,
          fontSize: 18.5,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
          height: 1.25,
        ),
        contentTextStyle: GoogleFonts.hindVadodara(
          color: textMuted,
          fontSize: 13.8,
          height: 1.42,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: softBorder, width: 1.1),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 68,
        indicatorColor: primaryMaroonSoft,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: primaryMaroon, size: 24);
          }
          return const IconThemeData(color: textMuted, size: 23);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: primaryMaroon,
            );
          }
          return const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: textMuted,
          );
        }),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return primaryMaroon;
            return Colors.white;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return Colors.white;
            return textPrimary;
          }),
          side: WidgetStateProperty.all(
            const BorderSide(color: inputBorder),
          ),
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          textStyle: WidgetStateProperty.all(
            const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        hintStyle: TextStyle(color: textMuted.withValues(alpha: 0.65), fontSize: 14.5),
        labelStyle: const TextStyle(color: textMuted, fontSize: 14),
        floatingLabelStyle: const TextStyle(
          color: primaryMaroon,
          fontWeight: FontWeight.w600,
          fontSize: 13.5,
        ),
        prefixIconColor: textMuted,
        suffixIconColor: textMuted,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: inputBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: inputBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: primaryMaroon, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFC62828)),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryMaroon,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(0, 46),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primaryMaroon,
          backgroundColor: Colors.white,
          side: const BorderSide(color: inputBorder),
          minimumSize: const Size(0, 46),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primaryMaroon,
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.white,
        selectedColor: primaryMaroonSoft,
        side: const BorderSide(color: softBorder),
        surfaceTintColor: Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        labelStyle: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
          color: textPrimary,
        ),
        secondaryLabelStyle: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: primaryMaroon,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        elevation: 2,
      ),
      dividerTheme: const DividerThemeData(
        color: softBorder,
        thickness: 1,
        space: 1,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shadowColor: Colors.black.withValues(alpha: 0.14),
        menuPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        position: PopupMenuPosition.under,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: softBorder),
        ),
        textStyle: const TextStyle(
          color: textPrimary,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        labelTextStyle: WidgetStateProperty.all(
          const TextStyle(
            color: textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        textStyle: const TextStyle(
          color: textPrimary,
          fontSize: 14.5,
          fontWeight: FontWeight.w500,
        ),
        menuStyle: MenuStyle(
          backgroundColor: WidgetStateProperty.all(Colors.white),
          surfaceTintColor: WidgetStateProperty.all(Colors.transparent),
          elevation: WidgetStateProperty.all(8),
          padding: WidgetStateProperty.all(
            const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          ),
          shadowColor:
              WidgetStateProperty.all(Colors.black.withValues(alpha: 0.14)),
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: softBorder),
            ),
          ),
        ),
      ),
    );
  }
}

/// Luxury calligraphy wordmark used for the "Nimantran" brand name on dark
/// royal-wine hero headers (Events, Auth, and Splash screens).
class BrandWordmark extends StatelessWidget {
  final double fontSize;
  final double letterSpacing;

  const BrandWordmark({
    super.key,
    this.fontSize = 24,
    this.letterSpacing = 0.6,
  });

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFFFFFDF7),
          Color(0xFFF3D999),
          Color(0xFFD4A243),
        ],
        stops: [0.0, 0.52, 1.0],
      ).createShader(bounds),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Text(
          'Nimantran',
          style: GoogleFonts.festive(
            fontSize: fontSize * 1.28,
            fontWeight: FontWeight.w400,
            letterSpacing: letterSpacing * 0.4,
            height: 1.05,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

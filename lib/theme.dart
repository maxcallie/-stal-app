import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Kleuren van de stal-app.
class K {
  // Huisstijl van het stalbord: warm crème, donkere knoppen, groen als accent
  static const groen = Color(0xFF1E2420);
  static const donker = Color(0xFF14251A);
  static const accent = Color(0xFF3E7B4C);
  static const accentDonker = Color(0xFF2F6B3E);
  static const tekst = Color(0xFF1E2420);
  static const grijs = Color(0xFF5A615B);
  static const lijn = Color(0xFFE4DED2);
  static const achtergrond = Color(0xFFEFEBE2);
  static const vlak = Color(0xFFE2DCCF);
  static const weide = Color(0xFFDCE8D2);
  static const oranje = Color(0xFFC2410C);
  static const oranjeTekst = Color(0xFFA6460F);
  static const oranjeZacht = Color(0xFFFFF8F2);
  static const geelZacht = Color(0xFFFFF2DA);
  static const geelTekst = Color(0xFF8A5A12);
  static const blauwZacht = Color(0xFFE2EBF7);
  static const blauwTekst = Color(0xFF2F5A8A);
  static const groenZacht = Color(0xFFE6F2E3);
  static const groenTekst = Color(0xFF2E6B36);
  static const wit = Colors.white;
}

TextStyle kop(double size, {Color color = K.tekst, FontWeight weight = FontWeight.w700}) =>
    GoogleFonts.fraunces(fontSize: size, fontWeight: weight == FontWeight.w600 ? FontWeight.w700 : weight, color: color, height: 1.1);

TextStyle tekst(double size, {Color color = K.tekst, FontWeight weight = FontWeight.w400}) =>
    GoogleFonts.inter(fontSize: size, fontWeight: weight, color: color);

ThemeData bouwThema() {
  final basis = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: K.accent, primary: K.groen, secondary: K.accent, surface: K.wit),
    scaffoldBackgroundColor: K.achtergrond,
  );
  return basis.copyWith(
    appBarTheme: AppBarTheme(
      backgroundColor: K.achtergrond,
      surfaceTintColor: Colors.transparent,
      foregroundColor: K.tekst,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: GoogleFonts.fraunces(fontSize: 22, fontWeight: FontWeight.w700, color: K.tekst),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: K.wit,
      selectedColor: const Color(0xFFDCEBDD),
      side: const BorderSide(color: K.lijn),
      shape: const StadiumBorder(),
      labelStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: K.tekst),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => K.wit),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? K.accent : const Color(0xFFCFC8BA)),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    dividerColor: K.lijn,
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: K.achtergrond, surfaceTintColor: Colors.transparent),
    dialogTheme: const DialogThemeData(backgroundColor: K.achtergrond, surfaceTintColor: Colors.transparent),
    textTheme: GoogleFonts.interTextTheme(basis.textTheme).apply(bodyColor: K.tekst, displayColor: K.tekst),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: K.wit,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: K.lijn)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: K.lijn)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: K.accentDonker, width: 2)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: K.groen,
        foregroundColor: K.wit,
        minimumSize: const Size(44, 48),
        shape: const StadiumBorder(),
        textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: K.groen,
        minimumSize: const Size(44, 48),
        shape: const StadiumBorder(),
        side: const BorderSide(color: Color(0xFFCFC8BA)),
        backgroundColor: K.wit,
        textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

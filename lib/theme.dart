import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Kleuren van de stal-app.
class K {
  // Huisstijl: lichtgrijs, zwarte panelen, zachte munt/lavendel/perzik-accenten
  static const groen = Color(0xFF111111); // hoofdkleur: zwart
  static const donker = Color(0xFF0B0B0B);
  static const accent = Color(0xFF2F8C7B); // diep munt voor tekst en iconen
  static const accentDonker = Color(0xFF111111);
  static const tekst = Color(0xFF111111);
  static const grijs = Color(0xFF6E6E6E);
  static const lijn = Color(0xFFE2E2E2);
  static const achtergrond = Color(0xFFEDEDED);
  static const vlak = Color(0xFFE4E4E4);
  static const paneel = Color(0xFF111111);
  static const paneelVak = Color(0xFF1E1E1E);
  static const munt = Color(0xFFCDE8E2);
  static const lavendel = Color(0xFFE4D8F6);
  static const perzik = Color(0xFFFBE0B4);
  static const weide = Color(0xFFDCE8D2);
  static const oranje = Color(0xFFC2410C);
  static const oranjeTekst = Color(0xFF9A4A0C);
  static const oranjeZacht = Color(0xFFFFF4E4);
  static const geelZacht = Color(0xFFFBE0B4);
  static const geelTekst = Color(0xFF7A4E0C);
  static const blauwZacht = Color(0xFFE4D8F6);
  static const blauwTekst = Color(0xFF4F3A7A);
  static const groenZacht = Color(0xFFCDE8E2);
  static const groenTekst = Color(0xFF1F6457);
  static const wit = Colors.white;
}

TextStyle kop(double size, {Color color = K.tekst, FontWeight weight = FontWeight.w600}) =>
    GoogleFonts.manrope(fontSize: size, fontWeight: weight == FontWeight.w700 ? FontWeight.w700 : FontWeight.w600, color: color, height: 1.1, letterSpacing: -size * 0.025);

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
      titleTextStyle: GoogleFonts.manrope(fontSize: 20, fontWeight: FontWeight.w700, color: K.tekst),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: K.wit,
      selectedColor: K.munt,
      side: const BorderSide(color: K.lijn),
      shape: const StadiumBorder(),
      labelStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: K.tekst),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => K.wit),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? K.accent : const Color(0xFFCFCFCF)),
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
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: K.lijn)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: K.lijn)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: K.accentDonker, width: 2)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: K.groen,
        foregroundColor: K.wit,
        minimumSize: const Size(44, 52),
        shape: const StadiumBorder(),
        textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: K.groen,
        minimumSize: const Size(44, 48),
        shape: const StadiumBorder(),
        side: const BorderSide(color: K.groen, width: 1.5),
        backgroundColor: K.wit,
        textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: K.paneel, shape: StadiumBorder()),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? K.paneel : K.wit),
        foregroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? K.wit : K.tekst),
        side: WidgetStateProperty.all(const BorderSide(color: K.groen, width: 1.5)),
      ),
    ),
  );
}

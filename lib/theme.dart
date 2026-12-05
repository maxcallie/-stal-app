import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Kleuren van de stal-app.
class K {
  static const groen = Color(0xFF1F3D2B);
  static const donker = Color(0xFF14251A);
  static const accent = Color(0xFF3FA34D);
  static const accentDonker = Color(0xFF2E7D3A);
  static const tekst = Color(0xFF17231B);
  static const grijs = Color(0xFF5B6B60);
  static const lijn = Color(0xFFE3E9E1);
  static const achtergrond = Color(0xFFF3F5F0);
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

TextStyle kop(double size, {Color color = K.tekst, FontWeight weight = FontWeight.w600}) =>
    GoogleFonts.outfit(fontSize: size, fontWeight: weight, color: color, height: 1.15);

TextStyle tekst(double size, {Color color = K.tekst, FontWeight weight = FontWeight.w400}) =>
    GoogleFonts.inter(fontSize: size, fontWeight: weight, color: color);

ThemeData bouwThema() {
  final basis = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: K.accent, primary: K.groen, surface: K.wit),
    scaffoldBackgroundColor: K.achtergrond,
  );
  return basis.copyWith(
    textTheme: GoogleFonts.interTextTheme(basis.textTheme).apply(bodyColor: K.tekst, displayColor: K.tekst),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFFFAFBF9),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFD3DBD1))),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFD3DBD1))),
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
        side: const BorderSide(color: Color(0xFFCBD5C8)),
        textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

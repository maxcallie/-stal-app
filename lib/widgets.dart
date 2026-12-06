import 'package:google_fonts/google_fonts.dart';
import 'dart:ui';

import 'package:flutter/material.dart';

import 'db.dart';
import 'models.dart';
import 'theme.dart';

/// Mat glas (Liquid Glass-stijl) voor zwevende bediening.
class Glas extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius radius;
  final bool donker;

  const Glas({super.key, required this.child, this.padding = EdgeInsets.zero, this.radius = const BorderRadius.all(Radius.circular(999)), this.donker = false});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: donker ? const [Color(0xC42A2A2A), Color(0xCC0A0A0A)] : const [Color(0xB3FFFFFF), Color(0x73FFFFFF)],
            ),
            border: Border.all(color: donker ? const Color(0x2EFFFFFF) : const Color(0xD9FFFFFF)),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Kaart van mat glas. Wit standaard; met een kleur wordt het getint glas.
class Kaart extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color kleur;
  final Color? rand;

  const Kaart({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.kleur = K.wit, this.rand});

  @override
  Widget build(BuildContext context) => GlasVlak(kleur: kleur, padding: padding, rand: rand, child: child);
}

/// Mat glas met blur, een lichte rand en een zachte glans van linksboven.
class GlasVlak extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color kleur;
  final Color? rand;
  final double radius;
  const GlasVlak({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.kleur = K.wit, this.rand, this.radius = 28});

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    return ClipRRect(
      borderRadius: r,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: r,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [kleur.withValues(alpha: kleur == K.wit ? 0.78 : 0.88), kleur.withValues(alpha: kleur == K.wit ? 0.52 : 0.66)],
            ),
            border: Border.all(color: rand ?? const Color(0xCCFFFFFF), width: 1.2),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Achtergrond van de app: lichtgrijs met zachte kleurvlekken, zodat het glas
/// er echt als glas uitziet.
class GlasAchtergrond extends StatelessWidget {
  const GlasAchtergrond({super.key});

  Widget _vlek(Color kleur, double grootte) => Container(
        width: grootte,
        height: grootte,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [kleur, kleur.withValues(alpha: 0)]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF3F3F1), Color(0xFFE6E6E4)]),
        ),
        child: Stack(clipBehavior: Clip.hardEdge, children: [
          Positioned(top: -120, right: -140, child: _vlek(const Color(0xAAB8E3D9), 420)),
          Positioned(top: 260, left: -170, child: _vlek(const Color(0x99D9C8F5), 420)),
          Positioned(bottom: -140, right: -120, child: _vlek(const Color(0x99FAD7A0), 440)),
        ]),
      ),
    );
  }
}

class Pil extends StatelessWidget {
  final String label;
  final Color achter;
  final Color voor;
  const Pil(this.label, {super.key, this.achter = K.wit, this.voor = K.tekst});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: achter.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(999), border: Border.all(color: const Color(0xCCFFFFFF))),
        child: Text(label, style: tekst(12, color: voor, weight: FontWeight.w600)),
      );
}

/// Ronde avatar: foto als die er is, anders de tekening in de juiste vachtkleur.
class PaardAvatar extends StatelessWidget {
  final Paard paard;
  final double grootte;
  const PaardAvatar(this.paard, {super.key, this.grootte = 54});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: grootte,
      height: grootte,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: K.wit, width: 2),
        boxShadow: const [BoxShadow(color: Color(0x1F172318), blurRadius: 8, offset: Offset(0, 2))],
      ),
      child: ClipOval(child: PaardBeeld(paard)),
    );
  }
}

/// Foto van het paard (passend bijgesneden), of de tekening als er geen foto is.
class PaardBeeld extends StatelessWidget {
  final Paard paard;
  final BoxFit fit;
  const PaardBeeld(this.paard, {super.key, this.fit = BoxFit.cover});

  @override
  Widget build(BuildContext context) {
    final tekening = PaardTekening(vacht: paard.vacht, bles: paard.bles);
    if (paard.fotoPad == null) return tekening;
    return FutureBuilder<String?>(
      future: Db.fotoUrl(paard.fotoPad),
      builder: (context, snap) {
        final url = snap.data;
        if (url == null) return tekening;
        return Image.network(url, fit: fit, width: double.infinity, height: double.infinity, errorBuilder: (_, __, ___) => tekening);
      },
    );
  }
}

/// Getekend paardenhoofd (van opzij) op een zachte achtergrond in de vachtkleur.
class PaardTekening extends StatelessWidget {
  final String vacht;
  final bool bles;
  const PaardTekening({super.key, required this.vacht, this.bles = false});

  @override
  Widget build(BuildContext context) {
    final k = vachtKleuren[vacht] ?? vachtKleuren['bruin']!;
    return ColoredBox(
      color: k.$4,
      child: CustomPaint(painter: _HoofdSchilder(k.$2, k.$3, bles, vacht), size: Size.infinite),
    );
  }
}

class _HoofdSchilder extends CustomPainter {
  final Color vacht, manen;
  final bool bles;
  final String soort;
  _HoofdSchilder(this.vacht, this.manen, this.bles, this.soort);

  @override
  void paint(Canvas canvas, Size size) {
    // Tekening in een vak van 100×100, onderaan gecentreerd en passend gemaakt
    final s = (size.shortestSide * 0.92) / 100;
    canvas.save();
    canvas.translate((size.width - 100 * s) / 2 + 4 * s, size.height - 100 * s + 2 * s);
    canvas.scale(s);
    final hoofd = Path()
      ..moveTo(68, 16)
      ..cubicTo(60, 12, 51, 15, 45, 22)
      ..lineTo(26, 45)
      ..cubicTo(20, 52, 17, 59, 19, 65)
      ..cubicTo(21, 71, 28, 73, 34, 71)
      ..lineTo(44, 67)
      ..cubicTo(49, 74, 53, 86, 55, 100)
      ..lineTo(88, 100)
      ..cubicTo(88, 78, 85, 56, 81, 41)
      ..cubicTo(78, 30, 75, 22, 68, 16)
      ..close();
    final maan = Path()
      ..moveTo(74, 20)
      ..cubicTo(84, 32, 90, 54, 92, 100)
      ..lineTo(84, 100)
      ..cubicTo(82, 62, 78, 42, 70, 28)
      ..close();
    final oor = Path()
      ..moveTo(64, 17)
      ..lineTo(67, 4)
      ..lineTo(73, 19)
      ..close();
    canvas.drawPath(maan, Paint()..color = manen);
    canvas.drawPath(hoofd, Paint()..color = vacht);
    canvas.drawPath(oor, Paint()..color = vacht);
    // Bont: grote vlekken; appaloosa: stippen
    if (soort == 'bont') {
      canvas.save();
      canvas.clipPath(hoofd);
      final vlek = Paint()..color = const Color(0xFF6B3F24);
      canvas.drawOval(const Rect.fromLTWH(56, 40, 40, 34), vlek);
      canvas.drawOval(const Rect.fromLTWH(46, 82, 30, 24), vlek);
      canvas.restore();
    } else if (soort == 'appaloosa') {
      canvas.save();
      canvas.clipPath(hoofd);
      final stip = Paint()..color = const Color(0xFF5A4636);
      for (final o in const [Offset(62, 50), Offset(72, 62), Offset(66, 78), Offset(78, 84), Offset(58, 90), Offset(80, 48), Offset(70, 92)]) {
        canvas.drawCircle(o, 2.6, stip);
      }
      canvas.restore();
    }
    if (bles) {
      final b = Path()
        ..moveTo(44, 25)
        ..cubicTo(40, 34, 32, 46, 27, 58)
        ..lineTo(31, 60)
        ..cubicTo(36, 49, 43, 37, 47, 27)
        ..close();
      canvas.drawPath(b, Paint()..color = const Color(0xFFF4EFE6));
    }
    // kaaklijn, oog, neusgat
    canvas.drawPath(
      Path()
        ..moveTo(44, 67)
        ..cubicTo(48, 60, 52, 52, 60, 48),
      Paint()
        ..color = const Color(0x1F000000)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    canvas.drawCircle(const Offset(52, 35), 2.6, Paint()..color = const Color(0xFF1A1210));
    canvas.drawOval(Rect.fromCenter(center: const Offset(25, 62), width: 4, height: 2.8), Paint()..color = const Color(0x991A1210));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _HoofdSchilder old) => old.vacht != vacht || old.bles != bles || old.soort != soort;
}

/// Klein dekentje in de kleur van de soort deken.
class DekenIcoon extends StatelessWidget {
  final DekenSoort soort;
  final double breedte;
  const DekenIcoon(this.soort, {super.key, this.breedte = 28});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size(breedte, breedte * 2 / 3), painter: _DekenSchilder(dekenKleuren[soort]!.$1, soort == DekenSoort.geen));
}

class _DekenSchilder extends CustomPainter {
  final Color kleur;
  final bool geen;
  _DekenSchilder(this.kleur, this.geen);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 48;
    canvas.scale(s);
    final deken = Path()
      ..moveTo(6, 8)
      ..quadraticBezierTo(24, 2, 42, 8)
      ..lineTo(44, 24)
      ..quadraticBezierTo(24, 31, 4, 24)
      ..close();
    if (geen) {
      canvas.drawPath(
        deken,
        Paint()
          ..color = kleur
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
      canvas.drawLine(const Offset(10, 26), const Offset(38, 6), Paint()
        ..color = kleur
        ..strokeWidth = 2.5);
      return;
    }
    canvas.drawPath(deken, Paint()..color = kleur);
    canvas.drawLine(const Offset(17, 6), const Offset(16, 28), Paint()
      ..color = const Color(0x99FFFFFF)
      ..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(covariant _DekenSchilder old) => old.kleur != kleur || old.geen != geen;
}

class Sectiekop extends StatelessWidget {
  final String titel;
  final String? actie;
  final VoidCallback? onActie;
  const Sectiekop(this.titel, {super.key, this.actie, this.onActie});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            Expanded(child: Text(titel, style: kop(17))),
            if (actie != null)
              TextButton(onPressed: onActie, child: Text(actie!, style: tekst(13, color: K.accentDonker, weight: FontWeight.w600))),
          ],
        ),
      );
}

class Labelveld extends StatelessWidget {
  final String label;
  final String waarde;
  final Color achter;
  final Color labelKleur;
  final IconData? icoon;
  const Labelveld({super.key, required this.label, required this.waarde, required this.achter, required this.labelKleur, this.icoon});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: achter.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(22), border: Border.all(color: const Color(0xB3FFFFFF))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              if (icoon != null) ...[Icon(icoon, size: 14, color: labelKleur), const SizedBox(width: 5)],
              Flexible(child: Text(label, style: tekst(11, color: labelKleur, weight: FontWeight.w700))),
            ]),
            const SizedBox(height: 3),
            Text(waarde.isEmpty ? 'Geen' : waarde, style: tekst(14, weight: FontWeight.w600)),
          ],
        ),
      );
}

void toonMelding(BuildContext context, String tekstje, {bool fout = false}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(tekstje),
    backgroundColor: fout ? K.oranje : K.paneel,
  ));
}

Future<bool> bevestig(BuildContext context, String titel, String vraag, {String ja = 'Ja'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(titel),
      content: Text(vraag),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuleren')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(ja)),
      ],
    ),
  );
  return r ?? false;
}


/// Rond icoon met een dunne rand, zoals in de rest van de app.
class RingIcoon extends StatelessWidget {
  final IconData icoon;
  final double grootte;
  final Color kleur;
  final Color? vulling;
  const RingIcoon(this.icoon, {super.key, this.grootte = 40, this.kleur = K.tekst, this.vulling});

  @override
  Widget build(BuildContext context) => Container(
        width: grootte,
        height: grootte,
        decoration: BoxDecoration(color: vulling, shape: BoxShape.circle, border: Border.all(color: kleur, width: 1.5)),
        child: Icon(icoon, size: grootte * 0.48, color: kleur),
      );
}

/// Zwart paneel met afgeronde hoeken.
class Paneel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const Paneel({super.key, required this.child, this.padding = const EdgeInsets.all(14)});

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(30),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xEB2B2B2B), Color(0xF5080808)],
              ),
              border: Border.all(color: const Color(0x29FFFFFF)),
            ),
            child: child,
          ),
        ),
      );
}

/// Rij in een zwart paneel: iets lichter zwart, afgerond.
class PaneelRij extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  const PaneelRij({super.key, required this.child, this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0x14FFFFFF),
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), border: Border.all(color: const Color(0x1FFFFFFF))),
            child: child,
          ),
        ),
      );
}

/// Twee knoppen als één geheel: links een omlijnde pil, rechts een gevulde,
/// met een klein zwart knooppunt ertussen.
class PilPaar extends StatelessWidget {
  final (String, IconData, VoidCallback?, Color) links;
  final (String, IconData, VoidCallback?, Color) rechts;
  final bool linksAan, rechtsAan;
  final IconData midden;
  const PilPaar({super.key, required this.links, required this.rechts, this.linksAan = true, this.rechtsAan = true, this.midden = Icons.swap_horiz_rounded});

  Widget _pil((String, IconData, VoidCallback?, Color) k, bool icoonLinks, bool aan) {
    final (label, icoon, onTap, kleur) = k;
    final inhoud = [
      RingIcoon(icoon, grootte: 40, kleur: aan ? K.tekst : K.grijs, vulling: K.wit.withValues(alpha: aan ? 0.0 : 0.0)),
      const SizedBox(width: 10),
      Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: tekst(14.5, weight: FontWeight.w700, color: aan ? K.tekst : K.grijs))),
    ];
    return Expanded(
      child: Semantics(
        button: true,
        selected: aan,
        label: label,
        excludeSemantics: true,
        child: Material(
          color: aan ? kleur.withValues(alpha: kleur == K.achtergrond ? 0.55 : 0.92) : const Color(0x8CFFFFFF),
          shape: StadiumBorder(side: BorderSide(color: aan ? K.tekst : const Color(0xD9FFFFFF), width: 1.5)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Container(
              height: 56,
              padding: const EdgeInsets.symmetric(horizontal: 7),
              child: Row(
                mainAxisAlignment: icoonLinks ? MainAxisAlignment.start : MainAxisAlignment.end,
                children: icoonLinks ? inhoud : [const SizedBox(width: 8), ...inhoud.reversed],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(alignment: Alignment.center, children: [
      Row(children: [
        _pil(links, true, linksAan),
        const SizedBox(width: 18),
        _pil(rechts, false, rechtsAan),
      ]),
      IgnorePointer(
        child: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(color: K.paneel, shape: BoxShape.circle, border: Border.all(color: const Color(0xE6FFFFFF), width: 3)),
          child: Icon(midden, size: 15, color: K.wit),
        ),
      ),
    ]);
  }
}


/// Het Stalplan-logo: kalenderblad met hoefijzer.
class StalplanLogo extends StatelessWidget {
  final double grootte;
  const StalplanLogo({super.key, this.grootte = 48});

  @override
  Widget build(BuildContext context) => Image.asset('assets/logo.png', width: grootte, height: grootte, semanticLabel: 'Stalplan');
}

/// Woordmerk "stalplan." voor koppen.
class StalplanMerk extends StatelessWidget {
  final double grootte;
  const StalplanMerk({super.key, this.grootte = 22});

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Stalplan',
        child: ExcludeSemantics(
          child: Text('stalplan.', style: GoogleFonts.manrope(fontSize: grootte * 0.9, fontWeight: FontWeight.w800, color: const Color(0xFF111111), height: 1.1, letterSpacing: -0.3)),
        ),
      );
}

// ---------- Laptop en telefoon ----------

/// Vanaf deze breedte krijgt de app de laptopindeling: zijbalk links en
/// kaarten naast elkaar.
const double breedVanaf = 900;

bool isBreed(BuildContext context) => MediaQuery.sizeOf(context).width >= breedVanaf;

/// Twee kolommen naast elkaar op een laptop, onder elkaar op een telefoon.
class Kolommen extends StatelessWidget {
  final List<Widget> links;
  final List<Widget> rechts;
  final int flexLinks;
  final int flexRechts;
  const Kolommen({super.key, required this.links, required this.rechts, this.flexLinks = 3, this.flexRechts = 2});

  @override
  Widget build(BuildContext context) {
    if (!isBreed(context)) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...links, ...rechts]);
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(flex: flexLinks, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: links)),
      const SizedBox(width: 20),
      Expanded(flex: flexRechts, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rechts)),
    ]);
  }
}

/// Opent een scherm: op een laptop als paneel aan de rechterkant, op een
/// telefoon als gewone pagina.
Future<T?> openPaneel<T>(BuildContext context, Widget scherm) {
  if (!isBreed(context)) {
    return Navigator.push<T>(context, MaterialPageRoute(builder: (_) => scherm));
  }
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Sluiten',
    barrierColor: const Color(0x33000000),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (c, _, __) => SafeArea(
      child: Align(
        alignment: Alignment.centerRight,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            width: 460,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: Material(color: K.achtergrond, child: scherm),
            ),
          ),
        ),
      ),
    ),
    transitionBuilder: (c, anim, _, child) => SlideTransition(
      position: Tween(begin: const Offset(0.15, 0), end: Offset.zero).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
      child: FadeTransition(opacity: anim, child: child),
    ),
  );
}

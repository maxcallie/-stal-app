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
            color: donker ? const Color(0xB814251A) : const Color(0x8CFFFFFF),
            borderRadius: radius,
            border: Border.all(color: donker ? const Color(0x38FFFFFF) : const Color(0xB3FFFFFF)),
          ),
          child: child,
        ),
      ),
    );
  }
}

class Kaart extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color kleur;
  final Color? rand;

  const Kaart({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.kleur = K.wit, this.rand});

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: kleur,
          borderRadius: BorderRadius.circular(20),
          border: rand == null ? null : Border.all(color: rand!),
          boxShadow: const [BoxShadow(color: Color(0x14172318), blurRadius: 20, offset: Offset(0, 6))],
        ),
        child: child,
      );
}

class Pil extends StatelessWidget {
  final String label;
  final Color achter;
  final Color voor;
  const Pil(this.label, {super.key, this.achter = const Color(0xFFF0F3EE), this.voor = const Color(0xFF3E4C42)});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: achter, borderRadius: BorderRadius.circular(999)),
        child: Text(label, style: tekst(12, color: voor, weight: FontWeight.w600)),
      );
}

class PaardAvatar extends StatelessWidget {
  final Paard paard;
  final double grootte;
  const PaardAvatar(this.paard, {super.key, this.grootte = 54});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: Db.fotoUrl(paard.fotoPad),
      builder: (context, snap) {
        final url = snap.data;
        return Container(
          width: grootte,
          height: grootte,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: tintVoor(paard.naam),
            border: Border.all(color: K.wit, width: 2),
            boxShadow: const [BoxShadow(color: Color(0x1F172318), blurRadius: 8, offset: Offset(0, 2))],
            image: url == null ? null : DecorationImage(image: NetworkImage(url), fit: BoxFit.cover),
          ),
          alignment: Alignment.center,
          child: url == null ? Text(paard.initiaal, style: kop(grootte * 0.34, color: K.groen, weight: FontWeight.w700)) : null,
        );
      },
    );
  }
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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: achter, borderRadius: BorderRadius.circular(14)),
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
    backgroundColor: fout ? K.oranje : K.groen,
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

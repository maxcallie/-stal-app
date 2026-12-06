import 'package:flutter/material.dart';

import '../adres.dart';
import '../db.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'platform.dart';

/// Kies een stal (als je bij meerdere stallen hoort, of als platformbeheerder).
class StalKeuzeScherm extends StatelessWidget {
  const StalKeuzeScherm({super.key});

  @override
  Widget build(BuildContext context) {
    final lijst = Db.mijnLocaties;
    return Scaffold(
      backgroundColor: K.achtergrond,
      body: Stack(children: [
        const Positioned.fill(child: GlasAchtergrond()),
        SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 32, 20, 32),
                children: [
                  const Align(alignment: Alignment.centerLeft, child: StalplanMerk(grootte: 26)),
                  const SizedBox(height: 22),
                  Text('Kies een stal', style: kop(32, weight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text(lijst.isEmpty ? 'Er zijn nog geen stallen.' : 'Je hoort bij meerdere stallen. Waar wil je naartoe?',
                      style: tekst(14.5, color: K.grijs)),
                  const SizedBox(height: 18),
                  for (final l in lijst) ...[
                    StalKaart(locatie: l, onTap: () => gaNaarStal(l.slug)),
                    const SizedBox(height: 10),
                  ],
                  if (Db.isPlatform) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PlatformScherm())),
                      icon: const Icon(Icons.hub_outlined),
                      label: const Text('Platform beheren'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

class StalKaart extends StatelessWidget {
  final Locatie locatie;
  final VoidCallback onTap;
  final bool huidig;
  const StalKaart({super.key, required this.locatie, required this.onTap, this.huidig = false});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: locatie.naam,
      excludeSemantics: true,
      child: Material(
        color: huidig ? K.munt : const Color(0xB3FFFFFF),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: const BorderSide(color: Color(0xD9FFFFFF))),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            child: Row(children: [
              const RingIcoon(Icons.house_siding_outlined, grootte: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Flexible(child: Text(locatie.naam, overflow: TextOverflow.ellipsis, style: tekst(16, weight: FontWeight.w700))),
                    if (locatie.isTest) ...[const SizedBox(width: 8), const Pil('test', achter: K.lavendel)],
                  ]),
                  Text('stalplan.nl/${locatie.slug}', style: tekst(12.5, color: K.grijs)),
                ]),
              ),
              Icon(huidig ? Icons.check_rounded : Icons.chevron_right_rounded, color: K.grijs),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Wisselen van stal vanuit de app.
Future<void> kiesAndereStal(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.8),
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
          Text('Stal kiezen', style: kop(22, weight: FontWeight.w700)),
          const SizedBox(height: 12),
          for (final l in Db.mijnLocaties) ...[
            StalKaart(
              locatie: l,
              huidig: l.id == Db.locatie?.id,
              onTap: () {
                Navigator.pop(c);
                if (l.id != Db.locatie?.id) gaNaarStal(l.slug);
              },
            ),
            const SizedBox(height: 8),
          ],
          if (Db.isPlatform) ...[
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(c);
                Navigator.push(context, MaterialPageRoute(builder: (_) => const PlatformScherm()));
              },
              icon: const Icon(Icons.hub_outlined),
              label: const Text('Platform beheren'),
            ),
          ],
        ]),
      ),
    ),
  );
}

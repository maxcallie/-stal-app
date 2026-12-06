import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../db.dart';
import '../models.dart';
import '../theme.dart';
import '../verdeling.dart';
import '../widgets.dart';
import 'deel_overzicht.dart';

/// Maandoverzicht voor de beheerder: hoeveel diensten er waren, wie wat deed,
/// wat er nog open staat en hoe de afgelopen maanden verliepen.
class MaandOverzicht extends StatefulWidget {
  final DateTime maand;
  const MaandOverzicht({super.key, required this.maand});
  @override
  State<MaandOverzicht> createState() => _MaandOverzichtState();
}

class _MaandOverzichtState extends State<MaandOverzicht> {
  late DateTime _maand = DateTime(widget.maand.year, widget.maand.month);

  bool _inMaand(DateTime d, DateTime m) => d.year == m.year && d.month == m.month;

  String _maandNaam(DateTime m) {
    final s = DateFormat('MMMM yyyy', 'nl').format(m);
    return s[0].toUpperCase() + s.substring(1);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: K.achtergrond,
      appBar: AppBar(title: const Text('Maandoverzicht'), backgroundColor: Colors.transparent),
      extendBodyBehindAppBar: false,
      body: Stack(children: [
        const Positioned.fill(child: GlasAchtergrond()),
        StreamBuilder<List<Dienst>>(
          stream: Db.diensten(),
          builder: (context, snap) => StreamBuilder<List<Stalgenoot>>(
          stream: Db.stalgenoten(),
          builder: (context, sg) => StreamBuilder<List<Paard>>(
          stream: Db.paarden(),
          builder: (context, ps) {
            final alle = snap.data ?? const <Dienst>[];
            final inMaand = alle.where((d) => _inMaand(d.begintOp, _maand)).toList()..sort((a, b) => a.begintOp.compareTo(b.begintOp));
            final open = inMaand.where((d) => d.open).toList();
            final stand = maandStand(_maand, alle, sg.data ?? const [], ps.data ?? const []);
            final bezet = stand.bezet;
            final procent = inMaand.isEmpty ? 0 : (bezet * 100 / inMaand.length).round();

            return Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
              children: [
                // Maand kiezen
                Row(children: [
                  Expanded(child: Text(_maandNaam(_maand), style: kop(28, weight: FontWeight.w700))),
                  IconButton(
                    tooltip: 'Vorige maand',
                    onPressed: () => setState(() => _maand = DateTime(_maand.year, _maand.month - 1)),
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  IconButton(
                    tooltip: 'Volgende maand',
                    onPressed: () => setState(() => _maand = DateTime(_maand.year, _maand.month + 1)),
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ]),
                const SizedBox(height: 4),
                Align(alignment: Alignment.centerLeft, child: SizedBox(width: isBreed(context) ? null : double.infinity, child: FilledButton.icon(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DeelOverzichtScherm(maand: _maand, stand: stand, open: open))),
                  icon: const Icon(Icons.ios_share_rounded),
                  label: const Text('Delen als afbeelding'),
                ))),
                const SizedBox(height: 12),
                if (isBreed(context))
                  Row(children: [
                    _Tegel(getal: '${inMaand.length}', label: 'diensten'),
                    const SizedBox(width: 12),
                    _Tegel(getal: '$procent%', label: 'bezet ($bezet)'),
                    const SizedBox(width: 12),
                    _Tegel(getal: '${open.length}', label: 'nog open', kleur: open.isEmpty ? K.tekst : K.oranjeTekst),
                    const SizedBox(width: 12),
                    _Tegel(getal: getal(stand.perPaard), label: 'diensten per paard'),
                  ])
                else ...[
                  Row(children: [
                    _Tegel(getal: '${inMaand.length}', label: 'diensten'),
                    const SizedBox(width: 8),
                    _Tegel(getal: '$procent%', label: 'bezet ($bezet)'),
                  ]),
                  const SizedBox(height: 8),
                  Row(children: [
                    _Tegel(getal: '${open.length}', label: 'nog open', kleur: open.isEmpty ? K.tekst : K.oranjeTekst),
                    const SizedBox(width: 8),
                    _Tegel(getal: getal(stand.perPaard), label: 'diensten per paard'),
                  ]),
                ],
                const SizedBox(height: 14),
                Kolommen(
                  links: [
                    _PerPersoonKaart(stand: stand),
                    const SizedBox(height: 14),
                  ],
                  rechts: [
                    _OpenKaart(open: open),
                    const SizedBox(height: 14),
                    _VerloopKaart(alle: alle, tot: _maand),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Wie een dienst deed, haalt de app uit de agenda (locatie of omschrijving) en koppelt dat aan een stalgenoot via naam of bijnaam. '
                  'Je eerlijke deel hangt af van je aantal paarden; bijrijders tellen niet mee.',
                  style: tekst(12, color: K.grijs).copyWith(height: 1.45),
                ),
              ],
            ),
            ),
            );
          },
        ),
        ),
        ),
      ]),
    );
  }
}

class _Tegel extends StatelessWidget {
  final String getal, label;
  final Color kleur;
  const _Tegel({required this.getal, required this.label, this.kleur = K.tekst});

  @override
  Widget build(BuildContext context) => Expanded(
        child: GlasVlak(
          radius: 24,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(getal, style: kop(28, color: kleur, weight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(label, style: tekst(12.5, color: K.grijs, weight: FontWeight.w500)),
          ]),
        ),
      );
}

class _PerPersoonKaart extends StatelessWidget {
  final MaandStand stand;
  const _PerPersoonKaart({required this.stand});

  static const _paars = Color(0xFF8B79C9);

  @override
  Widget build(BuildContext context) {
    final mensen = stand.mensen;
    final schaal = mensen.fold<double>(1, (a, p) => math.max(a, math.max(p.gedaan, p.verwacht * 1.2)));
    return Kaart(
      kleur: K.munt,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('Per persoon', style: kop(18, weight: FontWeight.w700))),
          const _Legenda(kleur: K.paneel, label: 'buiten'),
          const SizedBox(width: 10),
          const _Legenda(kleur: _paars, label: 'binnen'),
        ]),
        const SizedBox(height: 12),
        if (mensen.isEmpty) Text('Nog niemand telt mee. Koppel paarden aan hun eigenaar.', style: tekst(14, color: K.grijs)),
        for (final p in mensen) ...[
          Row(children: [
            SizedBox(
              width: 92,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.stalgenoot.naam, maxLines: 1, overflow: TextOverflow.ellipsis, style: tekst(14, weight: FontWeight.w700)),
                Text(p.telt ? '${p.paarden} paard${p.paarden == 1 ? '' : 'en'}' : 'telt niet mee', style: tekst(10.5, color: K.grijs, weight: FontWeight.w600)),
              ]),
            ),
            Expanded(
              child: LayoutBuilder(builder: (context, c) {
                final b = c.maxWidth * p.buiten / schaal;
                final i = c.maxWidth * p.binnen / schaal;
                return SizedBox(
                  height: 22,
                  child: Stack(children: [
                    Container(decoration: BoxDecoration(color: const Color(0x80FFFFFF), borderRadius: BorderRadius.circular(99))),
                    Row(children: [
                      if (p.buiten > 0)
                        Container(
                          width: b,
                          decoration: BoxDecoration(
                            color: K.paneel,
                            borderRadius: BorderRadius.horizontal(left: const Radius.circular(99), right: Radius.circular(p.binnen == 0 ? 99 : 0)),
                          ),
                        ),
                      if (p.binnen > 0)
                        Container(
                          width: i,
                          decoration: BoxDecoration(
                            color: _paars,
                            borderRadius: BorderRadius.horizontal(right: const Radius.circular(99), left: Radius.circular(p.buiten == 0 ? 99 : 0)),
                          ),
                        ),
                    ]),
                    if (p.verwacht > 0)
                      Positioned(left: c.maxWidth * p.verwacht / schaal - 1, top: 0, bottom: 0, child: Container(width: 2, color: const Color(0x99111111))),
                  ]),
                );
              }),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 52,
              child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(getal(p.gedaan), style: kop(17, weight: FontWeight.w700)),
                if (p.telt) Text('van ${getal(p.verwacht)}', style: tekst(11, color: K.grijs, weight: FontWeight.w600)),
              ]),
            ),
          ]),
          Padding(
            padding: const EdgeInsets.only(left: 92, top: 3),
            child: Row(children: [
              Text('${getal(p.buiten)} buiten · ${getal(p.binnen)} binnen', style: tekst(11.5, color: K.grijs)),
              const Spacer(),
              if (p.telt) Text(p.label.tekst, style: tekst(11.5, weight: FontWeight.w800, color: _labelKleur(p.label))),
            ]),
          ),
          for (final n in p.notities)
            Padding(
              padding: const EdgeInsets.only(left: 92, top: 3),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(padding: EdgeInsets.only(top: 1), child: Icon(Icons.info_outline_rounded, size: 13, color: Color(0xFF2F8C7B))),
                const SizedBox(width: 4),
                Expanded(child: Text(n, style: tekst(11.5, color: const Color(0xFF2F6B5E), weight: FontWeight.w600))),
              ]),
            ),
          const SizedBox(height: 12),
        ],
        if (stand.onbekend.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'Niet herkend: ${stand.onbekend.entries.map((e) => '${e.key} (${getal(e.value)})').join(', ')}. '
              'Voeg ze toe als stalgenoot of als andere schrijfwijze.',
              style: tekst(12, color: K.oranjeTekst).copyWith(height: 1.4),
            ),
          ),
        Text('Het streepje is het eerlijke deel: ${getal(stand.perPaard)} diensten per paard deze maand.',
            style: tekst(12, color: K.grijs).copyWith(height: 1.4)),
      ]),
    );
  }

  Color _labelKleur(Label l) => switch (l) {
        Label.teWeinig => const Color(0xFFB4561A),
        Label.onder => const Color(0xFF9A6A1E),
        Label.gemiddeld => K.tekst,
        Label.boven => const Color(0xFF5B48A8),
        Label.teVeel => const Color(0xFF4A3796),
      };
}

class _Legenda extends StatelessWidget {
  final Color kleur;
  final String label;
  const _Legenda({required this.kleur, required this.label});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 18, height: 8, decoration: BoxDecoration(color: kleur, borderRadius: BorderRadius.circular(99))),
        const SizedBox(width: 5),
        Text(label, style: tekst(11.5, color: K.grijs, weight: FontWeight.w600)),
      ]);
}

class _OpenKaart extends StatelessWidget {
  final List<Dienst> open;
  const _OpenKaart({required this.open});

  @override
  Widget build(BuildContext context) {
    final toon = open.take(12).toList();
    return Paneel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 2, 6, 10),
          child: Text(open.isEmpty ? 'Alle diensten zijn bezet' : 'Nog open (${open.length})',
              style: kop(18, color: K.wit, weight: FontWeight.w700)),
        ),
        for (final d in toon)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: PaneelRij(
              child: Row(children: [
                RingIcoon(d.soort == 'buiten' ? Icons.wb_sunny_outlined : Icons.nightlight_outlined, grootte: 36, kleur: K.wit),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _hoofdletter(DateFormat('EEEE d MMMM', 'nl').format(d.begintOp)),
                    style: tekst(14, weight: FontWeight.w700, color: K.wit),
                  ),
                ),
                Text(DateFormat('HH:mm').format(d.begintOp), style: tekst(13, color: K.perzik, weight: FontWeight.w700)),
              ]),
            ),
          ),
        if (open.length > toon.length)
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 4),
            child: Text('en nog ${open.length - toon.length} meer', style: tekst(13, color: const Color(0xFFADADAD))),
          ),
      ]),
    );
  }
}

/// Zes maanden tot en met de gekozen maand: grijs = alle diensten, zwart = bezet.
class _VerloopKaart extends StatelessWidget {
  final List<Dienst> alle;
  final DateTime tot;
  const _VerloopKaart({required this.alle, required this.tot});

  @override
  Widget build(BuildContext context) {
    final maanden = [for (var i = 5; i >= 0; i--) DateTime(tot.year, tot.month - i)];
    final totaal = [for (final m in maanden) alle.where((d) => d.begintOp.year == m.year && d.begintOp.month == m.month).length];
    final bezet = [for (final m in maanden) alle.where((d) => d.begintOp.year == m.year && d.begintOp.month == m.month && !d.open).length];
    final hoogste = totaal.fold<int>(1, math.max);
    return Kaart(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Afgelopen maanden', style: kop(18, weight: FontWeight.w700)),
        const SizedBox(height: 14),
        SizedBox(
          height: 150,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < 6; i++)
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Text(totaal[i] == 0 ? '' : '${bezet[i]}/${totaal[i]}', style: tekst(10.5, color: K.grijs, weight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: 104,
                    width: 30,
                    child: Stack(alignment: Alignment.bottomCenter, children: [
                      Container(
                        height: totaal[i] == 0 ? 8 : 104 * totaal[i] / hoogste,
                        decoration: BoxDecoration(color: const Color(0x26111111), borderRadius: BorderRadius.circular(99)),
                      ),
                      if (bezet[i] > 0)
                        Container(
                          height: math.max(16, 104 * bezet[i] / hoogste),
                          decoration: BoxDecoration(
                            color: K.paneel,
                            borderRadius: BorderRadius.circular(99),
                            border: i == 5 ? Border.all(color: K.wit, width: 2) : null,
                          ),
                        ),
                    ]),
                  ),
                  const SizedBox(height: 6),
                  Text(DateFormat('MMM', 'nl').format(maanden[i]).replaceAll('.', ''),
                      style: tekst(11.5, weight: i == 5 ? FontWeight.w800 : FontWeight.w500, color: i == 5 ? K.tekst : K.grijs)),
                ]),
              ),
          ]),
        ),
      ]),
    );
  }
}

String _hoofdletter(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

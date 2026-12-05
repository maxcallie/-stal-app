import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../db.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

/// Maandoverzicht voor de beheerder: hoeveel diensten er waren, wie wat deed,
/// wat er nog open staat en hoe de afgelopen maanden verliepen.
class MaandOverzicht extends StatefulWidget {
  final DateTime maand;
  final List<Profiel> profielen;
  const MaandOverzicht({super.key, required this.maand, required this.profielen});
  @override
  State<MaandOverzicht> createState() => _MaandOverzichtState();
}

class _Persoon {
  final String naam;
  final bool account;
  int buiten = 0, binnen = 0;
  _Persoon(this.naam, this.account);
  int get totaal => buiten + binnen;
}

class _MaandOverzichtState extends State<MaandOverzicht> {
  late DateTime _maand = DateTime(widget.maand.year, widget.maand.month);

  bool _inMaand(DateTime d, DateTime m) => d.year == m.year && d.month == m.month;

  String _maandNaam(DateTime m) {
    final s = DateFormat('MMMM yyyy', 'nl').format(m);
    return s[0].toUpperCase() + s.substring(1);
  }

  List<_Persoon> _perPersoon(List<Dienst> inMaand) {
    final leden = widget.profielen.where((p) => p.goedgekeurd);
    final mensen = <String, _Persoon>{for (final p in leden) p.id: _Persoon(p.voornaam, true)};
    for (final d in inMaand) {
      if (d.open) continue;
      final naam = (d.naam ?? '').trim();
      final sleutel = d.profielId ?? 'naam:${naam.toLowerCase()}';
      final p = mensen.putIfAbsent(sleutel, () => _Persoon(naam.isEmpty ? 'Onbekend' : naam, d.profielId != null));
      if (d.soort == 'buiten') {
        p.buiten++;
      } else {
        p.binnen++;
      }
    }
    final lijst = mensen.values.toList()
      ..sort((a, b) => b.totaal != a.totaal ? b.totaal.compareTo(a.totaal) : a.naam.compareTo(b.naam));
    return lijst;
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
          builder: (context, snap) {
            final alle = snap.data ?? const <Dienst>[];
            final inMaand = alle.where((d) => _inMaand(d.begintOp, _maand)).toList()..sort((a, b) => a.begintOp.compareTo(b.begintOp));
            final bezet = inMaand.where((d) => !d.open).length;
            final open = inMaand.where((d) => d.open).toList();
            final mensen = _perPersoon(inMaand);
            final actief = mensen.where((p) => p.totaal > 0).toList();
            final gemiddeld = actief.isEmpty ? 0.0 : bezet / actief.length;
            final procent = inMaand.isEmpty ? 0 : (bezet * 100 / inMaand.length).round();

            return ListView(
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
                const SizedBox(height: 10),
                Row(children: [
                  _Tegel(getal: '${inMaand.length}', label: 'diensten'),
                  const SizedBox(width: 8),
                  _Tegel(getal: '$procent%', label: 'bezet ($bezet)'),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  _Tegel(getal: '${open.length}', label: 'nog open', kleur: open.isEmpty ? K.tekst : K.oranjeTekst),
                  const SizedBox(width: 8),
                  _Tegel(getal: gemiddeld.toStringAsFixed(gemiddeld == gemiddeld.roundToDouble() ? 0 : 1), label: 'gemiddeld per persoon'),
                ]),
                const SizedBox(height: 14),
                _PerPersoonKaart(mensen: mensen, gemiddeld: gemiddeld, bezet: bezet),
                const SizedBox(height: 14),
                _OpenKaart(open: open),
                const SizedBox(height: 14),
                _VerloopKaart(alle: alle, tot: _maand),
                const SizedBox(height: 10),
                Text(
                  'Wie een dienst deed, haalt de app uit de agenda (locatie of omschrijving). '
                  'Namen die niet bij een account horen staan er ook in, met "geen account" erbij.',
                  style: tekst(12, color: K.grijs).copyWith(height: 1.45),
                ),
              ],
            );
          },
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
  final List<_Persoon> mensen;
  final double gemiddeld;
  final int bezet;
  const _PerPersoonKaart({required this.mensen, required this.gemiddeld, required this.bezet});

  @override
  Widget build(BuildContext context) {
    final hoogste = mensen.fold<int>(1, (a, p) => math.max(a, p.totaal));
    final schaal = math.max(hoogste.toDouble(), gemiddeld * 1.3);
    return Kaart(
      kleur: K.munt,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('Per persoon', style: kop(18, weight: FontWeight.w700))),
          _Legenda(kleur: K.paneel, label: 'buiten'),
          const SizedBox(width: 10),
          const _Legenda(kleur: Color(0xFF8B79C9), label: 'binnen'),
        ]),
        const SizedBox(height: 12),
        if (mensen.isEmpty) Text('Nog geen stalgenoten.', style: tekst(14, color: K.grijs)),
        for (final p in mensen) ...[
          Row(children: [
            SizedBox(
              width: 92,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.naam, maxLines: 1, overflow: TextOverflow.ellipsis, style: tekst(14, weight: FontWeight.w700)),
                if (!p.account) Text('geen account', style: tekst(10.5, color: K.grijs, weight: FontWeight.w600)),
              ]),
            ),
            Expanded(
              child: LayoutBuilder(builder: (context, c) {
                final b = c.maxWidth * p.buiten / schaal;
                final i = c.maxWidth * p.binnen / schaal;
                final streep = gemiddeld > 0 ? c.maxWidth * gemiddeld / schaal : null;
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
                            color: const Color(0xFF8B79C9),
                            borderRadius: BorderRadius.horizontal(right: const Radius.circular(99), left: Radius.circular(p.buiten == 0 ? 99 : 0)),
                          ),
                        ),
                    ]),
                    if (streep != null) Positioned(left: streep - 1, top: 0, bottom: 0, child: Container(width: 2, color: const Color(0x66111111))),
                  ]),
                );
              }),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 58,
              child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('${p.totaal}', style: kop(17, weight: FontWeight.w700)),
                Text(bezet == 0 ? '–' : '${(p.totaal * 100 / bezet).round()}%', style: tekst(11, color: K.grijs, weight: FontWeight.w600)),
              ]),
            ),
          ]),
          if (p.totaal > 0)
            Padding(
              padding: const EdgeInsets.only(left: 92, top: 2),
              child: Text('${p.buiten} buiten · ${p.binnen} binnen', style: tekst(11.5, color: K.grijs)),
            ),
          const SizedBox(height: 12),
        ],
        Text('Streepje = gemiddelde (${gemiddeld.toStringAsFixed(1)}). Percentage = aandeel van alle bezette diensten.',
            style: tekst(12, color: K.grijs).copyWith(height: 1.4)),
      ]),
    );
  }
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

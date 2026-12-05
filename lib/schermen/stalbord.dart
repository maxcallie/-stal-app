import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../db.dart';
import '../demo.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'paard.dart';
import 'indeling.dart';
import 'stal_bewerken.dart';

/// Kleuren van het stalbord: warm en rustig.
class _SB {
  static const achtergrond = K.achtergrond;
  static const tekst = K.tekst;
  static const grijs = K.grijs;
  static const lijn = Color(0xFFD6D6D6);
  static const groen = K.paneel;
  static const letOpAchter = K.perzik;
  static const letOpTekst = Color(0xFF3B2A10);
}

TextStyle _titel(double size, {Color color = _SB.tekst}) => kop(size, color: color, weight: FontWeight.w700);

/// Achtergrond van het dekenlabel op het zwarte vlak van een tegel.
Color _dekenVlak(DekenSoort s) => switch (s) {
      DekenSoort.geen => K.paneelVak,
      DekenSoort.regen => K.munt,
      DekenSoort.licht => K.lavendel,
      DekenSoort.warm => K.perzik,
    };

/// Het stalbord: alle paarden als fototegels, in de volgorde van de stal,
/// met wat ze nu nodig hebben (deken en voer) en een vinkje voor de ronde.
class StalbordScherm extends StatefulWidget {
  const StalbordScherm({super.key});
  @override
  State<StalbordScherm> createState() => _StalbordSchermState();
}

enum _Filter { alles, deken, letOp, teDoen }

class _StalbordSchermState extends State<StalbordScherm> {
  late bool _middag = isDemo && Uri.base.queryParameters['tijd'] != null
      ? Uri.base.queryParameters['tijd'] == 'middag'
      : DateTime.now().hour >= 12;
  _Filter _filter = _Filter.alles;

  String get _moment => _middag ? 'middag' : 'ochtend';

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.transparent,
      child: StreamBuilder<List<Stal>>(
        stream: Db.stallen(),
        builder: (context, stalSnap) => StreamBuilder<List<Paard>>(
          stream: Db.paarden(),
          builder: (context, paardSnap) => StreamBuilder<Set<String>>(
            stream: Db.vinkjes(),
            builder: (context, vinkSnap) {
              final stallen = stalSnap.data ?? const <Stal>[];
              final paarden = paardSnap.data ?? const <Paard>[];
              final vinkjes = vinkSnap.data ?? const <String>{};
              return _inhoud(stallen, paarden, vinkjes);
            },
          ),
        ),
      ),
    );
  }

  bool _klaar(Set<String> vinkjes, Paard p) => vinkjes.contains('$_moment|${p.id}');
  String? _deken(Paard p) => _middag ? p.dekenMiddag : p.dekenOchtend;
  String _voer(Paard p) => _middag ? p.voerAvond : p.voerOchtend;

  bool _past(Paard p, Set<String> vinkjes) {
    switch (_filter) {
      case _Filter.alles:
        return true;
      case _Filter.deken:
        return dekenSoort(_deken(p)) != DekenSoort.geen;
      case _Filter.letOp:
        return (p.bijzonderheden ?? '').trim().isNotEmpty;
      case _Filter.teDoen:
        return !_klaar(vinkjes, p);
    }
  }

  Widget _inhoud(List<Stal> stallen, List<Paard> paarden, Set<String> vinkjes) {
    final admin = Db.profiel.value?.isAdmin ?? false;
    final perStal = {for (final p in paarden) if (p.stalId != null) p.stalId!: p};
    final stalIds = {for (final s in stallen) s.id};
    final zonderStal = paarden.where((p) => p.stalId == null || !stalIds.contains(p.stalId)).toList();
    final metStal = paarden.where((p) => p.stalId != null && stalIds.contains(p.stalId)).toList();
    final klaar = metStal.where((p) => _klaar(vinkjes, p)).length;
    final totaal = metStal.length;

    // Gangen, elk met een linker- en rechterkant, in volgorde vanaf de ingang
    final gangen = {for (final s in stallen) s.gang}.toList()..sort();

    final filterAantal = {
      _Filter.alles: metStal.length,
      _Filter.deken: metStal.where((p) => dekenSoort(_deken(p)) != DekenSoort.geen).length,
      _Filter.letOp: metStal.where((p) => (p.bijzonderheden ?? '').trim().isNotEmpty).length,
      _Filter.teDoen: metStal.where((p) => !_klaar(vinkjes, p)).length,
    };

    final secties = <Widget>[];
    Widget? tegelVoor(Stal s) {
      final p = perStal[s.id];
      if (p == null) {
        if (_filter != _Filter.alles) return null;
        return _VrijeTegel(
          stal: s,
          admin: admin,
          onTap: admin ? () => _toewijzen(s, paarden, stallen) : null,
          onBewerk: admin ? () => bewerkStal(context, s, stallen, paarden) : null,
        );
      }
      if (!_past(p, vinkjes)) return null;
      return _Tegel(
        paard: p,
        stal: s,
        deken: _deken(p),
        voer: _voer(p),
        klaar: _klaar(vinkjes, p),
        middag: _middag,
        onVink: () => _vink(p, !_klaar(vinkjes, p)),
        onBewerk: admin ? () => bewerkStal(context, s, stallen, paarden) : null,
      );
    }

    for (final g in gangen) {
      final kanten = <String, List<Widget>>{};
      for (final kant in ['links', 'rechts']) {
        final lijst = stallen.where((s) => s.gang == g && s.kant == kant).toList()..sort((a, b) => a.nummer.compareTo(b.nummer));
        kanten[kant] = lijst.map(tegelVoor).whereType<Widget>().toList();
      }
      if (kanten.values.every((l) => l.isEmpty)) continue;
      secties.add(Padding(
        padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
        child: Text(gangen.length == 1 ? 'De stalgang' : 'Gang $g', style: _titel(20)),
      ));
      secties.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final kant in ['links', 'rechts']) ...[
          if (kant == 'rechts') const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 8),
                child: Text(kant == 'links' ? 'Links' : 'Rechts', style: tekst(13, weight: FontWeight.w800, color: _SB.grijs)),
              ),
              for (final t in kanten[kant]!) Padding(padding: const EdgeInsets.only(bottom: 10), child: t),
            ]),
          ),
        ],
      ]));
    }
    if (zonderStal.isNotEmpty && (_filter == _Filter.alles)) {
      secties.add(Padding(
        padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
        child: Text('Nog zonder stal', style: _titel(20)),
      ));
      secties.add(_Raster(children: [
        for (final p in zonderStal)
          _Tegel(paard: p, stal: null, deken: _deken(p), voer: _voer(p), klaar: false, middag: _middag, onVink: null),
      ]));
    }
    if (stallen.isEmpty) {
      secties.insert(0, _LegeStal(admin: admin));
    } else if (secties.isEmpty) {
      secties.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Text(_filter == _Filter.teDoen ? 'Alles is klaar. Goed gedaan!' : 'Geen paarden voor dit filter.',
            textAlign: TextAlign.center, style: tekst(15, color: _SB.grijs)),
      ));
    }

    final datum = DateFormat('EEEE d MMMM', 'nl').format(DateTime.now());
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 48, 14, 120),
      children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(color: const Color(0x99FFFFFF), borderRadius: BorderRadius.circular(99), border: Border.all(color: const Color(0xD9FFFFFF))),
            child: Text(datum[0].toUpperCase() + datum.substring(1), style: tekst(13, weight: FontWeight.w700, color: _SB.tekst)),
          ),
        ]),
        const SizedBox(height: 14),
        Text(Db.instellingen.value?.stalNaam ?? 'Stalbord', style: _titel(36)),
        const SizedBox(height: 6),
        Text(
          totaal == 0
              ? 'Nog geen paarden in een stal'
              : '${_middag ? 'Middag' : 'Ochtend'} · $klaar van $totaal ${_middag ? 'binnen' : 'buiten'}',
          style: tekst(15, color: _SB.grijs, weight: FontWeight.w500),
        ),
        const SizedBox(height: 10),
        Semantics(
          label: '$klaar van $totaal klaar',
          child: ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: totaal == 0 ? 0 : klaar / totaal),
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => LinearProgressIndicator(value: v, minHeight: 12, backgroundColor: const Color(0x99FFFFFF), color: K.paneel),
            ),
          ),
        ),
        const SizedBox(height: 16),
        PilPaar(
          links: ('Ochtend', Icons.wb_sunny_outlined, () => setState(() => _middag = false), K.perzik),
          rechts: ('Middag', Icons.nightlight_outlined, () => setState(() => _middag = true), K.munt),
          linksAan: !_middag,
          rechtsAan: _middag,
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final (f, label) in [
                (_Filter.alles, 'Alles'),
                (_Filter.teDoen, 'Nog te doen'),
                (_Filter.deken, 'Deken nodig'),
                (_Filter.letOp, 'Let op'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: _Chip(
                    label: '$label ${filterAantal[f]}',
                    aan: _filter == f,
                    onTap: () => setState(() => _filter = f),
                  ),
                ),
            ],
          ),
        ),
        if (admin && stallen.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
            child: Text('Tip: houd een tegel ingedrukt om de stal aan te passen.', style: tekst(12.5, color: _SB.grijs)),
          ),
        ...secties,
      ],
    );
  }

  bool stalSnapLeeg(List<Stal> stallen) => stallen.isEmpty;

  Future<void> _vink(Paard p, bool aan) async {
    try {
      await Db.zetVinkje(p.id, _moment, aan);
    } catch (e) {
      if (mounted) toonMelding(context, 'Afvinken mislukt: $e', fout: true);
    }
  }

  /// Kies welk paard in een vrije stal komt. Paarden zonder stal staan bovenaan.
  Future<void> _toewijzen(Stal stal, List<Paard> paarden, List<Stal> stallen) async {
    final nummers = {for (final s in stallen) s.id: s.nummer};
    final lijst = [...paarden]..sort((a, b) {
        final aVrij = a.stalId == null || nummers[a.stalId] == null;
        final bVrij = b.stalId == null || nummers[b.stalId] == null;
        if (aVrij != bVrij) return aVrij ? -1 : 1;
        return a.naam.compareTo(b.naam);
      });
    final keuze = await showModalBottomSheet<Paard>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.75),
        child: SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 8), child: Text('Welk paard komt in stal ${stal.nummer}?', style: _titel(20))),
              ListTile(
                leading: const CircleAvatar(backgroundColor: Color(0xFFE6F2E3), child: Icon(Icons.add, color: _SB.groen)),
                title: Text('Nieuw paard toevoegen', style: tekst(15, weight: FontWeight.w600)),
                onTap: () {
                  Navigator.pop(c);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => PaardFormulier(stalId: stal.id)));
                },
              ),
              for (final p in lijst)
                ListTile(
                  leading: PaardAvatar(p, grootte: 44),
                  title: Text(p.naam, style: tekst(15, weight: FontWeight.w600)),
                  subtitle: Text(
                    (p.stalId == null || nummers[p.stalId] == null) ? 'Nog geen stal' : 'Staat nu in stal ${nummers[p.stalId]} en verhuist hierheen',
                    style: tekst(13, color: _SB.grijs),
                  ),
                  onTap: () => Navigator.pop(c, p),
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (keuze == null) return;
    try {
      await Db.zetPaardInStal(keuze.id, stal.id);
      if (mounted) toonMelding(context, '${keuze.naam} staat nu in stal ${stal.nummer}');
    } catch (e) {
      if (mounted) toonMelding(context, 'Koppelen mislukt: $e', fout: true);
    }
  }
}

/// Twee kolommen tegels.
class _Raster extends StatelessWidget {
  final List<Widget> children;
  const _Raster({required this.children});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final kolommen = c.maxWidth > 700 ? 4 : (c.maxWidth > 500 ? 3 : 2);
      const ruimte = 10.0;
      final breedte = (c.maxWidth - ruimte * (kolommen - 1)) / kolommen;
      return Wrap(
        spacing: ruimte,
        runSpacing: ruimte,
        children: [for (final t in children) SizedBox(width: breedte, child: t)],
      );
    });
  }
}

/// Alle tegels op het stalbord zijn even groot, met of zonder paard.
const double _tegelHoogte = 318;
const double _fotoHoogte = 160;

class _Tegel extends StatelessWidget {
  final Paard paard;
  final Stal? stal;
  final String? deken;
  final String voer;
  final bool klaar, middag;
  final VoidCallback? onVink;
  final VoidCallback? onBewerk;
  const _Tegel({required this.paard, required this.stal, required this.deken, required this.voer, required this.klaar, required this.middag, required this.onVink, this.onBewerk});

  @override
  Widget build(BuildContext context) {
    final soort = dekenSoort(deken);
    final letOp = (paard.bijzonderheden ?? '').trim();
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 250),
      opacity: klaar ? 0.55 : 1,
      child: Material(
        color: K.paneel,
        borderRadius: BorderRadius.circular(26),
        clipBehavior: Clip.antiAlias,
        elevation: 0,
        child: InkWell(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PaardScherm(paardId: paard.id))),
          onLongPress: onBewerk,
          child: Semantics(
            button: true,
            label: '${paard.naam}${stal == null ? '' : ', stal ${stal!.nummer}'}',
            child: SizedBox(
              height: _tegelHoogte,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(
                height: _fotoHoogte,
                child: Stack(fit: StackFit.expand, children: [
                  PaardBeeld(paard),
                  const Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 46,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00111111), Color(0xCC111111)]),
                      ),
                    ),
                  ),
                  if (stal != null)
                    Positioned(
                      left: 10,
                      top: 10,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 120),
                        child: Glas(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          child: Text(stal!.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: tekst(12, weight: FontWeight.w800, color: _SB.tekst)),
                        ),
                      ),
                    ),
                  if (onVink != null)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: Semantics(
                        button: true,
                        label: klaar ? '${paard.naam} is klaar, terugzetten' : '${paard.naam} afvinken',
                        excludeSemantics: true,
                        child: GestureDetector(
                          onTap: onVink,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: 46,
                            height: 46,
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: klaar ? K.paneel : const Color(0xE6FFFFFF),
                              shape: BoxShape.circle,
                              border: Border.all(color: const Color(0xCCFFFFFF)),
                              boxShadow: const [BoxShadow(color: Color(0x29000000), blurRadius: 8, offset: Offset(0, 2))],
                            ),
                            child: Container(
                              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: klaar ? K.wit : K.paneel, width: 1.5)),
                              child: Icon(Icons.check_rounded, color: klaar ? K.wit : K.paneel, size: 22),
                            ),
                          ),
                        ),
                      ),
                    ),
                ]),
              ),
              Expanded(
                child: SingleChildScrollView(
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(paard.naam, maxLines: 1, overflow: TextOverflow.ellipsis, style: _titel(19, color: K.wit)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.fromLTRB(4, 3, 10, 3),
                    decoration: BoxDecoration(color: _dekenVlak(soort), borderRadius: BorderRadius.circular(99)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Container(
                        width: 26,
                        height: 22,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: K.wit, borderRadius: BorderRadius.circular(99)),
                        child: DekenIcoon(soort, breedte: 18),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(kortDeken(deken),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: tekst(12.5, weight: FontWeight.w800, color: soort == DekenSoort.geen ? const Color(0xFFBDBDBD) : K.tekst)),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 6),
                  Text(voer, maxLines: 2, overflow: TextOverflow.ellipsis, style: tekst(12, color: const Color(0xFFB5B5B5)).copyWith(height: 1.35)),
                  if (letOp.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(color: _SB.letOpAchter, borderRadius: BorderRadius.circular(10)),
                      child: Text(letOp, maxLines: 2, overflow: TextOverflow.ellipsis, style: tekst(11.5, weight: FontWeight.w700, color: _SB.letOpTekst)),
                    ),
                  ],
                ]),
                ),
              ),
            ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _VrijeTegel extends StatelessWidget {
  final Stal stal;
  final bool admin;
  final VoidCallback? onTap;
  final VoidCallback? onBewerk;
  const _VrijeTegel({required this.stal, required this.admin, this.onTap, this.onBewerk});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      label: 'Stal ${stal.nummer}, vrij',
      excludeSemantics: true,
      child: Material(
        color: const Color(0x8CFFFFFF),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26), side: const BorderSide(color: Color(0xD9FFFFFF))),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onBewerk,
          child: SizedBox(
            height: _tegelHoogte,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(
                height: _fotoHoogte,
                child: Stack(fit: StackFit.expand, children: [
                  const ColoredBox(
                    color: Color(0x33FFFFFF),
                    child: Center(child: RingIcoon(Icons.add_rounded, grootte: 52, kleur: Color(0xFF8A8A8A))),
                  ),
                  Positioned(
                    left: 10,
                    top: 10,
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 120),
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(color: const Color(0xE6FFFFFF), borderRadius: BorderRadius.circular(99)),
                      child: Text(stal.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: tekst(12, weight: FontWeight.w800, color: _SB.tekst)),
                    ),
                  ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Vrij', style: _titel(20).copyWith(color: _SB.grijs)),
                  const SizedBox(height: 6),
                  Text(admin ? 'Tik om een paard te plaatsen' : 'Nog geen paard in deze box',
                      style: tekst(12.5, color: _SB.grijs).copyWith(height: 1.35)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final bool aan;
  final VoidCallback onTap;
  const _Chip({required this.label, required this.aan, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: aan,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: aan ? _SB.tekst : const Color(0x99FFFFFF),
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: aan ? _SB.tekst : const Color(0xD9FFFFFF)),
          ),
          child: Text(label, style: tekst(13, weight: FontWeight.w700, color: aan ? K.wit : _SB.tekst)),
        ),
      ),
    );
  }
}

class _LegeStal extends StatelessWidget {
  final bool admin;
  const _LegeStal({required this.admin});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 24),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: const Color(0x99FFFFFF), borderRadius: BorderRadius.circular(26), border: Border.all(color: const Color(0xD9FFFFFF))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Je stal is nog leeg', style: _titel(22)),
        const SizedBox(height: 6),
        Text(
          admin
              ? 'Zet je stalgang klaar: boxen links en rechts, vanaf de ingang. Daarna plaats je de paarden.'
              : 'Een beheerder zet binnenkort de stallen en paarden klaar.',
          style: tekst(14, color: _SB.grijs),
        ),
        if (admin) ...[
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const IndelingScherm())),
            icon: const Icon(Icons.grid_view_rounded),
            label: const Text('Stal indelen'),
          ),
        ],
      ]),
    );
  }
}

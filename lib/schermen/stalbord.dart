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
  Map<String, String> _namen = const {};

  String get _moment => _middag ? 'middag' : 'ochtend';

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.transparent,
      child: StreamBuilder<List<Stal>>(
        stream: Db.stallen(),
        builder: (context, stalSnap) => StreamBuilder<List<Paard>>(
          stream: Db.paarden(),
          builder: (context, paardSnap) => StreamBuilder<List<Stalgenoot>>(
            stream: Db.stalgenoten(),
            builder: (context, sgSnap) {
              final stallen = stalSnap.data ?? const <Stal>[];
              final paarden = paardSnap.data ?? const <Paard>[];
              _namen = {for (final s in sgSnap.data ?? const <Stalgenoot>[]) s.id: s.naam};
              return ValueListenableBuilder<Instellingen?>(
                valueListenable: Db.instellingen,
                builder: (context, _, __) => _inhoud(stallen, paarden, const <String>{}),
              );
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
    final zonderStal = paarden.where((p) => (p.stalId == null || !stalIds.contains(p.stalId)) && !p.isVertrokken).toList();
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
        eigenaar: _namen[p.eigenaarId],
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
        child: Row(children: [
          Expanded(child: Text(gangen.length == 1 ? 'De stalgang' : 'Gang $g', style: _titel(20))),
          Text('links · rechts', style: tekst(13, color: _SB.grijs, weight: FontWeight.w600)),
        ]),
      ));
      final breed = isBreed(context);
      final richting = Db.instellingen.value?.richtingVan(g) ?? 'omlaag';
      final rijen = [kanten['links']!.length, kanten['rechts']!.length].reduce((x, y) => x > y ? x : y);
      Widget kolom(String kant) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final t in kanten[kant]!) Padding(padding: const EdgeInsets.only(bottom: 10), child: t),
          ]);
      secties.add(IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: kolom('links')),
          SizedBox(width: breed ? 16 : 8),
          _Gangpad(richting: richting, rijen: rijen, breed: breed),
          SizedBox(width: breed ? 16 : 8),
          Expanded(child: kolom('rechts')),
        ]),
      ));
    }
    if (zonderStal.isNotEmpty && (_filter == _Filter.alles)) {
      secties.add(Padding(
        padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
        child: Text('Nog zonder stal', style: _titel(20)),
      ));
      secties.add(_Raster(children: [
        for (final p in zonderStal)
          _Tegel(paard: p, stal: null, eigenaar: _namen[p.eigenaarId]),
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
        const SizedBox(height: 4),
        ...secties,
      ],
    );
  }

  bool stalSnapLeeg(List<Stal> stallen) => stallen.isEmpty;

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
double _tegelHoogte(BuildContext c) => isBreed(c) ? 96 : 76;

/// Het gangpad tussen links en rechts, met pijltjes in de looprichting.
class _Gangpad extends StatelessWidget {
  final String richting;
  final int rijen;
  final bool breed;
  const _Gangpad({required this.richting, required this.rijen, required this.breed});

  @override
  Widget build(BuildContext context) {
    final pijlen = richting == 'geen' ? 0 : (rijen / 2).ceil().clamp(1, 12);
    return ExcludeSemantics(
      child: Container(
        width: breed ? 52 : 26,
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(color: K.munt, borderRadius: BorderRadius.circular(99)),
        child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          for (var i = 0; i < pijlen; i++)
            Icon(richting == 'omhoog' ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded, size: breed ? 22 : 16, color: const Color(0xFF7FA59A)),
        ]),
      ),
    );
  }
}

/// Liggende tegel: kleine foto, naam, eigenaar (op een laptop) en boxnummer.
class _Tegel extends StatelessWidget {
  final Paard paard;
  final Stal? stal;
  final String? eigenaar;
  final VoidCallback? onBewerk;
  const _Tegel({required this.paard, required this.stal, this.eigenaar, this.onBewerk});

  @override
  Widget build(BuildContext context) {
    final letOp = (paard.bijzonderheden ?? '').trim();
    final breed = isBreed(context);
    final h = _tegelHoogte(context);
    return Material(
      color: K.wit,
      borderRadius: BorderRadius.circular(breed ? 22 : 18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openPaneel(context, PaardScherm(paardId: paard.id)),
        onLongPress: onBewerk,
        child: Semantics(
          button: true,
          label: '${paard.naam}${stal == null ? '' : ', ${stal!.label}'}${letOp.isEmpty ? '' : ', let op'}',
          excludeSemantics: true,
          child: SizedBox(
            height: h,
            child: Padding(
              padding: EdgeInsets.all(breed ? 10 : 8),
              child: Row(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(breed ? 14 : 12),
                  child: SizedBox(width: h - (breed ? 20 : 16), height: h - (breed ? 20 : 16), child: PaardBeeld(paard)),
                ),
                SizedBox(width: breed ? 12 : 8),
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Flexible(child: Text(paard.naam, maxLines: 1, overflow: TextOverflow.ellipsis, style: _titel(breed ? 16 : 14))),
                      if (letOp.isNotEmpty) ...[
                        const SizedBox(width: 5),
                        Tooltip(message: letOp, child: Container(width: 8, height: 8, decoration: const BoxDecoration(color: Color(0xFFE3A63B), shape: BoxShape.circle))),
                      ],
                    ]),
                    const SizedBox(height: 2),
                    Text(
                      breed ? (eigenaar ?? 'Nog geen eigenaar') : (stal?.label ?? 'Geen box'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tekst(breed ? 13 : 12, color: _SB.grijs, weight: FontWeight.w500),
                    ),
                  ]),
                ),
                if (breed && stal != null) ...[
                  const SizedBox(width: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 90),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: K.achtergrond, borderRadius: BorderRadius.circular(99)),
                      child: Text(stal!.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: tekst(12, weight: FontWeight.w800)),
                    ),
                  ),
                ],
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
    final breed = isBreed(context);
    final r = BorderRadius.circular(breed ? 22 : 18);
    return Semantics(
      button: onTap != null,
      label: '${stal.label}, vrij',
      excludeSemantics: true,
      child: Material(
        color: const Color(0x66FFFFFF),
        shape: RoundedRectangleBorder(borderRadius: r, side: const BorderSide(color: Color(0xFFBDBDBD), width: 1.5)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onBewerk,
          child: SizedBox(
            height: _tegelHoogte(context),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: breed ? 16 : 12),
              child: Row(children: [
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(stal.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: tekst(breed ? 14 : 13, weight: FontWeight.w700, color: const Color(0xFF6B6B6B))),
                    Text(admin && breed ? 'Vrij · klik om te vullen' : 'Vrij', style: tekst(12, color: const Color(0xFF6B6B6B))),
                  ]),
                ),
                if (admin) const Icon(Icons.add_rounded, color: Color(0xFF8A8A8A)),
              ]),
            ),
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

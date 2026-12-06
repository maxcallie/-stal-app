import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../db.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'home.dart';
import 'indeling.dart';
import 'agendalog.dart';
import 'overzicht.dart';
import 'paard.dart';

/// Alleen voor beheerders: verdeling, mededelingen, leden en instellingen.
class BeheerScherm extends StatefulWidget {
  const BeheerScherm({super.key});
  @override
  State<BeheerScherm> createState() => _BeheerSchermState();
}

class _BeheerSchermState extends State<BeheerScherm> {
  DateTime _maand = DateTime(DateTime.now().year, DateTime.now().month);
  late Future<List<Profiel>> _profielen = Db.profielen();

  void _herlaadLeden() => setState(() => _profielen = Db.profielen());

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Profiel>>(
      future: _profielen,
      builder: (context, profSnap) {
        final profielen = profSnap.data ?? const <Profiel>[];
        return StreamBuilder<List<Dienst>>(
          stream: Db.diensten(),
          builder: (context, dienstSnap) {
            final diensten = dienstSnap.data ?? const <Dienst>[];
            final nu = DateTime.now();
            final open = diensten.where((d) => d.open && d.begintOp.isAfter(nu) && d.begintOp.isBefore(nu.add(const Duration(days: 7)))).length;
            final leden = profielen.where((p) => p.goedgekeurd).toList();
            final wachtend = profielen.where((p) => !p.goedgekeurd).toList();
            final verdeling = _verdeling(diensten, leden);
            final gemiddeld = verdeling.isEmpty ? 0.0 : verdeling.map((e) => e.$2).reduce((a, b) => a + b) / verdeling.length;

            return ListView(
              padding: const EdgeInsets.fromLTRB(14, 48, 14, 120),
              children: [
                Row(children: [
                  Expanded(child: Text('Beheer', style: kop(34))),
                  const Pil('Beheerder', achter: K.groen, voor: K.wit),
                ]),
                const SizedBox(height: 16),
                Row(children: [
                  _tegel('$open', 'open deze week', kleur: K.oranjeTekst),
                  const SizedBox(width: 8),
                  _tegel(gemiddeld.toStringAsFixed(gemiddeld == gemiddeld.roundToDouble() ? 0 : 1), 'gemiddeld p.p.'),
                  const SizedBox(width: 8),
                  _tegel('${leden.length}', 'stalgenoten'),
                ]),
                const SizedBox(height: 16),
                _verdelingKaart(verdeling, gemiddeld),
                const SizedBox(height: 14),
                if (wachtend.isNotEmpty) ...[
                  _ledenKaart('Wachten op goedkeuring', wachtend),
                  const SizedBox(height: 14),
                ],
                _PaardenBeheer(profielen: profielen),
                const SizedBox(height: 14),
                const _NieuweMededeling(),
                const SizedBox(height: 14),
                const _Mededelingen(),
                const SizedBox(height: 14),
                _ledenKaart('Stalgenoten', leden),
                const SizedBox(height: 14),
                const _Instellingen(),
              ],
            );
          },
        );
      },
    );
  }

  Widget _tegel(String getal, String label, {Color kleur = K.tekst}) => Expanded(
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: const Color(0x99FFFFFF), borderRadius: BorderRadius.circular(22), border: Border.all(color: const Color(0xD9FFFFFF))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(getal, style: kop(24, color: kleur)),
            Text(label, style: tekst(12, color: K.grijs)),
          ]),
        ),
      );

  /// (naam, aantal) per persoon in de gekozen maand; leden zonder diensten tellen mee met 0.
  List<(String, int)> _verdeling(List<Dienst> diensten, List<Profiel> leden) {
    final tel = <String, int>{};
    final namen = <String, String>{};
    for (final p in leden) {
      tel[p.id] = 0;
      namen[p.id] = p.voornaam;
    }
    for (final d in diensten) {
      if (d.begintOp.year != _maand.year || d.begintOp.month != _maand.month || d.open) continue;
      final sleutel = d.profielId ?? 'naam:${(d.naam ?? '').trim().toLowerCase()}';
      tel[sleutel] = (tel[sleutel] ?? 0) + 1;
      namen.putIfAbsent(sleutel, () => d.naam ?? '?');
    }
    final lijst = [for (final e in tel.entries) (namen[e.key]!, e.value)];
    lijst.sort((a, b) => b.$2.compareTo(a.$2));
    return lijst;
  }

  Widget _verdelingKaart(List<(String, int)> verdeling, double gemiddeld) {
    final maxAantal = verdeling.isEmpty ? 1 : math.max(1, verdeling.map((e) => e.$2).reduce(math.max));
    final schaalMax = math.max(maxAantal.toDouble(), gemiddeld * 1.4);
    return Kaart(
      kleur: K.munt,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('Verdeling ${DateFormat('MMMM', 'nl').format(_maand)}', style: kop(17))),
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
        const SizedBox(height: 6),
        if (verdeling.isEmpty) Text('Nog geen diensten in deze maand.', style: tekst(14, color: K.grijs)),
        for (final (naam, aantal) in verdeling)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              SizedBox(width: 72, child: Text(naam, style: tekst(13, weight: FontWeight.w600), overflow: TextOverflow.ellipsis)),
              const SizedBox(width: 8),
              Expanded(
                child: LayoutBuilder(builder: (context, c) {
                  final kleur = _status(aantal, gemiddeld);
                  return SizedBox(
                    height: 20,
                    child: Stack(alignment: Alignment.centerLeft, children: [
                      Container(height: 12, decoration: BoxDecoration(color: const Color(0x99FFFFFF), borderRadius: BorderRadius.circular(99))),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 500),
                        curve: Curves.easeOutCubic,
                        height: 12,
                        width: c.maxWidth * (aantal / schaalMax),
                        decoration: BoxDecoration(color: kleur.$1, borderRadius: BorderRadius.circular(99)),
                      ),
                      if (gemiddeld > 0)
                        Positioned(
                          left: c.maxWidth * (gemiddeld / schaalMax) - 1,
                          child: Container(width: 2, height: 20, color: const Color(0x59172318)),
                        ),
                    ]),
                  );
                }),
              ),
              const SizedBox(width: 8),
              SizedBox(width: 22, child: Text('$aantal', textAlign: TextAlign.right, style: tekst(13, weight: FontWeight.w700))),
              const SizedBox(width: 8),
              SizedBox(width: 60, child: Pil(_status(aantal, gemiddeld).$2, achter: _status(aantal, gemiddeld).$3, voor: _status(aantal, gemiddeld).$4)),
            ]),
          ),
        const SizedBox(height: 8),
        Text('Streepje = gemiddelde (${gemiddeld.toStringAsFixed(1)}). Veel of weinig = 30% boven of onder het gemiddelde.',
            style: tekst(12, color: K.grijs)),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () async {
            final profielen = await _profielen;
            if (!mounted) return;
            Navigator.push(context, MaterialPageRoute(builder: (_) => MaandOverzicht(maand: _maand, profielen: profielen)));
          },
          icon: const Icon(Icons.insights_rounded),
          label: const Text('Volledig maandoverzicht'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AgendaLogScherm())),
          icon: const Icon(Icons.history_rounded),
          label: const Text('Agendalog: alle wijzigingen'),
        ),
      ]),
    );
  }

  /// (balkkleur, label, labelachtergrond, labeltekst)
  (Color, String, Color, Color) _status(int aantal, double gemiddeld) {
    if (gemiddeld > 0 && aantal >= gemiddeld * 1.3) return (const Color(0xFFD9822B), 'Veel', K.perzik, K.tekst);
    if (gemiddeld > 0 && aantal <= gemiddeld * 0.7) return (const Color(0xFF7A5FC0), 'Weinig', K.lavendel, K.tekst);
    return (K.paneel, 'Goed', K.wit, K.tekst);
  }

  Widget _ledenKaart(String titel, List<Profiel> lijst) {
    final ik = Db.profiel.value!;
    return Kaart(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(titel, style: kop(17)),
        const SizedBox(height: 6),
        for (final p in lijst)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(
              backgroundColor: googleKleuren[p.agendaKleur]?.$2 ?? const Color(0xFFE3E9E1),
              child: Text(p.voornaam.isEmpty ? '?' : p.voornaam[0].toUpperCase(), style: tekst(14, color: p.agendaKleur == null ? K.tekst : K.wit, weight: FontWeight.w700)),
            ),
            title: Text(p.naam),
            subtitle: Text(p.goedgekeurd ? (p.isAdmin ? 'Beheerder' : 'Stalgenoot') : 'Nieuw account'),
            trailing: !p.goedgekeurd
                ? Row(mainAxisSize: MainAxisSize.min, children: [
                    TextButton(
                      onPressed: () async {
                        await Db.werkProfielBij(p.id, {'goedgekeurd': true});
                        _herlaadLeden();
                      },
                      child: const Text('Goedkeuren'),
                    ),
                  ])
                : (p.id == ik.id
                    ? null
                    : PopupMenuButton<String>(
                        tooltip: 'Opties',
                        onSelected: (k) async {
                          try {
                            if (k == 'admin') await Db.werkProfielBij(p.id, {'rol': p.isAdmin ? 'lid' : 'admin'});
                            if (k == 'blokkeer') await Db.werkProfielBij(p.id, {'goedgekeurd': false});
                          } catch (e) {
                            if (mounted) toonMelding(context, 'Mislukt: $e', fout: true);
                          }
                          _herlaadLeden();
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem(value: 'admin', child: Text(p.isAdmin ? 'Beheerrechten afnemen' : 'Beheerder maken')),
                          const PopupMenuItem(value: 'blokkeer', child: Text('Toegang intrekken')),
                        ],
                      )),
          ),
      ]),
    );
  }
}

class _NieuweMededeling extends StatefulWidget {
  const _NieuweMededeling();
  @override
  State<_NieuweMededeling> createState() => _NieuweMededelingState();
}

class _NieuweMededelingState extends State<_NieuweMededeling> {
  final _titel = TextEditingController();
  final _bericht = TextEditingController();
  bool _vast = false;
  bool _bezig = false;

  @override
  void dispose() {
    _titel.dispose();
    _bericht.dispose();
    super.dispose();
  }

  Future<void> _plaats() async {
    if (_titel.text.trim().isEmpty || _bericht.text.trim().isEmpty) {
      toonMelding(context, 'Vul een titel en een bericht in', fout: true);
      return;
    }
    setState(() => _bezig = true);
    try {
      await Db.plaatsMededeling(_titel.text.trim(), _bericht.text.trim(), vastgepind: _vast);
      _titel.clear();
      _bericht.clear();
      setState(() => _vast = false);
      if (mounted) toonMelding(context, 'Mededeling geplaatst');
    } catch (e) {
      if (mounted) toonMelding(context, 'Plaatsen mislukt: $e', fout: true);
    } finally {
      if (mounted) setState(() => _bezig = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Kaart(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Nieuwe mededeling', style: kop(17)),
        const SizedBox(height: 12),
        TextField(controller: _titel, decoration: const InputDecoration(labelText: 'Titel', hintText: 'Bijv. Weidewissel maandag')),
        const SizedBox(height: 12),
        TextField(controller: _bericht, minLines: 3, maxLines: 6, decoration: const InputDecoration(labelText: 'Bericht')),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _vast,
          onChanged: (v) => setState(() => _vast = v),
          title: const Text('Bovenaan vastzetten'),
        ),
        FilledButton(onPressed: _bezig ? null : _plaats, child: const Text('Plaatsen')),
      ]),
    );
  }
}

class _Mededelingen extends StatelessWidget {
  const _Mededelingen();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Mededeling>>(
      stream: Db.mededelingen(),
      builder: (context, s) {
        final lijst = s.data ?? const <Mededeling>[];
        if (lijst.isEmpty) return const SizedBox.shrink();
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Geplaatste mededelingen', style: kop(17)),
          const SizedBox(height: 8),
          for (final m in lijst)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: MededelingKaart(
                m,
                acties: PopupMenuButton<String>(
                  tooltip: 'Opties',
                  onSelected: (k) async {
                    if (k == 'pin') await Db.pinMededeling(m.id, !m.vastgepind);
                    if (k == 'weg' && context.mounted && await bevestig(context, 'Verwijderen?', 'De mededeling verdwijnt voor iedereen.', ja: 'Verwijderen')) {
                      await Db.verwijderMededeling(m.id);
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'pin', child: Text(m.vastgepind ? 'Losmaken' : 'Bovenaan vastzetten')),
                    const PopupMenuItem(value: 'weg', child: Text('Verwijderen')),
                  ],
                ),
              ),
            ),
        ]);
      },
    );
  }
}

class _Instellingen extends StatefulWidget {
  const _Instellingen();
  @override
  State<_Instellingen> createState() => _InstellingenState();
}

class _InstellingenState extends State<_Instellingen> {
  final _inst = Db.instellingen.value;
  late final _stalNaam = TextEditingController(text: _inst?.stalNaam);
  late final _agenda = TextEditingController(text: _inst?.agendaId);
  late final _buiten = TextEditingController(text: _inst?.woordenBuiten ?? 'buiten');
  late final _binnen = TextEditingController(text: _inst?.woordenBinnen ?? 'binnen');
  late bool _alleenLezen = _inst?.alleenLezen ?? true;
  final _ical = TextEditingController();
  bool _icalZien = false;
  bool _bezig = false;

  @override
  void initState() {
    super.initState();
    Db.laadIcal().then((u) {
      if (mounted && u != null) setState(() => _ical.text = u);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    for (final c in [_stalNaam, _agenda, _buiten, _binnen, _ical]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _bewaarEnSync() async {
    setState(() => _bezig = true);
    try {
      final ical = _ical.text.trim();
      if (ical.isNotEmpty && !RegExp(r'^(https|webcal)://', caseSensitive: false).hasMatch(ical)) {
        throw 'Het iCal-adres moet met https:// beginnen';
      }
      await Db.bewaarIcal(ical.isEmpty ? null : ical);
      await Db.bewaarInstellingen({
        'stal_naam': _stalNaam.text.trim().isEmpty ? 'Onze stal' : _stalNaam.text.trim(),
        'agenda_id': _agenda.text.trim().isEmpty ? null : _agenda.text.trim(),
        'woorden_buiten': _buiten.text.trim(),
        'woorden_binnen': _binnen.text.trim(),
        'agenda_alleen_lezen': _alleenLezen,
      });
      final r = await Db.agenda('sync', forceer: true);
      if (mounted) toonMelding(context, 'Opgeslagen · ${r['aantal'] ?? 0} diensten uit de agenda gehaald');
    } catch (e) {
      if (mounted) toonMelding(context, e.toString(), fout: true);
    } finally {
      if (mounted) setState(() => _bezig = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Kaart(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Instellingen', style: kop(17)),
        const SizedBox(height: 12),
        TextField(controller: _stalNaam, decoration: const InputDecoration(labelText: 'Naam van de stal')),
        const SizedBox(height: 12),
        TextField(
          controller: _ical,
          obscureText: !_icalZien,
          autocorrect: false,
          decoration: InputDecoration(
            labelText: 'Geheim iCal-adres (.ics)',
            helperText: 'Google Agenda › Instellingen van de agenda › Agenda integreren › Geheim adres in iCal-indeling. Alleen beheerders zien dit.',
            helperMaxLines: 3,
            suffixIcon: IconButton(
              tooltip: _icalZien ? 'Verbergen' : 'Tonen',
              onPressed: () => setState(() => _icalZien = !_icalZien),
              icon: Icon(_icalZien ? Icons.visibility_off_outlined : Icons.visibility_outlined),
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _agenda,
          decoration: const InputDecoration(
            labelText: 'Agenda-ID (alleen nodig zonder iCal-adres)',
            helperText: 'Google Agenda › Instellingen van de agenda › Agenda integreren',
            hintText: 'iets@group.calendar.google.com',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _buiten,
          decoration: const InputDecoration(labelText: 'Titel bevat (buitenzetten)', helperText: 'Meerdere woorden scheiden met een komma'),
        ),
        const SizedBox(height: 12),
        TextField(controller: _binnen, decoration: const InputDecoration(labelText: 'Titel bevat (binnenzetten)')),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _alleenLezen,
          onChanged: (v) => setState(() => _alleenLezen = v),
          title: Text('Agenda alleen lezen', style: tekst(15, weight: FontWeight.w700)),
          subtitle: Text(
            _alleenLezen
                ? 'De app leest de diensten alleen. Er verandert niets in Google Agenda en aanmelden via de app staat uit.'
                : 'Stalgenoten kunnen zich via de app aanmelden: hun naam en kleur komen dan in Google Agenda.',
            style: tekst(12.5, color: K.grijs),
          ),
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: _bezig ? null : _bewaarEnSync,
          icon: _bezig
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: K.wit))
              : const Icon(Icons.sync_rounded),
          label: const Text('Opslaan en agenda ophalen'),
        ),
      ]),
    );
  }
}

/// Alle paarden met stal en gekoppelde accounts; tik om te bewerken.
class _PaardenBeheer extends StatelessWidget {
  final List<Profiel> profielen;
  const _PaardenBeheer({required this.profielen});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Paard>>(
      stream: Db.paarden(),
      builder: (context, ps) => StreamBuilder<List<Stal>>(
        stream: Db.stallen(),
        builder: (context, ss) => StreamBuilder<Map<String, Set<String>>>(
          stream: Db.eigenaren(),
          builder: (context, es) {
            final paarden = ps.data ?? const <Paard>[];
            final stalNr = {for (final s in ss.data ?? const <Stal>[]) s.id: s.nummer};
            final eigenaren = es.data ?? const <String, Set<String>>{};
            final naamVan = {for (final p in profielen) p.id: p.voornaam};
            return Kaart(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: Text('Paarden', style: kop(17))),
                  IconButton(
                    tooltip: 'Stal indelen',
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const IndelingScherm())),
                    icon: const Icon(Icons.grid_view_rounded, color: K.groen),
                  ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size(44, 40)),
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PaardFormulier())),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Nieuw paard'),
                  ),
                ]),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const IndelingScherm())),
                  icon: const Icon(Icons.grid_view_rounded, size: 18),
                  label: Text('Stal indelen · ${ss.data?.length ?? 0} boxen'),
                ),
                const SizedBox(height: 6),
                if (paarden.isEmpty) Text('Nog geen paarden. Voeg het eerste paard toe.', style: tekst(14, color: K.grijs)),
                for (final p in paarden)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: PaardAvatar(p, grootte: 42),
                    title: Text(p.naam, style: tekst(15, weight: FontWeight.w600)),
                    subtitle: Text(
                      [
                        p.stalId == null || stalNr[p.stalId] == null ? 'Geen stal' : 'Stal ${stalNr[p.stalId]}',
                        (eigenaren[p.id] ?? const <String>{}).isEmpty
                            ? 'nog niet gekoppeld'
                            : (eigenaren[p.id]!.map((id) => naamVan[id] ?? '?').join(', ')),
                      ].join(' · '),
                      style: tekst(13, color: (eigenaren[p.id] ?? const <String>{}).isEmpty ? K.oranjeTekst : K.grijs),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PaardFormulier(paard: p))),
                  ),
              ]),
            );
          },
        ),
      ),
    );
  }
}

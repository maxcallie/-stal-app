import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../db.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

/// Transactielog: elke wijziging die de app in de Google Agenda heeft gezien.
class AgendaLogScherm extends StatefulWidget {
  const AgendaLogScherm({super.key});
  @override
  State<AgendaLogScherm> createState() => _AgendaLogSchermState();
}

enum _Filter { alles, namen, tijden, nieuwWeg }

class _AgendaLogSchermState extends State<AgendaLogScherm> {
  late Future<List<AgendaLog>> _log = Db.agendaLog();
  _Filter _filter = _Filter.alles;
  bool _bezig = false;

  Future<void> _ophalen() async {
    setState(() => _bezig = true);
    try {
      await Db.agenda('sync', forceer: true);
      if (mounted) setState(() => _log = Db.agendaLog());
    } catch (e) {
      if (mounted) toonMelding(context, '$e', fout: true);
    } finally {
      if (mounted) setState(() => _bezig = false);
    }
  }

  bool _past(AgendaLog l) => switch (_filter) {
        _Filter.alles => true,
        _Filter.namen => const {'genomen', 'vrijgegeven', 'overgenomen'}.contains(l.soort),
        _Filter.tijden => const {'verschoven', 'gewijzigd'}.contains(l.soort),
        _Filter.nieuwWeg => const {'nieuw', 'verwijderd'}.contains(l.soort),
      };

  @override
  Widget build(BuildContext context) {
    final sync = Db.instellingen.value?.laatsteSync;
    return Scaffold(
      backgroundColor: K.achtergrond,
      appBar: AppBar(title: const Text('Agendalog'), backgroundColor: Colors.transparent),
      body: Stack(children: [
        const Positioned.fill(child: GlasAchtergrond()),
        FutureBuilder<List<AgendaLog>>(
          future: _log,
          builder: (context, snap) {
            if (snap.hasError) {
              return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('Log laden mislukt: ${snap.error}')));
            }
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final lijst = snap.data!.where(_past).toList();
            // Groeperen per dag waarop de wijziging is gezien
            final perDag = <DateTime, List<AgendaLog>>{};
            for (final l in lijst) {
              perDag.putIfAbsent(DateUtils.dateOnly(l.tijd), () => []).add(l);
            }
            return RefreshIndicator(
              onRefresh: _ophalen,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
                children: [
                  Row(children: [
                    Expanded(
                      child: Text(
                        sync == null ? 'Nog niet opgehaald' : 'Laatst opgehaald ${DateFormat('d MMM HH:mm', 'nl').format(sync)}',
                        style: tekst(13, color: K.grijs, weight: FontWeight.w600),
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: _bezig ? null : _ophalen,
                      icon: _bezig
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: K.wit))
                          : const Icon(Icons.sync_rounded, size: 18),
                      label: const Text('Nu ophalen'),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: [
                      for (final (f, label) in const [
                        (_Filter.alles, 'Alles'),
                        (_Filter.namen, 'Wie doet het'),
                        (_Filter.tijden, 'Tijd en titel'),
                        (_Filter.nieuwWeg, 'Nieuw en weg'),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(label: Text(label), selected: _filter == f, onSelected: (_) => setState(() => _filter = f)),
                        ),
                    ]),
                  ),
                  if (lijst.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Kaart(
                        child: Text(
                          'Nog geen wijzigingen gezien. Vanaf nu legt de app bij elke keer ophalen vast wat er in de agenda is veranderd.',
                          style: tekst(14, color: K.grijs).copyWith(height: 1.45),
                        ),
                      ),
                    ),
                  for (final dag in perDag.keys) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
                      child: Text(_dagLabel(dag), style: kop(18, weight: FontWeight.w700)),
                    ),
                    GlasVlak(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(children: [
                        for (var i = 0; i < perDag[dag]!.length; i++) ...[
                          if (i > 0) const Divider(height: 1, indent: 64, color: Color(0x1A111111)),
                          _Regel(perDag[dag]![i]),
                        ],
                      ]),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Text(
                    'De app vergelijkt de agenda elke keer dat hij wordt opgehaald (als iemand de app opent, of met "Nu ophalen"). '
                    'Je ziet dus wat er tussen twee momenten is veranderd. Wie de wijziging in Google heeft gedaan, staat niet in de agenda-link.',
                    style: tekst(12, color: K.grijs).copyWith(height: 1.45),
                  ),
                ],
              ),
            );
          },
        ),
      ]),
    );
  }

  String _dagLabel(DateTime d) {
    final vandaag = DateUtils.dateOnly(DateTime.now());
    if (d == vandaag) return 'Vandaag';
    if (d == vandaag.subtract(const Duration(days: 1))) return 'Gisteren';
    final s = DateFormat('EEEE d MMMM', 'nl').format(d);
    return s[0].toUpperCase() + s.substring(1);
  }
}

class _Regel extends StatelessWidget {
  final AgendaLog l;
  const _Regel(this.l);

  String _tijd(String? iso) {
    if (iso == null) return '?';
    final d = DateTime.tryParse(iso)?.toLocal();
    return d == null ? iso : DateFormat('EEE d MMM HH:mm', 'nl').format(d);
  }

  (IconData, Color, String) get _stijl {
    final oud = l.oud?.trim().isNotEmpty == true ? l.oud!.trim() : null;
    final nieuw = l.nieuw?.trim().isNotEmpty == true ? l.nieuw!.trim() : null;
    return switch (l.soort) {
      'genomen' => (Icons.person_add_alt_1_outlined, K.munt, '${nieuw ?? 'Iemand'} heeft de dienst genomen'),
      'vrijgegeven' => (Icons.person_remove_outlined, K.perzik, '${oud ?? 'Iemand'} heeft de dienst vrijgegeven'),
      'overgenomen' => (Icons.swap_horiz_rounded, K.lavendel, '${nieuw ?? '?'} nam over van ${oud ?? '?'}'),
      'verschoven' => (Icons.schedule_rounded, K.wit, 'Tijd veranderd: ${_tijd(l.oud)} → ${_tijd(l.nieuw)}'),
      'nieuw' => (Icons.add_rounded, K.munt, nieuw == null ? 'Nieuwe dienst in de agenda' : 'Nieuwe dienst, al genomen door $nieuw'),
      'verwijderd' => (Icons.delete_outline_rounded, K.perzik, oud == null ? 'Dienst uit de agenda gehaald' : 'Dienst uit de agenda gehaald (was $oud)'),
      'gewijzigd' => (Icons.edit_outlined, K.wit, 'Titel veranderd: "${oud ?? ''}" → "${nieuw ?? ''}"'),
      _ => (Icons.info_outline_rounded, K.wit, l.soort),
    };
  }

  @override
  Widget build(BuildContext context) {
    final (icoon, kleur, zin) = _stijl;
    final dienst = [
      if (l.dienstTitel != null) l.dienstTitel!,
      if (l.dienstBegin != null) DateFormat('EEE d MMM HH:mm', 'nl').format(l.dienstBegin!),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        RingIcoon(icoon, grootte: 40, vulling: kleur),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(zin, style: tekst(14, weight: FontWeight.w700).copyWith(height: 1.3)),
            if (dienst.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(dienst, style: tekst(12.5, color: K.grijs)),
            ],
          ]),
        ),
        const SizedBox(width: 8),
        Text(DateFormat('HH:mm').format(l.tijd), style: tekst(12, color: K.grijs, weight: FontWeight.w700)),
      ]),
    );
  }
}

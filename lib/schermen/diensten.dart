import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../db.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

class DienstenScherm extends StatefulWidget {
  const DienstenScherm({super.key});
  @override
  State<DienstenScherm> createState() => _DienstenSchermState();
}

class _DienstenSchermState extends State<DienstenScherm> {
  late DateTime _dag = DateUtils.dateOnly(DateTime.now());
  bool _syncBezig = false;

  DateTime get _maandag => _dag.subtract(Duration(days: _dag.weekday - 1));

  Future<void> _sync() async {
    setState(() => _syncBezig = true);
    try {
      await Db.agenda('sync', forceer: Db.profiel.value?.isAdmin ?? false);
    } catch (e) {
      if (mounted) toonMelding(context, e.toString(), fout: true);
    } finally {
      if (mounted) setState(() => _syncBezig = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Dienst>>(
      stream: Db.diensten(),
      builder: (context, snap) {
        final alle = snap.data ?? const <Dienst>[];
        final week = List.generate(7, (i) => _maandag.add(Duration(days: i)));
        final vanDag = alle.where((d) => DateUtils.isSameDay(d.begintOp, _dag)).toList();
        final mij = Db.profiel.value!;
        final nu = DateTime.now();
        final dezeMaand = alle.where((d) => d.begintOp.year == nu.year && d.begintOp.month == nu.month);
        final mijnAantal = dezeMaand.where((d) => d.profielId == mij.id).length;

        return RefreshIndicator(
          onRefresh: _sync,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 120),
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(20, 48, 20, 20),
                decoration: const BoxDecoration(color: K.groen, borderRadius: BorderRadius.vertical(bottom: Radius.circular(28))),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Diensten', style: kop(26, color: K.wit)),
                    const SizedBox(height: 8),
                    ValueListenableBuilder<Instellingen?>(
                      valueListenable: Db.instellingen,
                      builder: (context, inst, _) {
                        final laatst = inst?.laatsteSync;
                        final tijd = laatst == null ? 'nog niet gesynchroniseerd' : 'bijgewerkt om ${DateFormat('HH:mm').format(laatst)}';
                        return InkWell(
                          onTap: _syncBezig ? null : _sync,
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(color: const Color(0x1AFFFFFF), borderRadius: BorderRadius.circular(999)),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              _syncBezig
                                  ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: K.wit))
                                  : const Icon(Icons.sync_rounded, size: 14, color: Color(0xFFD5E4D8)),
                              const SizedBox(width: 6),
                              Text('Google Agenda · $tijd', style: tekst(12, color: const Color(0xFFD5E4D8))),
                            ]),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    Row(children: [
                      Expanded(
                        child: Text(
                          'Week ${_weeknummer(_maandag)} · ${DateFormat('d MMM', 'nl').format(week.first)} – ${DateFormat('d MMM', 'nl').format(week.last)}',
                          style: tekst(14, color: K.wit, weight: FontWeight.w600),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Vorige week',
                        onPressed: () => setState(() => _dag = _dag.subtract(const Duration(days: 7))),
                        icon: const Icon(Icons.chevron_left_rounded, color: K.wit),
                      ),
                      IconButton(
                        tooltip: 'Volgende week',
                        onPressed: () => setState(() => _dag = _dag.add(const Duration(days: 7))),
                        icon: const Icon(Icons.chevron_right_rounded, color: K.wit),
                      ),
                    ]),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        for (final d in week)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 2),
                              child: _DagKnop(
                                dag: d,
                                gekozen: DateUtils.isSameDay(d, _dag),
                                heeftOpen: alle.any((x) => x.open && DateUtils.isSameDay(x.begintOp, d)),
                                onTap: () => setState(() => _dag = d),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(_hoofdletter(DateFormat('EEEE d MMMM', 'nl').format(_dag)), style: kop(17)),
                    const SizedBox(height: 10),
                    if (vanDag.isEmpty)
                      Kaart(child: Text('Geen diensten op deze dag.', style: tekst(14, color: K.grijs))),
                    for (final d in vanDag)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                          decoration: BoxDecoration(
                            color: d.open ? K.oranjeZacht : K.wit,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: d.open ? const Color(0xFFF3C7A8) : K.lijn),
                          ),
                          child: DienstRij(dienst: d),
                        ),
                      ),
                    const SizedBox(height: 8),
                    Kaart(
                      child: Row(children: [
                        Text('$mijnAantal', style: kop(30, color: K.accentDonker)),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text('Jouw diensten in ${DateFormat('MMMM', 'nl').format(nu)}',
                              style: tekst(14, weight: FontWeight.w600)),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 10),
                    Text('Aanmelden zet je naam en je kleur direct op de afspraak in de gedeelde Google Agenda.',
                        style: tekst(12, color: const Color(0xFF6B776E)).copyWith(height: 1.45)),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

String _hoofdletter(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

int _weeknummer(DateTime d) {
  final donderdag = d.add(Duration(days: 4 - d.weekday));
  final eersteJan = DateTime(donderdag.year, 1, 1);
  return ((donderdag.difference(eersteJan).inDays) / 7).floor() + 1;
}

class _DagKnop extends StatelessWidget {
  final DateTime dag;
  final bool gekozen, heeftOpen;
  final VoidCallback onTap;
  const _DagKnop({required this.dag, required this.gekozen, required this.heeftOpen, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final wd = DateFormat('EE', 'nl').format(dag);
    return Material(
      color: gekozen ? K.accent : const Color(0x14FFFFFF),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: SizedBox(
          height: 62,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(_hoofdletter(wd.replaceAll('.', '')), style: tekst(11, color: gekozen ? K.wit : const Color(0xFFD5E4D8), weight: FontWeight.w600)),
            Text('${dag.day}', style: kop(18, color: gekozen ? K.wit : const Color(0xFFD5E4D8))),
            const SizedBox(height: 2),
            Container(width: 6, height: 6, decoration: BoxDecoration(shape: BoxShape.circle, color: heeftOpen ? const Color(0xFFFCD34D) : Colors.transparent)),
          ]),
        ),
      ),
    );
  }
}

/// Eén dienst met de knop om je aan of af te melden.
class DienstRij extends StatefulWidget {
  final Dienst dienst;
  final bool compact;
  const DienstRij({super.key, required this.dienst, this.compact = false});
  @override
  State<DienstRij> createState() => _DienstRijState();
}

class _DienstRijState extends State<DienstRij> {
  bool _bezig = false;

  Future<void> _doe(String actie) async {
    setState(() => _bezig = true);
    try {
      await Db.agenda(actie, dienstId: widget.dienst.id);
      if (mounted) toonMelding(context, actie == 'aanmelden' ? 'Je staat in de agenda' : 'Je bent afgemeld');
    } catch (e) {
      if (mounted) toonMelding(context, e.toString(), fout: true);
      await Db.agenda('sync', forceer: true).catchError((_) => <String, dynamic>{});
    } finally {
      if (mounted) setState(() => _bezig = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.dienst;
    final mij = Db.profiel.value!;
    final vanMij = d.profielId == mij.id;
    final buiten = d.soort == 'buiten';
    final tijd = DateFormat('HH:mm').format(d.begintOp);
    final kleur = googleKleuren[d.kleurId]?.$2;
    final wie = d.open ? 'nog niemand' : (vanMij ? '${d.naam ?? mij.voornaam} (jij)' : (d.naam ?? 'bezet'));

    Widget actie;
    if (_bezig) {
      actie = const SizedBox(width: 44, height: 44, child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 2)));
    } else if (d.open) {
      actie = FilledButton(
        style: FilledButton.styleFrom(backgroundColor: K.oranje, minimumSize: const Size(44, 44), padding: const EdgeInsets.symmetric(horizontal: 16)),
        onPressed: () => _doe('aanmelden'),
        child: const Text('Aanmelden'),
      );
    } else if (vanMij || mij.isAdmin) {
      actie = OutlinedButton(
        style: OutlinedButton.styleFrom(minimumSize: const Size(44, 44), padding: const EdgeInsets.symmetric(horizontal: 14)),
        onPressed: () async {
          final ok = await bevestig(context, 'Afmelden', vanMij ? 'Wil je je afmelden voor deze dienst?' : 'Wil je ${d.naam} afmelden voor deze dienst?', ja: 'Afmelden');
          if (ok) _doe('afmelden');
        },
        child: const Text('Afmelden'),
      );
    } else {
      actie = const SizedBox.shrink();
    }

    return Padding(
      padding: EdgeInsets.symmetric(vertical: widget.compact ? 6 : 10),
      child: Row(children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: buiten ? const Color(0xFFFFF1D6) : const Color(0xFFE4ECF7), borderRadius: BorderRadius.circular(12)),
          child: Icon(buiten ? Icons.wb_sunny_outlined : Icons.nightlight_outlined, color: buiten ? const Color(0xFFB45309) : K.blauwTekst, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d.titel, style: tekst(15, weight: FontWeight.w600), overflow: TextOverflow.ellipsis),
            const SizedBox(height: 2),
            Row(children: [
              if (kleur != null) ...[
                Container(width: 8, height: 8, decoration: BoxDecoration(color: kleur, shape: BoxShape.circle)),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text('$tijd · $wie',
                    style: tekst(13, color: d.open ? K.oranjeTekst : K.grijs), overflow: TextOverflow.ellipsis),
              ),
            ]),
          ]),
        ),
        actie,
      ]),
    );
  }
}

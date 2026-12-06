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
                padding: const EdgeInsets.fromLTRB(14, 48, 14, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Diensten', style: kop(34)),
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
                            decoration: BoxDecoration(color: const Color(0x99FFFFFF), borderRadius: BorderRadius.circular(999), border: Border.all(color: const Color(0xD9FFFFFF))),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              _syncBezig
                                  ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: K.accent))
                                  : const Icon(Icons.sync_rounded, size: 14, color: K.accent),
                              const SizedBox(width: 6),
                              Text('Google Agenda · $tijd${(Db.instellingen.value?.alleenLezen ?? true) ? ' · alleen lezen' : ''}', style: tekst(12.5, color: K.tekst, weight: FontWeight.w600)),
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
                          style: kop(18),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Vorige week',
                        onPressed: () => setState(() => _dag = _dag.subtract(const Duration(days: 7))),
                        icon: const Icon(Icons.chevron_left_rounded, color: K.tekst),
                      ),
                      IconButton(
                        tooltip: 'Volgende week',
                        onPressed: () => setState(() => _dag = _dag.add(const Duration(days: 7))),
                        icon: const Icon(Icons.chevron_right_rounded, color: K.tekst),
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
                padding: const EdgeInsets.fromLTRB(14, 18, 14, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(_hoofdletter(DateFormat('EEEE d MMMM', 'nl').format(_dag)), style: kop(21)),
                    const SizedBox(height: 10),
                    Paneel(
                      padding: const EdgeInsets.all(10),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        if (vanDag.isEmpty)
                          Padding(
                            padding: const EdgeInsets.all(10),
                            child: Text('Geen diensten op deze dag.', style: tekst(14, color: const Color(0xFFBDBDBD))),
                          ),
                        for (var i = 0; i < vanDag.length; i++)
                          Padding(
                            padding: EdgeInsets.only(bottom: i == vanDag.length - 1 ? 0 : 8),
                            child: PaneelRij(child: DienstRij(dienst: vanDag[i], compact: true, donker: true)),
                          ),
                      ]),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                      decoration: BoxDecoration(color: K.munt, borderRadius: BorderRadius.circular(30)),
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Jouw diensten in ${DateFormat('MMMM', 'nl').format(nu)}', style: tekst(13, color: K.grijs, weight: FontWeight.w600)),
                            const SizedBox(height: 2),
                            Text('$mijnAantal', style: kop(40, weight: FontWeight.w700)),
                          ]),
                        ),
                        const RingIcoon(Icons.event_available_outlined, grootte: 48),
                      ]),
                    ),
                    const SizedBox(height: 10),
                    Text(
                        (Db.instellingen.value?.alleenLezen ?? true)
                            ? 'De diensten komen uit de gedeelde Google Agenda. Aanmelden doe je voorlopig nog in Google Agenda zelf.'
                            : 'Aanmelden zet je naam en je kleur direct op de afspraak in de gedeelde Google Agenda.',
                        style: tekst(12, color: K.grijs).copyWith(height: 1.45)),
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
      color: gekozen ? K.paneel : const Color(0x99FFFFFF),
      shape: const StadiumBorder(side: BorderSide(color: Color(0xD9FFFFFF))),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: SizedBox(
          height: 70,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(_hoofdletter(wd.replaceAll('.', '')), style: tekst(11, color: gekozen ? K.wit : K.grijs, weight: FontWeight.w600)),
            Text('${dag.day}', style: kop(18, color: gekozen ? K.wit : K.tekst)),
            const SizedBox(height: 2),
            Container(width: 6, height: 6, decoration: BoxDecoration(shape: BoxShape.circle, color: heeftOpen ? (gekozen ? K.perzik : const Color(0xFFE08A1E)) : Colors.transparent)),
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
  final bool donker;
  const DienstRij({super.key, required this.dienst, this.compact = false, this.donker = false});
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
    final dk = widget.donker;
    final voor = dk ? K.wit : K.tekst;
    final zacht = dk ? const Color(0xFFADADAD) : K.grijs;

    Widget actie;
    if (_bezig) {
      actie = const SizedBox(width: 44, height: 44, child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 2)));
    } else if ((Db.instellingen.value?.alleenLezen ?? true) || mij.isBijrijder) {
      // Leesstand: niets aan de agenda veranderen, dus geen knoppen
      actie = const SizedBox.shrink();
    } else if (d.open) {
      actie = FilledButton(
        style: FilledButton.styleFrom(
            backgroundColor: dk ? K.wit : K.paneel, foregroundColor: dk ? K.tekst : K.wit, minimumSize: const Size(44, 42), padding: const EdgeInsets.symmetric(horizontal: 16)),
        onPressed: () => _doe('aanmelden'),
        child: const Text('Aanmelden'),
      );
    } else if (vanMij || mij.isAdmin) {
      actie = OutlinedButton(
        style: OutlinedButton.styleFrom(
            minimumSize: const Size(44, 42),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            backgroundColor: Colors.transparent,
            foregroundColor: voor,
            side: BorderSide(color: dk ? const Color(0xFF6A6A6A) : K.tekst, width: 1.5)),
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
        RingIcoon(buiten ? Icons.wb_sunny_outlined : Icons.nightlight_outlined, grootte: 42, kleur: voor),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d.titel, style: tekst(15, weight: FontWeight.w700, color: voor), overflow: TextOverflow.ellipsis),
            const SizedBox(height: 2),
            Row(children: [
              if (kleur != null) ...[
                Container(width: 8, height: 8, decoration: BoxDecoration(color: kleur, shape: BoxShape.circle)),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text('$tijd · $wie',
                    style: tekst(13, color: d.open ? (dk ? K.perzik : K.oranjeTekst) : zacht, weight: d.open ? FontWeight.w600 : FontWeight.w400), overflow: TextOverflow.ellipsis),
              ),
            ]),
          ]),
        ),
        actie,
      ]),
    );
  }
}

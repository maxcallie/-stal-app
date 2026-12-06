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
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 0),
                child: Kolommen(
                  links: [
                    if (isBreed(context)) ...[
                      const SizedBox(height: 18),
                      _MaandKalender(dag: _dag, alle: alle, kies: (d) => setState(() => _dag = d)),
                    ] else ...[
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
                    const SizedBox(height: 18),
                  ],
                  rechts: [
                    if (isBreed(context)) const SizedBox(height: 18),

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

/// Maandkalender voor de laptop: per dag twee streepjes, ochtend en avond.
/// Zwart is bezet, oranje is open.
class _MaandKalender extends StatefulWidget {
  final DateTime dag;
  final List<Dienst> alle;
  final void Function(DateTime) kies;
  const _MaandKalender({required this.dag, required this.alle, required this.kies});
  @override
  State<_MaandKalender> createState() => _MaandKalenderState();
}

class _MaandKalenderState extends State<_MaandKalender> {
  late DateTime _maand = DateTime(widget.dag.year, widget.dag.month);

  @override
  Widget build(BuildContext context) {
    final eerste = DateTime(_maand.year, _maand.month, 1);
    final start = eerste.subtract(Duration(days: eerste.weekday - 1));
    final dagenInMaand = DateUtils.getDaysInMonth(_maand.year, _maand.month);
    final cellen = ((eerste.weekday - 1 + dagenInMaand) / 7).ceil() * 7;
    final vandaag = DateUtils.dateOnly(DateTime.now());
    Color streep(DateTime d, bool ochtend) {
      final lijst = widget.alle.where((x) => DateUtils.isSameDay(x.begintOp, d) && (ochtend ? x.begintOp.hour < 12 : x.begintOp.hour >= 12)).toList();
      if (lijst.isEmpty) return const Color(0x1A111111);
      return lijst.any((x) => x.open) ? const Color(0xFFE3A63B) : K.paneel;
    }

    return GlasVlak(
      radius: 30,
      padding: const EdgeInsets.all(22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          IconButton(tooltip: 'Vorige maand', onPressed: () => setState(() => _maand = DateTime(_maand.year, _maand.month - 1)), icon: const Icon(Icons.chevron_left_rounded)),
          Expanded(child: Text(_hoofdletter(DateFormat('MMMM yyyy', 'nl').format(_maand)), textAlign: TextAlign.center, style: kop(20, weight: FontWeight.w700))),
          IconButton(tooltip: 'Volgende maand', onPressed: () => setState(() => _maand = DateTime(_maand.year, _maand.month + 1)), icon: const Icon(Icons.chevron_right_rounded)),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          for (final l in const ['ma', 'di', 'wo', 'do', 'vr', 'za', 'zo'])
            Expanded(child: Text(l, textAlign: TextAlign.center, style: tekst(12.5, color: K.grijs, weight: FontWeight.w600))),
        ]),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.15,
          children: [
            for (var i = 0; i < cellen; i++)
              Builder(builder: (context) {
                final d = start.add(Duration(days: i));
                if (d.month != _maand.month) return const SizedBox();
                final gekozen = DateUtils.isSameDay(d, widget.dag);
                return Material(
                  color: K.wit,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: gekozen ? K.paneel : Colors.transparent, width: 2)),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => widget.kies(d),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        Text('${d.day}', style: tekst(14, weight: FontWeight.w700, color: d.isBefore(vandaag) ? const Color(0xFF8A8A8A) : K.tekst)),
                        Row(children: [
                          Expanded(child: Container(height: 6, decoration: BoxDecoration(color: streep(d, true), borderRadius: BorderRadius.circular(99)))),
                          const SizedBox(width: 4),
                          Expanded(child: Container(height: 6, decoration: BoxDecoration(color: streep(d, false), borderRadius: BorderRadius.circular(99)))),
                        ]),
                      ]),
                    ),
                  ),
                );
              }),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 16, runSpacing: 6, children: [
          _Legenda(kleur: K.paneel, label: 'bezet'),
          const _Legenda(kleur: Color(0xFFE3A63B), label: 'open'),
          Text('links ochtend, rechts avond', style: tekst(12.5, color: K.grijs)),
        ]),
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
        Container(width: 18, height: 6, decoration: BoxDecoration(color: kleur, borderRadius: BorderRadius.circular(99))),
        const SizedBox(width: 6),
        Text(label, style: tekst(12.5, color: K.grijs)),
      ]);
}

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../db.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'diensten.dart';
import 'paard.dart';
import 'stal_keuze.dart';
import 'profiel.dart';

class HomeScherm extends StatelessWidget {
  final void Function(int) naarTab;
  const HomeScherm({super.key, required this.naarTab});

  String _groet() {
    final u = DateTime.now().hour;
    if (u < 12) return 'Goedemorgen';
    if (u < 18) return 'Goedemiddag';
    return 'Goedenavond';
  }

  @override
  Widget build(BuildContext context) {
    final p = Db.profiel.value!;
    return StreamBuilder<List<Paard>>(
      stream: Db.paarden(),
      builder: (context, paardSnap) {
        final paarden = paardSnap.data ?? const <Paard>[];
        return StreamBuilder<List<Dienst>>(
          stream: Db.diensten(),
          builder: (context, dienstSnap) {
            final alle = dienstSnap.data ?? const <Dienst>[];
            final nu = DateTime.now();
            final vandaag = alle.where((d) => DateUtils.isSameDay(d.begintOp, nu)).toList();

            final breed = isBreed(context);
            return ListView(
              padding: EdgeInsets.fromLTRB(16, breed ? 36 : 52, 16, breed ? 40 : 130),
              children: [
                if (!breed) Row(children: [
                  const StalplanMerk(grootte: 22),
                  const Spacer(),
                  if (Db.mijnLocaties.length > 1 || Db.isPlatform)
                    Semantics(
                      button: true,
                      label: 'Stal wisselen, nu ${Db.locatie?.naam ?? ''}',
                      excludeSemantics: true,
                      child: Material(
                        color: const Color(0x99FFFFFF),
                        shape: const StadiumBorder(side: BorderSide(color: Color(0xD9FFFFFF))),
                        child: InkWell(
                          customBorder: const StadiumBorder(),
                          onTap: () => kiesAndereStal(context),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 150),
                                child: Text(Db.locatie?.naam ?? 'Stal', overflow: TextOverflow.ellipsis, style: tekst(13, weight: FontWeight.w700)),
                              ),
                              if (Db.locatie?.isTest ?? false) ...[const SizedBox(width: 6), const Pil('test', achter: K.lavendel)],
                              const Icon(Icons.expand_more_rounded, size: 18),
                            ]),
                          ),
                        ),
                      ),
                    ),
                ]),
                SizedBox(height: breed ? 0 : 18),
                // Kop: groet en profiel
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Hoi, ${p.voornaam}!', style: kop(breed ? 40 : 24, weight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text('${_groet()} · ${Db.instellingen.value?.stalNaam ?? 'Onze stal'}', style: tekst(14, color: K.grijs, weight: FontWeight.w500)),
                    ]),
                  ),
                  if (!breed) Semantics(
                    button: true,
                    label: 'Mijn profiel',
                    excludeSemantics: true,
                    child: GestureDetector(
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfielScherm())),
                      child: Container(
                        width: 54,
                        height: 54,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: K.tekst, width: 1.5)),
                        child: Container(
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(color: K.munt, shape: BoxShape.circle),
                          child: Text(p.voornaam.isEmpty ? '?' : p.voornaam[0].toUpperCase(), style: kop(20, weight: FontWeight.w700)),
                        ),
                      ),
                    ),
                  ),
                ]),
                const SizedBox(height: 6),
                Text(toonDatum(nu), style: tekst(13, color: K.grijs, weight: FontWeight.w500)),
                if (Db.heeft('weidediensten')) ...[
                if (!breed) ...[
                  const SizedBox(height: 16),
                  PilPaar(
                    links: ('Stalbord', Icons.grid_view_outlined, () => naarTab(1), K.achtergrond),
                    rechts: ('Diensten', Icons.calendar_today_outlined, () => naarTab(2), K.wit),
                  ),
                ],
                SizedBox(height: breed ? 24 : 16),
                Kolommen(
                  flexLinks: 1,
                  flexRechts: 1,
                  links: [
                    _WeekKaart(diensten: alle, naarDiensten: () => naarTab(2)),
                    if (!breed) const SizedBox(height: 12),
                  ],
                  rechts: [
                    Paneel(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(6, 2, 0, 8),
                          child: Row(children: [
                            Expanded(child: Text('Vandaag', style: kop(19, color: K.wit, weight: FontWeight.w700))),
                            TextButton(
                              onPressed: () => naarTab(2),
                              child: Text('Alle diensten  ›', style: tekst(13, color: const Color(0xFFBDBDBD), weight: FontWeight.w600)),
                            ),
                          ]),
                        ),
                        if (vandaag.isEmpty)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
                            child: Text('Vandaag staan er geen diensten in de agenda.', style: tekst(14, color: const Color(0xFFBDBDBD))),
                          ),
                        for (final d in vandaag)
                          Padding(padding: const EdgeInsets.only(bottom: 8), child: PaneelRij(child: DienstRij(dienst: d, compact: true, donker: true))),
                      ]),
                    ),
                  ],
                ),
                ],
                const SizedBox(height: 14),
                Sectiekop('Paarden', actie: 'Stalbord  ›', onActie: () => naarTab(1)),
                if (breed && paarden.isNotEmpty)
                  Wrap(spacing: 14, runSpacing: 14, children: [
                    for (final paard in paarden)
                      SizedBox(
                        width: 168,
                        child: Material(
                          color: K.wit,
                          borderRadius: BorderRadius.circular(22),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => openPaneel(context, PaardScherm(paardId: paard.id)),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                ClipRRect(borderRadius: BorderRadius.circular(14), child: SizedBox(height: 100, width: double.infinity, child: PaardBeeld(paard))),
                                const SizedBox(height: 10),
                                Text(paard.naam, maxLines: 1, overflow: TextOverflow.ellipsis, style: kop(15, weight: FontWeight.w700)),
                              ]),
                            ),
                          ),
                        ),
                      ),
                  ])
                else SizedBox(
                  height: 88,
                  child: paarden.isEmpty
                      ? Align(
                          alignment: Alignment.centerLeft,
                          child: p.isAdmin
                              ? OutlinedButton.icon(
                                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PaardFormulier())),
                                  icon: const Icon(Icons.add),
                                  label: const Text('Eerste paard toevoegen'),
                                )
                              : Text('Er staan nog geen paarden in de app.', style: tekst(14, color: K.grijs)),
                        )
                      : ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: paarden.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 12),
                          itemBuilder: (context, i) {
                            final paard = paarden[i];
                            return InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => openPaneel(context, PaardScherm(paardId: paard.id)),
                              child: SizedBox(
                                width: 64,
                                child: Column(children: [
                                  Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: K.tekst, width: 1.5)),
                                    child: PaardAvatar(paard, grootte: 54),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(paard.naam, style: tekst(12, weight: FontWeight.w600), overflow: TextOverflow.ellipsis),
                                ]),
                              ),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

String toonDatum(DateTime d) {
  final s = DateFormat('EEEE d MMMM', 'nl').format(d);
  return s[0].toUpperCase() + s.substring(1);
}

/// Muntkleurige kaart met de diensten van deze week als staafjes:
/// grijs = alle diensten, zwart = bezet.
class _WeekKaart extends StatelessWidget {
  final List<Dienst> diensten;
  final VoidCallback naarDiensten;
  const _WeekKaart({required this.diensten, required this.naarDiensten});

  @override
  Widget build(BuildContext context) {
    final nu = DateTime.now();
    final maandag = DateUtils.dateOnly(nu).subtract(Duration(days: nu.weekday - 1));
    final dagen = [for (var i = 0; i < 7; i++) maandag.add(Duration(days: i))];
    final totaal = [for (final d in dagen) diensten.where((x) => DateUtils.isSameDay(x.begintOp, d)).length];
    final bezet = [for (final d in dagen) diensten.where((x) => DateUtils.isSameDay(x.begintOp, d) && !x.open).length];
    final hoogste = totaal.fold<int>(1, (a, b) => b > a ? b : a);
    final open = totaal.fold<int>(0, (a, b) => a + b) - bezet.fold<int>(0, (a, b) => a + b);
    const letters = ['ma', 'di', 'wo', 'do', 'vr', 'za', 'zo'];

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(color: K.munt, borderRadius: BorderRadius.circular(30)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(Icons.calendar_today_outlined, size: 16),
          const SizedBox(width: 6),
          Expanded(child: Text('Diensten deze week', style: tekst(14, weight: FontWeight.w700))),
          Material(
            color: K.lavendel,
            shape: const StadiumBorder(),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: naarDiensten,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Text(open == 0 ? 'Alles bezet' : '$open open  ›', style: tekst(12.5, weight: FontWeight.w700)),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 14),
        SizedBox(
          height: 120,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  SizedBox(
                    height: 96,
                    width: 30,
                    child: Stack(alignment: Alignment.bottomCenter, children: [
                      Container(
                        height: totaal[i] == 0 ? 10 : 96 * totaal[i] / hoogste,
                        decoration: BoxDecoration(color: const Color(0x33111111), borderRadius: BorderRadius.circular(99)),
                      ),
                      if (bezet[i] > 0)
                        Container(
                          height: (96 * bezet[i] / hoogste).clamp(30, 96).toDouble(),
                          alignment: Alignment.topCenter,
                          padding: const EdgeInsets.only(top: 6),
                          decoration: BoxDecoration(
                            color: K.paneel,
                            borderRadius: BorderRadius.circular(99),
                            border: DateUtils.isSameDay(dagen[i], nu) ? Border.all(color: K.wit, width: 2) : null,
                          ),
                          child: Text('${bezet[i]}', style: tekst(10.5, color: K.wit, weight: FontWeight.w700)),
                        ),
                    ]),
                  ),
                  const SizedBox(height: 6),
                  Text(letters[i],
                      style: tekst(11.5, weight: DateUtils.isSameDay(dagen[i], nu) ? FontWeight.w800 : FontWeight.w500, color: DateUtils.isSameDay(dagen[i], nu) ? K.tekst : K.grijs)),
                ]),
              ),
          ]),
        ),
        const SizedBox(height: 10),
        Row(children: [
          Container(width: 22, height: 8, decoration: BoxDecoration(color: K.paneel, borderRadius: BorderRadius.circular(99))),
          const SizedBox(width: 6),
          Text('bezet', style: tekst(11.5, color: K.grijs, weight: FontWeight.w600)),
          const SizedBox(width: 14),
          Container(width: 22, height: 8, decoration: BoxDecoration(color: const Color(0x33111111), borderRadius: BorderRadius.circular(99))),
          const SizedBox(width: 6),
          Text('open', style: tekst(11.5, color: K.grijs, weight: FontWeight.w600)),
        ]),
      ]),
    );
  }
}


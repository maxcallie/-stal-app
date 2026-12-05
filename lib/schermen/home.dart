import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../db.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'diensten.dart';
import 'paard.dart';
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

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 52, 16, 130),
              children: [
                // Kop: groet en profiel
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Hoi, ${p.voornaam}!', style: kop(24, weight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text('${_groet()} · ${Db.instellingen.value?.stalNaam ?? 'Onze stal'}', style: tekst(14, color: K.grijs, weight: FontWeight.w500)),
                    ]),
                  ),
                  Semantics(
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
                const SizedBox(height: 24),
                // Groot getal: de ronde van nu
                StreamBuilder<Set<String>>(
                  stream: Db.vinkjes(),
                  builder: (context, v) {
                    final middag = nu.hour >= 13;
                    final moment = middag ? 'middag' : 'ochtend';
                    final inStal = paarden.where((x) => x.stalId != null).toList();
                    final klaar = inStal.where((x) => (v.data ?? const {}).contains('$moment|${x.id}')).length;
                    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${middag ? 'Middagronde' : 'Ochtendronde'} · ${toonDatum(nu)}', style: tekst(12.5, color: K.grijs, weight: FontWeight.w500)),
                      const SizedBox(height: 4),
                      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text('$klaar', style: kop(52, weight: FontWeight.w700)),
                        Text('/${inStal.length}', style: kop(52, color: const Color(0xFFA8A8A8))),
                        const SizedBox(width: 10),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(middag ? 'binnen' : 'buiten', style: tekst(14, weight: FontWeight.w600, color: K.grijs)),
                        ),
                      ]),
                    ]);
                  },
                ),
                const SizedBox(height: 16),
                PilPaar(
                  links: ('Stalbord', Icons.grid_view_outlined, () => naarTab(1), K.achtergrond),
                  rechts: ('Diensten', Icons.calendar_today_outlined, () => naarTab(2), K.wit),
                ),
                const SizedBox(height: 16),
                _WeekKaart(diensten: alle, naarDiensten: () => naarTab(2)),
                const SizedBox(height: 12),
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
                const SizedBox(height: 14),
                StreamBuilder<List<Mededeling>>(
                  stream: Db.mededelingen(),
                  builder: (context, s) {
                    final lijst = (s.data ?? const <Mededeling>[]).take(3).toList();
                    return Column(
                      children: [for (final m in lijst) Padding(padding: const EdgeInsets.only(bottom: 10), child: MededelingKaart(m))],
                    );
                  },
                ),
                const SizedBox(height: 4),
                Sectiekop('Paarden', actie: 'Stalbord  ›', onActie: () => naarTab(1)),
                SizedBox(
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
                              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PaardScherm(paardId: paard.id))),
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

class MededelingKaart extends StatelessWidget {
  final Mededeling m;
  final Widget? acties;
  const MededelingKaart(this.m, {super.key, this.acties});

  @override
  Widget build(BuildContext context) {
    final wanneer = DateFormat('d MMM, HH:mm', 'nl').format(m.aangemaaktOp);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      decoration: BoxDecoration(
        color: K.lavendel,
        borderRadius: BorderRadius.circular(26),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RingIcoon(m.vastgepind ? Icons.push_pin_outlined : Icons.campaign_outlined, grootte: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Mededeling · $wanneer', style: tekst(12, color: K.blauwTekst, weight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(m.titel, style: tekst(15, weight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(m.bericht, style: tekst(13, color: const Color(0xFF3A3346)).copyWith(height: 1.45)),
            ]),
          ),
          if (acties != null) acties!,
        ],
      ),
    );
  }
}

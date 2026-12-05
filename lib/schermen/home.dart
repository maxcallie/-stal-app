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
            final weekEind = nu.add(const Duration(days: 7));
            final openWeek = alle.where((d) => d.open && d.begintOp.isAfter(nu) && d.begintOp.isBefore(weekEind)).length;

            return ListView(
              padding: const EdgeInsets.fromLTRB(0, 0, 0, 120),
              children: [
                _Kop(
                  stalNaam: Db.instellingen.value?.stalNaam ?? 'Onze stal',
                  datum: toonDatum(nu),
                  groet: '${_groet()}, ${p.voornaam}',
                  paarden: paarden.length,
                  vandaag: vandaag.length,
                  open: openWeek,
                ),
                Transform.translate(
                  offset: Offset.zero,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Kaart(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Sectiekop('Diensten vandaag', actie: 'Alle diensten', onActie: () => naarTab(2)),
                              if (vandaag.isEmpty)
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  child: Text('Vandaag staan er geen diensten in de agenda.', style: tekst(14, color: K.grijs)),
                                ),
                              for (final d in vandaag) DienstRij(dienst: d, compact: true),
                            ],
                          ),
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
                        const SizedBox(height: 6),
                        Sectiekop('Paarden', actie: 'Stalbord', onActie: () => naarTab(1)),
                        SizedBox(
                          height: 84,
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
                                  separatorBuilder: (_, __) => const SizedBox(width: 14),
                                  itemBuilder: (context, i) {
                                    final paard = paarden[i];
                                    return InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PaardScherm(paardId: paard.id))),
                                      child: SizedBox(
                                        width: 60,
                                        child: Column(children: [
                                          PaardAvatar(paard, grootte: 58),
                                          const SizedBox(height: 4),
                                          Text(paard.naam, style: tekst(12, weight: FontWeight.w600), overflow: TextOverflow.ellipsis),
                                        ]),
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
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

class _Kop extends StatelessWidget {
  final String stalNaam, datum, groet;
  final int paarden, vandaag, open;
  const _Kop({required this.stalNaam, required this.datum, required this.groet, required this.paarden, required this.vandaag, required this.open});

  Widget _tegel(String getal, String label, {Color kleur = K.tekst}) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(color: K.wit, borderRadius: BorderRadius.circular(18)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(getal, style: kop(24, color: kleur)),
            const SizedBox(height: 2),
            Text(label, style: tekst(12, color: K.grijs, weight: FontWeight.w500)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 48, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(color: K.wit, borderRadius: BorderRadius.circular(99)),
              child: Text(datum, style: tekst(13, weight: FontWeight.w700)),
            ),
            const Spacer(),
            Material(
              color: K.wit,
              shape: const CircleBorder(),
              child: IconButton(
                tooltip: 'Mijn profiel',
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfielScherm())),
                icon: const Icon(Icons.person_outline_rounded, color: K.tekst),
              ),
            ),
          ]),
          const SizedBox(height: 14),
          Text(groet, style: kop(34)),
          const SizedBox(height: 4),
          Text(stalNaam, style: tekst(15, color: K.grijs, weight: FontWeight.w500)),
          const SizedBox(height: 16),
          Row(children: [
            _tegel('$paarden', 'paarden'),
            const SizedBox(width: 8),
            _tegel('$vandaag', 'diensten vandaag'),
            const SizedBox(width: 8),
            _tegel('$open', 'open deze week', kleur: K.oranjeTekst),
          ]),
        ],
      ),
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
        color: const Color(0xFFFFF7E8),
        border: Border.all(color: const Color(0xFFF3D9A6)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: const Color(0xFFFDE7BE), borderRadius: BorderRadius.circular(10)),
            child: Icon(m.vastgepind ? Icons.push_pin_rounded : Icons.campaign_outlined, size: 18, color: const Color(0xFF92400E)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Mededeling · $wanneer', style: tekst(12, color: K.geelTekst, weight: FontWeight.w500)),
              const SizedBox(height: 2),
              Text(m.titel, style: tekst(15, weight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(m.bericht, style: tekst(13, color: const Color(0xFF4A3B22)).copyWith(height: 1.45)),
            ]),
          ),
          if (acties != null) acties!,
        ],
      ),
    );
  }
}

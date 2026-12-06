import 'package:intl/intl.dart';

import 'models.dart';

/// Wie deed welke dienst, en hoe verhoudt dat zich tot je eerlijke deel?
///
/// - De naam in de agenda kan meerdere mensen bevatten ("Lindsey en Moniek"):
///   dan krijgt ieder een even groot deel van die dienst.
/// - Een naam koppelt aan een stalgenoot via de naam of een bijnaam (hoofdletters maken niet uit).
/// - Je eerlijke deel hangt af van je aantal paarden. Bijrijders en mensen zonder paard tellen niet mee.

/// Splitst een agendanaam in losse personen.
List<String> naamDelen(String? naam) {
  final n = (naam ?? '').trim();
  if (n.isEmpty) return const [];
  return n
      .split(RegExp(r'\s+(?:en|and)\s+|\s*[&+/,]\s*', caseSensitive: false))
      .map((d) => d.trim())
      .where((d) => d.isNotEmpty)
      .toList();
}

/// Index van naam en bijnamen (kleine letters) naar stalgenoot.
Map<String, Stalgenoot> naamIndex(List<Stalgenoot> stalgenoten) {
  final m = <String, Stalgenoot>{};
  for (final s in stalgenoten) {
    for (final n in [s.naam, ...s.bijnamen]) {
      final k = n.trim().toLowerCase();
      if (k.isNotEmpty) m.putIfAbsent(k, () => s);
    }
    // Ook alleen de voornaam, als die nog vrij is
    final voornaam = s.naam.trim().split(' ').first.toLowerCase();
    if (voornaam.isNotEmpty) m.putIfAbsent(voornaam, () => s);
  }
  return m;
}

/// Toewijzing van één dienst: wie (ieder telt een volledige dienst) en namen die niet gekoppeld konden worden.
({List<Stalgenoot> wie, List<String> onbekend}) toewijzing(String? naam, Map<String, Stalgenoot> index) {
  final wie = <Stalgenoot>[];
  final onbekend = <String>[];
  for (final d in naamDelen(naam)) {
    final s = index[d.toLowerCase()];
    if (s == null) {
      onbekend.add(d);
    } else if (!wie.contains(s)) {
      wie.add(s);
    }
  }
  return (wie: wie, onbekend: onbekend);
}

enum Label { teWeinig, onder, gemiddeld, boven, teVeel }

extension LabelTekst on Label {
  String get tekst => switch (this) {
        Label.teWeinig => 'Te weinig',
        Label.onder => 'Onder gemiddelde',
        Label.gemiddeld => 'Gemiddeld',
        Label.boven => 'Boven gemiddelde',
        Label.teVeel => 'Te veel',
      };
}

/// Label op basis van het verschil tussen gedaan en je (naar boven afgeronde) doel.
Label labelVoor(double gedaan, double doel) {
  final verschil = gedaan - doel;
  if (verschil <= -2) return Label.teWeinig;
  if (verschil < 0) return Label.onder;
  if (verschil == 0) return Label.gemiddeld;
  if (verschil < 2) return Label.boven;
  return Label.teVeel;
}

class PersoonStand {
  final Stalgenoot stalgenoot;
  int paarden = 0; // paarden waarvoor diegene deze maand meetelde
  double buiten = 0, binnen = 0;
  double verwachtExact = 0;
  /// Uitleg als het doel afwijkt, bijv. "Telt mee vanaf 15 dec".
  final List<String> notities = [];
  PersoonStand(this.stalgenoot);
  double get gedaan => buiten + binnen;
  /// Doel: het eerlijke deel, altijd naar boven afgerond.
  double get verwacht => verwachtExact <= 0 ? 0 : (verwachtExact - 1e-9).ceilToDouble();
  bool get magMeetellen => !stalgenoot.isBijrijder && !stalgenoot.teltNietMee;
  bool get telt => magMeetellen && paarden > 0;
  Label get label => labelVoor(gedaan, verwacht);
}

class MaandStand {
  final List<PersoonStand> mensen; // wie meetelt, plus wie zonder meetellen toch diensten deed
  final Map<String, double> onbekend; // agendanaam -> aantal diensten
  final int totaal, bezet, open;
  final double perPaard; // gemiddeld aantal diensten per meetellend paard
  final int paardenTotaal;
  MaandStand({required this.mensen, required this.onbekend, required this.totaal, required this.bezet, required this.open, required this.perPaard, required this.paardenTotaal});
}

String getal(double d) => d == d.roundToDouble() ? d.toStringAsFixed(0) : d.toStringAsFixed(1);

/// Rekent de stand uit voor één maand.
///
/// Elke bezette dienst wordt verdeeld over de paarden die op die dag meetellen
/// (op stal, na "telt mee vanaf", vóór "vertrokken op", eigenaar telt mee).
/// Zo krijgt iemand die halverwege de maand instapt vanzelf een kleiner deel.
MaandStand maandStand(DateTime maand, List<Dienst> diensten, List<Stalgenoot> stalgenoten, List<Paard> paarden) {
  final index = naamIndex(stalgenoten);
  final stand = {for (final s in stalgenoten) s.id: PersoonStand(s)};
  final telbaar = paarden.where((p) => p.eigenaarId != null && (stand[p.eigenaarId]?.magMeetellen ?? false)).toList();
  final meegeteld = <String>{};
  final onbekend = <String, double>{};
  var totaal = 0, bezet = 0, open = 0;
  var paardenSom = 0;

  for (final d in diensten) {
    if (d.begintOp.year != maand.year || d.begintOp.month != maand.month) continue;
    totaal++;
    if (d.open) {
      open++;
      continue;
    }
    bezet++;
    // Gedaan: ieder genoemd persoon telt een volledige dienst
    final t = toewijzing(d.naam, index);
    for (final s in t.wie) {
      final p = stand[s.id]!;
      if (d.soort == 'buiten') {
        p.buiten += 1;
      } else {
        p.binnen += 1;
      }
    }
    for (final n in t.onbekend) {
      final k = n[0].toUpperCase() + n.substring(1);
      onbekend[k] = (onbekend[k] ?? 0) + 1;
    }
    // Verwacht: deze dienst verdelen over de paarden die vandaag meetellen
    final vandaag = telbaar.where((p) => p.teltOp(d.begintOp)).toList();
    paardenSom += vandaag.length;
    for (final p in vandaag) {
      stand[p.eigenaarId]!.verwachtExact += 1 / vandaag.length;
      meegeteld.add(p.id);
    }
  }

  // Ook zonder diensten deze maand: tel paarden die op de laatste dag meetellen
  final laatsteDag = DateTime(maand.year, maand.month + 1, 0);
  for (final p in telbaar) {
    if (meegeteld.contains(p.id) || p.teltOp(laatsteDag)) stand[p.eigenaarId]!.paarden++;
  }

  // Notities: waarom wijkt iemands doel af?
  final eersteDag = DateTime(maand.year, maand.month, 1);
  String dag(DateTime d) => DateFormat('d MMM', 'nl').format(d).replaceAll('.', '');
  for (final p in stand.values) {
    if (p.stalgenoot.teltNietMee && !p.stalgenoot.isBijrijder) p.notities.add('Telt deze maand niet mee (uitzondering)');
  }
  for (final h in telbaar) {
    final p = stand[h.eigenaarId]!;
    final meer = telbaar.where((x) => x.eigenaarId == h.eigenaarId).length > 1;
    final wie = meer ? ' (${h.naam})' : '';
    final vanaf = h.teltMeeVanaf ?? h.opStalSinds;
    if (vanaf != null && vanaf.isAfter(eersteDag) && !vanaf.isAfter(laatsteDag)) {
      p.notities.add('Telt mee vanaf ${dag(vanaf)}$wie, dus een kleiner deel');
    } else if (vanaf != null && vanaf.isAfter(laatsteDag)) {
      p.notities.add('Telt pas mee vanaf ${dag(vanaf)}$wie');
    }
    final weg = h.vertrokkenOp;
    if (weg != null && weg.isAfter(eersteDag) && !weg.isAfter(laatsteDag)) {
      p.notities.add('${h.naam} vertrokken op ${dag(weg)}, dus een kleiner deel');
    }
  }

  final mensen = stand.values.where((p) => p.telt || p.gedaan > 0 || p.notities.isNotEmpty).toList()
    ..sort((a, b) {
      final va = a.telt ? a.gedaan - a.verwacht : 99;
      final vb = b.telt ? b.gedaan - b.verwacht : 99;
      return va != vb ? va.compareTo(vb) : a.stalgenoot.naam.compareTo(b.stalgenoot.naam);
    });
  final gemPaarden = bezet == 0 ? 0.0 : paardenSom / bezet;
  return MaandStand(
    mensen: mensen,
    onbekend: onbekend,
    totaal: totaal,
    bezet: bezet,
    open: open,
    perPaard: gemPaarden == 0 ? 0 : bezet / gemPaarden,
    paardenTotaal: stand.values.where((p) => p.telt).fold<int>(0, (a, p) => a + p.paarden),
  );
}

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

/// Toewijzing van één dienst: (stalgenoot, aandeel) en namen die niet gekoppeld konden worden.
({List<(Stalgenoot, double)> wie, List<String> onbekend}) toewijzing(String? naam, Map<String, Stalgenoot> index) {
  final delen = naamDelen(naam);
  if (delen.isEmpty) return (wie: const [], onbekend: const []);
  final aandeel = 1 / delen.length;
  final wie = <(Stalgenoot, double)>[];
  final onbekend = <String>[];
  for (final d in delen) {
    final s = index[d.toLowerCase()];
    if (s != null) {
      wie.add((s, aandeel));
    } else {
      onbekend.add(d);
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

/// Label op basis van gedaan tegenover verwacht. "Te weinig"/"te veel" pas bij minstens 2 diensten verschil.
Label labelVoor(double gedaan, double verwacht) {
  if (verwacht <= 0) return gedaan > 0 ? Label.boven : Label.gemiddeld;
  final r = gedaan / verwacht;
  final verschil = gedaan - verwacht;
  if (r < 0.5 && verschil <= -2) return Label.teWeinig;
  if (r < 0.9) return Label.onder;
  if (r <= 1.1) return Label.gemiddeld;
  if (r > 1.5 && verschil >= 2) return Label.teVeel;
  return Label.boven;
}

class PersoonStand {
  final Stalgenoot stalgenoot;
  final int paarden;
  double buiten = 0, binnen = 0;
  double verwacht = 0;
  PersoonStand(this.stalgenoot, this.paarden);
  double get gedaan => buiten + binnen;
  bool get telt => paarden > 0 && !stalgenoot.isBijrijder && !stalgenoot.teltNietMee;
  Label get label => labelVoor(gedaan, verwacht);
}

class MaandStand {
  final List<PersoonStand> mensen; // wie meetelt, plus wie zonder paard toch diensten deed
  final Map<String, double> onbekend; // agendanaam -> aantal diensten
  final int totaal, bezet, open;
  final int paardenTotaal;
  MaandStand({required this.mensen, required this.onbekend, required this.totaal, required this.bezet, required this.open, required this.paardenTotaal});

  /// Gemiddeld aantal diensten per paard.
  double get perPaard => paardenTotaal == 0 ? 0 : bezet / paardenTotaal;
}

String getal(double d) => d == d.roundToDouble() ? d.toStringAsFixed(0) : d.toStringAsFixed(1);

/// Rekent de stand uit voor één maand.
MaandStand maandStand(DateTime maand, List<Dienst> diensten, List<Stalgenoot> stalgenoten, List<Paard> paarden) {
  final index = naamIndex(stalgenoten);
  final paardenPer = <String, int>{};
  for (final p in paarden) {
    if (p.eigenaarId != null) paardenPer[p.eigenaarId!] = (paardenPer[p.eigenaarId!] ?? 0) + 1;
  }
  final stand = {for (final s in stalgenoten) s.id: PersoonStand(s, s.isBijrijder ? 0 : (paardenPer[s.id] ?? 0))};
  final onbekend = <String, double>{};
  var totaal = 0, bezet = 0, open = 0;

  for (final d in diensten) {
    if (d.begintOp.year != maand.year || d.begintOp.month != maand.month) continue;
    totaal++;
    if (d.open) {
      open++;
      continue;
    }
    bezet++;
    final t = toewijzing(d.naam, index);
    final aandeel = 1 / (t.wie.length + t.onbekend.length).clamp(1, 99);
    for (final (s, _) in t.wie) {
      final p = stand[s.id]!;
      if (d.soort == 'buiten') {
        p.buiten += aandeel;
      } else {
        p.binnen += aandeel;
      }
    }
    for (final n in t.onbekend) {
      final k = n[0].toUpperCase() + n.substring(1);
      onbekend[k] = (onbekend[k] ?? 0) + aandeel;
    }
  }

  final paardenTotaal = stand.values.where((p) => p.telt).fold<int>(0, (a, p) => a + p.paarden);
  for (final p in stand.values) {
    p.verwacht = p.telt && paardenTotaal > 0 ? bezet * p.paarden / paardenTotaal : 0;
  }
  final mensen = stand.values.where((p) => p.telt || p.gedaan > 0).toList()
    ..sort((a, b) {
      final ra = a.verwacht == 0 ? 9.0 : a.gedaan / a.verwacht;
      final rb = b.verwacht == 0 ? 9.0 : b.gedaan / b.verwacht;
      return ra != rb ? ra.compareTo(rb) : a.stalgenoot.naam.compareTo(b.stalgenoot.naam);
    });
  return MaandStand(mensen: mensen, onbekend: onbekend, totaal: totaal, bezet: bezet, open: open, paardenTotaal: paardenTotaal);
}

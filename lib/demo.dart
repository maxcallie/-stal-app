import 'dart:async';

import 'package:flutter/foundation.dart';

import 'models.dart';

/// Demostand (open de app met ?demo): voorbeeldgegevens in het geheugen,
/// zonder inloggen. Handig om te laten zien en voor de automatische schermafbeeldingen.
final bool isDemo = kIsWeb && Uri.base.queryParameters.containsKey('demo');

class DemoData {
  static var _volgnummer = 100;
  static String nieuwId() => 'demo-${_volgnummer++}';

  static final profiel = Profiel(id: 'demo-ik', naam: 'Max (demo)', agendaNaam: 'Max', agendaKleur: '2', rol: 'admin', goedgekeurd: true);
  static final profielen = <Profiel>[
    profiel,
    Profiel(id: 'demo-p2', naam: 'Sanne de Vries', agendaNaam: 'Sanne', agendaKleur: '6', rol: 'lid', goedgekeurd: true),
    Profiel(id: 'demo-p3', naam: 'Tom Jansen', agendaNaam: 'Tom', agendaKleur: '7', rol: 'lid', goedgekeurd: true),
    Profiel(id: 'demo-p4', naam: 'Lisa Bakker', agendaNaam: 'Lisa', agendaKleur: '3', rol: 'lid', goedgekeurd: true),
  ];

  static final instellingen = Instellingen(stalNaam: 'Stal De Hoeve', woordenBuiten: 'buiten', woordenBinnen: 'binnen', laatsteSync: DateTime.now(), alleenLezen: false);

  static final stallen = ValueNotifier<List<Stal>>([
    for (var i = 0; i < 6; i++) Stal(id: 'demo-s${i + 1}', nummer: i + 1, x: 0, y: 0, breedte: 56, diepte: 70, gang: 1, kant: 'links'),
    for (var i = 0; i < 6; i++) Stal(id: 'demo-s${i + 7}', nummer: i + 7, x: 0, y: 0, breedte: 56, diepte: 70, gang: 1, kant: 'rechts'),
  ]);

  static final elementen = ValueNotifier<List<KaartElement>>([
    KaartElement(id: 'demo-e1', soort: 'schuur', naam: 'Stal', x: 0, y: 0, breedte: 372, diepte: 214, vergrendeld: true),
    KaartElement(id: 'demo-e2', soort: 'gangpad', naam: 'Gangpad', x: 12, y: 86, breedte: 346, diepte: 42),
    KaartElement(id: 'demo-e3', soort: 'ruimte', naam: 'Voerkamer', x: 384, y: 12, breedte: 84, diepte: 70),
    KaartElement(id: 'demo-e4', soort: 'ruimte', naam: 'Zadelkamer', x: 384, y: 132, breedte: 84, diepte: 70),
    KaartElement(id: 'demo-e5', soort: 'weide', naam: 'Weide Noord', x: 0, y: 240, breedte: 220, diepte: 150),
    KaartElement(id: 'demo-e6', soort: 'bak', naam: 'Rijbak', x: 236, y: 240, breedte: 232, diepte: 110),
    KaartElement(id: 'demo-e7', soort: 'paddock', naam: 'Paddock', x: 236, y: 362, breedte: 110, diepte: 90),
    KaartElement(id: 'demo-e8', soort: 'ingang', naam: 'Ingang', x: 380, y: 410, breedte: 64, diepte: 30),
    KaartElement(id: 'demo-e9', soort: 'parkeren', naam: 'Parkeren', x: 0, y: 410, breedte: 156, diepte: 56),
  ]);

  static final paarden = ValueNotifier<List<Paard>>([
    _paard('demo-h1', 'Bella', 'KWPN', 12, 'demo-s1', 'Regendeken 100g', 'Staldeken 200g', '1 schep brok + supplement', '1 schep brok, 3 kg hooi', 'bruin', true, 'Vliegenmasker op bij buitenzetten'),
    _paard('demo-h2', 'Duke', 'Fries', 9, 'demo-s2', 'Regendeken 0g', '', '1 schep brok, 2 kg hooi', '1 schep brok, 3 kg hooi', 'zwart', false, null),
    _paard('demo-h3', 'Luna', 'Welsh pony', 15, 'demo-s3', '', 'Staldeken 100g', '½ schep brok', '½ schep brok, mash', 'schimmel', false, null),
    _paard('demo-h4', 'Storm', 'Haflinger', 7, 'demo-s5', 'Regendeken 50g', '', '2 kg hooi', '1 schep brok, 2 kg hooi', 'vos', true, null),
    _paard('demo-h5', 'Joep', 'Shetlander', 21, 'demo-s7', '', '', 'Alleen hooi', 'Alleen hooi', 'palomino', false, 'Medicijn door het ochtendvoer'),
    _paard('demo-h6', 'Nova', 'KWPN', 6, 'demo-s8', 'Regendeken 200g', 'Staldeken 300g', '1,5 schep brok', '1,5 schep brok, 4 kg hooi', 'donkerbruin', true, null),
    _paard('demo-h7', 'Max', 'Tinker', 14, 'demo-s10', 'Regendeken 0g', '', '1 schep brok', '1 schep brok', 'bont', false, null),
    _paard('demo-h8', 'Fleur', 'NRPS', 10, null, 'Regendeken 100g', 'Staldeken 100g', '1 schep brok, lijnzaad', '1 schep brok, 3 kg hooi', 'appaloosa', true, null),
  ]);

  static Paard _paard(String id, String naam, String ras, int leeftijd, String? stal, String dekO, String dekM, String voerO, String voerA,
          String vacht, bool bles, String? bijz) =>
      Paard(
        vacht: vacht,
        bles: bles,
        bijzonderheden: bijz,
        id: id,
        naam: naam,
        ras: ras,
        leeftijd: leeftijd,
        stalId: stal,
        dekenOchtend: dekO,
        dekenMiddag: dekM,
        voerOchtend: voerO,
        voerAvond: voerA,
        bijgewerktOp: DateTime.now().subtract(const Duration(hours: 20)),
        bijgewerktDoor: 'demo-p2',
        teltMeeVanaf: id == 'demo-h5' ? DateTime(DateTime.now().year, DateTime.now().month, 15) : null,
        opStalSinds: id == 'demo-h5' ? DateTime(DateTime.now().year, DateTime.now().month, 12) : null,
        eigenaarId: const {
          'demo-h1': 'demo-g2',
          'demo-h2': 'demo-g3',
          'demo-h3': 'demo-g3',
          'demo-h4': 'demo-g4',
          'demo-h5': 'demo-g6',
          'demo-h6': 'demo-g1',
          'demo-h7': 'demo-g2',
        }[id],
      );

  static final stalgenoten = ValueNotifier<List<Stalgenoot>>([
    Stalgenoot(id: 'demo-g1', naam: 'Max', rol: 'beheerder', profielId: 'demo-ik'),
    Stalgenoot(id: 'demo-g2', naam: 'Sanne', profielId: 'demo-p2'),
    Stalgenoot(id: 'demo-g3', naam: 'Tom', bijnamen: ['Tommie'], profielId: 'demo-p3'),
    Stalgenoot(id: 'demo-g4', naam: 'Lisa', rol: 'agendabeheerder', profielId: 'demo-p4'),
    Stalgenoot(id: 'demo-g5', naam: 'Eva', rol: 'bijrijder'),
    Stalgenoot(id: 'demo-g6', naam: 'Noor'),
  ]);

  static final bijrijders = ValueNotifier<Map<String, Set<String>>>({
    'demo-h1': {'demo-g5'},
  });

  static final diensten = ValueNotifier<List<Dienst>>(_maakDiensten());
  static List<Dienst> _maakDiensten() {
    final vandaag = DateTime.now();
    final d0 = DateTime(vandaag.year, vandaag.month, vandaag.day);
    final namen = ['Sanne', 'Tom', null, 'Lisa', 'Max', null, 'Sanne en Noor', 'Tom', 'Lisa', null, 'Max', 'Kees', null, 'Tom'];
    final ids = {'Sanne': 'demo-p2', 'Tom': 'demo-p3', 'Lisa': 'demo-p4', 'Max': 'demo-ik'};
    final lijst = <Dienst>[];
    for (var i = 0; i < 7; i++) {
      final dag = d0.add(Duration(days: i - 1));
      for (var j = 0; j < 2; j++) {
        final naam = namen[(i * 2 + j) % namen.length];
        lijst.add(Dienst(
          id: 'demo-d$i$j',
          soort: j == 0 ? 'buiten' : 'binnen',
          titel: j == 0 ? 'Buitenzetten' : 'Binnenzetten',
          begintOp: dag.add(Duration(hours: j == 0 ? 8 : 16, minutes: j == 0 ? 0 : 30)),
          naam: naam,
          profielId: naam == null ? null : ids[naam],
          kleurId: naam == null ? null : {'Sanne': '6', 'Tom': '7', 'Lisa': '3', 'Max': '2'}[naam],
        ));
      }
    }
    return lijst;
  }

  // Omzetten naar database-rijen, zodat wijzigingen net zo werken als in de echte app.
  static Map<String, dynamic> paardMap(Paard p) => {
        'id': p.id,
        'naam': p.naam,
        'ras': p.ras,
        'leeftijd': p.leeftijd,
        'foto_pad': p.fotoPad,
        'deken_ochtend': p.dekenOchtend,
        'deken_middag': p.dekenMiddag,
        'voer_ochtend': p.voerOchtend,
        'voer_avond': p.voerAvond,
        'stal_id': p.stalId,
        'eigenaar_stalgenoot_id': p.eigenaarId,
        'bijgewerkt_door': p.bijgewerktDoor,
        'bijgewerkt_op': p.bijgewerktOp?.toUtc().toIso8601String(),
        'vacht': p.vacht,
        'bles': p.bles,
        'bijzonderheden': p.bijzonderheden,
        'geslacht': p.geslacht,
        'op_stal_sinds': p.opStalSinds?.toIso8601String().substring(0, 10),
        'telt_mee_vanaf': p.teltMeeVanaf?.toIso8601String().substring(0, 10),
        'vertrokken_op': p.vertrokkenOp?.toIso8601String().substring(0, 10),
      };

  static Map<String, dynamic> stalMap(Stal s) =>
      {'id': s.id, 'nummer': s.nummer, 'x': s.x, 'y': s.y, 'breedte': s.breedte, 'diepte': s.diepte, 'vergrendeld': s.vergrendeld, 'gang': s.gang, 'kant': s.kant, 'naam': s.naam};

  /// Vinkjes van de ronde: "moment|paard-id"
  static final vinkjes = ValueNotifier<Set<String>>({'ochtend|demo-h2', 'ochtend|demo-h3'});

  static Map<String, dynamic> elementMap(KaartElement e) => {
        'id': e.id,
        'soort': e.soort,
        'naam': e.naam,
        'x': e.x,
        'y': e.y,
        'breedte': e.breedte,
        'diepte': e.diepte,
        'vergrendeld': e.vergrendeld,
      };

  static void werkPaardBij(String id, Map<String, dynamic> velden) {
    paarden.value = [
      for (final p in paarden.value)
        if (p.id == id)
          Paard.fromMap({...paardMap(p), ...velden, 'bijgewerkt_op': DateTime.now().toUtc().toIso8601String(), 'bijgewerkt_door': profiel.id})
        else
          p
    ]..sort((a, b) => a.naam.compareTo(b.naam));
  }

  static void werkStalBij(String id, Map<String, dynamic> velden) {
    stallen.value = [for (final s in stallen.value) s.id == id ? Stal.fromMap({...stalMap(s), ...velden}) : s]
      ..sort((a, b) => a.nummer.compareTo(b.nummer));
  }

  static void werkElementBij(String id, Map<String, dynamic> velden) {
    elementen.value = [for (final e in elementen.value) e.id == id ? KaartElement.fromMap({...elementMap(e), ...velden}) : e];
  }

  /// Een stream die meteen de huidige waarde geeft en daarna elke wijziging.
  static Stream<T> volg<T>(ValueNotifier<T> bron) => Stream<T>.multi((c) {
        c.add(bron.value);
        void luister() => c.add(bron.value);
        bron.addListener(luister);
        c.onCancel = () => bron.removeListener(luister);
      });

  static List<AgendaLog> agendaLog() {
    final nu = DateTime.now();
    DateTime d(int dag, int uur) => DateTime(nu.year, nu.month, nu.day + dag, uur);
    return [
      AgendaLog(id: 7, tijd: nu.subtract(const Duration(minutes: 12)), soort: 'genomen', dienstSoort: 'buiten', dienstTitel: 'Paarden Buitenzetten', dienstBegin: d(2, 8), nieuw: 'Sanne'),
      AgendaLog(id: 6, tijd: nu.subtract(const Duration(hours: 2)), soort: 'overgenomen', dienstSoort: 'binnen', dienstTitel: 'Paarden Binnenzetten', dienstBegin: d(1, 17), oud: 'Tom', nieuw: 'Lisa'),
      AgendaLog(id: 5, tijd: nu.subtract(const Duration(hours: 3)), soort: 'vrijgegeven', dienstSoort: 'buiten', dienstTitel: 'Paarden Buitenzetten', dienstBegin: d(3, 8), oud: 'Max'),
      AgendaLog(id: 4, tijd: nu.subtract(const Duration(hours: 26)), soort: 'verschoven', dienstSoort: 'binnen', dienstTitel: 'Paarden Binnenzetten', dienstBegin: d(4, 17), oud: d(4, 16).toUtc().toIso8601String(), nieuw: d(4, 17).toUtc().toIso8601String()),
      AgendaLog(id: 3, tijd: nu.subtract(const Duration(hours: 27)), soort: 'nieuw', dienstSoort: 'buiten', dienstTitel: 'Paarden Buitenzetten', dienstBegin: d(20, 8)),
      AgendaLog(id: 2, tijd: nu.subtract(const Duration(hours: 50)), soort: 'verwijderd', dienstSoort: 'binnen', dienstTitel: 'Paarden Binnenzetten', dienstBegin: d(5, 17), oud: 'Tom'),
      AgendaLog(id: 1, tijd: nu.subtract(const Duration(hours: 51)), soort: 'gewijzigd', dienstSoort: 'buiten', dienstTitel: 'Paarden Buitenzetten (vroeg)', dienstBegin: d(6, 7), oud: 'Paarden Buitenzetten', nieuw: 'Paarden Buitenzetten (vroeg)'),
    ];
  }

  static List<Locatie> locaties = [
    Locatie(id: 'demo-l1', naam: 'Stal De Hoeve', slug: 'dehoeve'),
    Locatie(id: 'demo-l2', naam: 'Stal Nero', slug: 'nero', isTest: true),
  ];

  static final Map<String, Set<String>> functiesAan = {
    'demo-l1': {'weidediensten'},
    'demo-l2': {'weidediensten', 'ruilen', 'bak'},
  };

  static final functies = [
    Functie(code: 'weidediensten', naam: 'Weidediensten', omschrijving: 'Buiten- en binnenzetten plannen, met verdeling naar aantal paarden', status: 'klaar'),
    Functie(code: 'verzorging', naam: 'Verzorging', omschrijving: 'Deken en voer per paard', status: 'gepland'),
    Functie(code: 'ruilen', naam: 'Diensten ruilen of overnemen', omschrijving: 'Dienst aanbieden of een verzoek doen om over te nemen', status: 'ontwikkeling'),
    Functie(code: 'staldiensten', naam: 'Staldiensten en taken', omschrijving: 'Uitmesten, hooi, water, met afvinklijst', status: 'ontwikkeling'),
    Functie(code: 'bak', naam: 'Bak reserveren en lessen', omschrijving: 'Bakken boeken zonder dubbele boekingen', status: 'ontwikkeling'),
    Functie(code: 'gezondheid', naam: 'Gezondheidslogboek', omschrijving: 'Hoefsmid, ontworming, vaccinaties', status: 'ontwikkeling'),
    Functie(code: 'voorraad', naam: 'Voorraad', omschrijving: 'Hooi, krachtvoer en stro', status: 'gepland'),
    Functie(code: 'kosten', naam: 'Stalhuur en kosten', omschrijving: 'Wie wat betaalt', status: 'gepland'),
  ];
}

import 'package:flutter/material.dart';

double _d(dynamic v) => v == null ? 0 : (v as num).toDouble();

class Profiel {
  final String id;
  final String naam;
  final String? agendaNaam;
  final String? agendaKleur;
  final String rol;
  final bool goedgekeurd;

  Profiel({required this.id, required this.naam, this.agendaNaam, this.agendaKleur, required this.rol, required this.goedgekeurd});

  /// Platformbeheerder: ziet en beheert alle stallen.
  bool get isPlatform => rol == 'admin' && goedgekeurd;
  /// Beheerder van de gekozen stal (of platformbeheerder).
  bool get isAdmin => isPlatform || Rollen.stalRol == 'beheerder';
  bool get isAgendaBeheer => isAdmin || Rollen.stalRol == 'agendabeheerder';
  bool get isBijrijder => !isAdmin && Rollen.stalRol == 'bijrijder';
  String get voornaam => (agendaNaam?.trim().isNotEmpty ?? false) ? agendaNaam!.trim() : naam.split(' ').first;

  factory Profiel.fromMap(Map<String, dynamic> m) => Profiel(
        id: m['id'],
        naam: m['naam'] ?? '',
        agendaNaam: m['agenda_naam'],
        agendaKleur: m['agenda_kleur'],
        rol: m['rol'] ?? 'lid',
        goedgekeurd: m['goedgekeurd'] ?? false,
      );
}

class Stal {
  final String id;
  final int nummer;
  final double x, y, breedte, diepte;
  final bool vergrendeld;
  final int gang;
  final String kant; // 'links' of 'rechts'
  final String? naam;

  Stal({required this.id, required this.nummer, required this.x, required this.y, required this.breedte, required this.diepte, this.vergrendeld = false, this.gang = 1, this.kant = 'links', this.naam});

  bool get links => kant != 'rechts';
  String get plek => 'Gang $gang · ${links ? 'links' : 'rechts'}';

  /// "Stal 4" of "Stal 4 · Hengstenbox"
  String get label => (naam?.trim().isNotEmpty ?? false) ? 'Stal $nummer · ${naam!.trim()}' : 'Stal $nummer';

  factory Stal.fromMap(Map<String, dynamic> m) => Stal(
        id: m['id'],
        nummer: m['nummer'],
        x: _d(m['x']),
        y: _d(m['y']),
        breedte: _d(m['breedte']),
        diepte: _d(m['diepte']),
        vergrendeld: m['vergrendeld'] ?? false,
        gang: (m['gang'] as num?)?.toInt() ?? 1,
        kant: m['kant'] == 'rechts' ? 'rechts' : 'links',
        naam: m['naam'],
      );
}

class KaartElement {
  final String id;
  final String soort; // weide, paddock, bak, ruimte, gangpad, schuur, ingang, parkeren
  final String? naam;
  final double x, y, breedte, diepte;
  final bool vergrendeld;

  KaartElement({required this.id, required this.soort, this.naam, required this.x, required this.y, required this.breedte, required this.diepte, this.vergrendeld = false});

  factory KaartElement.fromMap(Map<String, dynamic> m) => KaartElement(
        id: m['id'],
        soort: m['soort'],
        naam: m['naam'],
        x: _d(m['x']),
        y: _d(m['y']),
        breedte: _d(m['breedte']),
        diepte: _d(m['diepte']),
        vergrendeld: m['vergrendeld'] ?? false,
      );
}

class Paard {
  final String id;
  final String naam;
  final String? ras;
  final int? leeftijd;
  final String? fotoPad;
  final String? dekenOchtend;
  final String? dekenMiddag;
  final String voerOchtend;
  final String voerAvond;
  final String? stalId;
  /// Stalgenoot die eigenaar (of aanspreekpunt) is van dit paard.
  final String? eigenaarId;
  final String? bijgewerktDoor;
  final DateTime? bijgewerktOp;
  final String vacht;
  final bool bles;
  final String? bijzonderheden;
  final String? geslacht; // ruin of merrie
  /// Wanneer het paard op stal kwam (als we het weten).
  final DateTime? opStalSinds;
  /// Vanaf wanneer de eigenaar voor dit paard meetelt in de diensten (anders: op stal sinds).
  final DateTime? teltMeeVanaf;
  /// Laatste dag niet meer meetellen: vanaf deze datum is het paard weg.
  final DateTime? vertrokkenOp;

  Paard({
    required this.id,
    required this.naam,
    this.ras,
    this.leeftijd,
    this.fotoPad,
    this.dekenOchtend,
    this.dekenMiddag,
    required this.voerOchtend,
    required this.voerAvond,
    this.stalId,
    this.eigenaarId,
    this.bijgewerktDoor,
    this.bijgewerktOp,
    this.vacht = 'bruin',
    this.bles = false,
    this.bijzonderheden,
    this.geslacht,
    this.opStalSinds,
    this.teltMeeVanaf,
    this.vertrokkenOp,
  });

  factory Paard.fromMap(Map<String, dynamic> m) => Paard(
        id: m['id'],
        naam: m['naam'] ?? '',
        ras: m['ras'],
        leeftijd: m['leeftijd'],
        fotoPad: m['foto_pad'],
        dekenOchtend: m['deken_ochtend'],
        dekenMiddag: m['deken_middag'],
        voerOchtend: m['voer_ochtend'] ?? '',
        voerAvond: m['voer_avond'] ?? '',
        stalId: m['stal_id'],
        eigenaarId: m['eigenaar_stalgenoot_id'],
        bijgewerktDoor: m['bijgewerkt_door'],
        bijgewerktOp: m['bijgewerkt_op'] == null ? null : DateTime.parse(m['bijgewerkt_op']).toLocal(),
        vacht: m['vacht'] ?? 'bruin',
        bles: m['bles'] ?? false,
        bijzonderheden: m['bijzonderheden'],
        geslacht: m['geslacht'],
        opStalSinds: _datum(m['op_stal_sinds']),
        teltMeeVanaf: _datum(m['telt_mee_vanaf']),
        vertrokkenOp: _datum(m['vertrokken_op']),
      );

  static DateTime? _datum(dynamic v) => v == null ? null : DateTime.tryParse(v.toString());

  /// Telt dit paard mee op deze dag?
  bool teltOp(DateTime dag) {
    final d = DateTime(dag.year, dag.month, dag.day);
    final vanaf = teltMeeVanaf ?? opStalSinds;
    if (vanaf != null && d.isBefore(vanaf)) return false;
    if (vertrokkenOp != null && !d.isBefore(vertrokkenOp!)) return false;
    return true;
  }

  bool get isVertrokken => vertrokkenOp != null && !DateTime.now().isBefore(vertrokkenOp!);

  String? get geslachtLabel => switch (geslacht) { 'ruin' => 'Ruin', 'merrie' => 'Merrie', _ => null };

  String get initiaal => naam.isEmpty ? '?' : naam.characters.first.toUpperCase();
}

class Dienst {
  final String id;
  final String soort; // buiten of binnen
  final String titel;
  final DateTime begintOp;
  final DateTime? eindigtOp;
  final String? naam;
  final String? profielId;
  final String? kleurId;

  Dienst({required this.id, required this.soort, required this.titel, required this.begintOp, this.eindigtOp, this.naam, this.profielId, this.kleurId});

  bool get open => (naam == null || naam!.trim().isEmpty) && profielId == null;

  factory Dienst.fromMap(Map<String, dynamic> m) => Dienst(
        id: m['id'],
        soort: m['soort'],
        titel: m['titel'] ?? '',
        begintOp: DateTime.parse(m['begint_op']).toLocal(),
        eindigtOp: m['eindigt_op'] == null ? null : DateTime.parse(m['eindigt_op']).toLocal(),
        naam: m['naam'],
        profielId: m['profiel_id'],
        kleurId: m['kleur_id'],
      );
}

class Mededeling {
  final String id;
  final String titel;
  final String bericht;
  final bool vastgepind;
  final String? auteurId;
  final DateTime aangemaaktOp;

  Mededeling({required this.id, required this.titel, required this.bericht, required this.vastgepind, this.auteurId, required this.aangemaaktOp});

  factory Mededeling.fromMap(Map<String, dynamic> m) => Mededeling(
        id: m['id'],
        titel: m['titel'] ?? '',
        bericht: m['bericht'] ?? '',
        vastgepind: m['vastgepind'] ?? false,
        auteurId: m['auteur_id'],
        aangemaaktOp: DateTime.parse(m['aangemaakt_op']).toLocal(),
      );
}

class Instellingen {
  final String stalNaam;
  final String? agendaId;
  final String woordenBuiten;
  final String woordenBinnen;
  final DateTime? laatsteSync;
  final bool alleenLezen;

  /// Looprichting per gang: 'omlaag', 'omhoog' of 'geen'. Standaard omlaag.
  final Map<String, String> looprichting;

  Instellingen({required this.stalNaam, this.agendaId, required this.woordenBuiten, required this.woordenBinnen, this.laatsteSync, this.alleenLezen = true, this.looprichting = const {}});

  String richtingVan(int gang) => looprichting['$gang'] ?? 'omlaag';

  factory Instellingen.fromMap(Map<String, dynamic> m) => Instellingen(
        stalNaam: m['stal_naam'] ?? 'Onze stal',
        agendaId: m['agenda_id'],
        woordenBuiten: m['woorden_buiten'] ?? 'buiten',
        woordenBinnen: m['woorden_binnen'] ?? 'binnen',
        laatsteSync: m['laatste_sync'] == null ? null : DateTime.parse(m['laatste_sync']).toLocal(),
        alleenLezen: m['agenda_alleen_lezen'] != false,
        looprichting: {for (final e in ((m['looprichting'] as Map?) ?? const {}).entries) '${e.key}': '${e.value}'},
      );

  Instellingen metRichting(int gang, String richting) => Instellingen(
        stalNaam: stalNaam,
        agendaId: agendaId,
        woordenBuiten: woordenBuiten,
        woordenBinnen: woordenBinnen,
        laatsteSync: laatsteSync,
        alleenLezen: alleenLezen,
        looprichting: {...looprichting, '$gang': richting},
      );
}

/// De 11 vaste afspraakkleuren van Google Agenda (colorId → naam en kleur).
const googleKleuren = <String, (String, Color)>{
  '1': ('Lavendel', Color(0xFF7986CB)),
  '2': ('Salie', Color(0xFF33B679)),
  '3': ('Druif', Color(0xFF8E24AA)),
  '4': ('Flamingo', Color(0xFFE67C73)),
  '5': ('Banaan', Color(0xFFF6BF26)),
  '6': ('Mandarijn', Color(0xFFF4511E)),
  '7': ('Pauw', Color(0xFF039BE5)),
  '8': ('Grafiet', Color(0xFF616161)),
  '9': ('Bosbes', Color(0xFF3F51B5)),
  '10': ('Basilicum', Color(0xFF0B8043)),
  '11': ('Tomaat', Color(0xFFD50000)),
};

/// Zachte vaste tint per paard, afgeleid van de naam.
Color tintVoor(String naam) {
  const tinten = [
    Color(0xFFCFE8D2), Color(0xFFF6DDB8), Color(0xFFD6E2F2), Color(0xFFE8D9F0), Color(0xFFF3D0C4),
    Color(0xFFD2ECEA), Color(0xFFF6E7B0), Color(0xFFF5D6E3), Color(0xFFDDE3CF),
  ];
  var h = 0;
  for (final c in naam.codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  return tinten[h % tinten.length];
}

/// Vachtkleuren voor de tekening als er geen foto is: (naam, vacht, manen, achtergrond).
const vachtKleuren = <String, (String, Color, Color, Color)>{
  'bruin': ('Bruin', Color(0xFF6B3F24), Color(0xFF3A2216), Color(0xFFE9D9C6)),
  'donkerbruin': ('Donkerbruin', Color(0xFF4A2C1A), Color(0xFF24150C), Color(0xFFE6D6CC)),
  'zwart': ('Zwart', Color(0xFF2A211D), Color(0xFF151110), Color(0xFFDCDAD6)),
  'vos': ('Vos', Color(0xFFA5582B), Color(0xFF6E3415), Color(0xFFF0D9C6)),
  'schimmel': ('Schimmel', Color(0xFFCFC9C2), Color(0xFF9C958E), Color(0xFFE3E1EA)),
  'palomino': ('Palomino', Color(0xFFD9B26F), Color(0xFFF1E6CC), Color(0xFFEFE5CF)),
  'bont': ('Bont', Color(0xFFF1ECE4), Color(0xFF3A2216), Color(0xFFE4E8DC)),
  'appaloosa': ('Appaloosa', Color(0xFFEDE7DE), Color(0xFF5A4636), Color(0xFFE6E2D8)),
};

/// Soort deken, afgeleid uit de vrije tekst ("Regendeken 100g" → licht).
enum DekenSoort { geen, regen, licht, warm }

DekenSoort dekenSoort(String? tekst) {
  final t = (tekst ?? '').trim().toLowerCase();
  if (t.isEmpty || t == 'geen' || t == '-' || t == 'nee' || t.startsWith('geen ')) return DekenSoort.geen;
  final gram = RegExp(r'(\d+)\s*g').firstMatch(t);
  if (gram != null) {
    final g = int.parse(gram.group(1)!);
    if (g <= 50) return DekenSoort.regen;
    if (g <= 150) return DekenSoort.licht;
    return DekenSoort.warm;
  }
  if (t.contains('regen') || t.contains('vlieg')) return DekenSoort.regen;
  if (t.contains('warm') || t.contains('winter') || t.contains('dik')) return DekenSoort.warm;
  return DekenSoort.licht;
}

/// (kleur van het dekentje, tekstkleur) per soort.
const dekenKleuren = <DekenSoort, (Color, Color)>{
  DekenSoort.geen: (Color(0xFFD9D6CE), Color(0xFF6A706A)),
  DekenSoort.regen: (Color(0xFF4FA3B0), Color(0xFF1D6873)),
  DekenSoort.licht: (Color(0xFF5B86D6), Color(0xFF2A55A8)),
  DekenSoort.warm: (Color(0xFF8A6BD1), Color(0xFF563AA0)),
};

/// "Regendeken 100g" → "Regen 100g"
String kortDeken(String? tekst) {
  if (dekenSoort(tekst) == DekenSoort.geen) return 'Geen deken';
  final k = tekst!.replaceAll(RegExp(r'deken', caseSensitive: false), '').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (k.isEmpty) return tekst.trim();
  return k[0].toUpperCase() + k.substring(1);
}

/// Eén regel in het transactielog van de agenda.
class AgendaLog {
  final int id;
  final DateTime tijd;
  final String soort; // nieuw, verwijderd, genomen, vrijgegeven, overgenomen, verschoven, gewijzigd
  final String? dienstSoort, dienstTitel, oud, nieuw;
  final DateTime? dienstBegin;

  AgendaLog({required this.id, required this.tijd, required this.soort, this.dienstSoort, this.dienstTitel, this.dienstBegin, this.oud, this.nieuw});

  factory AgendaLog.fromMap(Map<String, dynamic> m) => AgendaLog(
        id: (m['id'] as num).toInt(),
        tijd: DateTime.parse(m['tijd']).toLocal(),
        soort: m['soort'],
        dienstSoort: m['dienst_soort'],
        dienstTitel: m['dienst_titel'],
        dienstBegin: m['dienst_begin'] == null ? null : DateTime.parse(m['dienst_begin']).toLocal(),
        oud: m['oud'],
        nieuw: m['nieuw'],
      );
}


/// Iemand op stal, met of zonder account in de app.
class Stalgenoot {
  final String id;
  final String naam;
  final List<String> bijnamen;
  final String rol; // stalgenoot, bijrijder, agendabeheerder, beheerder
  final String? email;
  final String? profielId;
  /// Uitzondering: telt (tijdelijk) niet mee voor de weidediensten.
  final bool teltNietMee;

  Stalgenoot({required this.id, required this.naam, this.bijnamen = const [], this.rol = 'stalgenoot', this.email, this.profielId, this.teltNietMee = false});

  bool get isBijrijder => rol == 'bijrijder';

  String get rolLabel => switch (rol) {
        'bijrijder' => 'Bijrijder',
        'agendabeheerder' => 'Agendabeheerder',
        'beheerder' => 'Beheerder',
        _ => 'Stalgenoot',
      };

  factory Stalgenoot.fromMap(Map<String, dynamic> m) => Stalgenoot(
        id: m['id'],
        naam: m['naam'] ?? '',
        bijnamen: [for (final b in (m['bijnamen'] as List? ?? const [])) b.toString()],
        rol: m['rol'] ?? 'stalgenoot',
        email: m['email'],
        profielId: m['profiel_id'],
        teltNietMee: m['telt_niet_mee'] == true,
      );

  Map<String, dynamic> toMap() => {
        'naam': naam.trim(),
        'bijnamen': bijnamen,
        'rol': rol,
        'email': (email?.trim().isEmpty ?? true) ? null : email!.trim(),
      };
}


/// Rol van de ingelogde gebruiker in de gekozen stal.
class Rollen {
  static String? stalRol;
}

/// Een stal op het platform, bereikbaar op stalplan.nl/<slug>.
class Locatie {
  final String id;
  final String naam;
  final String slug;
  final bool isTest;
  Locatie({required this.id, required this.naam, required this.slug, this.isTest = false});

  factory Locatie.fromMap(Map<String, dynamic> m) =>
      Locatie(id: m['id'], naam: m['naam'] ?? '', slug: m['slug'] ?? '', isTest: m['is_test'] == true);
}

/// Een functie die per stal aan of uit kan.
class Functie {
  final String code;
  final String naam;
  final String? omschrijving;
  final String status; // klaar, ontwikkeling, gepland
  Functie({required this.code, required this.naam, this.omschrijving, required this.status});

  factory Functie.fromMap(Map<String, dynamic> m) =>
      Functie(code: m['code'], naam: m['naam'] ?? m['code'], omschrijving: m['omschrijving'], status: m['status'] ?? 'gepland');

  String get statusLabel => switch (status) { 'klaar' => 'Klaar', 'ontwikkeling' => 'In ontwikkeling', _ => 'Gepland' };
}

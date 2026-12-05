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

  bool get isAdmin => rol == 'admin' && goedgekeurd;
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

  Stal({required this.id, required this.nummer, required this.x, required this.y, required this.breedte, required this.diepte, this.vergrendeld = false});

  factory Stal.fromMap(Map<String, dynamic> m) => Stal(
        id: m['id'],
        nummer: m['nummer'],
        x: _d(m['x']),
        y: _d(m['y']),
        breedte: _d(m['breedte']),
        diepte: _d(m['diepte']),
        vergrendeld: m['vergrendeld'] ?? false,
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
  final String? eigenaarId;
  final String? bijgewerktDoor;
  final DateTime? bijgewerktOp;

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
        eigenaarId: m['eigenaar_id'],
        bijgewerktDoor: m['bijgewerkt_door'],
        bijgewerktOp: m['bijgewerkt_op'] == null ? null : DateTime.parse(m['bijgewerkt_op']).toLocal(),
      );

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

  Instellingen({required this.stalNaam, this.agendaId, required this.woordenBuiten, required this.woordenBinnen, this.laatsteSync});

  factory Instellingen.fromMap(Map<String, dynamic> m) => Instellingen(
        stalNaam: m['stal_naam'] ?? 'Onze stal',
        agendaId: m['agenda_id'],
        woordenBuiten: m['woorden_buiten'] ?? 'buiten',
        woordenBinnen: m['woorden_binnen'] ?? 'binnen',
        laatsteSync: m['laatste_sync'] == null ? null : DateTime.parse(m['laatste_sync']).toLocal(),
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

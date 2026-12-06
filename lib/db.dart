import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'demo.dart';
import 'models.dart';

SupabaseClient get sb => Supabase.instance.client;

/// Alle toegang tot de database op één plek.
class Db {
  static final profiel = ValueNotifier<Profiel?>(null);
  static final instellingen = ValueNotifier<Instellingen?>(null);

  // ---------- Stal (locatie) ----------
  /// De stal waar je nu in werkt; alles hieronder is per stal.
  static Locatie? locatie;
  static String get locatieId => locatie!.id;
  /// Stallen waar je bij hoort (de platformbeheerder: alle stallen).
  static List<Locatie> mijnLocaties = const [];
  /// Functies die in deze stal aan staan.
  static Set<String> functies = const {};
  static bool heeft(String functie) => functies.contains(functie);
  static bool get isPlatform => profiel.value?.isPlatform ?? false;

  /// Alle functies uit de catalogus (voor de platformpagina).
  static Future<List<Functie>> alleFuncties() async {
    if (isDemo) return DemoData.functies;
    final data = await sb.from('functies').select().order('volgorde');
    return data.map(Functie.fromMap).toList();
  }

  /// Laadt je stallen en kiest de stal uit het adres (stalplan.nl/<slug>).
  /// Geeft null als er (nog) geen keuze te maken is.
  static Future<Locatie?> laadLocaties(String? slug) async {
    if (isDemo) {
      mijnLocaties = DemoData.locaties;
    } else if (isPlatform) {
      final data = await sb.from('locaties').select().order('naam');
      mijnLocaties = data.map(Locatie.fromMap).toList();
    } else {
      final uid = sb.auth.currentUser!.id;
      final data = await sb.from('stalgenoten').select('rol, locaties(*)').eq('profiel_id', uid);
      mijnLocaties = [
        for (final r in data)
          if (r['locaties'] != null) Locatie.fromMap(r['locaties'] as Map<String, dynamic>)
      ]..sort((a, b) => a.naam.compareTo(b.naam));
    }
    Locatie? gekozen = mijnLocaties.where((l) => l.slug == slug).firstOrNull;
    if (gekozen == null && mijnLocaties.length == 1 && !isPlatform) gekozen = mijnLocaties.first;
    if (gekozen != null) await kiesLocatie(gekozen);
    return gekozen;
  }

  static Future<void> kiesLocatie(Locatie l) async {
    locatie = l;
    if (isDemo) {
      functies = DemoData.functiesAan[l.id] ?? const {};
      Rollen.stalRol = 'beheerder';
    } else {
      final f = await sb.from('locatie_functies').select('functie_code').eq('locatie_id', l.id);
      functies = {for (final r in f) r['functie_code'] as String};
      final uid = sb.auth.currentUser!.id;
      final mij = await sb.from('stalgenoten').select('rol').eq('locatie_id', l.id).eq('profiel_id', uid).maybeSingle();
      Rollen.stalRol = mij?['rol'] as String?;
    }
    resetLive();
    await laadInstellingen();
  }

  // ---------- Platform (alleen platformbeheerder) ----------
  static Future<Locatie> nieuweLocatie(String naam, String slug, bool test) async {
    if (isDemo) {
      final l = Locatie(id: DemoData.nieuwId(), naam: naam, slug: slug, isTest: test);
      DemoData.locaties = [...DemoData.locaties, l];
      DemoData.functiesAan[l.id] = {'weidediensten'};
      return l;
    }
    final r = await sb.from('locaties').insert({'naam': naam, 'slug': slug, 'is_test': test}).select().single();
    final l = Locatie.fromMap(r);
    await sb.from('instellingen').insert({'locatie_id': l.id, 'stal_naam': naam});
    await sb.from('locatie_functies').insert({'locatie_id': l.id, 'functie_code': 'weidediensten'});
    return l;
  }

  static Future<void> werkLocatieBij(String id, Map<String, dynamic> velden) async {
    if (isDemo) {
      DemoData.locaties = [
        for (final l in DemoData.locaties)
          l.id == id ? Locatie.fromMap({'id': l.id, 'naam': l.naam, 'slug': l.slug, 'is_test': l.isTest, ...velden}) : l
      ];
      return;
    }
    await sb.from('locaties').update(velden).eq('id', id);
    if (velden.containsKey('naam')) await sb.from('instellingen').update({'stal_naam': velden['naam']}).eq('locatie_id', id);
  }

  static Future<Set<String>> functiesVan(String locatieId) async {
    if (isDemo) return {...?DemoData.functiesAan[locatieId]};
    final f = await sb.from('locatie_functies').select('functie_code').eq('locatie_id', locatieId);
    return {for (final r in f) r['functie_code'] as String};
  }

  static Future<void> zetFunctie(String locatieId, String code, bool aan) async {
    if (isDemo) {
      final set = {...?DemoData.functiesAan[locatieId]};
      aan ? set.add(code) : set.remove(code);
      DemoData.functiesAan[locatieId] = set;
    } else if (aan) {
      await sb.from('locatie_functies').upsert({'locatie_id': locatieId, 'functie_code': code});
    } else {
      await sb.from('locatie_functies').delete().eq('locatie_id', locatieId).eq('functie_code', code);
    }
    if (locatie?.id == locatieId) {
      final f = {...functies};
      aan ? f.add(code) : f.remove(code);
      functies = f;
    }
  }

  // ---------- Profiel ----------
  static Future<Profiel?> laadProfiel() async {
    final uid = sb.auth.currentUser?.id;
    if (uid == null) {
      profiel.value = null;
      return null;
    }
    final data = await sb.from('profielen').select().eq('id', uid).maybeSingle();
    profiel.value = data == null ? null : Profiel.fromMap(data);
    return profiel.value;
  }

  static Future<List<Profiel>> profielen() async {
    if (isDemo) return DemoData.profielen;
    final data = await sb.from('profielen').select().order('naam');
    return data.map(Profiel.fromMap).toList();
  }

  static Future<void> werkProfielBij(String id, Map<String, dynamic> velden) async {
    if (isDemo) return;
    await sb.from('profielen').update(velden).eq('id', id);
    if (id == profiel.value?.id) await laadProfiel();
  }

  // ---------- Instellingen ----------
  static Future<Instellingen?> laadInstellingen() async {
    if (isDemo) return instellingen.value = DemoData.instellingen;
    final data = await sb.from('instellingen').select().eq('locatie_id', locatieId).maybeSingle();
    instellingen.value = data == null ? null : Instellingen.fromMap(data);
    return instellingen.value;
  }

  /// Transactielog van de agenda (alleen beheerders), nieuwste eerst.
  static Future<List<AgendaLog>> agendaLog({int limiet = 500}) async {
    if (isDemo) return DemoData.agendaLog();
    final data = await sb.from('agenda_log').select().eq('locatie_id', locatieId).order('tijd', ascending: false).order('id', ascending: false).limit(limiet);
    return [for (final m in data) AgendaLog.fromMap(m)];
  }

  /// Geheim iCal-adres: alleen beheerders kunnen het lezen en wijzigen.
  static Future<String?> laadIcal() async {
    if (isDemo) return null;
    final data = await sb.from('agenda_geheim').select('ical_url').eq('locatie_id', locatieId).maybeSingle();
    return data?['ical_url'] as String?;
  }

  static Future<void> bewaarIcal(String? url) async {
    if (isDemo) return;
    await sb.from('agenda_geheim').upsert({'locatie_id': locatieId, 'ical_url': url, 'bijgewerkt_op': DateTime.now().toUtc().toIso8601String()});
  }

  /// Looprichting van een gang op het stalbord: 'omlaag', 'omhoog' of 'geen'.
  static Future<void> zetLooprichting(int gang, String richting) async {
    final nu = instellingen.value;
    if (nu == null) return;
    final nieuw = nu.metRichting(gang, richting);
    instellingen.value = nieuw;
    if (isDemo) return;
    await sb.from('instellingen').update({'looprichting': nieuw.looprichting}).eq('locatie_id', locatieId);
  }

  static Future<void> bewaarInstellingen(Map<String, dynamic> velden) async {
    if (isDemo) return;
    await sb.from('instellingen').update(velden).eq('locatie_id', locatieId);
    await laadInstellingen();
  }

  // ---------- Live lijsten ----------
  // Elke lijst heeft één realtime-verbinding die alle schermen delen.
  static final _paarden = Live<List<Paard>>(() => isDemo ? DemoData.volg(DemoData.paarden) : sb
      .from('paarden')
      .stream(primaryKey: ['id'])
      .eq('locatie_id', locatieId)
      .order('naam', ascending: true)
      .map((rijen) => rijen.map(Paard.fromMap).toList()));

  static final _stallen = Live<List<Stal>>(() => isDemo ? DemoData.volg(DemoData.stallen) : sb
      .from('stallen')
      .stream(primaryKey: ['id'])
      .eq('locatie_id', locatieId)
      .order('nummer', ascending: true)
      .map((rijen) => rijen.map(Stal.fromMap).toList()..sort((a, b) => a.nummer.compareTo(b.nummer))));

  static final _diensten = Live<List<Dienst>>(() => isDemo ? DemoData.volg(DemoData.diensten) : sb
      .from('diensten')
      .stream(primaryKey: ['id'])
      .eq('locatie_id', locatieId)
      .order('begint_op', ascending: true)
      .map((rijen) => rijen.map(Dienst.fromMap).toList()));

  static final _stalgenoten = Live<List<Stalgenoot>>(() => isDemo ? DemoData.volg(DemoData.stalgenoten) : sb
      .from('stalgenoten')
      .stream(primaryKey: ['id'])
      .eq('locatie_id', locatieId)
      .map((rijen) => rijen.map(Stalgenoot.fromMap).toList()..sort((a, b) => a.naam.toLowerCase().compareTo(b.naam.toLowerCase()))));

  /// paard-id → stalgenoten die bijrijder zijn van dat paard
  static final _bijrijders = Live<Map<String, Set<String>>>(() => isDemo ? DemoData.volg(DemoData.bijrijders) : sb
      .from('paard_bijrijders')
      .stream(primaryKey: ['paard_id', 'stalgenoot_id'])
      .map((rijen) {
        final m = <String, Set<String>>{};
        for (final r in rijen) {
          m.putIfAbsent(r['paard_id'] as String, () => <String>{}).add(r['stalgenoot_id'] as String);
        }
        return m;
      }));

  static Stream<Map<String, Set<String>>> bijrijders() => _bijrijders.stream;
  static Stream<List<Stalgenoot>> stalgenoten() => _stalgenoten.stream;

  /// Beheerders mogen elk paard aanpassen; de eigenaar en bijrijders alleen hun eigen paard.
  static bool magPaardBewerken(Paard p, Map<String, Set<String>> bijrijders, List<Stalgenoot> stalgenoten) {
    final ik = profiel.value;
    if (ik == null) return false;
    if (ik.isAdmin) return true;
    final mij = stalgenoten.where((s) => s.profielId == ik.id).map((s) => s.id).toSet();
    return mij.contains(p.eigenaarId) || (bijrijders[p.id]?.any(mij.contains) ?? false);
  }

  static Future<void> zetEigenaar(String paardId, String? stalgenootId) async {
    if (isDemo) {
      DemoData.werkPaardBij(paardId, {'eigenaar_stalgenoot_id': stalgenootId});
      return;
    }
    await sb.from('paarden').update({'eigenaar_stalgenoot_id': stalgenootId}).eq('id', paardId);
  }

  static Future<void> zetBijrijders(String paardId, Set<String> stalgenootIds) async {
    if (isDemo) {
      DemoData.bijrijders.value = {...DemoData.bijrijders.value, paardId: {...stalgenootIds}};
      return;
    }
    await sb.from('paard_bijrijders').delete().eq('paard_id', paardId);
    if (stalgenootIds.isNotEmpty) {
      await sb.from('paard_bijrijders').insert([for (final id in stalgenootIds) {'paard_id': paardId, 'stalgenoot_id': id}]);
    }
  }

  /// Stalgenoot opslaan; geeft het id terug.
  static Future<String> bewaarStalgenoot(String? id, Map<String, dynamic> velden) async {
    if (isDemo) {
      final lijst = [...DemoData.stalgenoten.value];
      final nieuwId = id ?? DemoData.nieuwId();
      final oud = lijst.where((s) => s.id == id).firstOrNull;
      final s = Stalgenoot.fromMap({'id': nieuwId, 'profiel_id': oud?.profielId, ...velden});
      if (oud == null) {
        lijst.add(s);
      } else {
        lijst[lijst.indexOf(oud)] = s;
      }
      DemoData.stalgenoten.value = lijst;
      return nieuwId;
    }
    if (id == null) {
      final r = await sb.from('stalgenoten').insert({...velden, 'locatie_id': locatieId}).select('id').single();
      return r['id'] as String;
    }
    await sb.from('stalgenoten').update(velden).eq('id', id);
    return id;
  }

  static Future<void> verwijderStalgenoot(String id) async {
    if (isDemo) {
      DemoData.stalgenoten.value = [for (final s in DemoData.stalgenoten.value) if (s.id != id) s];
      return;
    }
    await sb.from('stalgenoten').delete().eq('id', id);
  }

  /// Koppelt een account aan een stalgenoot; het account wordt dan goedgekeurd en krijgt de rol.
  static Future<void> koppelStalgenoot(String stalgenootId, String profielId) async {
    if (isDemo) {
      DemoData.stalgenoten.value = [
        for (final s in DemoData.stalgenoten.value)
          if (s.id == stalgenootId)
            Stalgenoot(id: s.id, naam: s.naam, bijnamen: s.bijnamen, rol: s.rol, email: s.email, profielId: profielId, teltNietMee: s.teltNietMee)
          else if (s.profielId == profielId)
            Stalgenoot(id: s.id, naam: s.naam, bijnamen: s.bijnamen, rol: s.rol, email: s.email, teltNietMee: s.teltNietMee)
          else
            s
      ];
      return;
    }
    await sb.rpc('koppel_stalgenoot', params: {'p_stalgenoot': stalgenootId, 'p_profiel': profielId});
  }

  static Stream<List<Paard>> paarden() => _paarden.stream;
  static Stream<List<Stal>> stallen() => _stallen.stream;
  static Stream<List<Dienst>> diensten() => _diensten.stream;

  /// Na uitloggen: verbindingen opnieuw opbouwen bij de volgende gebruiker.
  static void resetLive() {
    for (final l in <Live<Object>>[_paarden, _stallen, _diensten, _stalgenoten, _bijrijders]) {
      l.reset();
    }
  }

  // ---------- Paarden ----------
  static Future<String> bewaarPaard(String? id, Map<String, dynamic> velden) async {
    if (isDemo) {
      if (id == null) {
        final nieuw = Paard.fromMap({'id': DemoData.nieuwId(), 'voer_ochtend': '', 'voer_avond': '', ...velden});
        DemoData.paarden.value = [...DemoData.paarden.value, nieuw]..sort((a, b) => a.naam.compareTo(b.naam));
        return nieuw.id;
      }
      DemoData.werkPaardBij(id, velden);
      return id;
    }
    if (id == null) {
      final rij = await sb
          .from('paarden')
          .insert({...velden, 'locatie_id': locatieId})
          .select('id')
          .single();
      return rij['id'] as String;
    }
    await sb.from('paarden').update(velden).eq('id', id);
    return id;
  }

  static Future<void> verwijderPaard(Paard p) async {
    if (isDemo) {
      DemoData.paarden.value = [for (final x in DemoData.paarden.value) if (x.id != p.id) x];
      return;
    }
    if (p.fotoPad != null) {
      await sb.storage.from('paardenfotos').remove([p.fotoPad!]);
    }
    await sb.from('paarden').delete().eq('id', p.id);
  }

  static Future<void> zetPaardInStal(String paardId, String? stalId) async {
    if (isDemo) {
      // Een stal heeft één paard: een eventueel ander paard verhuist eruit
      for (final p in DemoData.paarden.value) {
        if (stalId != null && p.stalId == stalId && p.id != paardId) DemoData.werkPaardBij(p.id, {'stal_id': null});
      }
      DemoData.werkPaardBij(paardId, {'stal_id': stalId});
      return;
    }
    await sb.from('paarden').update({'stal_id': stalId}).eq('id', paardId);
  }

  // ---------- Foto's ----------
  static final _fotoCache = <String, String>{};

  static Future<String?> fotoUrl(String? pad) async {
    if (pad == null || isDemo) return null;
    final bekend = _fotoCache[pad];
    if (bekend != null) return bekend;
    final url = await sb.storage.from('paardenfotos').createSignedUrl(pad, 60 * 60 * 6);
    _fotoCache[pad] = url;
    return url;
  }

  static Future<String> uploadFoto(String paardId, Uint8List bytes, String extensie) async {
    if (isDemo) throw Exception('Foto\'s uploaden kan niet in de demo');
    final ext = extensie.toLowerCase().replaceAll('jpeg', 'jpg');
    final pad = '$paardId/${DateTime.now().millisecondsSinceEpoch}.$ext';
    await sb.storage.from('paardenfotos').uploadBinary(
          pad,
          bytes,
          fileOptions: FileOptions(contentType: ext == 'png' ? 'image/png' : 'image/jpeg', upsert: true),
        );
    return pad;
  }

  // ---------- Plattegrond ----------
  static Future<String> nieuweStal(int nummer, {int gang = 1, String kant = 'links'}) async {
    const x = 0.0, y = 0.0, breedte = 56.0, diepte = 70.0;
    if (isDemo) {
      final s = Stal(id: DemoData.nieuwId(), nummer: nummer, x: x, y: y, breedte: breedte, diepte: diepte, gang: gang, kant: kant);
      DemoData.stallen.value = [...DemoData.stallen.value, s]..sort((a, b) => a.nummer.compareTo(b.nummer));
      return s.id;
    }
    final res = await sb
        .from('stallen')
        .insert({'locatie_id': locatieId, 'nummer': nummer, 'x': x, 'y': y, 'breedte': breedte, 'diepte': diepte, 'gang': gang, 'kant': kant})
        .select('id')
        .single();
    return res['id'] as String;
  }

  static Future<void> verwijderStal(String id) async {
    if (isDemo) {
      for (final p in DemoData.paarden.value) {
        if (p.stalId == id) DemoData.werkPaardBij(p.id, {'stal_id': null});
      }
      DemoData.stallen.value = [for (final s in DemoData.stallen.value) if (s.id != id) s];
      return;
    }
    await sb.from('stallen').delete().eq('id', id);
  }

  static Future<void> werkStalBij(String id, Map<String, dynamic> velden) async {
    if (isDemo) return DemoData.werkStalBij(id, velden);
    await sb.from('stallen').update(velden).eq('id', id);
  }

  static Future<Map<String, dynamic>> agenda(String actie, {String? dienstId, bool forceer = false}) async {
    if (isDemo) {
      if (actie == 'aanmelden' || actie == 'afmelden') {
        final ik = DemoData.profiel;
        DemoData.diensten.value = [
          for (final d in DemoData.diensten.value)
            if (d.id == dienstId)
              Dienst(
                id: d.id,
                soort: d.soort,
                titel: d.titel,
                begintOp: d.begintOp,
                naam: actie == 'aanmelden' ? ik.voornaam : null,
                profielId: actie == 'aanmelden' ? ik.id : null,
                kleurId: actie == 'aanmelden' ? ik.agendaKleur : null,
              )
            else
              d
        ];
      }
      return {'aantal': DemoData.diensten.value.length};
    }
    try {
      final res = await sb.functions.invoke('agenda', body: {
        'actie': actie,
        if (locatie != null && actie != 'verwijder_account') 'locatie_id': locatieId,
        if (dienstId != null) 'dienst_id': dienstId,
        if (forceer) 'forceer': true,
      });
      final data = res.data;
      if (actie == 'sync') await laadInstellingen();
      return data is Map<String, dynamic> ? data : <String, dynamic>{};
    } on FunctionException catch (e) {
      final details = e.details;
      final melding = details is Map && details['fout'] != null ? details['fout'].toString() : 'Agenda niet bereikbaar (${e.status})';
      throw AgendaFout(melding);
    }
  }
}

class AgendaFout implements Exception {
  final String melding;
  AgendaFout(this.melding);
  @override
  String toString() => melding;
}

/// Een gedeelde live-lijst: één bron, veel luisteraars, en nieuwe luisteraars
/// krijgen meteen de laatst bekende waarde.
class Live<T> {
  Live(this._maak);
  final Stream<T> Function() _maak;
  final _uit = StreamController<T>.broadcast();
  StreamSubscription<T>? _bron;
  T? _laatst;

  late final Stream<T> stream = Stream<T>.multi((c) {
    _bron ??= _maak().listen((v) {
      _laatst = v;
      _uit.add(v);
    }, onError: _uit.addError);
    final l = _laatst;
    if (l != null) c.add(l);
    final sub = _uit.stream.listen(c.add, onError: c.addError);
    c.onCancel = sub.cancel;
  });

  void reset() {
    _bron?.cancel();
    _bron = null;
    _laatst = null;
  }
}


/// Rol van de ingelogde gebruiker in de gekozen stal (gezet door Db.kiesLocatie).

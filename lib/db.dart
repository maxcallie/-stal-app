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
    final data = await sb.from('instellingen').select().eq('id', 1).maybeSingle();
    instellingen.value = data == null ? null : Instellingen.fromMap(data);
    return instellingen.value;
  }

  /// Transactielog van de agenda (alleen beheerders), nieuwste eerst.
  static Future<List<AgendaLog>> agendaLog({int limiet = 500}) async {
    if (isDemo) return DemoData.agendaLog();
    final data = await sb.from('agenda_log').select().order('tijd', ascending: false).order('id', ascending: false).limit(limiet);
    return [for (final m in data) AgendaLog.fromMap(m)];
  }

  /// Geheim iCal-adres: alleen beheerders kunnen het lezen en wijzigen.
  static Future<String?> laadIcal() async {
    if (isDemo) return null;
    final data = await sb.from('agenda_geheim').select('ical_url').eq('id', 1).maybeSingle();
    return data?['ical_url'] as String?;
  }

  static Future<void> bewaarIcal(String? url) async {
    if (isDemo) return;
    await sb.from('agenda_geheim').upsert({'id': 1, 'ical_url': url, 'bijgewerkt_op': DateTime.now().toUtc().toIso8601String()});
  }

  static Future<void> bewaarInstellingen(Map<String, dynamic> velden) async {
    if (isDemo) return;
    await sb.from('instellingen').update(velden).eq('id', 1);
    await laadInstellingen();
  }

  // ---------- Live lijsten ----------
  // Elke lijst heeft één realtime-verbinding die alle schermen delen.
  static final _paarden = Live<List<Paard>>(() => isDemo ? DemoData.volg(DemoData.paarden) : sb
      .from('paarden')
      .stream(primaryKey: ['id'])
      .order('naam', ascending: true)
      .map((rijen) => rijen.map(Paard.fromMap).toList()));

  static final _stallen = Live<List<Stal>>(() => isDemo ? DemoData.volg(DemoData.stallen) : sb
      .from('stallen')
      .stream(primaryKey: ['id'])
      .order('nummer', ascending: true)
      .map((rijen) => rijen.map(Stal.fromMap).toList()..sort((a, b) => a.nummer.compareTo(b.nummer))));

  static final _diensten = Live<List<Dienst>>(() => isDemo ? DemoData.volg(DemoData.diensten) : sb
      .from('diensten')
      .stream(primaryKey: ['id'])
      .order('begint_op', ascending: true)
      .map((rijen) => rijen.map(Dienst.fromMap).toList()));

  static final _stalgenoten = Live<List<Stalgenoot>>(() => isDemo ? DemoData.volg(DemoData.stalgenoten) : sb
      .from('stalgenoten')
      .stream(primaryKey: ['id'])
      .map((rijen) => rijen.map(Stalgenoot.fromMap).toList()..sort((a, b) => a.naam.toLowerCase().compareTo(b.naam.toLowerCase()))));

  static final _elementen = Live<List<KaartElement>>(() => isDemo ? DemoData.volg(DemoData.elementen) : sb
      .from('kaart_elementen')
      .stream(primaryKey: ['id'])
      .order('aangemaakt_op', ascending: true)
      .map((rijen) => rijen.map(KaartElement.fromMap).toList()));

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

  /// Vinkjes van vandaag, als "moment|paard-id" (bijv. "ochtend|abc…")
  static String get vandaag {
    final n = DateTime.now();
    return '${n.year.toString().padLeft(4, '0')}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  static final _vinkjes = Live<Set<String>>(() => isDemo
      ? DemoData.volg(DemoData.vinkjes)
      : sb
          .from('ronde_vinkjes')
          .stream(primaryKey: ['datum', 'moment', 'paard_id'])
          .eq('datum', vandaag)
          .map((rijen) => {for (final r in rijen) '${r['moment']}|${r['paard_id']}'}));

  static Stream<Set<String>> vinkjes() => _vinkjes.stream;

  static Future<void> zetVinkje(String paardId, String moment, bool aan) async {
    if (isDemo) {
      final v = {...DemoData.vinkjes.value};
      aan ? v.add('$moment|$paardId') : v.remove('$moment|$paardId');
      DemoData.vinkjes.value = v;
      return;
    }
    if (aan) {
      await sb.from('ronde_vinkjes').upsert({'datum': vandaag, 'moment': moment, 'paard_id': paardId});
    } else {
      await sb.from('ronde_vinkjes').delete().eq('datum', vandaag).eq('moment', moment).eq('paard_id', paardId);
    }
  }



  static Stream<List<KaartElement>> elementen() => _elementen.stream;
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
      final r = await sb.from('stalgenoten').insert(velden).select('id').single();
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
    for (final l in <Live<Object>>[_paarden, _stallen, _diensten, _stalgenoten, _elementen, _bijrijders, _vinkjes]) {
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
          .insert(velden)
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
  static Future<void> verplaatsStal(String id, double x, double y) async {
    await sb.from('stallen').update({'x': x, 'y': y}).eq('id', id);
  }

  static Future<String> nieuweStal(int nummer, {int gang = 1, String kant = 'links'}) async {
    const x = 0.0, y = 0.0, breedte = 56.0, diepte = 70.0;
    if (isDemo) {
      final s = Stal(id: DemoData.nieuwId(), nummer: nummer, x: x, y: y, breedte: breedte, diepte: diepte, gang: gang, kant: kant);
      DemoData.stallen.value = [...DemoData.stallen.value, s]..sort((a, b) => a.nummer.compareTo(b.nummer));
      return s.id;
    }
    final res = await sb
        .from('stallen')
        .insert({'nummer': nummer, 'x': x, 'y': y, 'breedte': breedte, 'diepte': diepte, 'gang': gang, 'kant': kant})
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

  static Future<String> nieuwElement(String soort, String? naam, double x, double y, double breedte, double diepte) async {
    if (isDemo) {
      final e = KaartElement(id: DemoData.nieuwId(), soort: soort, naam: naam, x: x, y: y, breedte: breedte, diepte: diepte);
      DemoData.elementen.value = [...DemoData.elementen.value, e];
      return e.id;
    }
    final rij = await sb
        .from('kaart_elementen')
        .insert({'soort': soort, 'naam': naam, 'x': x, 'y': y, 'breedte': breedte, 'diepte': diepte})
        .select('id')
        .single();
    return rij['id'] as String;
  }

  static Future<void> werkElementBij(String id, Map<String, dynamic> velden) async {
    if (isDemo) return DemoData.werkElementBij(id, velden);
    await sb.from('kaart_elementen').update(velden).eq('id', id);
  }

  static Future<void> verwijderElement(String id) async {
    if (isDemo) {
      DemoData.elementen.value = [for (final e in DemoData.elementen.value) if (e.id != id) e];
      return;
    }
    await sb.from('kaart_elementen').delete().eq('id', id);
  }

  /// Hele plattegrond leeg, behalve verankerde onderdelen. Paarden blijven bestaan (zonder stal), tenzij [ookPaarden].
  static Future<void> kaartLeegmaken({bool ookPaarden = false}) async {
    if (isDemo) {
      DemoData.stallen.value = [for (final s in DemoData.stallen.value) if (s.vergrendeld) s];
      DemoData.elementen.value = [for (final e in DemoData.elementen.value) if (e.vergrendeld) e];
      if (ookPaarden) DemoData.paarden.value = [];
      return;
    }
    const geen = '00000000-0000-0000-0000-000000000000';
    if (ookPaarden) {
      final rijen = await sb.from('paarden').select('foto_pad');
      final fotos = [for (final r in rijen) if (r['foto_pad'] != null) r['foto_pad'] as String];
      if (fotos.isNotEmpty) await sb.storage.from('paardenfotos').remove(fotos);
      await sb.from('paarden').delete().neq('id', geen);
    }
    // Verankerde onderdelen blijven staan
    await sb.from('stallen').delete().eq('vergrendeld', false);
    await sb.from('kaart_elementen').delete().eq('vergrendeld', false);
  }

  // ---------- Google Agenda (via Edge Function) ----------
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

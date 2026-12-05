import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
    final data = await sb.from('profielen').select().order('naam');
    return data.map(Profiel.fromMap).toList();
  }

  static Future<void> werkProfielBij(String id, Map<String, dynamic> velden) async {
    await sb.from('profielen').update(velden).eq('id', id);
    if (id == profiel.value?.id) await laadProfiel();
  }

  // ---------- Instellingen ----------
  static Future<Instellingen?> laadInstellingen() async {
    final data = await sb.from('instellingen').select().eq('id', 1).maybeSingle();
    instellingen.value = data == null ? null : Instellingen.fromMap(data);
    return instellingen.value;
  }

  static Future<void> bewaarInstellingen(Map<String, dynamic> velden) async {
    await sb.from('instellingen').update(velden).eq('id', 1);
    await laadInstellingen();
  }

  // ---------- Live lijsten ----------
  // Elke lijst heeft één realtime-verbinding die alle schermen delen.
  static final _paarden = Live<List<Paard>>(() => sb
      .from('paarden')
      .stream(primaryKey: ['id'])
      .order('naam', ascending: true)
      .map((rijen) => rijen.map(Paard.fromMap).toList()));

  static final _stallen = Live<List<Stal>>(() => sb
      .from('stallen')
      .stream(primaryKey: ['id'])
      .order('nummer', ascending: true)
      .map((rijen) => rijen.map(Stal.fromMap).toList()));

  static final _diensten = Live<List<Dienst>>(() => sb
      .from('diensten')
      .stream(primaryKey: ['id'])
      .order('begint_op', ascending: true)
      .map((rijen) => rijen.map(Dienst.fromMap).toList()));

  static final _mededelingen = Live<List<Mededeling>>(() => sb
      .from('mededelingen')
      .stream(primaryKey: ['id'])
      .order('aangemaakt_op', ascending: false)
      .map((rijen) {
        final lijst = rijen.map(Mededeling.fromMap).toList();
        lijst.sort((a, b) {
          if (a.vastgepind != b.vastgepind) return a.vastgepind ? -1 : 1;
          return b.aangemaaktOp.compareTo(a.aangemaaktOp);
        });
        return lijst;
      }));

  static final _elementen = Live<List<KaartElement>>(() => sb
      .from('kaart_elementen')
      .stream(primaryKey: ['id'])
      .order('aangemaakt_op', ascending: true)
      .map((rijen) => rijen.map(KaartElement.fromMap).toList()));

  /// paard-id → de accounts die aan dat paard gekoppeld zijn
  static final _eigenaren = Live<Map<String, Set<String>>>(() => sb
      .from('paard_eigenaren')
      .stream(primaryKey: ['paard_id', 'profiel_id'])
      .map((rijen) {
        final m = <String, Set<String>>{};
        for (final r in rijen) {
          m.putIfAbsent(r['paard_id'] as String, () => <String>{}).add(r['profiel_id'] as String);
        }
        return m;
      }));

  static Stream<List<KaartElement>> elementen() => _elementen.stream;
  static Stream<Map<String, Set<String>>> eigenaren() => _eigenaren.stream;

  /// Beheerders mogen elk paard aanpassen, gekoppelde accounts alleen hun eigen paard.
  static bool magPaardBewerken(String paardId, Map<String, Set<String>> eigenaren) {
    final ik = profiel.value;
    if (ik == null) return false;
    return ik.isAdmin || (eigenaren[paardId]?.contains(ik.id) ?? false);
  }

  static Future<void> zetEigenaren(String paardId, Set<String> profielIds) async {
    await sb.from('paard_eigenaren').delete().eq('paard_id', paardId);
    if (profielIds.isNotEmpty) {
      await sb.from('paard_eigenaren').insert([for (final id in profielIds) {'paard_id': paardId, 'profiel_id': id}]);
    }
  }
  static Stream<List<Paard>> paarden() => _paarden.stream;
  static Stream<List<Stal>> stallen() => _stallen.stream;
  static Stream<List<Dienst>> diensten() => _diensten.stream;
  static Stream<List<Mededeling>> mededelingen() => _mededelingen.stream;

  /// Na uitloggen: verbindingen opnieuw opbouwen bij de volgende gebruiker.
  static void resetLive() {
    for (final l in <Live<Object>>[_paarden, _stallen, _diensten, _mededelingen, _elementen, _eigenaren]) {
      l.reset();
    }
  }

  // ---------- Paarden ----------
  static Future<String> bewaarPaard(String? id, Map<String, dynamic> velden) async {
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
    if (p.fotoPad != null) {
      await sb.storage.from('paardenfotos').remove([p.fotoPad!]);
    }
    await sb.from('paarden').delete().eq('id', p.id);
  }

  static Future<void> zetPaardInStal(String paardId, String? stalId) async {
    await sb.from('paarden').update({'stal_id': stalId}).eq('id', paardId);
  }

  // ---------- Foto's ----------
  static final _fotoCache = <String, String>{};

  static Future<String?> fotoUrl(String? pad) async {
    if (pad == null) return null;
    final bekend = _fotoCache[pad];
    if (bekend != null) return bekend;
    final url = await sb.storage.from('paardenfotos').createSignedUrl(pad, 60 * 60 * 6);
    _fotoCache[pad] = url;
    return url;
  }

  static Future<String> uploadFoto(String paardId, Uint8List bytes, String extensie) async {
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

  static Future<String> nieuweStal(int nummer, double x, double y, {double breedte = 56, double diepte = 70}) async {
    final rij = await sb
        .from('stallen')
        .insert({'nummer': nummer, 'x': x, 'y': y, 'breedte': breedte, 'diepte': diepte})
        .select('id')
        .single();
    return rij['id'] as String;
  }

  static Future<void> verwijderStal(String id) async {
    await sb.from('stallen').delete().eq('id', id);
  }

  static Future<void> werkStalBij(String id, Map<String, dynamic> velden) async {
    await sb.from('stallen').update(velden).eq('id', id);
  }

  static Future<String> nieuwElement(String soort, String? naam, double x, double y, double breedte, double diepte) async {
    final rij = await sb
        .from('kaart_elementen')
        .insert({'soort': soort, 'naam': naam, 'x': x, 'y': y, 'breedte': breedte, 'diepte': diepte})
        .select('id')
        .single();
    return rij['id'] as String;
  }

  static Future<void> werkElementBij(String id, Map<String, dynamic> velden) async {
    await sb.from('kaart_elementen').update(velden).eq('id', id);
  }

  static Future<void> verwijderElement(String id) async {
    await sb.from('kaart_elementen').delete().eq('id', id);
  }

  /// Hele plattegrond leeg, behalve verankerde onderdelen. Paarden blijven bestaan (zonder stal), tenzij [ookPaarden].
  static Future<void> kaartLeegmaken({bool ookPaarden = false}) async {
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

  // ---------- Mededelingen ----------
  static Future<void> plaatsMededeling(String titel, String bericht, {bool vastgepind = false}) async {
    await sb.from('mededelingen').insert({'titel': titel, 'bericht': bericht, 'vastgepind': vastgepind});
  }

  static Future<void> verwijderMededeling(String id) async {
    await sb.from('mededelingen').delete().eq('id', id);
  }

  static Future<void> pinMededeling(String id, bool vast) async {
    await sb.from('mededelingen').update({'vastgepind': vast}).eq('id', id);
  }

  // ---------- Google Agenda (via Edge Function) ----------
  static Future<Map<String, dynamic>> agenda(String actie, {String? dienstId, bool forceer = false}) async {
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

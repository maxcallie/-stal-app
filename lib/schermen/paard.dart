import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../db.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'foto.dart';

/// Paardenkaart: alles wat je bij het voeren en dekens wisselen moet weten.
class PaardScherm extends StatelessWidget {
  final String paardId;
  const PaardScherm({super.key, required this.paardId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: K.achtergrond,
      body: StreamBuilder<List<Paard>>(
        stream: Db.paarden(),
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final lijst = snap.data!.where((p) => p.id == paardId).toList();
          if (lijst.isEmpty) {
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('Dit paard bestaat niet meer.', style: tekst(15, color: K.grijs)),
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Terug')),
              ]),
            );
          }
          final p = lijst.first;
          return StreamBuilder<List<Stal>>(
            stream: Db.stallen(),
            builder: (context, stalSnap) {
              Stal? stal;
              for (final s in stalSnap.data ?? const <Stal>[]) {
                if (s.id == p.stalId) stal = s;
              }
              return Stack(children: [
                ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    _Foto(paard: p),
                    Transform.translate(
                      offset: const Offset(0, -28),
                      child: Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF6F6F4), Color(0xFFE9E9E7)]),
                          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
                        ),
                        padding: const EdgeInsets.fromLTRB(20, 22, 20, 40),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(p.naam, style: kop(34)),
                                const SizedBox(height: 8),
                                Wrap(spacing: 6, runSpacing: 6, children: [
                                  if (p.ras != null && p.ras!.isNotEmpty) Pil(p.ras!, achter: K.wit),
                                  if (p.geslachtLabel != null) Pil(p.geslachtLabel!, achter: K.wit),
                                  if (p.leeftijd != null) Pil('${p.leeftijd} jaar', achter: K.wit),
                                ]),
                              ]),
                            ),
                            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                              Text('Stal', style: tekst(12, color: K.grijs)),
                              Text(stal == null ? '–' : '${stal.nummer}', style: kop(30, color: K.accentDonker)),
                              if (stal?.naam?.trim().isNotEmpty ?? false) Text(stal!.naam!.trim(), style: tekst(12, color: K.grijs, weight: FontWeight.w600)),
                            ]),
                          ]),
                          const SizedBox(height: 18),
                          _Datums(paard: p),
                          if ((p.bijzonderheden ?? '').trim().isNotEmpty) ...[
                            const SizedBox(height: 18),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(color: K.perzik, borderRadius: BorderRadius.circular(22)),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text('LET OP', style: tekst(12, color: const Color(0xFF5C3D0C), weight: FontWeight.w800).copyWith(letterSpacing: 0.5)),
                                const SizedBox(height: 4),
                                Text(p.bijzonderheden!.trim(), style: tekst(15, weight: FontWeight.w600).copyWith(height: 1.4)),
                              ]),
                            ),
                          ],
                          const SizedBox(height: 14),
                          _Gekoppeld(paard: p),
                          if (p.bijgewerktOp != null)
                            FutureBuilder<List<Profiel>>(
                              future: Db.profielen(),
                              builder: (context, s) {
                                String? wie;
                                for (final x in s.data ?? const <Profiel>[]) {
                                  if (x.id == p.bijgewerktDoor) wie = x.voornaam;
                                }
                                final wanneer = DateFormat('d MMMM, HH:mm', 'nl').format(p.bijgewerktOp!);
                                return Text('Laatst aangepast${wie == null ? '' : ' door $wie'} · $wanneer',
                                    style: tekst(12, color: K.grijs));
                              },
                            ),
                        ]),
                      ),
                    ),
                  ],
                ),
                Positioned(
                  top: 44,
                  left: 16,
                  child: Glas(
                    child: IconButton(
                      tooltip: 'Terug',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back_rounded, color: K.tekst),
                    ),
                  ),
                ),
                Positioned(
                  top: 44,
                  right: 16,
                  child: StreamBuilder<List<Stalgenoot>>(
                    stream: Db.stalgenoten(),
                    builder: (context, sg) => StreamBuilder<Map<String, Set<String>>>(
                    stream: Db.bijrijders(),
                    builder: (context, es) {
                      if (!Db.magPaardBewerken(p, es.data ?? const {}, sg.data ?? const [])) return const SizedBox.shrink();
                      return Glas(
                        child: IconButton(
                          tooltip: 'Paard bewerken',
                          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PaardFormulier(paard: p))),
                          icon: const Icon(Icons.edit_outlined, color: K.tekst),
                        ),
                      );
                    },
                  ),
                  ),
                ),
              ]);
            },
          );
        },
      ),
    );
  }
}

/// Laat zien wie eigenaar en bijrijder van het paard is.
class _Gekoppeld extends StatelessWidget {
  final Paard paard;
  const _Gekoppeld({required this.paard});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Stalgenoot>>(
      stream: Db.stalgenoten(),
      builder: (context, sg) => StreamBuilder<Map<String, Set<String>>>(
        stream: Db.bijrijders(),
        builder: (context, bs) {
          final alle = sg.data ?? const <Stalgenoot>[];
          final eigenaar = alle.where((s) => s.id == paard.eigenaarId).firstOrNull;
          final ids = bs.data?[paard.id] ?? const <String>{};
          final rijders = [for (final s in alle) if (ids.contains(s.id)) s.naam];
          if (eigenaar == null && rijders.isEmpty) return const SizedBox.shrink();
          Widget regel(IconData i, String t) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(children: [
                  Icon(i, size: 16, color: K.grijs),
                  const SizedBox(width: 6),
                  Expanded(child: Text(t, style: tekst(13, color: K.grijs, weight: FontWeight.w500))),
                ]),
              );
          return Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (eigenaar != null) regel(Icons.person_outline_rounded, 'Eigenaar: ${eigenaar.naam}'),
              if (rijders.isNotEmpty) regel(Icons.people_outline_rounded, 'Bijrijder${rijders.length == 1 ? '' : 's'}: ${rijders.join(', ')}'),
            ]),
          );
        },
      ),
    );
  }
}

/// Datums op de paardenkaart.
class _Datums extends StatelessWidget {
  final Paard paard;
  const _Datums({required this.paard});

  @override
  Widget build(BuildContext context) {
    String f(DateTime d) => DateFormat('d MMMM yyyy', 'nl').format(d);
    final regels = [
      if (paard.opStalSinds != null) ('Op stal sinds', f(paard.opStalSinds!)),
      if (paard.teltMeeVanaf != null) ('Telt mee in diensten vanaf', f(paard.teltMeeVanaf!)),
      if (paard.vertrokkenOp != null) ('Vertrokken op', f(paard.vertrokkenOp!)),
    ];
    if (regels.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: K.wit, borderRadius: BorderRadius.circular(22)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final (l, w) in regels)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              Expanded(child: Text(l, style: tekst(13, color: K.grijs))),
              Text(w, style: tekst(14, weight: FontWeight.w700)),
            ]),
          ),
      ]),
    );
  }
}

class _Foto extends StatelessWidget {
  final Paard paard;
  const _Foto({required this.paard});

  @override
  Widget build(BuildContext context) => SizedBox(height: 340, child: PaardBeeld(paard));
}

class _VoerRij extends StatelessWidget {
  final String label, waarde;
  final IconData icoon;
  const _VoerRij({required this.label, required this.waarde, required this.icoon});

  @override
  Widget build(BuildContext context) => PaneelRij(
        child: Row(children: [
          RingIcoon(icoon, grootte: 40, kleur: K.wit),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: tekst(12, color: const Color(0xFFADADAD), weight: FontWeight.w500)),
              Text(waarde, style: tekst(15, weight: FontWeight.w700, color: K.wit)),
            ]),
          ),
        ]),
      );
}

/// Paard aanmaken of bewerken.
class PaardFormulier extends StatefulWidget {
  final Paard? paard;
  final String? stalId;
  const PaardFormulier({super.key, this.paard, this.stalId});
  @override
  State<PaardFormulier> createState() => _PaardFormulierState();
}

class _PaardFormulierState extends State<PaardFormulier> {
  final _form = GlobalKey<FormState>();
  late final _naam = TextEditingController(text: widget.paard?.naam);
  late final _ras = TextEditingController(text: widget.paard?.ras);
  late final _leeftijd = TextEditingController(text: widget.paard?.leeftijd?.toString());
  late final _dekenO = TextEditingController(text: widget.paard?.dekenOchtend);
  late final _dekenM = TextEditingController(text: widget.paard?.dekenMiddag);
  late final _voerO = TextEditingController(text: widget.paard?.voerOchtend);
  late final _voerA = TextEditingController(text: widget.paard?.voerAvond);
  late final _bijz = TextEditingController(text: widget.paard?.bijzonderheden);
  late String? _stalId = widget.paard?.stalId ?? widget.stalId;
  late String _vacht = widget.paard?.vacht ?? 'bruin';
  late bool _bles = widget.paard?.bles ?? false;
  late String? _geslacht = widget.paard?.geslacht;
  late DateTime? _opStal = widget.paard?.opStalSinds;
  late DateTime? _teltVanaf = widget.paard?.teltMeeVanaf;
  late DateTime? _vertrokken = widget.paard?.vertrokkenOp;

  String? _dag(DateTime? d) => d == null
      ? null
      : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Widget _datumVeld(String label, String uitleg, DateTime? waarde, ValueChanged<DateTime?> zet) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: K.wit,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () async {
            final d = await showDatePicker(
              context: context,
              locale: const Locale('nl'),
              initialDate: waarde ?? DateTime.now(),
              firstDate: DateTime(2000),
              lastDate: DateTime(DateTime.now().year + 3),
            );
            if (d != null) setState(() => zet(d));
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
            child: Row(children: [
              const Icon(Icons.event_outlined, size: 20, color: K.grijs),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: tekst(12, color: K.grijs, weight: FontWeight.w600)),
                  Text(waarde == null ? 'Niet ingevuld' : DateFormat('d MMMM yyyy', 'nl').format(waarde),
                      style: tekst(15, weight: FontWeight.w700, color: waarde == null ? K.grijs : K.tekst)),
                  Text(uitleg, style: tekst(11.5, color: K.grijs)),
                ]),
              ),
              if (waarde != null)
                IconButton(tooltip: 'Wissen', onPressed: () => setState(() => zet(null)), icon: const Icon(Icons.close_rounded, size: 18)),
            ]),
          ),
        ),
      ),
    );
  }
  Uint8List? _foto;
  String _fotoExt = 'png';
  bool _bezig = false;
  late String? _eigenaar = widget.paard?.eigenaarId;
  Set<String>? _bijrijders; // alleen beheerder; null = nog niet geladen
  bool get _admin => Db.profiel.value?.isAdmin ?? false;

  @override
  void dispose() {
    for (final c in [_naam, _ras, _leeftijd, _dekenO, _dekenM, _voerO, _voerA, _bijz]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _kiesFoto() async {
    final bytes = await kiesPaardFoto(context);
    if (bytes == null) return;
    setState(() {
      _foto = bytes;
      _fotoExt = 'png';
    });
  }

  String? _leeg(String? t) => (t == null || t.trim().isEmpty) ? null : t.trim();

  Future<void> _bewaar() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _bezig = true);
    try {
      final velden = <String, dynamic>{
        'naam': _naam.text.trim(),
        'ras': _leeg(_ras.text),
        'leeftijd': int.tryParse(_leeftijd.text.trim()),
        'geslacht': _geslacht,
        'op_stal_sinds': _dag(_opStal),
        'telt_mee_vanaf': _dag(_teltVanaf),
        'vertrokken_op': _dag(_vertrokken),
        'stal_id': _stalId,
        'vacht': _vacht,
        'bles': _bles,
        'bijzonderheden': _leeg(_bijz.text),
      };
      if (!_admin) {
        for (final k in ['stal_id', 'op_stal_sinds', 'telt_mee_vanaf', 'vertrokken_op']) {
          velden.remove(k);
        }
      }
      final id = await Db.bewaarPaard(widget.paard?.id, velden);
      if (_admin) {
        if (_eigenaar != widget.paard?.eigenaarId) await Db.zetEigenaar(id, _eigenaar);
        if (_bijrijders != null) await Db.zetBijrijders(id, {..._bijrijders!}..remove(_eigenaar));
      }
      if (_foto != null) {
        final pad = await Db.uploadFoto(id, _foto!, _fotoExt);
        final oud = widget.paard?.fotoPad;
        await Db.bewaarPaard(id, {'foto_pad': pad});
        if (oud != null) await sb.storage.from('paardenfotos').remove([oud]);
      }
      if (mounted) {
        toonMelding(context, '${_naam.text.trim()} is opgeslagen');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) toonMelding(context, 'Opslaan mislukt: $e', fout: true);
    } finally {
      if (mounted) setState(() => _bezig = false);
    }
  }

  Future<void> _verwijder() async {
    final p = widget.paard!;
    final ok = await bevestig(context, '${p.naam} verwijderen?', 'Het paard en de foto worden definitief verwijderd.', ja: 'Verwijderen');
    if (!ok) return;
    try {
      await Db.verwijderPaard(p);
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) toonMelding(context, 'Verwijderen mislukt: $e', fout: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final nieuw = widget.paard == null;
    return Scaffold(
      appBar: AppBar(title: Text(nieuw ? 'Nieuw paard' : '${widget.paard!.naam} bewerken', style: kop(20)), backgroundColor: K.achtergrond),
      body: StreamBuilder<List<Stal>>(
        stream: Db.stallen(),
        builder: (context, stalSnap) => StreamBuilder<List<Paard>>(
          stream: Db.paarden(),
          builder: (context, paardSnap) {
            final bezet = {for (final p in paardSnap.data ?? const <Paard>[]) if (p.stalId != null && p.id != widget.paard?.id) p.stalId!};
            final stallen = (stalSnap.data ?? const <Stal>[]).where((s) => !bezet.contains(s.id) || s.id == _stalId).toList();
            if (_stalId != null && !stallen.any((s) => s.id == _stalId) && stalSnap.hasData) _stalId = null;

            return Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
                children: [
                  Center(
                    child: Semantics(
                      button: true,
                      label: 'Foto kiezen',
                      child: GestureDetector(
                        onTap: _kiesFoto,
                        child: Stack(clipBehavior: Clip.none, children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(24),
                            child: SizedBox(
                              width: 160,
                              height: 160,
                              child: _foto != null
                                  ? Image.memory(_foto!, fit: BoxFit.cover)
                                  : (widget.paard?.fotoPad != null
                                      ? PaardBeeld(Paard(
                                          id: widget.paard!.id,
                                          naam: '',
                                          voerOchtend: '',
                                          voerAvond: '',
                                          fotoPad: widget.paard!.fotoPad,
                                          vacht: _vacht,
                                          bles: _bles,
                                        ))
                                      : PaardTekening(vacht: _vacht, bles: _bles)),
                            ),
                          ),
                          Positioned(
                            right: -6,
                            bottom: -6,
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(color: K.groen, shape: BoxShape.circle, border: Border.all(color: K.achtergrond, width: 3)),
                              child: const Icon(Icons.photo_camera_outlined, color: K.wit, size: 20),
                            ),
                          ),
                        ]),
                      ),
                    ),
                  ),
                  Center(child: TextButton(onPressed: _kiesFoto, child: Text(_foto != null || widget.paard?.fotoPad != null ? 'Andere foto' : 'Foto toevoegen'))),
                  const SizedBox(height: 4),
                  Text('Zonder foto tekenen we je paard in deze vachtkleur', textAlign: TextAlign.center, style: tekst(12.5, color: K.grijs)),
                  const SizedBox(height: 8),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final e in vachtKleuren.entries)
                        ChoiceChip(
                          label: Text(e.value.$1),
                          avatar: CircleAvatar(backgroundColor: e.value.$2, radius: 8),
                          selected: _vacht == e.key,
                          onSelected: (_) => setState(() => _vacht = e.key),
                        ),
                    ],
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _bles,
                    onChanged: (v) => setState(() => _bles = v),
                    title: const Text('Bles (witte streep over het hoofd)'),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _naam,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Naam *'),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Vul een naam in' : null,
                  ),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(flex: 3, child: TextFormField(controller: _ras, decoration: const InputDecoration(labelText: 'Ras'))),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: _leeftijd,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Leeftijd'),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return null;
                          final n = int.tryParse(v.trim());
                          return (n == null || n < 0 || n > 50) ? 'Getal 0–50' : null;
                        },
                      ),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  Text('Geslacht', style: tekst(13, weight: FontWeight.w700, color: K.grijs)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 8, children: [
                    for (final (g, label) in const [('ruin', 'Ruin'), ('merrie', 'Merrie')])
                      ChoiceChip(
                        label: Text(label),
                        selected: _geslacht == g,
                        onSelected: (aan) => setState(() => _geslacht = aan ? g : null),
                      ),
                  ]),
                  if (_admin) ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String?>(
                      value: _stalId,
                      decoration: const InputDecoration(labelText: 'Stal'),
                      items: [
                        const DropdownMenuItem<String?>(value: null, child: Text('Nog geen stal')),
                        for (final s in stallen) DropdownMenuItem<String?>(value: s.id, child: Text('${s.label} · ${s.plek}')),
                      ],
                      onChanged: (v) => setState(() => _stalId = v),
                    ),
                    const SizedBox(height: 22),
                    Text('Eigenaar en bijrijders', style: kop(17)),
                    const SizedBox(height: 2),
                    Text('De eigenaar telt mee in de verdeling van de diensten. Eigenaar en bijrijders mogen de gegevens en de foto van dit paard aanpassen.',
                        style: tekst(13, color: K.grijs)),
                    const SizedBox(height: 10),
                    StreamBuilder<List<Stalgenoot>>(
                      stream: Db.stalgenoten(),
                      builder: (context, sg) => StreamBuilder<Map<String, Set<String>>>(
                        stream: Db.bijrijders(),
                        builder: (context, bs) {
                          if (bs.hasData && _bijrijders == null) {
                            _bijrijders = {...?bs.data![widget.paard?.id ?? '']};
                          }
                          if (!sg.hasData || _bijrijders == null) return const LinearProgressIndicator();
                          final alle = sg.data!;
                          final eigenaren = alle.where((s) => !s.isBijrijder).toList();
                          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            DropdownButtonFormField<String?>(
                              value: eigenaren.any((s) => s.id == _eigenaar) ? _eigenaar : null,
                              decoration: const InputDecoration(labelText: 'Eigenaar (of aanspreekpunt)'),
                              items: [
                                const DropdownMenuItem<String?>(value: null, child: Text('Nog geen eigenaar')),
                                for (final s in eigenaren) DropdownMenuItem<String?>(value: s.id, child: Text(s.naam)),
                              ],
                              onChanged: (v) => setState(() => _eigenaar = v),
                            ),
                            const SizedBox(height: 12),
                            Text('Bijrijders', style: tekst(13, weight: FontWeight.w700, color: K.grijs)),
                            const SizedBox(height: 6),
                            Wrap(spacing: 8, runSpacing: 8, children: [
                              for (final s in alle.where((s) => s.id != _eigenaar))
                                FilterChip(
                                  label: Text(s.naam),
                                  selected: _bijrijders!.contains(s.id),
                                  onSelected: (aan) => setState(() => aan ? _bijrijders!.add(s.id) : _bijrijders!.remove(s.id)),
                                ),
                            ]),
                          ]);
                        },
                      ),
                    ),
                  ],
                  if (_admin) ...[
                    const SizedBox(height: 22),
                    Text('Op stal en meetellen', style: kop(17)),
                    const SizedBox(height: 2),
                    Text('Bepaalt vanaf wanneer de eigenaar voor dit paard meetelt in de verdeling van de diensten.', style: tekst(13, color: K.grijs)),
                    const SizedBox(height: 10),
                    _datumVeld('Op stal sinds', 'Als je het weet.', _opStal, (d) => _opStal = d),
                    _datumVeld('Telt mee in diensten vanaf', 'Leeg = vanaf "op stal sinds".', _teltVanaf, (d) => _teltVanaf = d),
                    _datumVeld('Vertrokken op', 'Vul in als het paard weggaat, in plaats van het te verwijderen.', _vertrokken, (d) => _vertrokken = d),
                  ],
                  const SizedBox(height: 22),
                  Text('Let op', style: kop(17)),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _bijz,
                    maxLines: 3,
                    minLines: 1,
                    decoration: const InputDecoration(
                      labelText: 'Bijzonderheden (optioneel)',
                      hintText: 'Bijv. vliegenmasker op, medicijn door het voer',
                    ),
                  ),
                  const SizedBox(height: 28),
                  FilledButton(
                    onPressed: _bezig ? null : _bewaar,
                    child: _bezig
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: K.wit))
                        : const Text('Opslaan'),
                  ),
                  if (!nieuw && _admin) ...[
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: _verwijder,
                      style: TextButton.styleFrom(foregroundColor: K.oranje),
                      child: const Text('Paard verwijderen'),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

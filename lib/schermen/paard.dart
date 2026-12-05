import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../db.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

/// Paardenkaart: alles wat je bij het voeren en dekens wisselen moet weten.
class PaardScherm extends StatelessWidget {
  final String paardId;
  const PaardScherm({super.key, required this.paardId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: K.wit,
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
                        decoration: const BoxDecoration(color: K.wit, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
                        padding: const EdgeInsets.fromLTRB(20, 22, 20, 40),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(p.naam, style: kop(28)),
                                const SizedBox(height: 8),
                                Wrap(spacing: 6, runSpacing: 6, children: [
                                  if (p.ras != null && p.ras!.isNotEmpty) Pil(p.ras!),
                                  if (p.leeftijd != null) Pil('${p.leeftijd} jaar'),
                                ]),
                              ]),
                            ),
                            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                              Text('Stal', style: tekst(12, color: K.grijs)),
                              Text(stal == null ? '–' : '${stal.nummer}', style: kop(26, color: K.accentDonker)),
                            ]),
                          ]),
                          const SizedBox(height: 20),
                          Text('DEKENS', style: tekst(13, color: K.grijs, weight: FontWeight.w600).copyWith(letterSpacing: 0.4)),
                          const SizedBox(height: 8),
                          Row(children: [
                            Expanded(
                              child: Labelveld(
                                label: 'Ochtend · naar buiten',
                                waarde: p.dekenOchtend ?? '',
                                achter: K.geelZacht,
                                labelKleur: K.geelTekst,
                                icoon: Icons.wb_sunny_outlined,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Labelveld(
                                label: 'Middag · binnen',
                                waarde: p.dekenMiddag ?? '',
                                achter: K.blauwZacht,
                                labelKleur: K.blauwTekst,
                                icoon: Icons.nightlight_outlined,
                              ),
                            ),
                          ]),
                          const SizedBox(height: 18),
                          Text('VOER', style: tekst(13, color: K.grijs, weight: FontWeight.w600).copyWith(letterSpacing: 0.4)),
                          const SizedBox(height: 8),
                          _VoerRij(label: 'Ochtend', waarde: p.voerOchtend, icoon: Icons.wb_twilight_rounded),
                          const SizedBox(height: 8),
                          _VoerRij(label: 'Avond', waarde: p.voerAvond, icoon: Icons.dark_mode_outlined),
                          const SizedBox(height: 14),
                          _Gekoppeld(paardId: p.id),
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
                                    style: tekst(12, color: const Color(0xFF6B776E)));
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
                  child: StreamBuilder<Map<String, Set<String>>>(
                    stream: Db.eigenaren(),
                    builder: (context, es) {
                      if (!Db.magPaardBewerken(p.id, es.data ?? const {})) return const SizedBox.shrink();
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
              ]);
            },
          );
        },
      ),
    );
  }
}

/// Laat zien aan welke accounts het paard gekoppeld is.
class _Gekoppeld extends StatelessWidget {
  final String paardId;
  const _Gekoppeld({required this.paardId});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Map<String, Set<String>>>(
      stream: Db.eigenaren(),
      builder: (context, es) {
        final ids = es.data?[paardId] ?? const <String>{};
        if (ids.isEmpty) return const SizedBox.shrink();
        return FutureBuilder<List<Profiel>>(
          future: Db.profielen(),
          builder: (context, ps) {
            final namen = [for (final x in ps.data ?? const <Profiel>[]) if (ids.contains(x.id)) x.voornaam];
            if (namen.isEmpty) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(children: [
                const Icon(Icons.people_outline_rounded, size: 16, color: K.grijs),
                const SizedBox(width: 6),
                Expanded(child: Text('Gekoppeld aan ${namen.join(', ')}', style: tekst(13, color: K.grijs, weight: FontWeight.w500))),
              ]),
            );
          },
        );
      },
    );
  }
}

class _Foto extends StatelessWidget {
  final Paard paard;
  const _Foto({required this.paard});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 320,
      child: FutureBuilder<String?>(
        future: Db.fotoUrl(paard.fotoPad),
        builder: (context, s) {
          if (s.data != null) return Image.network(s.data!, fit: BoxFit.cover, width: double.infinity);
          return Container(
            color: const Color(0xFF2B4A35),
            alignment: Alignment.center,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.photo_camera_outlined, size: 52, color: Color(0xFFCFE0D3)),
              const SizedBox(height: 8),
              Text(paard.fotoPad == null ? 'Nog geen foto van ${paard.naam}' : 'Foto laden…', style: tekst(14, color: const Color(0xFFCFE0D3))),
            ]),
          );
        },
      ),
    );
  }
}

class _VoerRij extends StatelessWidget {
  final String label, waarde;
  final IconData icoon;
  const _VoerRij({required this.label, required this.waarde, required this.icoon});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: K.lijn)),
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: K.groenZacht, borderRadius: BorderRadius.circular(12)),
            child: Icon(icoon, color: K.groenTekst, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: tekst(12, color: K.grijs, weight: FontWeight.w500)),
              Text(waarde, style: tekst(15, weight: FontWeight.w600)),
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
  late String? _stalId = widget.paard?.stalId ?? widget.stalId;
  Uint8List? _foto;
  String _fotoExt = 'jpg';
  bool _bezig = false;
  Set<String>? _eigenaren; // alleen beheerder; null = nog niet geladen
  late final Future<List<Profiel>> _profielen = Db.profielen();
  bool get _admin => Db.profiel.value?.isAdmin ?? false;

  @override
  void dispose() {
    for (final c in [_naam, _ras, _leeftijd, _dekenO, _dekenM, _voerO, _voerA]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _kiesFoto() async {
    final bestand = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 82);
    if (bestand == null) return;
    final bytes = await bestand.readAsBytes();
    final naam = bestand.name.toLowerCase();
    setState(() {
      _foto = bytes;
      _fotoExt = naam.endsWith('.png') ? 'png' : 'jpg';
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
        'deken_ochtend': _leeg(_dekenO.text),
        'deken_middag': _leeg(_dekenM.text),
        'voer_ochtend': _voerO.text.trim(),
        'voer_avond': _voerA.text.trim(),
        'stal_id': _stalId,
      };
      if (!_admin) {
        velden.remove('stal_id');
      }
      final id = await Db.bewaarPaard(widget.paard?.id, velden);
      if (_admin && _eigenaren != null) await Db.zetEigenaren(id, _eigenaren!);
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
                    child: GestureDetector(
                      onTap: _kiesFoto,
                      child: Container(
                        width: 120,
                        height: 120,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF2B4A35),
                          image: _foto != null ? DecorationImage(image: MemoryImage(_foto!), fit: BoxFit.cover) : null,
                        ),
                        child: _foto != null
                            ? null
                            : (widget.paard?.fotoPad != null
                                ? ClipOval(child: FutureBuilder<String?>(
                                    future: Db.fotoUrl(widget.paard!.fotoPad),
                                    builder: (c, s) => s.data == null ? const SizedBox() : Image.network(s.data!, fit: BoxFit.cover, width: 120, height: 120),
                                  ))
                                : const Icon(Icons.add_a_photo_outlined, color: Color(0xFFCFE0D3), size: 32)),
                      ),
                    ),
                  ),
                  Center(child: TextButton(onPressed: _kiesFoto, child: const Text('Foto kiezen (optioneel)'))),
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
                  if (_admin) ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String?>(
                      value: _stalId,
                      decoration: const InputDecoration(labelText: 'Stal'),
                      items: [
                        const DropdownMenuItem<String?>(value: null, child: Text('Nog geen stal')),
                        for (final s in stallen) DropdownMenuItem<String?>(value: s.id, child: Text('Stal ${s.nummer}')),
                      ],
                      onChanged: (v) => setState(() => _stalId = v),
                    ),
                    const SizedBox(height: 22),
                    Text('Gekoppelde accounts', style: kop(17)),
                    const SizedBox(height: 2),
                    Text('Deze stalgenoten mogen de dekens, het voer en de foto van dit paard aanpassen.',
                        style: tekst(13, color: K.grijs)),
                    const SizedBox(height: 10),
                    StreamBuilder<Map<String, Set<String>>>(
                      stream: Db.eigenaren(),
                      builder: (context, es) {
                        if (es.hasData && _eigenaren == null) {
                          _eigenaren = {...?es.data![widget.paard?.id ?? '']};
                        }
                        return FutureBuilder<List<Profiel>>(
                          future: _profielen,
                          builder: (context, ps) {
                            final leden = (ps.data ?? const <Profiel>[]).where((x) => x.goedgekeurd).toList();
                            if (!ps.hasData || _eigenaren == null) return const LinearProgressIndicator();
                            return Wrap(spacing: 8, runSpacing: 8, children: [
                              for (final lid in leden)
                                FilterChip(
                                  label: Text(lid.naam),
                                  selected: _eigenaren!.contains(lid.id),
                                  selectedColor: K.groenZacht,
                                  checkmarkColor: K.groenTekst,
                                  onSelected: (aan) => setState(() => aan ? _eigenaren!.add(lid.id) : _eigenaren!.remove(lid.id)),
                                ),
                            ]);
                          },
                        );
                      },
                    ),
                  ],
                  const SizedBox(height: 22),
                  Text('Dekens', style: kop(17)),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _dekenO,
                    decoration: const InputDecoration(labelText: 'Deken ochtend (naar buiten)', hintText: 'Bijv. regendeken 100g'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _dekenM,
                    decoration: const InputDecoration(labelText: 'Deken middag (binnen)', hintText: 'Bijv. staldeken 200g'),
                  ),
                  const SizedBox(height: 22),
                  Text('Voer', style: kop(17)),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _voerO,
                    maxLines: 2,
                    minLines: 1,
                    decoration: const InputDecoration(labelText: 'Voer ochtend *'),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Voer ochtend is verplicht' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _voerA,
                    maxLines: 2,
                    minLines: 1,
                    decoration: const InputDecoration(labelText: 'Voer avond *'),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Voer avond is verplicht' : null,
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

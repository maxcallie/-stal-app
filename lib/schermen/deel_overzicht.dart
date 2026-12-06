import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:web/web.dart' as web;

import '../db.dart';
import '../models.dart';
import '../theme.dart';
import '../verdeling.dart';
import '../widgets.dart';

/// Voorbeeld van het maandoverzicht als afbeelding, met delen en opslaan.
class DeelOverzichtScherm extends StatefulWidget {
  final DateTime maand;
  final MaandStand stand;
  final List<Dienst> open;
  const DeelOverzichtScherm({super.key, required this.maand, required this.stand, required this.open});
  @override
  State<DeelOverzichtScherm> createState() => _DeelOverzichtSchermState();
}

class _DeelOverzichtSchermState extends State<DeelOverzichtScherm> {
  final _sleutel = GlobalKey();
  ui.Image? _beeld;
  Uint8List? _bytes;

  String get _bestandsnaam => 'Stalplan weidediensten ${DateFormat('MMMM yyyy', 'nl').format(widget.maand)}.png';

  @override
  void initState() {
    super.initState();
    // Alvast maken, zodat delen direct na de tik kan (telefoons eisen dat)
    WidgetsBinding.instance.addPostFrameCallback((_) => Future.delayed(const Duration(milliseconds: 400), _maak));
  }

  Future<void> _maak() async {
    final rand = _sleutel.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (rand == null) return;
    final beeld = await rand.toImage(pixelRatio: 3);
    final data = await beeld.toByteData(format: ui.ImageByteFormat.png);
    if (!mounted || data == null) return;
    setState(() {
      _beeld = beeld;
      _bytes = data.buffer.asUint8List();
    });
  }

  void _download() {
    final a = web.HTMLAnchorElement()
      ..href = 'data:image/png;base64,${base64Encode(_bytes!)}'
      ..download = _bestandsnaam;
    web.document.body!.append(a);
    a.click();
    a.remove();
  }

  Future<void> _deel() async {
    if (_bytes == null) return;
    try {
      final res = await Share.shareXFiles(
        [XFile.fromData(_bytes!, mimeType: 'image/png', name: _bestandsnaam)],
        fileNameOverrides: [_bestandsnaam],
      );
      if (res.status == ShareResultStatus.unavailable) _download();
    } catch (_) {
      // Browser kan geen bestanden delen: dan downloaden
      _download();
      if (mounted) toonMelding(context, 'Delen kan hier niet, de afbeelding is gedownload');
    }
  }

  @override
  void dispose() {
    _beeld?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final klaar = _bytes != null;
    return Scaffold(
      backgroundColor: const Color(0xFFDADADA),
      appBar: AppBar(title: const Text('Delen als afbeelding'), backgroundColor: const Color(0xFFDADADA)),
      body: Column(children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: FittedBox(
                child: RepaintBoundary(
                  key: _sleutel,
                  child: _DeelKaart(maand: widget.maand, stand: widget.stand, open: widget.open),
                ),
              ),
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: klaar ? _download : null,
                  icon: const Icon(Icons.download_rounded),
                  label: const Text('Opslaan'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: klaar ? _deel : null,
                  icon: klaar
                      ? const Icon(Icons.ios_share_rounded)
                      : const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: K.wit)),
                  label: Text(klaar ? 'Delen' : 'Even maken…'),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// De afbeelding zelf: vaste breedte, geen glas (dat komt niet mee in een plaatje).
class _DeelKaart extends StatelessWidget {
  final DateTime maand;
  final MaandStand stand;
  final List<Dienst> open;
  const _DeelKaart({required this.maand, required this.stand, required this.open});

  static const _paars = Color(0xFF8B79C9);

  (Color, Color) _labelKleur(Label l) => switch (l) {
        Label.teWeinig => (K.perzik, const Color(0xFF7A3A0C)),
        Label.onder => (const Color(0xFFFBEBD0), const Color(0xFF7A5512)),
        Label.gemiddeld => (K.wit, K.tekst),
        Label.boven => (const Color(0xFFEDE6FA), const Color(0xFF4A3796)),
        Label.teVeel => (K.lavendel, const Color(0xFF3A2A80)),
      };

  Widget _tegel(String getal, String label, {Color kleur = K.tekst}) => Expanded(
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(color: K.wit, borderRadius: BorderRadius.circular(20)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(getal, style: kop(26, color: kleur, weight: FontWeight.w700)),
            Text(label, style: tekst(12, color: K.grijs, weight: FontWeight.w500)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final maandNaam = DateFormat('MMMM yyyy', 'nl').format(maand);
    final procent = stand.totaal == 0 ? 0 : (stand.bezet * 100 / stand.totaal).round();
    final mensen = stand.mensen;
    final schaal = mensen.fold<double>(1, (a, p) => math.max(a, math.max(p.gedaan, p.verwacht * 1.2)));
    final toonOpen = open.take(16).toList();

    return Container(
      width: 420,
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFE3F1EC), Color(0xFFF1EEF6), Color(0xFFF8EEDF)]),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          const StalplanMerk(grootte: 24),
          const Spacer(),
          Text(Db.instellingen.value?.stalNaam ?? 'Onze stal', style: tekst(13, color: K.grijs, weight: FontWeight.w700)),
        ]),
        const SizedBox(height: 10),
        const SizedBox(height: 2),
        Text('Weidediensten ${maandNaam[0].toUpperCase()}${maandNaam.substring(1)}', style: kop(26, weight: FontWeight.w700)),
        const SizedBox(height: 16),
        Row(children: [
          _tegel('${stand.totaal}', 'diensten'),
          const SizedBox(width: 8),
          _tegel('$procent%', 'bezet (${stand.bezet})'),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          _tegel('${stand.open}', 'nog open', kleur: stand.open == 0 ? K.tekst : K.oranjeTekst),
          const SizedBox(width: 8),
          _tegel(getal(stand.perPaard), 'diensten per paard'),
        ]),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          decoration: BoxDecoration(color: const Color(0xCCFFFFFF), borderRadius: BorderRadius.circular(24)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text('Per persoon', style: kop(18, weight: FontWeight.w700))),
              _legenda(K.paneel, 'buiten'),
              const SizedBox(width: 10),
              _legenda(_paars, 'binnen'),
            ]),
            const SizedBox(height: 12),
            for (final p in mensen) ...[
              Row(children: [
                SizedBox(
                  width: 92,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.stalgenoot.naam, maxLines: 1, overflow: TextOverflow.ellipsis, style: tekst(14, weight: FontWeight.w700)),
                    Text(p.telt ? '${p.paarden} paard${p.paarden == 1 ? '' : 'en'}' : 'telt niet mee', style: tekst(10.5, color: K.grijs)),
                  ]),
                ),
                Expanded(
                  child: LayoutBuilder(builder: (context, c) {
                    final b = c.maxWidth * p.buiten / schaal;
                    final i = c.maxWidth * p.binnen / schaal;
                    return SizedBox(
                      height: 18,
                      child: Stack(children: [
                        Container(decoration: BoxDecoration(color: const Color(0xFFEDEDED), borderRadius: BorderRadius.circular(99))),
                        Row(children: [
                          if (p.buiten > 0)
                            Container(
                              width: b,
                              decoration: BoxDecoration(
                                color: K.paneel,
                                borderRadius: BorderRadius.horizontal(left: const Radius.circular(99), right: Radius.circular(p.binnen == 0 ? 99 : 0)),
                              ),
                            ),
                          if (p.binnen > 0)
                            Container(
                              width: i,
                              decoration: BoxDecoration(
                                color: _paars,
                                borderRadius: BorderRadius.horizontal(right: const Radius.circular(99), left: Radius.circular(p.buiten == 0 ? 99 : 0)),
                              ),
                            ),
                        ]),
                        if (p.verwacht > 0)
                          Positioned(left: c.maxWidth * p.verwacht / schaal - 1, top: 0, bottom: 0, child: Container(width: 2, color: const Color(0x99111111))),
                      ]),
                    );
                  }),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 64,
                  child: Text(p.telt ? '${getal(p.gedaan)} / ${getal(p.verwacht)}' : getal(p.gedaan),
                      textAlign: TextAlign.right, style: tekst(13, weight: FontWeight.w700)),
                ),
              ]),
              Padding(
                padding: const EdgeInsets.only(left: 92, top: 3),
                child: Row(children: [
                  Text('${getal(p.buiten)} buiten · ${getal(p.binnen)} binnen', style: tekst(11.5, color: K.grijs)),
                  const Spacer(),
                  if (p.telt)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                      decoration: BoxDecoration(color: _labelKleur(p.label).$1, borderRadius: BorderRadius.circular(99)),
                      child: Text(p.label.tekst, style: tekst(11, weight: FontWeight.w800, color: _labelKleur(p.label).$2)),
                    ),
                ]),
              ),
              for (final n in p.notities)
                Padding(
                  padding: const EdgeInsets.only(left: 92, top: 3),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Padding(padding: EdgeInsets.only(top: 1), child: Icon(Icons.info_outline_rounded, size: 13, color: Color(0xFF2F8C7B))),
                    const SizedBox(width: 4),
                    Expanded(child: Text(n, style: tekst(11.5, color: const Color(0xFF2F6B5E), weight: FontWeight.w600))),
                  ]),
                ),
              const SizedBox(height: 10),
            ],
            if (mensen.isEmpty) Text('Nog niemand telt mee.', style: tekst(13, color: K.grijs)),
            if (stand.onbekend.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 4),
                child: Text('Niet herkend: ${stand.onbekend.entries.map((e) => '${e.key} (${getal(e.value)})').join(', ')}',
                    style: tekst(11.5, color: K.oranjeTekst)),
              ),
            Text('Streepje = eerlijk deel naar aantal paarden (${getal(stand.perPaard)} per paard).', style: tekst(11.5, color: K.grijs)),
          ]),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          decoration: BoxDecoration(color: K.paneel, borderRadius: BorderRadius.circular(24)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(open.isEmpty ? 'Alle diensten zijn bezet' : 'Nog open (${open.length})', style: kop(18, color: K.wit, weight: FontWeight.w700)),
            const SizedBox(height: 8),
            for (final d in toonOpen)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  Icon(d.soort == 'buiten' ? Icons.wb_sunny_outlined : Icons.nightlight_outlined, size: 16, color: K.wit),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      () {
                        final t = DateFormat('EEEE d MMMM', 'nl').format(d.begintOp);
                        return t[0].toUpperCase() + t.substring(1);
                      }(),
                      style: tekst(13.5, color: K.wit, weight: FontWeight.w600),
                    ),
                  ),
                  Text('${d.soort == 'buiten' ? 'Buiten' : 'Binnen'} · ${DateFormat('HH:mm').format(d.begintOp)}',
                      style: tekst(12.5, color: K.perzik, weight: FontWeight.w700)),
                ]),
              ),
            if (open.length > toonOpen.length)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('en nog ${open.length - toonOpen.length} meer', style: tekst(12, color: const Color(0xFFADADAD))),
              ),
          ]),
        ),
        const SizedBox(height: 12),
        Text('Stalplan · stand van ${DateFormat('d MMMM yyyy, HH:mm', 'nl').format(DateTime.now())}',
            textAlign: TextAlign.center, style: tekst(11, color: K.grijs)),
      ]),
    );
  }

  Widget _legenda(Color kleur, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 16, height: 8, decoration: BoxDecoration(color: kleur, borderRadius: BorderRadius.circular(99))),
        const SizedBox(width: 4),
        Text(label, style: tekst(11, color: K.grijs, weight: FontWeight.w600)),
      ]);
}

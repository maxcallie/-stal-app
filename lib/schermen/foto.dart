import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart';

import '../theme.dart';
import '../widgets.dart';

/// Foto kiezen (camera of bibliotheek) en daarna vierkant uitsnijden.
/// Geeft PNG-bytes van 720×720 terug, of null als je annuleert.
Future<Uint8List?> kiesPaardFoto(BuildContext context) async {
  final bron = await showModalBottomSheet<ImageSource>(
    context: context,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
          child: Text('Foto van je paard', style: kop(20)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Text('Tip: het hoofd op ooghoogte, bij daglicht en niet te dichtbij. Dan ziet het stalbord er mooi en gelijk uit.',
              style: tekst(13, color: K.grijs)),
        ),
        ListTile(
          leading: const Icon(Icons.photo_camera_outlined, color: K.groen),
          title: const Text('Foto maken'),
          onTap: () => Navigator.pop(c, ImageSource.camera),
        ),
        ListTile(
          leading: const Icon(Icons.photo_library_outlined, color: K.groen),
          title: const Text('Kies uit je foto\'s'),
          onTap: () => Navigator.pop(c, ImageSource.gallery),
        ),
        const SizedBox(height: 8),
      ]),
    ),
  );
  if (bron == null) return null;
  final XFile? bestand;
  try {
    bestand = await ImagePicker().pickImage(source: bron, maxWidth: 2000, maxHeight: 2000, imageQuality: 90);
  } catch (e) {
    if (context.mounted) toonMelding(context, 'Foto kiezen lukte niet: $e', fout: true);
    return null;
  }
  if (bestand == null) return null;
  final bytes = await bestand.readAsBytes();
  if (!context.mounted) return null;
  return Navigator.push<Uint8List>(context, MaterialPageRoute(fullscreenDialog: true, builder: (_) => FotoUitsnijden(bytes: bytes)));
}

/// Schuif en zoom de foto zodat het hoofd mooi in het vierkant staat.
class FotoUitsnijden extends StatefulWidget {
  final Uint8List bytes;
  const FotoUitsnijden({super.key, required this.bytes});
  @override
  State<FotoUitsnijden> createState() => _FotoUitsnijdenState();
}

class _FotoUitsnijdenState extends State<FotoUitsnijden> {
  final _vak = GlobalKey();
  bool _bezig = false;

  Future<void> _gebruik() async {
    setState(() => _bezig = true);
    try {
      final grens = _vak.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final breedte = grens.size.width;
      final ui.Image beeld = await grens.toImage(pixelRatio: 720 / breedte);
      final data = await beeld.toByteData(format: ui.ImageByteFormat.png);
      if (!mounted) return;
      Navigator.pop(context, data!.buffer.asUint8List());
    } catch (e) {
      if (mounted) {
        setState(() => _bezig = false);
        toonMelding(context, 'Uitsnijden mislukt: $e', fout: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF111512),
      appBar: AppBar(
        backgroundColor: const Color(0xFF111512),
        foregroundColor: K.wit,
        title: Text('Foto uitsnijden', style: kop(19, color: K.wit)),
      ),
      body: SafeArea(
        child: Column(children: [
          const SizedBox(height: 12),
          Text('Schuif en knijp tot het hoofd mooi in het vak staat', style: tekst(14, color: const Color(0xFFC9D2CB))),
          const SizedBox(height: 16),
          Expanded(
            child: Center(
              child: LayoutBuilder(builder: (context, c) {
                final zijde = (c.maxWidth < c.maxHeight ? c.maxWidth : c.maxHeight) - 32;
                return Container(
                  width: zijde,
                  height: zijde,
                  decoration: BoxDecoration(border: Border.all(color: K.wit, width: 2), borderRadius: BorderRadius.circular(4)),
                  child: RepaintBoundary(
                    key: _vak,
                    child: ClipRect(
                      child: InteractiveViewer(
                        minScale: 1,
                        maxScale: 6,
                        child: SizedBox(
                          width: zijde,
                          height: zijde,
                          child: Image.memory(widget.bytes, fit: BoxFit.cover),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Row(children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: K.wit, side: const BorderSide(color: Color(0xFF4A524C))),
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Annuleren'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: K.wit, foregroundColor: K.tekst),
                  onPressed: _bezig ? null : _gebruik,
                  child: _bezig ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Gebruiken'),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

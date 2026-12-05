import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../db.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'paard.dart';

/// 3D-plattegrond van de stal. Slepen draait de kaart, knijpen zoomt.
/// Beheerders kunnen in de bewerkstand stallen en weides verschuiven, toevoegen en verwijderen.
class PlattegrondScherm extends StatefulWidget {
  const PlattegrondScherm({super.key});
  @override
  State<PlattegrondScherm> createState() => _PlattegrondSchermState();
}

class _PlattegrondSchermState extends State<PlattegrondScherm> with SingleTickerProviderStateMixin {
  static const _standaardDraai = -38 * math.pi / 180;
  static const _standaardKanteling = 58 * math.pi / 180;

  double _draai = _standaardDraai;
  double _kanteling = _standaardKanteling;
  double _zoom = 1;
  double _zoomStart = 1;

  late final AnimationController _anim;
  double _vanDraai = 0, _naarDraai = 0, _vanKant = 0, _naarKant = 0;

  String? _gekozenStal;
  bool _bewerken = false;
  final _verplaatst = <String, Offset>{};
  List<KaartElement> _elementen = [];

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 700))
      ..addListener(() {
        final t = Curves.easeOutCubic.transform(_anim.value);
        setState(() {
          _draai = _vanDraai + (_naarDraai - _vanDraai) * t;
          _kanteling = _vanKant + (_naarKant - _vanKant) * t;
        });
      });
    _laadElementen();
  }

  Future<void> _laadElementen() async {
    try {
      final e = await Db.kaartElementen();
      if (mounted) setState(() => _elementen = e);
    } catch (_) {}
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  void _animeer(double draai, double kanteling) {
    _vanDraai = _draai;
    _vanKant = _kanteling;
    _naarDraai = draai;
    _naarKant = kanteling;
    _anim.forward(from: 0);
  }

  bool get _plat => _kanteling < 0.05;

  void _wisselBewerken() {
    setState(() => _bewerken = !_bewerken);
    if (_bewerken) {
      _animeer(0, 0);
    } else {
      _animeer(_standaardDraai, _standaardKanteling);
    }
  }

  // Diepte van een punt in de kaart: groter = verder weg (wordt eerder getekend).
  double _diepte(double x, double y, double z, double cx, double cy) {
    final px = x - cx, py = y - cy;
    final y1 = px * math.sin(_draai) + py * math.cos(_draai);
    return -math.sin(_kanteling) * y1 + math.cos(_kanteling) * z;
  }

  Offset _plek(String id, double x, double y) => _verplaatst[id] ?? Offset(x, y);

  @override
  Widget build(BuildContext context) {
    return Container(
      color: K.weide,
      child: StreamBuilder<List<Stal>>(
        stream: Db.stallen(),
        builder: (context, stalSnap) {
          final stallen = stalSnap.data ?? const <Stal>[];
          return StreamBuilder<List<Paard>>(
            stream: Db.paarden(),
            builder: (context, paardSnap) {
              final paarden = paardSnap.data ?? const <Paard>[];
              final perStal = {for (final p in paarden) if (p.stalId != null) p.stalId!: p};
              final admin = Db.profiel.value?.isAdmin ?? false;
              Stal? gekozen;
              for (final s in stallen) {
                if (s.id == _gekozenStal) gekozen = s;
              }

              return Stack(
                children: [
                  Positioned(left: 0, right: 0, top: 60, bottom: 230, child: _scene(stallen, perStal)),
                  Positioned(
                    left: 16,
                    right: 16,
                    top: 44,
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Glas(
                        radius: BorderRadius.circular(22),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${Db.instellingen.value?.stalNaam ?? 'Stal'} · ${perStal.length} van ${stallen.length} bezet',
                              style: tekst(12, color: const Color(0xFF3E4C42), weight: FontWeight.w500)),
                          Text(_bewerken ? 'Plattegrond bewerken' : 'Plattegrond', style: kop(22)),
                        ]),
                      ),
                      const Spacer(),
                      if (admin)
                        Glas(
                          child: IconButton(
                            tooltip: _bewerken ? 'Klaar met bewerken' : 'Plattegrond bewerken',
                            onPressed: _wisselBewerken,
                            icon: Icon(_bewerken ? Icons.check_rounded : Icons.edit_outlined, color: K.groen),
                          ),
                        ),
                    ]),
                  ),
                  if (!_bewerken)
                    Positioned(
                      right: 16,
                      bottom: 250,
                      child: Glas(
                        padding: const EdgeInsets.all(4),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(
                            tooltip: 'Draai links',
                            onPressed: () => _animeer(_draai - math.pi / 4, _plat ? _standaardKanteling : _kanteling),
                            icon: const Icon(Icons.rotate_left_rounded, color: K.groen),
                          ),
                          IconButton(
                            tooltip: 'Draai rechts',
                            onPressed: () => _animeer(_draai + math.pi / 4, _plat ? _standaardKanteling : _kanteling),
                            icon: const Icon(Icons.rotate_right_rounded, color: K.groen),
                          ),
                          Material(
                            color: K.groen,
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () => _plat ? _animeer(_standaardDraai, _standaardKanteling) : _animeer(0, 0),
                              child: SizedBox(
                                width: 44,
                                height: 44,
                                child: Center(child: Text(_plat ? '3D' : '2D', style: tekst(13, color: K.wit, weight: FontWeight.w700))),
                              ),
                            ),
                          ),
                        ]),
                      ),
                    ),
                  Positioned(
                    left: 10,
                    right: 10,
                    bottom: 10,
                    child: Glas(
                      radius: BorderRadius.circular(30),
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 100),
                      child: _bewerken
                          ? _bewerkPaneel(stallen)
                          : _infoPaneel(gekozen, gekozen == null ? null : perStal[gekozen.id], paarden),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  // ---------------- De 3D-scène ----------------
  Widget _scene(List<Stal> stallen, Map<String, Paard> perStal) {
    const marge = 44.0;
    var minX = double.infinity, minY = double.infinity, maxX = -double.infinity, maxY = -double.infinity;
    void neem(double x, double y, double w, double d) {
      minX = math.min(minX, x);
      minY = math.min(minY, y);
      maxX = math.max(maxX, x + w);
      maxY = math.max(maxY, y + d);
    }

    for (final s in stallen) {
      final p = _plek(s.id, s.x, s.y);
      neem(p.dx, p.dy, s.breedte, s.diepte);
    }
    for (final e in _elementen.where((e) => e.soort != 'boom')) {
      final p = _plek(e.id, e.x, e.y);
      neem(p.dx, p.dy, e.breedte, e.diepte);
    }
    if (minX == double.infinity) {
      minX = 0;
      minY = 0;
      maxX = 300;
      maxY = 300;
    }
    final ox = marge - minX, oy = marge - minY;
    final w = maxX - minX + marge * 2, h = maxY - minY + marge * 2;
    final cx = w / 2, cy = h / 2;

    final vloeren = <Widget>[];
    final vlakken = <(double, Widget)>[];

    // Elementen (schuur, gangpad, weide, paddock, ruimte)
    const volgorde = ['schuur', 'weide', 'paddock', 'ruimte', 'gangpad'];
    final elementen = [..._elementen.where((e) => e.soort != 'boom')]
      ..sort((a, b) => volgorde.indexOf(a.soort).compareTo(volgorde.indexOf(b.soort)));
    for (final e in elementen) {
      final p = _plek(e.id, e.x, e.y);
      final x = p.dx + ox, y = p.dy + oy;
      vloeren.add(_sleepbaar(
        id: e.id,
        x: x,
        y: y,
        w: e.breedte,
        d: e.diepte,
        origineel: Offset(e.x, e.y),
        opslaan: (n) => Db.verplaatsElement(e.id, n.dx, n.dy),
        child: _elementVloer(e),
      ));
      if (e.soort == 'schuur') {
        _muren(vlakken, x, y, e.breedte, e.diepte, 46, cx, cy,
            achter: const Color(0xFFB4533C), links: const Color(0xFF96432F), voor: null, rechts: null);
      } else if (e.soort == 'weide' || e.soort == 'paddock') {
        _muren(vlakken, x, y, e.breedte, e.diepte, 11, cx, cy, hek: true);
      }
    }

    // Stallen
    for (final s in stallen) {
      final p = _plek(s.id, s.x, s.y);
      final x = p.dx + ox, y = p.dy + oy;
      final paard = perStal[s.id];
      final gekozen = s.id == _gekozenStal;
      vloeren.add(_sleepbaar(
        id: s.id,
        x: x,
        y: y,
        w: s.breedte,
        d: s.diepte,
        origineel: Offset(s.x, s.y),
        opslaan: (n) => Db.verplaatsStal(s.id, n.dx, n.dy),
        lang: () => _verwijderStal(s, paard),
        tik: () => setState(() => _gekozenStal = s.id),
        child: Semantics(
          button: true,
          label: 'Stal ${s.nummer}${paard == null ? ', vrij' : ', ${paard.naam}'}',
          child: Container(
            decoration: BoxDecoration(
              color: gekozen ? const Color(0xFFF2D77C) : (paard != null ? const Color(0xFFE6D29C) : const Color(0xFFCFC4A8)),
              borderRadius: BorderRadius.circular(3),
              boxShadow: gekozen ? const [BoxShadow(color: Color(0x8C3FA34D), blurRadius: 18, spreadRadius: 4)] : null,
              border: gekozen ? Border.all(color: K.accent, width: 3) : null,
            ),
            padding: const EdgeInsets.all(4),
            alignment: Alignment.topLeft,
            child: Stack(children: [
              Text('${s.nummer}', style: tekst(10, color: const Color(0xFF5E4A2A), weight: FontWeight.w700)),
              if (paard == null)
                Center(
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFF8E7B57), width: 2)),
                    child: const Icon(Icons.add, size: 16, color: Color(0xFF6E5C3A)),
                  ),
                ),
            ]),
          ),
        ),
      ));
      _muren(vlakken, x, y, s.breedte, s.diepte, 16, cx, cy,
          achter: const Color(0xFF7A5233), voor: const Color(0xFFB07E52), links: const Color(0xFF8C5E3A), rechts: const Color(0xFF9C6B44));

      if (paard != null) {
        final hoogte = gekozen ? 34.0 : 24.0;
        vlakken.add((
          _diepte(x + s.breedte / 2, y + s.diepte / 2, -hoogte - 40, cx, cy),
          _bord(x + s.breedte / 2, y + s.diepte / 2, hoogte, 84, 76, _speld(paard, gekozen)),
        ));
      }
    }

    // Bomen rondom
    for (final b in [Offset(14, h * 0.42), Offset(14, h * 0.82), Offset(w - 14, 34), Offset(w - 14, h * 0.7)]) {
      vloeren.add(Positioned(
        left: b.dx - 17,
        top: b.dy - 7,
        width: 34,
        height: 14,
        child: const IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(color: Color(0x471E3C1E), borderRadius: BorderRadius.all(Radius.circular(99))))),
      ));
      vlakken.add((_diepte(b.dx, b.dy, -30, cx, cy), _bord(b.dx, b.dy, 0, 34, 54, const _Boom())));
    }

    vlakken.sort((a, b) => b.$1.compareTo(a.$1));

    final m = Matrix4.identity()..setEntry(3, 2, 0.0011);
    m.multiply(Matrix4.diagonal3Values(_zoom, _zoom, _zoom));
    m.multiply(Matrix4.rotationX(-_kanteling));
    m.multiply(Matrix4.rotationZ(_draai));

    return LayoutBuilder(builder: (context, c) {
      // Pas de kaart passend in het scherm
      final schaal = math.min(c.maxWidth / (w * 1.25), c.maxHeight / (h * 1.0)).clamp(0.3, 1.6);
      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onScaleStart: _bewerken ? null : (_) => _zoomStart = _zoom,
        onScaleUpdate: _bewerken
            ? null
            : (d) {
                _anim.stop();
                setState(() {
                  _draai += d.focalPointDelta.dx * 0.008;
                  _kanteling = (_kanteling - d.focalPointDelta.dy * 0.005).clamp(0.0, 1.25);
                  if (d.pointerCount > 1) _zoom = (_zoomStart * d.scale).clamp(0.6, 2.2);
                });
              },
        child: Center(
          child: Transform.scale(
            scale: schaal,
            child: Transform(
              alignment: Alignment.center,
              transform: m,
              child: Container(
                width: w,
                height: h,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  color: const Color(0xFF98C17A),
                  boxShadow: const [BoxShadow(color: Color(0xFFB9D6A1), spreadRadius: 10)],
                ),
                child: Stack(clipBehavior: Clip.none, children: [
                  ...vloeren,
                  for (final v in vlakken) v.$2,
                ]),
              ),
            ),
          ),
        ),
      );
    });
  }

  /// Een vloerdeel dat je kunt aantikken en (in de bewerkstand) verslepen.
  Widget _sleepbaar({
    required String id,
    required double x,
    required double y,
    required double w,
    required double d,
    required Offset origineel,
    required Future<void> Function(Offset nieuw) opslaan,
    required Widget child,
    VoidCallback? tik,
    VoidCallback? lang,
  }) {
    return Positioned(
      left: x,
      top: y,
      width: w,
      height: d,
      child: GestureDetector(
        onTap: _bewerken ? null : tik,
        onLongPress: _bewerken ? lang : null,
        onPanUpdate: _bewerken
            ? (det) => setState(() {
                  final huidig = _verplaatst[id] ?? origineel;
                  _verplaatst[id] = huidig + det.delta;
                })
            : null,
        onPanEnd: _bewerken
            ? (_) async {
                final p = _verplaatst[id];
                if (p == null) return;
                final gesnapt = Offset((p.dx / 2).roundToDouble() * 2, (p.dy / 2).roundToDouble() * 2);
                try {
                  await opslaan(gesnapt);
                } catch (e) {
                  if (mounted) toonMelding(context, 'Opslaan mislukt: $e', fout: true);
                }
                if (id.isNotEmpty) await _laadElementen();
                if (mounted) setState(() => _verplaatst.remove(id));
              }
            : null,
        child: child,
      ),
    );
  }

  Widget _elementVloer(KaartElement e) {
    switch (e.soort) {
      case 'schuur':
        return DecoratedBox(decoration: BoxDecoration(color: const Color(0xFFD8D2C4), borderRadius: BorderRadius.circular(6)));
      case 'gangpad':
        return Center(child: Text((e.naam ?? 'Gangpad').toUpperCase(), style: tekst(11, color: const Color(0xFF8E8676), weight: FontWeight.w700).copyWith(letterSpacing: 3)));
      case 'paddock':
        return Container(
          decoration: BoxDecoration(color: const Color(0xFFCDB98E), borderRadius: BorderRadius.circular(6)),
          alignment: Alignment.center,
          child: Text(e.naam ?? 'Paddock', style: tekst(13, color: const Color(0xFF6B5530), weight: FontWeight.w700)),
        );
      case 'ruimte':
        return Container(
          decoration: BoxDecoration(color: const Color(0xFFF1EDE4), borderRadius: BorderRadius.circular(6)),
          alignment: Alignment.center,
          child: Text(e.naam ?? 'Ruimte', style: tekst(12, color: const Color(0xFF6B5A3A), weight: FontWeight.w600)),
        );
      default: // weide
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            gradient: const LinearGradient(
              colors: [Color(0xFF86B567), Color(0xFF86B567), Color(0xFF7EAE5F), Color(0xFF7EAE5F)],
              stops: [0, 0.5, 0.5, 1],
              tileMode: TileMode.repeated,
              begin: Alignment.centerLeft,
              end: Alignment(-0.82, 0),
            ),
          ),
          alignment: Alignment.center,
          child: Text(e.naam ?? 'Weide', style: tekst(13, color: const Color(0xFF2F5A2A), weight: FontWeight.w700)),
        );
    }
  }

  /// Vier opstaande wanden rond een rechthoek. Een kleur van null laat die wand weg.
  void _muren(List<(double, Widget)> vlakken, double x, double y, double w, double d, double hoogte, double cx, double cy,
      {Color? achter, Color? voor, Color? links, Color? rechts, bool hek = false}) {
    Widget vlak(Color? kleur, {required bool horizontaal}) => IgnorePointer(
          child: hek
              ? CustomPaint(painter: _Hek(horizontaal: horizontaal))
              : DecoratedBox(decoration: BoxDecoration(color: kleur)),
        );
    if (achter != null || hek) {
      vlakken.add((
        _diepte(x + w / 2, y, -hoogte / 2, cx, cy),
        Positioned(left: x, top: y, width: w, height: hoogte,
            child: Transform(alignment: Alignment.topCenter, transform: Matrix4.rotationX(-math.pi / 2), child: vlak(achter, horizontaal: true))),
      ));
    }
    if (voor != null || hek) {
      vlakken.add((
        _diepte(x + w / 2, y + d, -hoogte / 2, cx, cy),
        Positioned(left: x, top: y + d - hoogte, width: w, height: hoogte,
            child: Transform(alignment: Alignment.bottomCenter, transform: Matrix4.rotationX(math.pi / 2), child: vlak(voor, horizontaal: true))),
      ));
    }
    if (links != null || hek) {
      vlakken.add((
        _diepte(x, y + d / 2, -hoogte / 2, cx, cy),
        Positioned(left: x, top: y, width: hoogte, height: d,
            child: Transform(alignment: Alignment.centerLeft, transform: Matrix4.rotationY(math.pi / 2), child: vlak(links, horizontaal: false))),
      ));
    }
    if (rechts != null || hek) {
      vlakken.add((
        _diepte(x + w, y + d / 2, -hoogte / 2, cx, cy),
        Positioned(left: x + w - hoogte, top: y, width: hoogte, height: d,
            child: Transform(alignment: Alignment.centerRight, transform: Matrix4.rotationY(-math.pi / 2), child: vlak(rechts, horizontaal: false))),
      ));
    }
  }

  /// Iets dat rechtop staat en altijd naar je toe kijkt (speld of boom).
  Widget _bord(double x, double y, double hoogte, double breedte, double lengte, Widget child) {
    final t = Matrix4.translationValues(0, 0, -hoogte);
    t.multiply(Matrix4.rotationZ(-_draai));
    t.multiply(Matrix4.rotationX(_kanteling));
    return Positioned(
      left: x - breedte / 2,
      top: y - lengte,
      width: breedte,
      height: lengte,
      child: IgnorePointer(child: Transform(alignment: Alignment.bottomCenter, transform: t, child: child)),
    );
  }

  Widget _speld(Paard p, bool gekozen) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Container(
          decoration: const BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x59172318), blurRadius: 10, offset: Offset(0, 6))]),
          child: Container(
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: gekozen ? K.accent : K.wit, width: 3)),
            child: PaardAvatar(p, grootte: gekozen ? 40 : 32),
          ),
        ),
        const SizedBox(height: 3),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(color: gekozen ? K.groen : const Color(0xEBFFFFFF), borderRadius: BorderRadius.circular(99)),
          child: Text(p.naam, style: tekst(11, color: gekozen ? K.wit : K.groen, weight: FontWeight.w700), overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }

  // ---------------- Panelen ----------------
  Widget _infoPaneel(Stal? stal, Paard? paard, List<Paard> paarden) {
    final greep = Center(
      child: Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 12), decoration: BoxDecoration(color: const Color(0xFFCBD3C9), borderRadius: BorderRadius.circular(4))),
    );
    if (stal == null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        greep,
        Text('Tik op een stal', style: kop(20)),
        const SizedBox(height: 4),
        Text('Je ziet dan meteen het paard, de dekens en het voer. Sleep om de stal te draaien.', style: tekst(14, color: const Color(0xFF4F5E54))),
      ]);
    }
    if (paard == null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        greep,
        Text('Stal ${stal.nummer} is vrij', style: kop(22)),
        const SizedBox(height: 4),
        Text('Wijs een bestaand paard toe of maak een nieuw paard aan.', style: tekst(14, color: const Color(0xFF4F5E54))),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: FilledButton(onPressed: () => _toewijzen(stal, paarden), child: const Text('Paard toewijzen'))),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PaardFormulier(stalId: stal.id))),
              child: const Text('Nieuw paard'),
            ),
          ),
        ]),
      ]);
    }
    final meta = [if (paard.ras != null && paard.ras!.isNotEmpty) paard.ras!, if (paard.leeftijd != null) '${paard.leeftijd} jaar', 'Stal ${stal.nummer}'].join(' · ');
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      greep,
      Row(children: [
        PaardAvatar(paard, grootte: 48),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(paard.naam, style: kop(22)),
            Text(meta, style: tekst(13, color: const Color(0xFF4F5E54))),
          ]),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(44, 44)),
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PaardScherm(paardId: paard.id))),
          child: const Text('Open kaart'),
        ),
      ]),
      const SizedBox(height: 12),
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
        childAspectRatio: 2.9,
        children: [
          Labelveld(label: 'DEKEN OCHTEND', waarde: paard.dekenOchtend ?? '', achter: K.geelZacht, labelKleur: K.geelTekst),
          Labelveld(label: 'DEKEN MIDDAG', waarde: paard.dekenMiddag ?? '', achter: K.blauwZacht, labelKleur: K.blauwTekst),
          Labelveld(label: 'VOER OCHTEND', waarde: paard.voerOchtend, achter: K.groenZacht, labelKleur: K.groenTekst),
          Labelveld(label: 'VOER AVOND', waarde: paard.voerAvond, achter: K.groenZacht, labelKleur: K.groenTekst),
        ],
      ),
    ]);
  }

  Widget _bewerkPaneel(List<Stal> stallen) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text('Bewerkstand', style: kop(22)),
      const SizedBox(height: 4),
      Text('Sleep stallen en weides naar hun plek. Houd een stal ingedrukt om hem te verwijderen.',
          style: tekst(14, color: const Color(0xFF4F5E54))),
      const SizedBox(height: 14),
      Row(children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: () async {
              final nummer = stallen.isEmpty ? 1 : stallen.map((s) => s.nummer).reduce(math.max) + 1;
              var y = 0.0;
              for (final s in stallen) {
                y = math.max(y, s.y + s.diepte);
              }
              try {
                await Db.nieuweStal(nummer, 10, y + 20);
              } catch (e) {
                if (mounted) toonMelding(context, 'Toevoegen mislukt: $e', fout: true);
              }
            },
            icon: const Icon(Icons.add),
            label: const Text('Stal toevoegen'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: OutlinedButton(onPressed: _wisselBewerken, child: const Text('Klaar'))),
      ]),
    ]);
  }

  Future<void> _toewijzen(Stal stal, List<Paard> paarden) async {
    final keuze = await showModalBottomSheet<Paard>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 8), child: Text('Welk paard gaat naar stal ${stal.nummer}?', style: kop(18))),
            if (paarden.isEmpty) Padding(padding: const EdgeInsets.all(20), child: Text('Er zijn nog geen paarden.', style: tekst(14, color: K.grijs))),
            for (final p in paarden)
              ListTile(
                leading: PaardAvatar(p, grootte: 40),
                title: Text(p.naam),
                subtitle: Text(p.stalId == null ? 'Nog geen stal' : 'Verhuist uit zijn huidige stal'),
                onTap: () => Navigator.pop(c, p),
              ),
          ],
        ),
      ),
    );
    if (keuze == null) return;
    try {
      await Db.zetPaardInStal(keuze.id, stal.id);
    } catch (e) {
      if (mounted) toonMelding(context, 'Toewijzen mislukt: $e', fout: true);
    }
  }

  Future<void> _verwijderStal(Stal s, Paard? paard) async {
    final ok = await bevestig(context, 'Stal ${s.nummer} verwijderen?',
        paard == null ? 'De stal verdwijnt van de plattegrond.' : '${paard.naam} staat hier nu. Het paard blijft bestaan maar heeft daarna geen stal.',
        ja: 'Verwijderen');
    if (!ok) return;
    try {
      await Db.verwijderStal(s.id);
      if (_gekozenStal == s.id) setState(() => _gekozenStal = null);
    } catch (e) {
      if (mounted) toonMelding(context, 'Verwijderen mislukt: $e', fout: true);
    }
  }
}

class _Boom extends StatelessWidget {
  const _Boom();
  @override
  Widget build(BuildContext context) => Column(mainAxisAlignment: MainAxisAlignment.end, children: [
        Container(
          width: 34,
          height: 38,
          decoration: const BoxDecoration(
            borderRadius: BorderRadius.all(Radius.elliptical(17, 19)),
            gradient: RadialGradient(center: Alignment(-0.35, -0.4), radius: 0.9, colors: [Color(0xFF3E8049), Color(0xFF24562E)]),
          ),
        ),
        Container(width: 5, height: 14, color: const Color(0xFF6B4A2C)),
      ]);
}

/// Wit houten hek: palen met een bovenlat.
class _Hek extends CustomPainter {
  final bool horizontaal;
  _Hek({required this.horizontaal});

  @override
  void paint(Canvas canvas, Size size) {
    final verf = Paint()..color = const Color(0xFFF4F0E4);
    if (horizontaal) {
      canvas.drawRect(Rect.fromLTWH(0, 0, size.width, 2), verf);
      canvas.drawRect(Rect.fromLTWH(0, size.height - 2, size.width, 2), verf);
      canvas.drawRect(Rect.fromLTWH(0, size.height * 0.5, size.width, 1.5), verf);
      for (double x = 0; x <= size.width; x += 16) {
        canvas.drawRect(Rect.fromLTWH(x, 0, 3, size.height), verf);
      }
    } else {
      canvas.drawRect(Rect.fromLTWH(0, 0, 2, size.height), verf);
      canvas.drawRect(Rect.fromLTWH(size.width - 2, 0, 2, size.height), verf);
      canvas.drawRect(Rect.fromLTWH(size.width * 0.5, 0, 1.5, size.height), verf);
      for (double y = 0; y <= size.height; y += 16) {
        canvas.drawRect(Rect.fromLTWH(0, y, size.width, 3), verf);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _Hek old) => old.horizontaal != horizontaal;
}

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../db.dart';
import '../demo.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'paard.dart';

/// Soorten kaartonderdelen die een beheerder kan toevoegen.
class _Soort {
  final String code, label;
  final String? naam;
  final IconData icoon;
  final Size maat;
  const _Soort(this.code, this.label, this.naam, this.icoon, this.maat);
}

const _soorten = [
  _Soort('stal', 'Stal', null, Icons.door_sliding_outlined, Size(56, 70)),
  _Soort('weide', 'Weide', 'Weide', Icons.grass_rounded, Size(180, 120)),
  _Soort('paddock', 'Paddock', 'Paddock', Icons.crop_square_rounded, Size(110, 110)),
  _Soort('bak', 'Rijbak', 'Rijbak', Icons.sports_score_outlined, Size(180, 84)),
  _Soort('ruimte', 'Ruimte', 'Voerkamer', Icons.inventory_2_outlined, Size(80, 44)),
  _Soort('schuur', 'Schuur', 'Schuur', Icons.warehouse_outlined, Size(310, 206)),
  _Soort('gangpad', 'Gangpad', 'Gangpad', Icons.horizontal_rule_rounded, Size(290, 36)),
  _Soort('ingang', 'Ingang', 'Ingang', Icons.login_rounded, Size(64, 30)),
  _Soort('parkeren', 'Parkeren', 'Parkeren', Icons.local_parking_rounded, Size(130, 56)),
];

/// Grasgroen: de achtergrond van het hele scherm, zodat de kaart naadloos doorloopt.
const _gras = Color(0xFF7EAA5A);

_Soort _soortVan(String code) => _soorten.firstWhere((s) => s.code == code, orElse: () => _soorten[1]);

/// 3D-plattegrond van de stal. Slepen draait de kaart, knijpen zoomt.
/// Beheerders bouwen in de bewerkstand de hele kaart: stallen, weides, rijbak, ruimtes, bomen.
class PlattegrondScherm extends StatefulWidget {
  const PlattegrondScherm({super.key});
  @override
  State<PlattegrondScherm> createState() => _PlattegrondSchermState();
}

class _PlattegrondSchermState extends State<PlattegrondScherm> with SingleTickerProviderStateMixin {
  static const _standaardDraai = -38 * math.pi / 180;
  static const _standaardKanteling = 54 * math.pi / 180;

  double _draai = _standaardDraai;
  double _kanteling = _standaardKanteling;
  double _zoom = 1;
  double _zoomStart = 1;

  late final AnimationController _anim;
  double _vanDraai = 0, _naarDraai = 0, _vanKant = 0, _naarKant = 0;

  String? _gekozenStal; // bekijkstand
  bool _bewerken = false;
  String? _bewerkId; // bewerkstand: geselecteerd onderdeel
  final _verplaatst = <String, Offset>{};
  final _maat = <String, Size>{};
  final _naamVeld = TextEditingController();
  Timer? _naamTimer;

  // Bewerkstand: plat bovenaanzicht met een vrije camera die nooit vanzelf beweegt.
  static const _wereld = 6000.0; // grootte van de tekenvloer
  static const _nul = 3000.0; // kaartcoördinaat 0,0 ligt midden op de tekenvloer
  final _tc = TransformationController();
  Size _beeld = Size.zero;
  bool _snappen = true;

  // Bekijken: platte kaart van bovenaf (standaard) of 3D
  bool _drieD = false;
  bool _middag = DateTime.now().hour >= 12; // welke deken en welk voer de kaart toont
  final _tcKijk = TransformationController();
  Size _beeldKijk = Size.zero;
  bool _kijkGepast = false;
  int _detail = 0; // 0 = overzicht, 1 = deken als tekst, 2 = ook voer
  bool _paneelDicht = false; // bewerkmenu ingeklapt
  final _ruw = <String, Offset>{}; // plek zonder snappen, tijdens het slepen
  Size? _ruwMaat; // maat zonder snappen, tijdens het vergroten
  double? _gidsX, _gidsY; // hulplijnen (kaartcoördinaten)
  List<Stal> _laatsteStallen = const [];
  List<KaartElement> _laatsteElementen = const [];
  List<Paard> _laatstePaarden = const [];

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
    // Demo: met ?stal=3 is stal 3 gekozen, met ?bewerk=1 start de bewerkstand (voor schermafbeeldingen)
    if (isDemo) {
      final q = Uri.base.queryParameters;
      if (q['stal'] != null) _gekozenStal = 'demo-s${q['stal']}';
      if (q['weergave'] == '3d') _drieD = true;
      if (q['tijd'] == 'middag') _middag = true;
      if (q['tijd'] == 'ochtend') _middag = false;
      if (q['bewerk'] == '1') {
        _bewerken = true;
        _kanteling = 0;
        _draai = 0;
      }
    }
    // De hoekgreep blijft even groot op het scherm, ook als je inzoomt
    _tc.addListener(() {
      if (_bewerken && _bewerkId != null && mounted) setState(() {});
    });
    // Meer details op de stallen naarmate je verder inzoomt
    _tcKijk.addListener(() {
      final z = _tcKijk.value.getMaxScaleOnAxis();
      final d = z < 1.25 ? 0 : (z < 1.9 ? 1 : 2);
      if (d != _detail && mounted) setState(() => _detail = d);
    });
  }

  @override
  void dispose() {
    _anim.dispose();
    _tc.dispose();
    _tcKijk.dispose();
    _naamVeld.dispose();
    _naamTimer?.cancel();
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
    setState(() {
      _bewerken = !_bewerken;
      _bewerkId = null;
    });
    if (_bewerken) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _pasPassend());
    } else {
      _animeer(_standaardDraai, _standaardKanteling);
    }
  }

  /// Het deel van het scherm dat niet onder de kop en het paneel valt.
  Rect get _zichtbaar => Rect.fromLTRB(12, 110, _beeld.width - 12, math.max(_beeld.height - (_paneelDicht ? 190 : 340), 230));

  /// Camera zo zetten dat de hele kaart in beeld is.
  void _pasPassend() {
    if (_beeld.isEmpty) return;
    Rect? r;
    for (final s in _laatsteStallen) {
      final v = _plek(s.id, s.x, s.y) & _grootte(s.id, s.breedte, s.diepte);
      r = r == null ? v : r.expandToInclude(v);
    }
    for (final e in _laatsteElementen) {
      final v = _plek(e.id, e.x, e.y) & _grootte(e.id, e.breedte, e.diepte);
      r = r == null ? v : r.expandToInclude(v);
    }
    final vak = (r ?? const Rect.fromLTWH(0, 0, 300, 300)).inflate(20).shift(const Offset(_nul, _nul));
    final zicht = _zichtbaar;
    final schaal = math.min(zicht.width / vak.width, zicht.height / vak.height).clamp(0.25, 3.0);
    final tx = zicht.left + (zicht.width - vak.width * schaal) / 2 - vak.left * schaal;
    final ty = zicht.top + (zicht.height - vak.height * schaal) / 2 - vak.top * schaal;
    _tc.value = Matrix4.translationValues(tx, ty, 0)..multiply(Matrix4.diagonal3Values(schaal, schaal, 1));
  }

  // Diepte van een punt in de kaart: groter = verder weg (wordt eerder getekend).
  double _diepte(double x, double y, double z, double cx, double cy) {
    final px = x - cx, py = y - cy;
    final y1 = px * math.sin(_draai) + py * math.cos(_draai);
    return -math.sin(_kanteling) * y1 + math.cos(_kanteling) * z;
  }

  /// Plaats en maat, met lokale wijzigingen die nog onderweg zijn naar de database.
  /// Zodra de database dezelfde waarde heeft, vervalt de lokale wijziging.
  Offset _plek(String id, double x, double y) {
    final lokaal = _verplaatst[id];
    if (lokaal != null && (lokaal.dx - x).abs() < 0.5 && (lokaal.dy - y).abs() < 0.5) _verplaatst.remove(id);
    return _verplaatst[id] ?? Offset(x, y);
  }

  Size _grootte(String id, double w, double d) {
    final lokaal = _maat[id];
    if (lokaal != null && (lokaal.width - w).abs() < 0.5 && (lokaal.height - d).abs() < 0.5) _maat.remove(id);
    return _maat[id] ?? Size(w, d);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _gras,
      child: StreamBuilder<List<KaartElement>>(
        stream: Db.elementen(),
        builder: (context, elSnap) {
          final elementen = elSnap.data ?? const <KaartElement>[];
          return StreamBuilder<List<Stal>>(
            stream: Db.stallen(),
            builder: (context, stalSnap) {
              final stallen = stalSnap.data ?? const <Stal>[];
              return StreamBuilder<List<Paard>>(
                stream: Db.paarden(),
                builder: (context, paardSnap) {
                  final paarden = paardSnap.data ?? const <Paard>[];
                  final perStal = {for (final p in paarden) if (p.stalId != null) p.stalId!: p};
                  final admin = Db.profiel.value?.isAdmin ?? false;
                  _laatsteStallen = stallen;
                  _laatstePaarden = paarden;
                  _laatsteElementen = elementen;
                  Stal? gekozen;
                  Stal? bewerkStal;
                  KaartElement? bewerkElement;
                  for (final s in stallen) {
                    if (s.id == _gekozenStal) gekozen = s;
                    if (s.id == _bewerkId) bewerkStal = s;
                  }
                  for (final e in elementen) {
                    if (e.id == _bewerkId) bewerkElement = e;
                  }

                  return Stack(
                    children: [
                      if (_bewerken)
                        Positioned.fill(child: _editor(stallen, elementen, perStal))
                      else if (_drieD)
                        Positioned(left: 0, right: 0, top: 60, bottom: 230, child: _scene(stallen, elementen, perStal))
                      else
                        Positioned.fill(child: _platteKaart(stallen, elementen, perStal)),
                      if (_bewerken)
                        Positioned(
                          right: 16,
                          top: 120,
                          child: Glas(
                            padding: const EdgeInsets.all(4),
                            child: Column(mainAxisSize: MainAxisSize.min, children: [
                              IconButton(
                                tooltip: 'Alles in beeld',
                                onPressed: _pasPassend,
                                icon: const Icon(Icons.fit_screen_rounded, color: K.groen),
                              ),
                              Material(
                                color: _snappen ? K.groen : Colors.transparent,
                                shape: const CircleBorder(),
                                child: IconButton(
                                  tooltip: _snappen ? 'Snappen staat aan' : 'Snappen staat uit',
                                  isSelected: _snappen,
                                  onPressed: () {
                                    setState(() => _snappen = !_snappen);
                                    toonMelding(context, _snappen ? 'Snappen aan: onderdelen klikken aan elkaar vast' : 'Snappen uit: vrij verplaatsen');
                                  },
                                  icon: Icon(_snappen ? Icons.link_rounded : Icons.link_off_rounded, color: _snappen ? K.wit : K.groen),
                                ),
                              ),
                            ]),
                          ),
                        ),
                      Positioned(
                        left: 16,
                        right: 16,
                        top: 44,
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Flexible(
                            child: Glas(
                              radius: BorderRadius.circular(22),
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text('${Db.instellingen.value?.stalNaam ?? 'Stal'} · ${perStal.length} van ${stallen.length} bezet',
                                    style: tekst(12, color: const Color(0xFF3E4C42), weight: FontWeight.w500)),
                                Text(_bewerken ? 'Kaart bewerken' : 'Plattegrond', style: kop(22)),
                              ]),
                            ),
                          ),
                          const Spacer(),
                          if (admin)
                            Glas(
                              child: IconButton(
                                tooltip: _bewerken ? 'Klaar met bewerken' : 'Kaart bewerken',
                                onPressed: _wisselBewerken,
                                icon: Icon(_bewerken ? Icons.check_rounded : Icons.edit_outlined, color: K.groen),
                              ),
                            ),
                        ]),
                      ),
                      if (!_bewerken && !_drieD) ..._platteKnoppen(),
                      if (!_bewerken && _drieD)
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
                                  onTap: () => setState(() => _drieD = false),
                                  child: SizedBox(
                                    width: 44,
                                    height: 44,
                                    child: Center(child: Text('2D', style: tekst(13, color: K.wit, weight: FontWeight.w700))),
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
                          child: AnimatedSize(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            alignment: Alignment.bottomCenter,
                            child: !_bewerken
                                ? _infoPaneel(gekozen, gekozen == null ? null : perStal[gekozen.id], paarden)
                                : _inklapbaar(
                                    titel: bewerkStal != null
                                        ? 'Stal ${bewerkStal.nummer}'
                                        : bewerkElement != null
                                            ? ((bewerkElement.naam?.isNotEmpty ?? false) ? bewerkElement.naam! : _soortVan(bewerkElement.soort).label)
                                            : 'Toevoegen',
                                    vast: bewerkStal?.vergrendeld ?? bewerkElement?.vergrendeld ?? false,
                                    inhoud: bewerkStal != null
                                        ? _stalBewerken(bewerkStal, stallen, perStal[bewerkStal.id])
                                        : bewerkElement != null
                                            ? _elementBewerken(bewerkElement)
                                            : _toevoegPaneel(stallen, elementen),
                                  ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          );
        },
      ),
    );
  }


  // ---------------- Bekijken: platte kaart van bovenaf ----------------
  /// Zwevende knoppen bij de platte kaart: ochtend/middag, zoomen, alles in beeld, 3D.
  List<Widget> _platteKnoppen() => [
        Positioned(
          left: 16,
          top: 128,
          child: Glas(
            padding: const EdgeInsets.all(4),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              for (final (middag, label, icoon) in [(false, 'Ochtend', Icons.wb_sunny_outlined), (true, 'Middag', Icons.nightlight_outlined)])
                Semantics(
                  button: true,
                  selected: _middag == middag,
                  child: GestureDetector(
                    onTap: () => setState(() => _middag = middag),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(color: _middag == middag ? K.groen : Colors.transparent, borderRadius: BorderRadius.circular(99)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(icoon, size: 16, color: _middag == middag ? K.wit : K.groen),
                        const SizedBox(width: 6),
                        Text(label, style: tekst(13, color: _middag == middag ? K.wit : K.groen, weight: FontWeight.w700)),
                      ]),
                    ),
                  ),
                ),
            ]),
          ),
        ),
        Positioned(
          right: 16,
          bottom: 250,
          child: Glas(
            padding: const EdgeInsets.all(4),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              IconButton(tooltip: 'Inzoomen', onPressed: () => _zoomKijk(1.4), icon: const Icon(Icons.add_rounded, color: K.groen)),
              IconButton(tooltip: 'Uitzoomen', onPressed: () => _zoomKijk(1 / 1.4), icon: const Icon(Icons.remove_rounded, color: K.groen)),
              IconButton(tooltip: 'Alle stallen in beeld', onPressed: _pasKijk, icon: const Icon(Icons.center_focus_strong_rounded, color: K.groen)),
              Material(
                color: K.groen,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () {
                    setState(() {
                      _drieD = true;
                      _draai = 0;
                      _kanteling = 0;
                    });
                    _animeer(_standaardDraai, _standaardKanteling);
                  },
                  child: SizedBox(width: 44, height: 44, child: Center(child: Text('3D', style: tekst(13, color: K.wit, weight: FontWeight.w700)))),
                ),
              ),
            ]),
          ),
        ),
      ];

  /// Zichtbaar deel van het scherm bij de platte kaart (onder de knoppen, boven het paneel).
  Rect get _zichtKijk => Rect.fromLTRB(6, 186, _beeldKijk.width - 6, math.max(_beeldKijk.height - 240, 320));

  void _zoomKijk(double factor) {
    if (_beeldKijk.isEmpty) return;
    final huidig = _tcKijk.value.getMaxScaleOnAxis();
    final f = (huidig * factor).clamp(0.3, 5.0) / huidig;
    final c = _zichtKijk.center;
    final m = Matrix4.translationValues(c.dx, c.dy, 0)
      ..multiply(Matrix4.diagonal3Values(f, f, 1))
      ..multiply(Matrix4.translationValues(-c.dx, -c.dy, 0))
      ..multiply(_tcKijk.value);
    _tcKijk.value = m;
  }

  /// Camera zo zetten dat alle stallen groot in beeld zijn.
  void _pasKijk() {
    if (_beeldKijk.isEmpty) return;
    Rect? r;
    final bron = _laatsteStallen.isNotEmpty
        ? [for (final s in _laatsteStallen) Rect.fromLTWH(s.x, s.y, s.breedte, s.diepte)]
        : [for (final e in _laatsteElementen) Rect.fromLTWH(e.x, e.y, e.breedte, e.diepte)];
    for (final v in bron) {
      r = r == null ? v : r.expandToInclude(v);
    }
    final vak = (r ?? const Rect.fromLTWH(0, 0, 300, 300)).inflate(8).shift(const Offset(_nul, _nul));
    final zicht = _zichtKijk;
    final schaal = math.min(zicht.width / vak.width, zicht.height / vak.height).clamp(0.3, 3.0);
    final tx = zicht.left + (zicht.width - vak.width * schaal) / 2 - vak.left * schaal;
    final ty = zicht.top + (zicht.height - vak.height * schaal) / 2 - vak.top * schaal;
    _tcKijk.value = Matrix4.translationValues(tx, ty, 0)..multiply(Matrix4.diagonal3Values(schaal, schaal, 1));
  }

  Widget _platteKaart(List<Stal> stallen, List<KaartElement> elementen, Map<String, Paard> perStal) {
    const volgorde = ['parkeren', 'schuur', 'weide', 'bak', 'paddock', 'ruimte', 'gangpad', 'ingang', 'boom'];
    final gesorteerd = [...elementen]..sort((a, b) => volgorde.indexOf(a.soort).compareTo(volgorde.indexOf(b.soort)));
    final admin = Db.profiel.value?.isAdmin ?? false;
    final items = <Widget>[];
    for (final e in gesorteerd) {
      items.add(Positioned(left: e.x + _nul, top: e.y + _nul, width: e.breedte, height: e.diepte, child: IgnorePointer(child: _vloerPlat(e))));
    }
    for (final st in stallen) {
      items.add(Positioned(
        left: st.x + _nul,
        top: st.y + _nul,
        width: st.breedte,
        height: st.diepte,
        child: _StalTegel(
          stal: st,
          paard: perStal[st.id],
          gekozen: st.id == _gekozenStal,
          detail: _detail,
          middag: _middag,
          admin: admin,
          onTap: () => setState(() => _gekozenStal = st.id),
        ),
      ));
    }

    return LayoutBuilder(builder: (context, c) {
      _beeldKijk = c.biggest;
      if (!_kijkGepast && (stallen.isNotEmpty || elementen.isNotEmpty)) {
        _kijkGepast = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _pasKijk();
          // Demo: ?zoom=2 zoomt in (voor schermafbeeldingen van de details)
          final z = isDemo ? double.tryParse(Uri.base.queryParameters['zoom'] ?? '') : null;
          if (z != null) _zoomKijk(z);
        });
      }
      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => setState(() => _gekozenStal = null),
        child: InteractiveViewer(
          transformationController: _tcKijk,
          constrained: false,
          minScale: 0.3,
          maxScale: 5,
          boundaryMargin: const EdgeInsets.all(double.infinity),
          child: SizedBox(
            width: _wereld,
            height: _wereld,
            child: Stack(children: [
              Positioned.fill(child: IgnorePointer(child: _textuur('gras', schaal: 2.0))),
              ...items,
            ]),
          ),
        ),
      );
    });
  }

  /// Onderdelen van bovenaf, met zachte schaduwen zodat wanden en hekken iets opstaan.
  Widget _vloerPlat(KaartElement e) {
    const schaduw = [BoxShadow(color: Color(0x40142010), blurRadius: 8, offset: Offset(3, 4))];
    const hek = Color(0xFFF7F3EA);
    final naam = (e.naam ?? '').toLowerCase();
    switch (e.soort) {
      case 'schuur':
        return Container(
          decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Color(0x47142010), blurRadius: 14, offset: Offset(5, 7))]),
          foregroundDecoration: BoxDecoration(border: Border.all(color: const Color(0xFFF2EEE6), width: 7)),
          child: Stack(fit: StackFit.expand, children: [
            _vloer3d(e),
            // schaduw langs de binnenkant van de muren
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment(-0.6, -0.6), colors: [Color(0x33000000), Color(0x00000000)]),
              ),
            ),
          ]),
        );
      case 'ruimte':
        return Container(
          decoration: const BoxDecoration(boxShadow: schaduw),
          foregroundDecoration: BoxDecoration(border: Border.all(color: const Color(0xFFF2EEE6), width: 4)),
          child: _vloer3d(e),
        );
      case 'weide':
      case 'bak':
        return Container(
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(4), boxShadow: schaduw),
          foregroundDecoration: BoxDecoration(border: Border.all(color: hek, width: 3), borderRadius: BorderRadius.circular(4)),
          child: ClipRRect(borderRadius: BorderRadius.circular(4), child: _vloer3d(e)),
        );
      case 'paddock':
        if (naam.contains('longeer') || naam.contains('kraal') || naam.contains('rond')) {
          // Longeerkraal: rond
          return Container(
            decoration: const BoxDecoration(shape: BoxShape.circle, boxShadow: schaduw),
            foregroundDecoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: hek, width: 3)),
            child: ClipOval(child: _vloer3d(e)),
          );
        }
        return Container(
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(4), boxShadow: schaduw),
          foregroundDecoration: BoxDecoration(border: Border.all(color: hek, width: 3), borderRadius: BorderRadius.circular(4)),
          child: ClipRRect(borderRadius: BorderRadius.circular(4), child: _vloer3d(e)),
        );
      case 'ingang':
        final liggend = e.breedte >= e.diepte;
        Widget pilaar() => Container(
              width: 9,
              height: 9,
              decoration: const BoxDecoration(color: Color(0xFFF2EEE6), boxShadow: [BoxShadow(color: Color(0x55142010), blurRadius: 4, offset: Offset(2, 3))]),
            );
        return Stack(clipBehavior: Clip.none, fit: StackFit.expand, children: [
          _vloer3d(e),
          Align(alignment: liggend ? Alignment.centerLeft : Alignment.topCenter, child: pilaar()),
          Align(alignment: liggend ? Alignment.centerRight : Alignment.bottomCenter, child: pilaar()),
          Center(
            child: RotatedBox(
              quarterTurns: liggend ? 0 : 1,
              child: Text((e.naam ?? 'Ingang').toUpperCase(),
                  style: tekst(8, color: const Color(0xFF4F4128), weight: FontWeight.w800).copyWith(letterSpacing: 1.5)),
            ),
          ),
        ]);
      case 'parkeren':
        return Container(
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(4), boxShadow: schaduw),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Stack(fit: StackFit.expand, children: [
              _vloer3d(e),
              Positioned(
                left: 5,
                top: 5,
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(color: const Color(0xFF1F5FBF), borderRadius: BorderRadius.circular(3), border: Border.all(color: K.wit, width: 1.2)),
                  alignment: Alignment.center,
                  child: const Text('P', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900, height: 1)),
                ),
              ),
            ]),
          ),
        );
      default:
        return _vloer3d(e);
    }
  }

  // ---------------- De 3D-scène (maquette-stijl) ----------------
  // Licht valt van linksboven (in kaartrichting): vlakken naar links/achter zijn lichter,
  // vlakken naar rechts/voor donkerder, en schaduwen vallen naar rechtsonder.
  static Color _tint(Color c, double f) => f >= 0 ? Color.lerp(c, const Color(0xFFFFFFFF), f)! : Color.lerp(c, const Color(0xFF000000), -f)!;

  /// Textuur die herhaalt; schaal bepaalt hoe groot de korrel lijkt.
  static Widget _textuur(String naam, {double schaal = 2.4, BorderRadius? hoek, Widget? child}) => Container(
        decoration: BoxDecoration(
          borderRadius: hoek,
          image: DecorationImage(
            image: AssetImage('assets/tex/$naam.png'),
            repeat: ImageRepeat.repeat,
            scale: schaal,
            filterQuality: FilterQuality.medium,
          ),
        ),
        child: child,
      );

  /// Zachte schaduw op de grond voor iets met deze voetafdruk en hoogte.
  static Widget _schaduw(Rect r, double hoogte, {double sterkte = 0.28}) {
    final verschuif = Offset(hoogte * 0.32, hoogte * 0.42);
    return Positioned.fromRect(
      rect: r.shift(verschuif),
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(2),
            boxShadow: [BoxShadow(color: Color.fromRGBO(20, 30, 15, sterkte), blurRadius: 4 + hoogte * 0.45, spreadRadius: -1)],
          ),
        ),
      ),
    );
  }

  /// Een blok (muur, pilaar) met vier zijvlakken en een bovenvlak, elk met eigen belichting.
  void _blok(List<(double, Widget)> vlakken, Rect r, double hoogte, Color basis, double cx, double cy,
      {Widget? voorkant, Widget? zijkant, bool zijden = true}) {
    final x = r.left, y = r.top, w = r.width, d = r.height;
    Widget vlak(Color c, Widget? extra) => IgnorePointer(child: Container(color: c, child: extra));
    if (zijden) {
      // achter (naar -y): licht
      vlakken.add((
        _diepte(x + w / 2, y, -hoogte / 2, cx, cy),
        Positioned(
            left: x,
            top: y,
            width: w,
            height: hoogte,
            child: Transform(alignment: Alignment.topCenter, transform: Matrix4.rotationX(-math.pi / 2), child: vlak(_tint(basis, 0.10), voorkant))),
      ));
      // voor (naar +y): donker
      vlakken.add((
        _diepte(x + w / 2, y + d, -hoogte / 2, cx, cy),
        Positioned(
            left: x,
            top: y + d - hoogte,
            width: w,
            height: hoogte,
            child: Transform(alignment: Alignment.bottomCenter, transform: Matrix4.rotationX(math.pi / 2), child: vlak(_tint(basis, -0.16), voorkant))),
      ));
      // links (naar -x): licht
      vlakken.add((
        _diepte(x, y + d / 2, -hoogte / 2, cx, cy),
        Positioned(
            left: x,
            top: y,
            width: hoogte,
            height: d,
            child: Transform(alignment: Alignment.centerLeft, transform: Matrix4.rotationY(math.pi / 2), child: vlak(_tint(basis, 0.04), zijkant))),
      ));
      // rechts (naar +x): donker
      vlakken.add((
        _diepte(x + w, y + d / 2, -hoogte / 2, cx, cy),
        Positioned(
            left: x + w - hoogte,
            top: y,
            width: hoogte,
            height: d,
            child: Transform(alignment: Alignment.centerRight, transform: Matrix4.rotationY(-math.pi / 2), child: vlak(_tint(basis, -0.24), zijkant))),
      ));
    }
    // bovenkant
    vlakken.add((
      _diepte(x + w / 2, y + d / 2, -hoogte, cx, cy) - 0.01,
      Positioned(
        left: x,
        top: y,
        width: w,
        height: d,
        child: IgnorePointer(child: Transform(transform: Matrix4.translationValues(0, 0, -hoogte), child: Container(color: _tint(basis, 0.28)))),
      ),
    ));
  }

  Widget _scene(List<Stal> stallen, List<KaartElement> elementen, Map<String, Paard> perStal) {
    const marge = 40.0;
    var minX = double.infinity, minY = double.infinity, maxX = -double.infinity, maxY = -double.infinity;
    void neem(Offset p, Size m) {
      minX = math.min(minX, p.dx);
      minY = math.min(minY, p.dy);
      maxX = math.max(maxX, p.dx + m.width);
      maxY = math.max(maxY, p.dy + m.height);
    }

    for (final s in stallen) {
      neem(Offset(s.x, s.y), Size(s.breedte, s.diepte));
    }
    for (final e in elementen) {
      neem(Offset(e.x, e.y), Size(e.breedte, e.diepte));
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
    final schaduwen = <Widget>[];
    final vlakken = <(double, Widget)>[];

    // Gras rondom, ver doorlopend zodat je geen rand ziet
    vloeren.add(Positioned(left: -1200, top: -1200, width: w + 2400, height: h + 2400, child: IgnorePointer(child: _textuur('gras', schaal: 2.0))));

    const volgorde = ['parkeren', 'schuur', 'weide', 'bak', 'paddock', 'ruimte', 'gangpad', 'ingang', 'boom'];
    final gesorteerd = [...elementen]..sort((a, b) => volgorde.indexOf(a.soort).compareTo(volgorde.indexOf(b.soort)));
    const wit = Color(0xFFEFEBE4);
    for (final e in gesorteerd) {
      final r = Rect.fromLTWH(e.x + ox, e.y + oy, e.breedte, e.diepte);
      vloeren.add(Positioned.fromRect(rect: r, child: IgnorePointer(child: _vloer3d(e))));
      switch (e.soort) {
        case 'schuur':
          // Maquette: alleen achter- en linkerwand, met ramen, zodat je erin kijkt
          const dik = 6.0, hoog = 48.0;
          final ramenH = Row(children: [
            for (var i = 0; i < math.max(1, (r.width / 60).floor()); i++)
              Expanded(
                child: Container(
                  margin: const EdgeInsets.fromLTRB(6, 12, 6, 14),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF3B4B52), Color(0xFF61757D), Color(0xFF34434A)]),
                  ),
                ),
              ),
          ]);
          final ramenV = Column(children: [
            for (var i = 0; i < math.max(1, (r.height / 60).floor()); i++)
              Expanded(
                child: Container(
                  margin: const EdgeInsets.fromLTRB(14, 6, 12, 6),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF3B4B52), Color(0xFF61757D), Color(0xFF34434A)]),
                  ),
                ),
              ),
          ]);
          final achter = Rect.fromLTWH(r.left - dik, r.top - dik, r.width + dik, dik);
          final links = Rect.fromLTWH(r.left - dik, r.top, dik, r.height);
          schaduwen.add(_schaduw(achter, hoog * 0.5, sterkte: 0.18));
          schaduwen.add(_schaduw(links, hoog * 0.5, sterkte: 0.18));
          _blok(vlakken, achter, hoog, wit, cx, cy, voorkant: ramenH);
          _blok(vlakken, links, hoog, wit, cx, cy, zijkant: ramenV);
        case 'ruimte':
          const dik = 4.0, hoog = 26.0;
          for (final rand in [
            Rect.fromLTWH(r.left, r.top, r.width, dik),
            Rect.fromLTWH(r.left, r.bottom - dik, r.width, dik),
            Rect.fromLTWH(r.left, r.top, dik, r.height),
            Rect.fromLTWH(r.right - dik, r.top, dik, r.height),
          ]) {
            schaduwen.add(_schaduw(rand, hoog * 0.6, sterkte: 0.16));
            _blok(vlakken, rand, hoog, wit, cx, cy);
          }
        case 'weide':
        case 'paddock':
        case 'bak':
          _muren(vlakken, r.left, r.top, r.width, r.height, e.soort == 'bak' ? 9 : 11, cx, cy, hek: true);
          schaduwen.add(Positioned.fromRect(
            rect: r.shift(const Offset(3, 4)),
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(border: Border.all(color: const Color(0x2A1E2A14), width: 2.5), borderRadius: BorderRadius.circular(4)),
              ),
            ),
          ));
        case 'ingang':
          const steen = Color(0xFFE8E3DA);
          for (final p in [Rect.fromLTWH(r.left - 4, r.center.dy - 5, 9, 10), Rect.fromLTWH(r.right - 5, r.center.dy - 5, 9, 10)]) {
            schaduwen.add(_schaduw(p, 30));
            _blok(vlakken, p, 30, steen, cx, cy);
          }
          vlakken.add((
            _diepte(r.center.dx, r.center.dy, -70, cx, cy),
            _bord(r.center.dx, r.center.dy, 34, 110, 30, _Bordje(e.naam ?? 'Ingang')),
          ));
        case 'parkeren':
          vlakken.add((
            _diepte(r.left + 10, r.top + 10, -40, cx, cy),
            _bord(r.left + 10, r.top + 10, 0, 24, 46, const _ParkeerBord()),
          ));
      }
    }

    // Stallen: strooisel, houten wanden met een bovenrand, een paard van bovenaf en een naamlabel
    const hout = Color(0xFFB98A5E);
    for (final s in stallen) {
      final r = Rect.fromLTWH(s.x + ox, s.y + oy, s.breedte, s.diepte);
      final paard = perStal[s.id];
      final gekozen = s.id == _gekozenStal;
      vloeren.add(Positioned.fromRect(
        rect: r,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _gekozenStal = s.id),
          child: Semantics(
            button: true,
            label: 'Stal ${s.nummer}${paard == null ? ', vrij' : ', ${paard.naam}'}',
            child: Stack(fit: StackFit.expand, children: [
              _textuur(paard == null ? 'beton' : 'stro', schaal: 3),
              if (paard != null) Padding(padding: EdgeInsets.all(math.min(r.width, r.height) * 0.12), child: CustomPaint(painter: _PaardVanBoven(paard.naam))),
              Positioned(
                left: 6,
                top: 5,
                child: Text('${s.nummer}', style: tekst(10, color: const Color(0xFF4A3A20), weight: FontWeight.w800)),
              ),
              if (gekozen) DecoratedBox(decoration: BoxDecoration(color: const Color(0x333FA34D), border: Border.all(color: K.accent, width: 3))),
            ]),
          ),
        ),
      ));
      const dik = 3.0, hoog = 17.0;
      final wanden = [
        Rect.fromLTWH(r.left, r.top, r.width, dik),
        Rect.fromLTWH(r.left, r.bottom - dik, r.width, dik),
        Rect.fromLTWH(r.left, r.top, dik, r.height),
        Rect.fromLTWH(r.right - dik, r.top, dik, r.height),
      ];
      schaduwen.add(_schaduw(r.deflate(1), hoog * 0.5, sterkte: 0.16));
      for (var i = 0; i < wanden.length; i++) {
        // Voorwand (naar het gangpad) iets lager, zoals een staldeur
        _blok(vlakken, wanden[i], i == 1 ? hoog * 0.75 : hoog, hout, cx, cy);
      }
      if (paard != null) {
        final lift = gekozen ? 40.0 : 30.0;
        vlakken.add((
          _diepte(r.center.dx, r.center.dy, -lift - 60, cx, cy),
          _bord(r.center.dx, r.center.dy, lift, 120, 34, _Label(paard, gekozen)),
        ));
      }
    }

    vlakken.sort((a, b) => b.$1.compareTo(a.$1));

    final m = Matrix4.identity()..setEntry(3, 2, 0.0011);
    m.multiply(Matrix4.diagonal3Values(_zoom, _zoom, _zoom));
    m.multiply(Matrix4.rotationX(-_kanteling));
    m.multiply(Matrix4.rotationZ(_draai));

    return LayoutBuilder(builder: (context, c) {
      final schaal = math.min(c.maxWidth / (w * 1.08), c.maxHeight / (h * 0.9)).clamp(0.25, 2.0);
      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onScaleStart: (_) => _zoomStart = _zoom,
        onScaleUpdate: (d) {
          _anim.stop();
          setState(() {
            _draai += d.focalPointDelta.dx * 0.008;
            _kanteling = (_kanteling - d.focalPointDelta.dy * 0.005).clamp(0.0, 1.2);
            if (d.pointerCount > 1) _zoom = (_zoomStart * d.scale).clamp(0.6, 2.4);
          });
        },
        child: Center(
          child: Transform.scale(
            scale: schaal,
            child: Transform(
              alignment: Alignment.center,
              transform: m,
              child: SizedBox(
                width: w,
                height: h,
                child: Stack(clipBehavior: Clip.none, children: [
                  ...vloeren,
                  ...schaduwen,
                  for (final v in vlakken) v.$2,
                ]),
              ),
            ),
          ),
        ),
      );
    });
  }

  /// Vloer van een kaartonderdeel in de 3D-weergave.
  Widget _vloer3d(KaartElement e) {
    final naam = e.naam ?? '';
    Widget label(Color kleur, {double grootte = 13}) => Center(
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Text(naam, textAlign: TextAlign.center, style: tekst(grootte, color: kleur, weight: FontWeight.w700), overflow: TextOverflow.ellipsis),
          ),
        );
    switch (e.soort) {
      case 'schuur':
        return _textuur('beton', schaal: 2.6);
      case 'gangpad':
        return Container(
          foregroundDecoration: const BoxDecoration(color: Color(0x14000000)),
          child: _textuur('beton', schaal: 2.6, child: Center(
            child: Text(naam.toUpperCase(), style: tekst(10, color: const Color(0xFF7E7666), weight: FontWeight.w800).copyWith(letterSpacing: 3)),
          )),
        );
      case 'weide':
        return _textuur('weide', schaal: 2.2, hoek: BorderRadius.circular(4), child: label(const Color(0xF2FFFFFF), grootte: 14));
      case 'bak':
        return _textuur('zand', schaal: 2.4, child: Stack(children: [
          const Positioned(left: 6, top: 0, bottom: 0, child: Center(child: Text('A', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF7A5F30))))),
          const Positioned(right: 6, top: 0, bottom: 0, child: Center(child: Text('C', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF7A5F30))))),
          Center(child: Container(height: 1.2, margin: const EdgeInsets.symmetric(horizontal: 22), color: const Color(0x66FFFFFF))),
          label(const Color(0xFF6B5530)),
        ]));
      case 'paddock':
        return _textuur('zand', schaal: 2.4, child: label(const Color(0xFF6B5530)));
      case 'ruimte':
        return _textuur('beton', schaal: 2.6, child: label(const Color(0xFF5E5A50), grootte: 11));
      case 'ingang':
        return _textuur('grind', schaal: 2.6);
      case 'parkeren':
        return Stack(fit: StackFit.expand, children: [
          _textuur('asfalt', schaal: 2.6),
          const CustomPaint(painter: _Parkeervakken(alleenLijnen: true)),
        ]);
      default:
        return const SizedBox.shrink();
    }
  }

  void _kies(String id) {
    if (_bewerkId == id) return;
    _naamTimer?.cancel();
    _naamVeld.text = '';
    setState(() => _bewerkId = id);
  }

  Future<void> _bewaarMaat(String id, bool isStal) async {
    final m = _maat[id];
    if (m == null) return;
    final rond = Size(m.width.roundToDouble(), m.height.roundToDouble());
    setState(() => _maat[id] = rond);
    final velden = {'breedte': rond.width, 'diepte': rond.height};
    try {
      if (isStal) {
        await Db.werkStalBij(id, velden);
      } else {
        await Db.werkElementBij(id, velden);
      }
    } catch (e) {
      if (mounted) {
        toonMelding(context, 'Opslaan mislukt: $e', fout: true);
        setState(() => _maat.remove(id));
      }
    }
  }

  /// Vloer in het bovenaanzicht van de bewerkstand: dezelfde texturen als in 3D.
  Widget _elementVloer(KaartElement e) => _vloer3d(e);

  /// Vier opstaande wanden rond een rechthoek. Een kleur van null laat die wand weg.
  void _muren(List<(double, Widget)> vlakken, double x, double y, double w, double d, double hoogte, double cx, double cy,
      {Color? achter, Color? voor, Color? links, Color? rechts, bool hek = false}) {
    Widget vlak(Color? kleur, {required bool horizontaal}) => IgnorePointer(
          child: hek ? CustomPaint(painter: _Hek(horizontaal: horizontaal)) : DecoratedBox(decoration: BoxDecoration(color: kleur)),
        );
    if (achter != null || hek) {
      vlakken.add((
        _diepte(x + w / 2, y, -hoogte / 2, cx, cy),
        Positioned(
            left: x,
            top: y,
            width: w,
            height: hoogte,
            child: Transform(alignment: Alignment.topCenter, transform: Matrix4.rotationX(-math.pi / 2), child: vlak(achter, horizontaal: true))),
      ));
    }
    if (voor != null || hek) {
      vlakken.add((
        _diepte(x + w / 2, y + d, -hoogte / 2, cx, cy),
        Positioned(
            left: x,
            top: y + d - hoogte,
            width: w,
            height: hoogte,
            child: Transform(alignment: Alignment.bottomCenter, transform: Matrix4.rotationX(math.pi / 2), child: vlak(voor, horizontaal: true))),
      ));
    }
    if (links != null || hek) {
      vlakken.add((
        _diepte(x, y + d / 2, -hoogte / 2, cx, cy),
        Positioned(
            left: x,
            top: y,
            width: hoogte,
            height: d,
            child: Transform(alignment: Alignment.centerLeft, transform: Matrix4.rotationY(math.pi / 2), child: vlak(links, horizontaal: false))),
      ));
    }
    if (rechts != null || hek) {
      vlakken.add((
        _diepte(x + w, y + d / 2, -hoogte / 2, cx, cy),
        Positioned(
            left: x + w - hoogte,
            top: y,
            width: hoogte,
            height: d,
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




  // ---------------- Snappen ----------------
  /// Randen en middens van alle andere onderdelen (behalve bomen), in kaartcoördinaten.
  List<Rect> _andere(String id) => [
        for (final s in _laatsteStallen)
          if (s.id != id) _plek(s.id, s.x, s.y) & _grootte(s.id, s.breedte, s.diepte),
        for (final e in _laatsteElementen)
          if (e.id != id && e.soort != 'boom') _plek(e.id, e.x, e.y) & _grootte(e.id, e.breedte, e.diepte),
      ];

  /// Beste verschuiving (kleiner dan de drempel) om een van [eigen] op een van [doelen] te leggen.
  (double, double?) _dichtste(List<double> eigen, List<double> doelen, double drempel) {
    double? beste;
    double? lijn;
    for (final a in eigen) {
      for (final b in doelen) {
        final d = b - a;
        if (d.abs() <= drempel && (beste == null || d.abs() < beste.abs())) {
          beste = d;
          lijn = b;
        }
      }
    }
    return (beste ?? 0, lijn);
  }

  /// Snapt een verschoven rechthoek aan de randen en middens van de andere onderdelen.
  Offset _snapPlek(String id, Rect r) {
    _gidsX = null;
    _gidsY = null;
    if (!_snappen) return r.topLeft;
    final drempel = 10 / _tc.value.getMaxScaleOnAxis();
    final andere = _andere(id);
    final xs = [for (final o in andere) ...[o.left, o.right, o.center.dx]];
    final ys = [for (final o in andere) ...[o.top, o.bottom, o.center.dy]];
    final (dx, gx) = _dichtste([r.left, r.right, r.center.dx], xs, drempel);
    final (dy, gy) = _dichtste([r.top, r.bottom, r.center.dy], ys, drempel);
    _gidsX = gx;
    _gidsY = gy;
    return r.topLeft + Offset(dx, dy);
  }

  /// Snapt de rechter- en onderrand bij het vergroten.
  Size _snapMaat(String id, Offset plek, Size m) {
    _gidsX = null;
    _gidsY = null;
    if (!_snappen) return m;
    final drempel = 10 / _tc.value.getMaxScaleOnAxis();
    final andere = _andere(id);
    final (dx, gx) = _dichtste([plek.dx + m.width], [for (final o in andere) ...[o.left, o.right]], drempel);
    final (dy, gy) = _dichtste([plek.dy + m.height], [for (final o in andere) ...[o.top, o.bottom]], drempel);
    _gidsX = gx;
    _gidsY = gy;
    return Size(m.width + dx, m.height + dy);
  }

  // ---------------- Bewerkstand: plat bovenaanzicht ----------------
  Widget _editor(List<Stal> stallen, List<KaartElement> elementen, Map<String, Paard> perStal) {
    final schaal = _tc.value.getMaxScaleOnAxis();
    final items = <Widget>[];
    Rect? selectie;
    bool selIsStal = false;
    bool selVast = false;

    const volgorde = ['parkeren', 'schuur', 'weide', 'bak', 'paddock', 'ruimte', 'gangpad', 'ingang', 'boom'];
    final gesorteerd = [...elementen]..sort((a, b) => volgorde.indexOf(a.soort).compareTo(volgorde.indexOf(b.soort)));
    for (final e in gesorteerd) {
      final p = _plek(e.id, e.x, e.y);
      final m = _grootte(e.id, e.breedte, e.diepte);
      final vak = (p + const Offset(_nul, _nul)) & m;
      if (e.id == _bewerkId) {
        selectie = vak;
        selVast = e.vergrendeld;
      }
      items.add(_versleepbaar(e.id, vak, Offset(e.x, e.y), (n) => Db.werkElementBij(e.id, {'x': n.dx, 'y': n.dy}), _bovenaanzicht(e),
          vast: e.vergrendeld, schaal: schaal));
    }
    for (final st in stallen) {
      final p = _plek(st.id, st.x, st.y);
      final m = _grootte(st.id, st.breedte, st.diepte);
      final vak = (p + const Offset(_nul, _nul)) & m;
      if (st.id == _bewerkId) {
        selectie = vak;
        selIsStal = true;
        selVast = st.vergrendeld;
      }
      final paard = perStal[st.id];
      items.add(_versleepbaar(
        st.id,
        vak,
        Offset(st.x, st.y),
        (n) => Db.werkStalBij(st.id, {'x': n.dx, 'y': n.dy}),
        Semantics(
          button: true,
          label: 'Stal ${st.nummer}${paard == null ? ', vrij' : ', ${paard.naam}'}',
          child: Container(
          foregroundDecoration: BoxDecoration(border: Border.all(color: const Color(0xFFB98A5E), width: 3), borderRadius: BorderRadius.circular(2)),
          child: _textuur(paard == null ? 'beton' : 'stro', schaal: 3, child: Stack(fit: StackFit.expand, children: [
            if (paard != null) Padding(padding: const EdgeInsets.all(8), child: CustomPaint(painter: _PaardVanBoven(paard.naam))),
            Positioned(left: 6, top: 5, child: Text('${st.nummer}', style: tekst(12, color: const Color(0xFF4A3A20), weight: FontWeight.w800))),
            if (paard != null)
              Positioned(
                left: 2,
                right: 2,
                bottom: 4,
                child: Text(paard.naam,
                    textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: tekst(9, color: const Color(0xFF3A2C14), weight: FontWeight.w700)),
              ),
          ])),
        )),
        vast: st.vergrendeld,
        schaal: schaal,
      ));
    }

    final overlay = <Widget>[];
    final sel = selectie;
    final selId = _bewerkId;
    if (sel != null && selId != null) {
      final greep = 34 / schaal;
      overlay.add(Positioned.fromRect(
        rect: sel.inflate(3 / schaal),
        child: IgnorePointer(
          child: DecoratedBox(decoration: BoxDecoration(border: Border.all(color: K.wit, width: 3 / schaal), borderRadius: BorderRadius.circular(4))),
        ),
      ));
      if (!selVast) overlay.add(Positioned(
        left: sel.right - greep / 2,
        top: sel.bottom - greep / 2,
        width: greep,
        height: greep,
        child: GestureDetector(
          onPanStart: (_) => _ruwMaat = _maat[selId] ?? sel.size,
          onPanUpdate: (det) => setState(() {
            final huidig = _ruwMaat ?? _maat[selId] ?? sel.size;
            final min = selIsStal ? 30.0 : 20.0;
            final ruw = Size((huidig.width + det.delta.dx).clamp(min, 1200.0), (huidig.height + det.delta.dy).clamp(min, 1200.0));
            _ruwMaat = ruw;
            final m = _snapMaat(selId, sel.topLeft - const Offset(_nul, _nul), ruw);
            _maat[selId] = Size(math.max(min, m.width), math.max(min, m.height));
          }),
          onPanEnd: (_) {
            _ruwMaat = null;
            setState(() {
              _gidsX = null;
              _gidsY = null;
            });
            _bewaarMaat(selId, selIsStal);
          },
          child: Container(
            decoration: BoxDecoration(
              color: K.accent,
              shape: BoxShape.circle,
              border: Border.all(color: K.wit, width: 3 / schaal),
              boxShadow: const [BoxShadow(color: Color(0x40172318), blurRadius: 6)],
            ),
            child: Icon(Icons.open_in_full_rounded, size: 16 / schaal, color: K.wit),
          ),
        ),
      ));
    }

    // Hulplijnen tijdens het snappen
    final dik = 1.5 / schaal;
    if (_gidsX != null) {
      overlay.add(Positioned(
        left: _gidsX! + _nul - dik / 2,
        top: 0,
        width: dik,
        height: _wereld,
        child: const IgnorePointer(child: ColoredBox(color: Color(0xFFFFE066))),
      ));
    }
    if (_gidsY != null) {
      overlay.add(Positioned(
        left: 0,
        top: _gidsY! + _nul - dik / 2,
        width: _wereld,
        height: dik,
        child: const IgnorePointer(child: ColoredBox(color: Color(0xFFFFE066))),
      ));
    }

    return LayoutBuilder(builder: (context, c) {
      final eerste = _beeld.isEmpty;
      _beeld = c.biggest;
      if (eerste) WidgetsBinding.instance.addPostFrameCallback((_) => _pasPassend());
      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => setState(() => _bewerkId = null),
        child: InteractiveViewer(
          transformationController: _tc,
          constrained: false,
          minScale: 0.25,
          maxScale: 4,
          boundaryMargin: const EdgeInsets.all(double.infinity),
          child: SizedBox(
            width: _wereld,
            height: _wereld,
            child: Stack(children: [
              const Positioned.fill(child: CustomPaint(painter: _Raster())),
              ...items,
              ...overlay,
            ]),
          ),
        ),
      );
    });
  }

  /// Een onderdeel in de bewerkstand: tikken kiest het, slepen verplaatst het.
  Widget _versleepbaar(String id, Rect vak, Offset origineel, Future<void> Function(Offset) opslaan, Widget child,
      {bool vast = false, double schaal = 1}) {
    final inhoud = vast
        ? Stack(fit: StackFit.expand, children: [
            child,
            Positioned(
              right: 2 / schaal,
              top: 2 / schaal,
              child: Container(
                padding: EdgeInsets.all(3 / schaal),
                decoration: const BoxDecoration(color: Color(0xCC14251A), shape: BoxShape.circle),
                child: Icon(Icons.lock_rounded, size: 12 / schaal, color: K.wit),
              ),
            ),
          ])
        : child;
    if (vast) {
      // Verankerd: alleen kiezen; slepen beweegt de camera in plaats van het onderdeel
      return Positioned.fromRect(rect: vak, child: GestureDetector(onTap: () => _kies(id), child: inhoud));
    }
    return Positioned.fromRect(
      rect: vak,
      child: GestureDetector(
        onTap: () => _kies(id),
        onPanStart: (_) {
          _kies(id);
          _ruw[id] = _verplaatst[id] ?? origineel;
        },
        onPanUpdate: (det) => setState(() {
          final ruw = (_ruw[id] ?? _verplaatst[id] ?? origineel) + det.delta;
          _ruw[id] = ruw;
          _verplaatst[id] = _snapPlek(id, ruw & vak.size);
        }),
        onPanEnd: (_) async {
          final p = _verplaatst[id];
          _ruw.remove(id);
          if (p == null) return;
          // Vastgeklikt: precies houden. Anders afronden op 2.
          final gesnapt = Offset(
            _gidsX != null ? p.dx : (p.dx / 2).roundToDouble() * 2,
            _gidsY != null ? p.dy : (p.dy / 2).roundToDouble() * 2,
          );
          setState(() {
            _verplaatst[id] = gesnapt;
            _gidsX = null;
            _gidsY = null;
          });
          try {
            await opslaan(gesnapt);
          } catch (e) {
            if (mounted) {
              toonMelding(context, 'Opslaan mislukt: $e', fout: true);
              setState(() => _verplaatst.remove(id));
            }
          }
        },
        child: inhoud,
      ),
    );
  }

  /// Hoe een onderdeel er van bovenaf uitziet in de bewerkstand.
  Widget _bovenaanzicht(KaartElement e) {
    switch (e.soort) {
      case 'boom':
        return DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFF1E4626), width: 2),
            gradient: const RadialGradient(center: Alignment(-0.3, -0.3), colors: [Color(0xFF3E8049), Color(0xFF24562E)]),
          ),
        );
      case 'schuur':
        return Container(
          foregroundDecoration: BoxDecoration(border: Border.all(color: const Color(0xFFB4533C), width: 5), borderRadius: BorderRadius.circular(6)),
          child: _elementVloer(e),
        );
      case 'ruimte':
        return Container(
          foregroundDecoration: BoxDecoration(border: Border.all(color: const Color(0xFFB9A684), width: 3), borderRadius: BorderRadius.circular(4)),
          child: _elementVloer(e),
        );
      case 'ingang':
        return Container(
          foregroundDecoration: BoxDecoration(
            border: const Border(left: BorderSide(color: Color(0xFF7E7A71), width: 5), right: BorderSide(color: Color(0xFF7E7A71), width: 5)),
            borderRadius: BorderRadius.circular(3),
          ),
          child: _elementVloer(e),
        );
      case 'weide':
      case 'paddock':
      case 'bak':
        return Container(
          foregroundDecoration: BoxDecoration(border: Border.all(color: const Color(0xFFF4F0E4), width: 3), borderRadius: BorderRadius.circular(6)),
          child: _elementVloer(e),
        );
      default:
        return _elementVloer(e);
    }
  }

  /// Bewerkmenu met greep: tikken of omlaag vegen klapt het in tot één regel.
  Widget _inklapbaar({required String titel, required bool vast, required Widget inhoud}) {
    void zet(bool dicht) {
      setState(() => _paneelDicht = dicht);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Semantics(
        button: true,
        label: _paneelDicht ? 'Menu uitklappen' : 'Menu inklappen',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => zet(!_paneelDicht),
          onVerticalDragEnd: (d) {
            final v = d.primaryVelocity ?? 0;
            if (v > 150) zet(true);
            if (v < -150) zet(false);
          },
          child: SizedBox(
            height: 26,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Container(width: 36, height: 4, decoration: BoxDecoration(color: const Color(0xFFB7C1B5), borderRadius: BorderRadius.circular(4))),
              const SizedBox(width: 6),
              Icon(_paneelDicht ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 20, color: K.grijs),
            ]),
          ),
        ),
      ),
      if (_paneelDicht)
        Row(children: [
          if (vast) const Padding(padding: EdgeInsets.only(right: 6), child: Icon(Icons.lock_rounded, size: 18, color: K.groen)),
          Expanded(child: Text(titel, style: kop(18), overflow: TextOverflow.ellipsis)),
          TextButton(onPressed: () => zet(false), child: const Text('Uitklappen')),
        ])
      else
        inhoud,
    ]);
  }

  // ---------------- Panelen: bekijken ----------------
  Widget get _greep => Center(
        child: Container(
          width: 40,
          height: 4,
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(color: const Color(0xFFCBD3C9), borderRadius: BorderRadius.circular(4)),
        ),
      );

  Widget _infoPaneel(Stal? stal, Paard? paard, List<Paard> paarden) {
    if (stal == null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        _greep,
        Text('Tik op een stal', style: kop(20)),
        const SizedBox(height: 4),
        Text(_drieD
            ? 'Je ziet dan meteen het paard, de dekens en het voer. Sleep om de stal te draaien.'
            : 'Je ziet dan meteen het paard, de dekens en het voer. Knijp om in te zoomen voor meer details.',
            style: tekst(14, color: const Color(0xFF4F5E54))),
      ]);
    }
    if (paard == null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        _greep,
        Text('Stal ${stal.nummer} is vrij', style: kop(22)),
        const SizedBox(height: 4),
        if (!(Db.profiel.value?.isAdmin ?? false))
          Text('Er staat nog geen paard in deze stal.', style: tekst(14, color: const Color(0xFF4F5E54)))
        else ...[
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
        ],
      ]);
    }
    final meta = [if (paard.ras != null && paard.ras!.isNotEmpty) paard.ras!, if (paard.leeftijd != null) '${paard.leeftijd} jaar', 'Stal ${stal.nummer}'].join(' · ');
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      _greep,
      Row(children: [
        PaardAvatar(paard, grootte: 48),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(paard.naam, style: kop(22)),
            Text(meta, style: tekst(13, color: const Color(0xFF4F5E54))),
          ]),
        ),
        if (Db.profiel.value?.isAdmin ?? false)
          IconButton(
            tooltip: 'Ander paard of stal leegmaken',
            onPressed: () => _toewijzen(stal, paarden),
            icon: const Icon(Icons.swap_horiz_rounded, color: K.groen),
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

  // ---------------- Panelen: bewerken ----------------
  Widget _toevoegPaneel(List<Stal> stallen, List<KaartElement> elementen) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text('Toevoegen', style: kop(20)),
      const SizedBox(height: 2),
      Text('Kies wat je wilt neerzetten. Tik daarna iets aan om het te verslepen, groter te maken of een naam te geven.',
          style: tekst(13, color: const Color(0xFF4F5E54))),
      const SizedBox(height: 12),
      GridView.count(
        crossAxisCount: 5,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
        childAspectRatio: 0.95,
        children: [
          for (final s in _soorten)
            Material(
              color: K.wit,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => _voegToe(s, stallen, elementen),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(s.icoon, color: K.accentDonker),
                  const SizedBox(height: 3),
                  FittedBox(fit: BoxFit.scaleDown, child: Text(s.label, style: tekst(11, weight: FontWeight.w600))),
                ]),
              ),
            ),
        ],
      ),
      const SizedBox(height: 8),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: K.oranje),
          onPressed: (stallen.isEmpty && elementen.isEmpty) ? null : _leegmaken,
          icon: const Icon(Icons.delete_sweep_outlined),
          label: const Text('Kaart leegmaken'),
        ),
      ),
    ]);
  }

  Future<void> _leegmaken() async {
    final keuze = await showDialog<bool>(context: context, builder: (_) => const _LeegmaakVraag());
    if (keuze == null) return;
    try {
      await Db.kaartLeegmaken(ookPaarden: keuze);
      if (mounted) {
        setState(() {
          _bewerkId = null;
          _gekozenStal = null;
          _verplaatst.clear();
          _maat.clear();
        });
        toonMelding(context, keuze ? 'Kaart en paarden verwijderd' : 'Kaart leeggemaakt');
      }
    } catch (e) {
      if (mounted) toonMelding(context, 'Leegmaken mislukt: $e', fout: true);
    }
  }

  Future<void> _voegToe(_Soort s, List<Stal> stallen, List<KaartElement> elementen) async {
    // Nieuw onderdeel midden in het zichtbare deel van de kaart
    final midden = _beeld.isEmpty ? const Offset(_nul + 150, _nul + 150) : _tc.toScene(_zichtbaar.center);
    final x = ((midden.dx - _nul - s.maat.width / 2) / 2).roundToDouble() * 2;
    final y = ((midden.dy - _nul - s.maat.height / 2) / 2).roundToDouble() * 2;
    try {
      final String id;
      if (s.code == 'stal') {
        final nummer = stallen.isEmpty ? 1 : stallen.map((e) => e.nummer).reduce(math.max) + 1;
        id = await Db.nieuweStal(nummer, x, y, breedte: s.maat.width, diepte: s.maat.height);
      } else {
        final aantal = elementen.where((e) => e.soort == s.code).length;
        final naam = s.naam == null ? null : (aantal == 0 ? s.naam : '${s.naam} ${aantal + 1}');
        id = await Db.nieuwElement(s.code, naam, x, y, s.maat.width, s.maat.height);
      }
      if (mounted) _kies(id);
    } catch (e) {
      if (mounted) toonMelding(context, 'Toevoegen mislukt: $e', fout: true);
    }
  }

  Widget _kopBewerk(String label, IconData icoon) => Row(children: [
        Icon(icoon, color: K.accentDonker, size: 20),
        const SizedBox(width: 8),
        Expanded(child: Text(label, style: kop(20), overflow: TextOverflow.ellipsis)),
        IconButton(tooltip: 'Klaar', onPressed: () => setState(() => _bewerkId = null), icon: const Icon(Icons.close_rounded)),
      ]);

  Widget _maatSliders(String id, double w, double d, bool isStal, {bool vast = false}) {
    final m = _grootte(id, w, d);
    final min = isStal ? 30.0 : 20.0;
    final max = isStal ? 160.0 : 600.0;
    Widget slider(String label, double waarde, void Function(double) zet) => Row(children: [
          SizedBox(width: 56, child: Text(label, style: tekst(13, weight: FontWeight.w600))),
          Expanded(
            child: Slider(
              value: waarde.clamp(min, max),
              min: min,
              max: max,
              activeColor: K.accentDonker,
              onChanged: vast ? null : (v) => setState(() => zet(v)),
              onChangeEnd: vast ? null : (_) => _bewaarMaat(id, isStal),
            ),
          ),
          SizedBox(width: 34, child: Text('${waarde.round()}', textAlign: TextAlign.right, style: tekst(12, color: K.grijs))),
        ]);
    return Column(children: [
      slider('Breedte', m.width, (v) => _maat[id] = Size(v, m.height)),
      slider('Diepte', m.height, (v) => _maat[id] = Size(m.width, v)),
    ]);
  }

  Widget _knoppen({
    required bool vast,
    required VoidCallback wisselVast,
    required VoidCallback kwartslag,
    required VoidCallback kopie,
    required VoidCallback weg,
  }) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
              child: OutlinedButton.icon(
                  onPressed: vast ? null : kwartslag, icon: const Icon(Icons.rotate_90_degrees_cw_outlined, size: 18), label: const Text('Draai'))),
          const SizedBox(width: 6),
          Expanded(child: OutlinedButton.icon(onPressed: kopie, icon: const Icon(Icons.copy_rounded, size: 18), label: const Text('Kopie'))),
          const SizedBox(width: 6),
          IconButton(
            tooltip: vast ? 'Losmaken' : 'Verankeren',
            isSelected: vast,
            style: IconButton.styleFrom(
              backgroundColor: vast ? K.groen : const Color(0xFFE6F2E3),
              foregroundColor: vast ? K.wit : K.groen,
              fixedSize: const Size(48, 48),
            ),
            onPressed: wisselVast,
            icon: Icon(vast ? Icons.lock_rounded : Icons.lock_open_rounded),
          ),
          const SizedBox(width: 6),
          IconButton(
            tooltip: vast ? 'Verankerd: eerst losmaken om te verwijderen' : 'Verwijderen',
            style: IconButton.styleFrom(backgroundColor: const Color(0xFFFDEBDD), foregroundColor: K.oranje, fixedSize: const Size(48, 48)),
            onPressed: vast ? null : weg,
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ]),
        if (vast)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Verankerd: verslepen, maat, draaien en verwijderen staan uit. Tik op het slotje om los te maken.',
                style: tekst(12, color: K.grijs)),
          ),
      ]);

  Future<void> _wisselVast(String id, bool isStal, bool nu) async {
    try {
      if (isStal) {
        await Db.werkStalBij(id, {'vergrendeld': !nu});
      } else {
        await Db.werkElementBij(id, {'vergrendeld': !nu});
      }
      if (mounted) toonMelding(context, nu ? 'Losgemaakt' : 'Verankerd');
    } catch (e) {
      if (mounted) toonMelding(context, 'Mislukt: $e', fout: true);
    }
  }

  Widget _elementBewerken(KaartElement e) {
    final soort = _soortVan(e.soort);
    if (_naamVeld.text.isEmpty && _naamTimer?.isActive != true && (e.naam ?? '').isNotEmpty) {
      _naamVeld.text = e.naam!;
    }
    final m = _grootte(e.id, e.breedte, e.diepte);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      _kopBewerk(e.naam?.isNotEmpty == true ? e.naam! : soort.label, soort.icoon),
      if (e.soort != 'boom') ...[
        const SizedBox(height: 4),
        TextField(
          key: ValueKey('naam-${e.id}'),
          controller: _naamVeld,
          decoration: const InputDecoration(labelText: 'Naam', isDense: true),
          onChanged: (v) {
            _naamTimer?.cancel();
            _naamTimer = Timer(const Duration(milliseconds: 600), () {
              Db.werkElementBij(e.id, {'naam': v.trim().isEmpty ? null : v.trim()}).catchError((Object _) {});
            });
          },
        ),
      ],
      const SizedBox(height: 4),
      _maatSliders(e.id, e.breedte, e.diepte, false, vast: e.vergrendeld),
      _knoppen(
        vast: e.vergrendeld,
        wisselVast: () => _wisselVast(e.id, false, e.vergrendeld),
        kwartslag: () async {
          setState(() => _maat[e.id] = Size(m.height, m.width));
          await _bewaarMaat(e.id, false);
        },
        kopie: () async {
          try {
            final id = await Db.nieuwElement(e.soort, e.naam, e.x + 20, e.y + 20, m.width, m.height);
            if (mounted) _kies(id);
          } catch (err) {
            if (mounted) toonMelding(context, 'Kopiëren mislukt: $err', fout: true);
          }
        },
        weg: () async {
          final ok = await bevestig(context, '${e.naam ?? soort.label} verwijderen?', 'Het verdwijnt van de plattegrond.', ja: 'Verwijderen');
          if (!ok) return;
          try {
            await Db.verwijderElement(e.id);
            if (mounted) setState(() => _bewerkId = null);
          } catch (err) {
            if (mounted) toonMelding(context, 'Verwijderen mislukt: $err', fout: true);
          }
        },
      ),
    ]);
  }

  Widget _stalBewerken(Stal s, List<Stal> stallen, Paard? paard) {
    final m = _grootte(s.id, s.breedte, s.diepte);
    Future<void> zetNummer(int n) async {
      if (n < 1) return;
      if (stallen.any((x) => x.nummer == n && x.id != s.id)) {
        toonMelding(context, 'Stal $n bestaat al', fout: true);
        return;
      }
      try {
        await Db.werkStalBij(s.id, {'nummer': n});
      } catch (err) {
        if (mounted) toonMelding(context, 'Opslaan mislukt: $err', fout: true);
      }
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      _kopBewerk('Stal ${s.nummer}${paard == null ? '' : ' · ${paard.naam}'}', Icons.door_sliding_outlined),
      Material(
        color: paard == null ? const Color(0xFFFFF2DA) : const Color(0xFFE6F2E3),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _toewijzen(s, _laatstePaarden),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(children: [
              if (paard != null) PaardAvatar(paard, grootte: 32) else const Icon(Icons.add_circle_outline_rounded, color: K.geelTekst),
              const SizedBox(width: 10),
              Expanded(
                child: Text(paard == null ? 'Paard in deze stal zetten' : '${paard.naam} staat hier',
                    style: tekst(14, weight: FontWeight.w600, color: paard == null ? K.geelTekst : K.groenTekst)),
              ),
              Text(paard == null ? 'Kiezen' : 'Wijzigen', style: tekst(13, weight: FontWeight.w700, color: K.groen)),
            ]),
          ),
        ),
      ),
      const SizedBox(height: 6),
      Row(children: [
        Text('Nummer', style: tekst(13, weight: FontWeight.w600)),
        const Spacer(),
        IconButton.outlined(tooltip: 'Lager nummer', onPressed: () => zetNummer(s.nummer - 1), icon: const Icon(Icons.remove)),
        SizedBox(width: 44, child: Text('${s.nummer}', textAlign: TextAlign.center, style: kop(20))),
        IconButton.outlined(tooltip: 'Hoger nummer', onPressed: () => zetNummer(s.nummer + 1), icon: const Icon(Icons.add)),
      ]),
      _maatSliders(s.id, s.breedte, s.diepte, true, vast: s.vergrendeld),
      _knoppen(
        vast: s.vergrendeld,
        wisselVast: () => _wisselVast(s.id, true, s.vergrendeld),
        kwartslag: () async {
          setState(() => _maat[s.id] = Size(m.height, m.width));
          await _bewaarMaat(s.id, true);
        },
        kopie: () async {
          final nummer = stallen.map((e) => e.nummer).reduce(math.max) + 1;
          try {
            final id = await Db.nieuweStal(nummer, s.x + m.width + 2, s.y, breedte: m.width, diepte: m.height);
            if (mounted) _kies(id);
          } catch (err) {
            if (mounted) toonMelding(context, 'Kopiëren mislukt: $err', fout: true);
          }
        },
        weg: () async {
          final ok = await bevestig(context, 'Stal ${s.nummer} verwijderen?',
              paard == null ? 'De stal verdwijnt van de plattegrond.' : '${paard.naam} staat hier nu. Het paard blijft bestaan maar heeft daarna geen stal.',
              ja: 'Verwijderen');
          if (!ok) return;
          try {
            await Db.verwijderStal(s.id);
            if (mounted) setState(() => _bewerkId = null);
          } catch (err) {
            if (mounted) toonMelding(context, 'Verwijderen mislukt: $err', fout: true);
          }
        },
      ),
    ]);
  }

  /// Kies welk paard in deze stal staat. Paarden zonder stal staan bovenaan.
  Future<void> _toewijzen(Stal stal, List<Paard> paarden) async {
    final nummers = {for (final s in _laatsteStallen) s.id: s.nummer};
    final lijst = [...paarden]..sort((a, b) {
        final aVrij = a.stalId == null || nummers[a.stalId] == null;
        final bVrij = b.stalId == null || nummers[b.stalId] == null;
        if (aVrij != bVrij) return aVrij ? -1 : 1;
        return a.naam.compareTo(b.naam);
      });
    final huidig = paarden.where((p) => p.stalId == stal.id).firstOrNull;
    final keuze = await showModalBottomSheet<Object>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.75),
        child: SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 8), child: Text('Welk paard staat in stal ${stal.nummer}?', style: kop(18))),
              if (lijst.isEmpty)
                Padding(padding: const EdgeInsets.all(20), child: Text('Er zijn nog geen paarden. Voeg eerst een paard toe.', style: tekst(14, color: K.grijs))),
              for (final p in lijst)
                ListTile(
                  leading: PaardAvatar(p, grootte: 40),
                  title: Text(p.naam, style: tekst(15, weight: FontWeight.w600)),
                  subtitle: Text(
                    p.stalId == stal.id
                        ? 'Staat hier nu'
                        : (p.stalId == null || nummers[p.stalId] == null)
                            ? 'Nog geen stal'
                            : 'Staat nu in stal ${nummers[p.stalId]} en verhuist hierheen',
                    style: tekst(13, color: p.stalId == stal.id ? K.accentDonker : K.grijs),
                  ),
                  trailing: p.stalId == stal.id ? const Icon(Icons.check_rounded, color: K.accentDonker) : null,
                  onTap: () => Navigator.pop(c, p),
                ),
              if (huidig != null)
                ListTile(
                  leading: const CircleAvatar(backgroundColor: Color(0xFFFDEBDD), child: Icon(Icons.logout_rounded, color: K.oranje)),
                  title: Text('${huidig.naam} uit deze stal halen', style: tekst(15, color: K.oranje, weight: FontWeight.w600)),
                  onTap: () => Navigator.pop(c, 'leeg'),
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (keuze == null) return;
    try {
      if (keuze == 'leeg' && huidig != null) {
        await Db.zetPaardInStal(huidig.id, null);
        if (mounted) toonMelding(context, '${huidig.naam} heeft nu geen stal');
      } else if (keuze is Paard && keuze.stalId != stal.id) {
        // Een stal heeft één paard: het paard dat er stond, krijgt geen stal
        if (huidig != null) await Db.zetPaardInStal(huidig.id, null);
        await Db.zetPaardInStal(keuze.id, stal.id);
        if (mounted) toonMelding(context, '${keuze.naam} staat nu in stal ${stal.nummer}');
      }
    } catch (e) {
      if (mounted) toonMelding(context, 'Koppelen mislukt: $e', fout: true);
    }
  }

}


/// Wit houten hek: palen met twee latten.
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

/// Bevestiging voor het leegmaken van de kaart: pas na het intypen van "leegmaken".
/// Geeft true (ook paarden weg), false (alleen kaart) of null (annuleren).
class _LeegmaakVraag extends StatefulWidget {
  const _LeegmaakVraag();
  @override
  State<_LeegmaakVraag> createState() => _LeegmaakVraagState();
}

class _LeegmaakVraagState extends State<_LeegmaakVraag> {
  final _veld = TextEditingController();
  bool _ookPaarden = false;

  @override
  void dispose() {
    _veld.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ok = _veld.text.trim().toLowerCase() == 'leegmaken';
    return AlertDialog(
      title: const Text('Hele kaart leegmaken?'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          _ookPaarden
              ? 'Alle stallen, weides, de rijbak en andere onderdelen worden verwijderd, en ook alle paarden met hun foto\'s. Verankerde onderdelen blijven staan. Dit kun je niet ongedaan maken.'
              : 'Alle stallen, weides, de rijbak en andere onderdelen worden verwijderd. Verankerde onderdelen blijven staan. Paarden blijven bestaan, maar hebben daarna geen stal. Dit kun je niet ongedaan maken.',
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _ookPaarden,
          onChanged: (v) => setState(() => _ookPaarden = v ?? false),
          title: const Text('Ook alle paarden verwijderen'),
        ),
        const SizedBox(height: 4),
        TextField(
          controller: _veld,
          autocorrect: false,
          decoration: const InputDecoration(labelText: 'Typ "leegmaken" om te bevestigen'),
          onChanged: (_) => setState(() {}),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuleren')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: K.oranje),
          onPressed: ok ? () => Navigator.pop(context, _ookPaarden) : null,
          child: const Text('Leegmaken'),
        ),
      ],
    );
  }
}

/// Lichte rasterlijnen op het gras, zodat je in de bewerkstand houvast hebt.
class _Raster extends CustomPainter {
  const _Raster();

  @override
  void paint(Canvas canvas, Size size) {
    final fijn = Paint()
      ..color = const Color(0x14000000)
      ..strokeWidth = 1;
    final grof = Paint()
      ..color = const Color(0x24000000)
      ..strokeWidth = 1.5;
    for (double v = 0; v <= size.width; v += 20) {
      final p = (v % 100 == 0) ? grof : fijn;
      canvas.drawLine(Offset(v, 0), Offset(v, size.height), p);
      canvas.drawLine(Offset(0, v), Offset(size.width, v), p);
    }
  }

  @override
  bool shouldRepaint(covariant _Raster old) => false;
}

/// Bordje boven de ingang.
class _Bordje extends StatelessWidget {
  final String naam;
  const _Bordje(this.naam);
  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: K.groen,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: K.wit, width: 1.5),
            boxShadow: const [BoxShadow(color: Color(0x40172318), blurRadius: 6, offset: Offset(0, 3))],
          ),
          child: Text(naam, style: tekst(11, color: K.wit, weight: FontWeight.w700), overflow: TextOverflow.ellipsis),
        ),
      );
}

/// Blauw P-bord op een paaltje.
class _ParkeerBord extends StatelessWidget {
  const _ParkeerBord();
  @override
  Widget build(BuildContext context) => Column(mainAxisAlignment: MainAxisAlignment.end, children: [
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(color: const Color(0xFF1F5FBF), borderRadius: BorderRadius.circular(3), border: Border.all(color: K.wit, width: 1.5)),
          alignment: Alignment.center,
          child: const Text('P', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900, height: 1)),
        ),
        Container(width: 2.5, height: 24, color: const Color(0xFF9AA0A6)),
      ]);
}

/// Asfalt met witte vaklijnen; vakken van ongeveer 26 breed.
class _Parkeervakken extends CustomPainter {
  final bool alleenLijnen;
  const _Parkeervakken({this.alleenLijnen = false});

  @override
  void paint(Canvas canvas, Size size) {
    if (!alleenLijnen) canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF5F6366));
    final lijn = Paint()
      ..color = const Color(0xE6FFFFFF)
      ..strokeWidth = 1.5;
    final breed = size.width >= size.height;
    final lengte = breed ? size.width : size.height;
    final diep = breed ? size.height : size.width;
    final aantal = math.max(1, (lengte / 26).floor());
    final stap = lengte / aantal;
    for (var i = 0; i <= aantal; i++) {
      final v = i * stap;
      if (breed) {
        canvas.drawLine(Offset(v, 0), Offset(v, diep * 0.62), lijn);
      } else {
        canvas.drawLine(Offset(0, v), Offset(diep * 0.62, v), lijn);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _Parkeervakken old) => false;
}

/// Naamlabel boven een stal, zoals de witte labels in een maquette.
class _Label extends StatelessWidget {
  final Paard paard;
  final bool gekozen;
  const _Label(this.paard, this.gekozen);

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          padding: const EdgeInsets.fromLTRB(3, 3, 10, 3),
          decoration: BoxDecoration(
            color: gekozen ? K.groen : const Color(0xF7FFFFFF),
            borderRadius: BorderRadius.circular(99),
            boxShadow: const [BoxShadow(color: Color(0x40172318), blurRadius: 10, offset: Offset(0, 4))],
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(shape: BoxShape.circle, color: tintVoor(paard.naam)),
              alignment: Alignment.center,
              child: Text(paard.initiaal, style: tekst(10, color: K.groen, weight: FontWeight.w800)),
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(paard.naam,
                  style: tekst(12, color: gekozen ? K.wit : K.tekst, weight: FontWeight.w700), overflow: TextOverflow.ellipsis),
            ),
          ]),
        ),
      );
}

/// Een paard van bovenaf gezien, liggend in het stro. Vachtkleur en richting volgen uit de naam.
class _PaardVanBoven extends CustomPainter {
  final String naam;
  _PaardVanBoven(this.naam);

  @override
  void paint(Canvas canvas, Size size) {
    var h = 0;
    for (final c in naam.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    const vachten = [Color(0xFF7B4A2A), Color(0xFF4A2E1C), Color(0xFFA8683A), Color(0xFF2E2420), Color(0xFFB9A48E), Color(0xFF8C8580)];
    final vacht = vachten[h % vachten.length];
    final manen = Color.lerp(vacht, const Color(0xFF000000), 0.45)!;
    final lengte = size.height * 0.92;
    final breedte = math.min(size.width * 0.62, lengte * 0.36);

    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(((h >> 3) % 40 - 20) * math.pi / 180);
    if ((h >> 6) % 2 == 0) canvas.rotate(math.pi);

    // schaduw
    canvas.drawOval(Rect.fromCenter(center: Offset(breedte * 0.12, lengte * 0.06), width: breedte * 1.15, height: lengte * 0.78),
        Paint()
          ..color = const Color(0x40000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    final vul = Paint()..color = vacht;
    // staart
    canvas.drawLine(Offset(0, lengte * 0.30), Offset(breedte * 0.08, lengte * 0.47),
        Paint()
          ..color = manen
          ..strokeWidth = breedte * 0.16
          ..strokeCap = StrokeCap.round);
    // romp
    canvas.drawOval(Rect.fromCenter(center: Offset(0, lengte * 0.05), width: breedte, height: lengte * 0.56), vul);
    // hals
    final hals = Path()
      ..moveTo(-breedte * 0.26, -lengte * 0.16)
      ..quadraticBezierTo(-breedte * 0.18, -lengte * 0.34, -breedte * 0.12, -lengte * 0.38)
      ..lineTo(breedte * 0.12, -lengte * 0.38)
      ..quadraticBezierTo(breedte * 0.18, -lengte * 0.34, breedte * 0.26, -lengte * 0.16)
      ..close();
    canvas.drawPath(hals, vul);
    // hoofd
    canvas.drawOval(Rect.fromCenter(center: Offset(0, -lengte * 0.43), width: breedte * 0.34, height: lengte * 0.2), vul);
    // oren
    final oor = Paint()..color = manen;
    canvas.drawOval(Rect.fromCenter(center: Offset(-breedte * 0.1, -lengte * 0.35), width: breedte * 0.08, height: lengte * 0.05), oor);
    canvas.drawOval(Rect.fromCenter(center: Offset(breedte * 0.1, -lengte * 0.35), width: breedte * 0.08, height: lengte * 0.05), oor);
    // manen over de hals
    canvas.drawLine(Offset(0, -lengte * 0.33), Offset(0, -lengte * 0.17),
        Paint()
          ..color = manen
          ..strokeWidth = breedte * 0.09
          ..strokeCap = StrokeCap.round);
    // glans op de rug
    canvas.drawOval(Rect.fromCenter(center: Offset(-breedte * 0.14, -lengte * 0.02), width: breedte * 0.34, height: lengte * 0.3),
        Paint()
          ..color = const Color(0x22FFFFFF)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PaardVanBoven old) => old.naam != naam;
}

/// Eén stal op de platte kaart: stro, houten wanden met schaduw, het paard als "pin"
/// en een dekenlabel voor het gekozen moment. Hoe verder ingezoomd, hoe meer details.
class _StalTegel extends StatelessWidget {
  final Stal stal;
  final Paard? paard;
  final bool gekozen, middag, admin;
  final int detail;
  final VoidCallback onTap;
  const _StalTegel({
    required this.stal,
    required this.paard,
    required this.gekozen,
    required this.detail,
    required this.middag,
    required this.admin,
    required this.onTap,
  });

  /// "Regendeken 100g" → "Regen 100g", zodat het op de stal past.
  static String _kort(String d) => d.replaceAll(RegExp(r'deken', caseSensitive: false), '').replaceAll(RegExp(r'\s+'), ' ').trim();

  static bool _heeftDeken(String? d) {
    final t = (d ?? '').trim().toLowerCase();
    return t.isNotEmpty && t != 'geen' && t != '-' && t != 'nee';
  }

  @override
  Widget build(BuildContext context) {
    final p = paard;
    final deken = p == null ? null : (middag ? p.dekenMiddag : p.dekenOchtend);
    final voer = p == null ? null : (middag ? p.voerAvond : p.voerOchtend);
    final dekenNodig = _heeftDeken(deken);

    final inhoud = <Widget>[];
    if (p != null) {
      inhoud.add(PaardAvatar(p, grootte: detail >= 2 ? 18 : 26));
      inhoud.add(const SizedBox(height: 2));
      inhoud.add(Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
        decoration: BoxDecoration(color: const Color(0xF2FFFFFF), borderRadius: BorderRadius.circular(99)),
        child: FittedBox(fit: BoxFit.scaleDown, child: Text(p.naam, maxLines: 1, style: tekst(10.5, color: K.tekst, weight: FontWeight.w800))),
      ));
      if (detail >= 1) {
        inhoud.add(const SizedBox(height: 2));
        inhoud.add(Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
          decoration: BoxDecoration(color: dekenNodig ? const Color(0xFF2F5A8A) : const Color(0xCCFFFFFF), borderRadius: BorderRadius.circular(4)),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(dekenNodig ? _kort(deken!) : 'Geen deken',
                maxLines: 1, style: tekst(7, color: dekenNodig ? K.wit : K.grijs, weight: FontWeight.w800)),
          ),
        ));
      }
      if (detail >= 2 && (voer ?? '').trim().isNotEmpty) {
        inhoud.add(const SizedBox(height: 2));
        inhoud.add(Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
          decoration: BoxDecoration(color: const Color(0xE6E6F2E3), borderRadius: BorderRadius.circular(4)),
          child: Text(voer!.trim(), maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: tekst(5.5, color: K.groenTekst, weight: FontWeight.w700)),
        ));
      }
    } else if (admin) {
      inhoud.add(Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFF9A917F), width: 1.5)),
        child: const Icon(Icons.add, size: 14, color: Color(0xFF7E7666)),
      ));
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Semantics(
        button: true,
        label: 'Stal ${stal.nummer}${p == null ? ', vrij' : ', ${p.naam}'}',
        child: Container(
          decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Color(0x47142010), blurRadius: 5, offset: Offset(2, 3))]),
          foregroundDecoration: BoxDecoration(
            border: Border.all(color: gekozen ? const Color(0xFFFFD84D) : const Color(0xFFB98A5E), width: gekozen ? 3.5 : 3.5),
            boxShadow: gekozen ? const [BoxShadow(color: Color(0x99FFD84D), blurRadius: 12, spreadRadius: 1)] : null,
          ),
          child: Stack(fit: StackFit.expand, children: [
            _PlattegrondSchermState._textuur(p == null ? 'beton' : 'stro', schaal: 3),
            // schaduw van de wanden aan de binnenkant
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment(-0.2, -0.2), colors: [Color(0x38000000), Color(0x00000000)]),
              ),
            ),
            if (gekozen) const ColoredBox(color: Color(0x33FFD84D)),
            Padding(
              padding: const EdgeInsets.fromLTRB(5, 6, 5, 4),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: inhoud),
            ),
            Positioned(
              left: 4,
              top: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(color: const Color(0xCC14251A), borderRadius: BorderRadius.circular(99)),
                child: Text('${stal.nummer}', style: tekst(7.5, color: K.wit, weight: FontWeight.w800)),
              ),
            ),
            if (p != null && detail == 0 && dekenNodig)
              Positioned(
                right: 4,
                top: 4,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: const BoxDecoration(color: Color(0xFF2F5A8A), shape: BoxShape.circle),
                  child: const Icon(Icons.checkroom_rounded, size: 8, color: Colors.white),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

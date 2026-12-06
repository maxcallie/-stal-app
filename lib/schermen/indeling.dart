import 'package:flutter/material.dart';

import '../db.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'stal_bewerken.dart';

/// Stal indelen in gangen: per gang een linker- en een rechterkant met boxen,
/// in de volgorde vanaf de ingang. Tik op een box om hem aan te passen.
class IndelingScherm extends StatefulWidget {
  const IndelingScherm({super.key});
  @override
  State<IndelingScherm> createState() => _IndelingSchermState();
}

class _IndelingSchermState extends State<IndelingScherm> {
  final Set<int> _extraGangen = {};
  bool _bezig = false;

  Future<void> _boxErbij(int gang, String kant, List<Stal> stallen) async {
    final nummer = stallen.isEmpty ? 1 : stallen.map((s) => s.nummer).reduce((a, b) => a > b ? a : b) + 1;
    try {
      await Db.nieuweStal(nummer, gang: gang, kant: kant);
    } catch (e) {
      if (mounted) toonMelding(context, 'Toevoegen mislukt: $e', fout: true);
    }
  }

  Future<void> _gangWeg(int gang, List<Stal> inGang, List<Paard> paarden) async {
    if (inGang.isEmpty) {
      setState(() => _extraGangen.remove(gang));
      return;
    }
    final ids = {for (final s in inGang) s.id};
    final namen = paarden.where((p) => ids.contains(p.stalId)).map((p) => p.naam).toList();
    final ok = await bevestig(
      context,
      'Gang $gang verwijderen?',
      '${inGang.length} ${inGang.length == 1 ? 'box verdwijnt' : 'boxen verdwijnen'}.${namen.isEmpty ? '' : ' ${namen.join(', ')} ${namen.length == 1 ? 'krijgt' : 'krijgen'} daarna geen stal.'}',
      ja: 'Verwijderen',
    );
    if (!ok) return;
    setState(() => _bezig = true);
    try {
      for (final s in inGang) {
        await Db.verwijderStal(s.id);
      }
      _extraGangen.remove(gang);
    } catch (e) {
      if (mounted) toonMelding(context, 'Verwijderen mislukt: $e', fout: true);
    } finally {
      if (mounted) setState(() => _bezig = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Stal indelen')),
      body: StreamBuilder<List<Stal>>(
        stream: Db.stallen(),
        builder: (context, stalSnap) => StreamBuilder<List<Paard>>(
          stream: Db.paarden(),
          builder: (context, paardSnap) {
            if (!stalSnap.hasData) return const Center(child: CircularProgressIndicator());
            final stallen = stalSnap.data!;
            final paarden = paardSnap.data ?? const <Paard>[];
            final perStal = {for (final p in paarden) if (p.stalId != null) p.stalId!: p};
            final gangen = {1, ..._extraGangen, for (final s in stallen) s.gang}.toList()..sort();
            final volgende = gangen.last + 1;

            return ListView(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 40),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text('Zet per gang de boxen links en rechts, van de ingang naar achteren. Tik op een box om hem aan te passen.',
                      style: tekst(14, color: K.grijs).copyWith(height: 1.45)),
                ),
                for (final g in gangen) ...[
                  const SizedBox(height: 18),
                  Row(children: [
                    const SizedBox(width: 4),
                    Expanded(child: Text('Gang $g', style: kop(24))),
                    Text('${stallen.where((s) => s.gang == g).length} boxen', style: tekst(13, color: K.grijs, weight: FontWeight.w600)),
                    if (gangen.length > 1)
                      IconButton(
                        tooltip: 'Gang $g verwijderen',
                        onPressed: _bezig ? null : () => _gangWeg(g, stallen.where((s) => s.gang == g).toList(), paarden),
                        icon: const Icon(Icons.delete_outline_rounded, color: K.grijs),
                      ),
                  ]),
                  const SizedBox(height: 6),
                  _Looprichting(gang: g),
                  const SizedBox(height: 10),
                  _Ingang(),
                  const SizedBox(height: 8),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    for (final kant in ['links', 'rechts']) ...[
                      if (kant == 'rechts') const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Padding(
                            padding: const EdgeInsets.only(left: 4, bottom: 6),
                            child: Text(kant == 'links' ? 'Links' : 'Rechts', style: tekst(13, weight: FontWeight.w800, color: K.grijs)),
                          ),
                          for (final s in (stallen.where((s) => s.gang == g && s.kant == kant).toList()..sort((a, b) => a.nummer.compareTo(b.nummer))))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: _BoxRij(stal: s, paard: perStal[s.id], onTap: () => bewerkStal(context, s, stallen, paarden)),
                            ),
                          _PlusKnop(label: 'Box ${kant == 'links' ? 'links' : 'rechts'}', onTap: () => _boxErbij(g, kant, stallen)),
                        ]),
                      ),
                    ],
                  ]),
                ],
                const SizedBox(height: 22),
                OutlinedButton.icon(
                  onPressed: _bezig ? null : () => setState(() => _extraGangen.add(volgende)),
                  icon: const Icon(Icons.add),
                  label: Text('Gang $volgende toevoegen'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Kies per gang welke kant de pijltjes in het gangpad op wijzen.
class _Looprichting extends StatelessWidget {
  final int gang;
  const _Looprichting({required this.gang});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Instellingen?>(
      valueListenable: Db.instellingen,
      builder: (context, ins, _) {
        final nu = ins?.richtingVan(gang) ?? 'omlaag';
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 6),
            child: Text('Looprichting op het stalbord', style: tekst(13, weight: FontWeight.w800, color: K.grijs)),
          ),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'omlaag', icon: Icon(Icons.arrow_downward_rounded), label: Text('Omlaag')),
              ButtonSegment(value: 'omhoog', icon: Icon(Icons.arrow_upward_rounded), label: Text('Omhoog')),
              ButtonSegment(value: 'geen', icon: Icon(Icons.block_rounded), label: Text('Geen')),
            ],
            selected: {nu},
            onSelectionChanged: (k) async {
              try {
                await Db.zetLooprichting(gang, k.first);
              } catch (e) {
                if (context.mounted) toonMelding(context, 'Opslaan mislukt: $e', fout: true);
              }
            },
          ),
        ]);
      },
    );
  }
}

class _Ingang extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(children: [
      const Expanded(child: Divider(color: Color(0xFFC9C2B3))),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.door_front_door_outlined, size: 16, color: K.grijs),
          const SizedBox(width: 4),
          Text('Ingang', style: tekst(12, color: K.grijs, weight: FontWeight.w600)),
        ]),
      ),
      const Expanded(child: Divider(color: Color(0xFFC9C2B3))),
    ]);
  }
}

class _BoxRij extends StatelessWidget {
  final Stal stal;
  final Paard? paard;
  final VoidCallback onTap;
  const _BoxRij({required this.stal, required this.paard, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final naam = stal.naam?.trim();
    return Semantics(
      button: true,
      label: '${stal.label}${paard == null ? ', vrij' : ', ${paard!.naam}'}',
      excludeSemantics: true,
      child: Material(
        color: K.wit,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 64,
            child: Row(children: [
              SizedBox(
                width: 56,
                child: paard != null
                    ? PaardBeeld(paard!)
                    : const ColoredBox(color: Color(0xFFEDE8DE), child: Icon(Icons.add_rounded, color: Color(0xFFA9A293))),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Stal ${stal.nummer}', style: tekst(12, weight: FontWeight.w800, color: K.grijs)),
                  Text(paard?.naam ?? (naam?.isNotEmpty == true ? naam! : 'Vrij'),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: tekst(14, weight: FontWeight.w700, color: paard == null ? K.grijs : K.tekst)),
                ]),
              ),
              const SizedBox(width: 6),
            ]),
          ),
        ),
      ),
    );
  }
}

class _PlusKnop extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _PlusKnop({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          height: 48,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFC9C2B3), width: 1.5)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.add_rounded, color: K.accent, size: 20),
            const SizedBox(width: 4),
            Text('Box', style: tekst(13, weight: FontWeight.w700, color: K.accentDonker)),
          ]),
        ),
      ),
    );
  }
}

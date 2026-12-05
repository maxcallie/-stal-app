import 'package:flutter/material.dart';

import '../db.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'stal_bewerken.dart';

/// Stal indelen: rijen met boxen. Tik op een box om nummer, naam, rij of paard aan te passen.
class IndelingScherm extends StatefulWidget {
  const IndelingScherm({super.key});
  @override
  State<IndelingScherm> createState() => _IndelingSchermState();
}

class _IndelingSchermState extends State<IndelingScherm> {
  bool _bezig = false;

  Future<void> _boxErbij(String rij, List<Stal> stallen) async {
    final nummer = stallen.isEmpty ? 1 : stallen.map((s) => s.nummer).reduce((a, b) => a > b ? a : b) + 1;
    try {
      await Db.nieuweStal(nummer, 0, 0, rij: rij);
    } catch (e) {
      if (mounted) toonMelding(context, 'Toevoegen mislukt: $e', fout: true);
    }
  }

  Future<void> _rijWeg(String rij, List<Stal> inRij, List<Paard> paarden) async {
    final ids = {for (final s in inRij) s.id};
    final namen = paarden.where((p) => ids.contains(p.stalId)).map((p) => p.naam).toList();
    final ok = await bevestig(
      context,
      'Rij $rij verwijderen?',
      '${inRij.length} ${inRij.length == 1 ? 'box verdwijnt' : 'boxen verdwijnen'}.${namen.isEmpty ? '' : ' ${namen.join(', ')} ${namen.length == 1 ? 'krijgt' : 'krijgen'} daarna geen stal.'}',
      ja: 'Verwijderen',
    );
    if (!ok) return;
    setState(() => _bezig = true);
    try {
      for (final s in inRij) {
        await Db.verwijderStal(s.id);
      }
    } catch (e) {
      if (mounted) toonMelding(context, 'Verwijderen mislukt: $e', fout: true);
    } finally {
      if (mounted) setState(() => _bezig = false);
    }
  }

  Future<void> _hernummer(List<String> rijen, Map<String, List<Stal>> perRij) async {
    final ok = await bevestig(context, 'Doorlopend nummeren?',
        'Alle boxen krijgen opnieuw een nummer: rij A eerst, dan B, enzovoort. Paarden blijven in hun box staan. Eigen nummers gaan verloren.',
        ja: 'Hernummeren');
    if (!ok) return;
    setState(() => _bezig = true);
    try {
      // stal_indeling nummert alles doorlopend; ontbrekende rij-letters worden opgeschoven
      await Db.stalIndeling([for (final r in rijen) perRij[r]!.length]);
      if (mounted) toonMelding(context, 'Alle boxen zijn doorlopend genummerd');
    } catch (e) {
      if (mounted) toonMelding(context, 'Hernummeren mislukt: $e', fout: true);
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
            final perRij = <String, List<Stal>>{};
            for (final s in stallen) {
              perRij.putIfAbsent(s.rij, () => []).add(s);
            }
            for (final l in perRij.values) {
              l.sort((a, b) => a.nummer.compareTo(b.nummer));
            }
            final rijen = perRij.keys.toList()..sort();
            final volgendeRij = String.fromCharCode((rijen.isEmpty ? 64 : rijen.last.codeUnitAt(0)) + 1);
            final aaneengesloten = [for (var i = 0; i < rijen.length; i++) rijen[i] == String.fromCharCode(65 + i)].every((x) => x);

            return ListView(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 40),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text('Tik op een box om het nummer, de naam, de rij of het paard aan te passen. Het stalbord volgt deze volgorde.',
                      style: tekst(14, color: K.grijs).copyWith(height: 1.45)),
                ),
                for (final r in rijen) ...[
                  const SizedBox(height: 18),
                  Row(children: [
                    const SizedBox(width: 4),
                    Expanded(child: Text('Rij $r', style: kop(22))),
                    Text('${perRij[r]!.length} ${perRij[r]!.length == 1 ? 'box' : 'boxen'}', style: tekst(13, color: K.grijs, weight: FontWeight.w600)),
                    IconButton(
                      tooltip: 'Rij $r verwijderen',
                      onPressed: _bezig ? null : () => _rijWeg(r, perRij[r]!, paarden),
                      icon: const Icon(Icons.delete_outline_rounded, color: K.grijs),
                    ),
                  ]),
                  const SizedBox(height: 6),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final s in perRij[r]!)
                      _BoxKnop(
                        stal: s,
                        paard: perStal[s.id],
                        onTap: () => bewerkStal(context, s, stallen, paarden),
                      ),
                    _PlusKnop(onTap: () => _boxErbij(r, stallen)),
                  ]),
                ],
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  onPressed: _bezig || volgendeRij.codeUnitAt(0) > 90 ? null : () => _boxErbij(volgendeRij, stallen),
                  icon: const Icon(Icons.add),
                  label: Text('Rij $volgendeRij toevoegen'),
                ),
                const SizedBox(height: 8),
                if (stallen.isNotEmpty && aaneengesloten)
                  TextButton.icon(
                    onPressed: _bezig ? null : () => _hernummer(rijen, perRij),
                    icon: const Icon(Icons.format_list_numbered_rounded),
                    label: const Text('Alle boxen doorlopend nummeren'),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _BoxKnop extends StatelessWidget {
  final Stal stal;
  final Paard? paard;
  final VoidCallback onTap;
  const _BoxKnop({required this.stal, required this.paard, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final naam = stal.naam?.trim();
    return Semantics(
      button: true,
      label: '${stal.label}${paard == null ? ', vrij' : ', ${paard!.naam}'}',
      excludeSemantics: true,
      child: Material(
        color: K.wit,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 104,
            height: 120,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(
                height: 66,
                child: Stack(fit: StackFit.expand, children: [
                  if (paard != null)
                    PaardBeeld(paard!)
                  else
                    const ColoredBox(color: Color(0xFFEDE8DE), child: Icon(Icons.add_rounded, color: Color(0xFFA9A293))),
                  Positioned(
                    left: 6,
                    top: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(color: const Color(0xE6FFFFFF), borderRadius: BorderRadius.circular(99)),
                      child: Text('${stal.nummer}', style: tekst(12, weight: FontWeight.w800)),
                    ),
                  ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(paard?.naam ?? 'Vrij', maxLines: 1, overflow: TextOverflow.ellipsis, style: tekst(13, weight: FontWeight.w700, color: paard == null ? K.grijs : K.tekst)),
                  if (naam != null && naam.isNotEmpty)
                    Text(naam, maxLines: 1, overflow: TextOverflow.ellipsis, style: tekst(11, color: K.grijs)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _PlusKnop extends StatelessWidget {
  final VoidCallback onTap;
  const _PlusKnop({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Box toevoegen',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          width: 104,
          height: 120,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFC9C2B3), width: 1.5)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.add_rounded, color: K.accent),
            const SizedBox(height: 4),
            Text('Box', style: tekst(13, weight: FontWeight.w700, color: K.accentDonker)),
          ]),
        ),
      ),
    );
  }
}

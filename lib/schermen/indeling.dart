import 'package:flutter/material.dart';

import '../db.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

/// Stal indelen: per rij het aantal boxen. Het stalbord volgt deze volgorde.
class IndelingScherm extends StatefulWidget {
  const IndelingScherm({super.key});
  @override
  State<IndelingScherm> createState() => _IndelingSchermState();
}

class _IndelingSchermState extends State<IndelingScherm> {
  List<int>? _rijen; // aantal boxen per rij
  bool _bezig = false;

  void _vulVanuit(List<Stal> stallen) {
    if (_rijen != null) return;
    final telling = <String, int>{};
    for (final s in stallen) {
      telling[s.rij] = (telling[s.rij] ?? 0) + 1;
    }
    final letters = telling.keys.toList()..sort();
    _rijen = letters.isEmpty ? [6] : [for (final l in letters) telling[l]!];
  }

  Future<void> _bewaar(List<Stal> stallen, List<Paard> paarden) async {
    final rijen = _rijen!;
    // Welke paarden raken hun stal kwijt?
    final blijft = <String>{};
    final perRij = <String, List<Stal>>{};
    for (final s in stallen) {
      perRij.putIfAbsent(s.rij, () => []).add(s);
    }
    for (var i = 0; i < rijen.length; i++) {
      final lijst = perRij[String.fromCharCode(65 + i)] ?? [];
      lijst.sort((a, b) => a.nummer.compareTo(b.nummer));
      blijft.addAll(lijst.take(rijen[i]).map((s) => s.id));
    }
    final kwijt = paarden.where((p) => p.stalId != null && !blijft.contains(p.stalId)).map((p) => p.naam).toList();
    if (kwijt.isNotEmpty) {
      final ok = await bevestig(context, 'Boxen verdwijnen',
          '${kwijt.join(', ')} ${kwijt.length == 1 ? 'staat' : 'staan'} in een box die verdwijnt en ${kwijt.length == 1 ? 'krijgt' : 'krijgen'} dan geen stal. Doorgaan?',
          ja: 'Doorgaan');
      if (!ok) return;
    }
    setState(() => _bezig = true);
    try {
      await Db.stalIndeling(rijen);
      if (mounted) {
        toonMelding(context, 'Stal ingedeeld: ${rijen.fold(0, (a, b) => a + b)} boxen');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) toonMelding(context, 'Opslaan mislukt: $e', fout: true);
    } finally {
      if (mounted) setState(() => _bezig = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Stal indelen', style: kop(20)), backgroundColor: K.achtergrond),
      body: StreamBuilder<List<Stal>>(
        stream: Db.stallen(),
        builder: (context, stalSnap) => StreamBuilder<List<Paard>>(
          stream: Db.paarden(),
          builder: (context, paardSnap) {
            if (!stalSnap.hasData) return const Center(child: CircularProgressIndicator());
            final stallen = stalSnap.data!;
            final paarden = paardSnap.data ?? const <Paard>[];
            _vulVanuit(stallen);
            final rijen = _rijen!;
            final bezetIds = {for (final p in paarden) if (p.stalId != null) p.stalId!};
            final perRij = <String, List<Stal>>{};
            for (final s in stallen) {
              perRij.putIfAbsent(s.rij, () => []).add(s);
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
              children: [
                Text('Vertel per rij hoeveel boxen er zijn. Het stalbord volgt de route die je door de stal loopt. Bestaande boxen houden hun paard.',
                    style: tekst(14, color: K.grijs).copyWith(height: 1.45)),
                const SizedBox(height: 16),
                Kaart(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    for (var i = 0; i < rijen.length; i++) ...[
                      if (i > 0) const SizedBox(height: 10),
                      Text('RIJ ${String.fromCharCode(65 + i)}', style: tekst(11, color: K.grijs, weight: FontWeight.w800).copyWith(letterSpacing: 0.5)),
                      const SizedBox(height: 4),
                      Wrap(spacing: 4, runSpacing: 4, children: [
                        for (var k = 0; k < rijen[i]; k++)
                          _Box(
                            nummer: rijen.take(i).fold(0, (a, b) => a + b) + k + 1,
                            vol: k < (perRij[String.fromCharCode(65 + i)] ?? const <Stal>[]).length &&
                                bezetIds.contains(((perRij[String.fromCharCode(65 + i)]!)..sort((a, b) => a.nummer.compareTo(b.nummer)))[k].id),
                          ),
                      ]),
                    ],
                    const SizedBox(height: 12),
                    Row(children: [
                      Container(width: 12, height: 12, decoration: BoxDecoration(color: const Color(0xFFCFE8D2), borderRadius: BorderRadius.circular(3))),
                      const SizedBox(width: 6),
                      Text('Met paard', style: tekst(12, color: K.grijs)),
                      const SizedBox(width: 14),
                      Container(width: 12, height: 12, decoration: BoxDecoration(color: const Color(0xFFE9ECE6), borderRadius: BorderRadius.circular(3))),
                      const SizedBox(width: 6),
                      Text('Vrij', style: tekst(12, color: K.grijs)),
                    ]),
                  ]),
                ),
                const SizedBox(height: 16),
                Kaart(
                  padding: EdgeInsets.zero,
                  child: Column(children: [
                    for (var i = 0; i < rijen.length; i++)
                      Container(
                        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                        decoration: BoxDecoration(border: i == 0 ? null : const Border(top: BorderSide(color: K.lijn))),
                        child: Row(children: [
                          Expanded(child: Text('Rij ${String.fromCharCode(65 + i)}', style: tekst(16, weight: FontWeight.w700))),
                          IconButton.outlined(
                            tooltip: 'Box minder',
                            onPressed: rijen[i] > 1 ? () => setState(() => rijen[i]--) : null,
                            icon: const Icon(Icons.remove),
                          ),
                          SizedBox(width: 36, child: Text('${rijen[i]}', textAlign: TextAlign.center, style: kop(20))),
                          IconButton.outlined(
                            tooltip: 'Box erbij',
                            onPressed: rijen[i] < 40 ? () => setState(() => rijen[i]++) : null,
                            icon: const Icon(Icons.add),
                          ),
                          IconButton(
                            tooltip: 'Rij verwijderen',
                            onPressed: rijen.length > 1 ? () => setState(() => rijen.removeAt(i)) : null,
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ]),
                      ),
                    InkWell(
                      onTap: rijen.length < 26 ? () => setState(() => rijen.add(6)) : null,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: const BoxDecoration(border: Border(top: BorderSide(color: K.lijn))),
                        child: Text('+ Rij toevoegen', style: tekst(15, weight: FontWeight.w700, color: K.accentDonker)),
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _bezig ? null : () => _bewaar(stallen, paarden),
                  child: _bezig
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: K.wit))
                      : Text('Opslaan · ${rijen.fold(0, (a, b) => a + b)} boxen'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Box extends StatelessWidget {
  final int nummer;
  final bool vol;
  const _Box({required this.nummer, required this.vol});

  @override
  Widget build(BuildContext context) => Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: vol ? const Color(0xFFCFE8D2) : const Color(0xFFE9ECE6), borderRadius: BorderRadius.circular(8)),
        child: Text('$nummer', style: tekst(12, weight: FontWeight.w800, color: vol ? K.groen : const Color(0xFF8A948C))),
      );
}

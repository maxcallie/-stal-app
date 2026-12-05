import 'package:flutter/material.dart';

import '../db.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'paard.dart';

/// Eén box aanpassen: nummer, naam, gang en kant, paard, of verwijderen. Alleen voor beheerders.
Future<void> bewerkStal(BuildContext context, Stal stal, List<Stal> stallen, List<Paard> paarden) {
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
      child: _StalBewerken(stal: stal, stallen: stallen, paarden: paarden),
    ),
  );
}

class _StalBewerken extends StatefulWidget {
  final Stal stal;
  final List<Stal> stallen;
  final List<Paard> paarden;
  const _StalBewerken({required this.stal, required this.stallen, required this.paarden});
  @override
  State<_StalBewerken> createState() => _StalBewerkenState();
}

class _StalBewerkenState extends State<_StalBewerken> {
  late final _nummer = TextEditingController(text: '${widget.stal.nummer}');
  late final _naam = TextEditingController(text: widget.stal.naam);
  late int _gang = widget.stal.gang;
  late String _kant = widget.stal.kant;
  Paard? _paard;
  Paard? _paardWas;
  bool _bezig = false;

  @override
  void initState() {
    super.initState();
    _paardWas = widget.paarden.where((p) => p.stalId == widget.stal.id).firstOrNull;
    _paard = _paardWas;
  }

  @override
  void dispose() {
    _nummer.dispose();
    _naam.dispose();
    super.dispose();
  }

  List<int> get _gangen {
    final g = {1, for (final s in widget.stallen) s.gang}.toList()..sort();
    return g;
  }

  Future<void> _kiesPaard() async {
    final nummers = {for (final s in widget.stallen) s.id: s.nummer};
    final lijst = [...widget.paarden]..sort((a, b) {
        final aVrij = a.stalId == null || nummers[a.stalId] == null;
        final bVrij = b.stalId == null || nummers[b.stalId] == null;
        if (aVrij != bVrij) return aVrij ? -1 : 1;
        return a.naam.compareTo(b.naam);
      });
    final keuze = await showModalBottomSheet<Object>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.7),
        child: SafeArea(
          child: ListView(shrinkWrap: true, children: [
            Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 8), child: Text('Welk paard staat hier?', style: kop(20))),
            ListTile(
              leading: const CircleAvatar(backgroundColor: Color(0xFFE6F2E3), child: Icon(Icons.add, color: K.accent)),
              title: const Text('Nieuw paard toevoegen'),
              onTap: () => Navigator.pop(c, 'nieuw'),
            ),
            ListTile(
              leading: const CircleAvatar(backgroundColor: Color(0xFFEDE8DE), child: Icon(Icons.remove, color: K.grijs)),
              title: const Text('Geen paard (box is vrij)'),
              onTap: () => Navigator.pop(c, 'leeg'),
            ),
            for (final p in lijst)
              ListTile(
                leading: PaardAvatar(p, grootte: 42),
                title: Text(p.naam),
                subtitle: Text(p.stalId == widget.stal.id
                    ? 'Staat hier nu'
                    : (p.stalId == null || nummers[p.stalId] == null)
                        ? 'Nog geen stal'
                        : 'Staat nu in stal ${nummers[p.stalId]}'),
                onTap: () => Navigator.pop(c, p),
              ),
          ]),
        ),
      ),
    );
    if (!mounted || keuze == null) return;
    if (keuze == 'nieuw') {
      Navigator.pop(context);
      Navigator.push(context, MaterialPageRoute(builder: (_) => PaardFormulier(stalId: widget.stal.id)));
      return;
    }
    setState(() => _paard = keuze is Paard ? keuze : null);
  }

  Future<void> _bewaar() async {
    final n = int.tryParse(_nummer.text.trim());
    if (n == null || n < 1 || n > 9999) {
      toonMelding(context, 'Vul een geldig stalnummer in', fout: true);
      return;
    }
    if (widget.stallen.any((s) => s.nummer == n && s.id != widget.stal.id)) {
      toonMelding(context, 'Stal $n bestaat al. Kies een ander nummer.', fout: true);
      return;
    }
    setState(() => _bezig = true);
    try {
      await Db.werkStalBij(widget.stal.id, {
        'nummer': n,
        'naam': _naam.text.trim().isEmpty ? null : _naam.text.trim(),
        'gang': _gang,
        'kant': _kant,
      });
      if (_paard?.id != _paardWas?.id) {
        if (_paardWas != null) await Db.zetPaardInStal(_paardWas!.id, null);
        if (_paard != null) await Db.zetPaardInStal(_paard!.id, widget.stal.id);
      }
      if (mounted) {
        Navigator.pop(context);
        toonMelding(context, 'Stal $n opgeslagen');
      }
    } catch (e) {
      if (mounted) toonMelding(context, 'Opslaan mislukt: $e', fout: true);
    } finally {
      if (mounted) setState(() => _bezig = false);
    }
  }

  Future<void> _verwijder() async {
    final ok = await bevestig(
      context,
      'Stal ${widget.stal.nummer} verwijderen?',
      _paardWas == null ? 'De box verdwijnt van het stalbord.' : '${_paardWas!.naam} staat hier nu. Het paard blijft bestaan maar heeft daarna geen stal.',
      ja: 'Verwijderen',
    );
    if (!ok) return;
    try {
      await Db.verwijderStal(widget.stal.id);
      if (mounted) {
        Navigator.pop(context);
        toonMelding(context, 'Stal ${widget.stal.nummer} verwijderd');
      }
    } catch (e) {
      if (mounted) toonMelding(context, 'Verwijderen mislukt: $e', fout: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text('Stal ${widget.stal.nummer} aanpassen', style: kop(24)),
          const SizedBox(height: 16),
          Row(children: [
            SizedBox(
              width: 110,
              child: TextField(
                controller: _nummer,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Nummer'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _naam,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Naam (optioneel)', hintText: 'Bijv. Hengstenbox'),
              ),
            ),
          ]),
          const SizedBox(height: 16),
          Text('Plek in de stal', style: tekst(13, weight: FontWeight.w700, color: K.grijs)),
          const SizedBox(height: 6),
          if (_gangen.length > 1) ...[
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final g in _gangen)
                ChoiceChip(label: Text('Gang $g'), selected: _gang == g, onSelected: (_) => setState(() => _gang = g)),
            ]),
            const SizedBox(height: 8),
          ],
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'links', label: Text('Links'), icon: Icon(Icons.west_rounded, size: 18)),
              ButtonSegment(value: 'rechts', label: Text('Rechts'), icon: Icon(Icons.east_rounded, size: 18)),
            ],
            selected: {_kant},
            onSelectionChanged: (k) => setState(() => _kant = k.first),
          ),
          const SizedBox(height: 16),
          Text('Paard in deze stal', style: tekst(13, weight: FontWeight.w700, color: K.grijs)),
          const SizedBox(height: 6),
          Material(
            color: K.wit,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: _kiesPaard,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  if (_paard != null) PaardAvatar(_paard!, grootte: 40) else const Icon(Icons.add_circle_outline_rounded, color: K.accent, size: 32),
                  const SizedBox(width: 12),
                  Expanded(child: Text(_paard?.naam ?? 'Vrij · tik om een paard te plaatsen', style: tekst(15, weight: FontWeight.w600))),
                  Text('Wijzigen', style: tekst(13, weight: FontWeight.w700, color: K.accentDonker)),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 22),
          FilledButton(
            onPressed: _bezig ? null : _bewaar,
            child: _bezig ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: K.wit)) : const Text('Opslaan'),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: _verwijder,
            style: TextButton.styleFrom(foregroundColor: K.oranje),
            child: const Text('Deze stal verwijderen'),
          ),
        ]),
      ),
    );
  }
}

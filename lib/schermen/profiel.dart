import 'package:flutter/material.dart';

import '../db.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

/// Eigen naam en agendakleur. De kleur en naam komen op de afspraak als je een dienst neemt.
class ProfielScherm extends StatefulWidget {
  const ProfielScherm({super.key});
  @override
  State<ProfielScherm> createState() => _ProfielSchermState();
}

class _ProfielSchermState extends State<ProfielScherm> {
  final _ik = Db.profiel.value!;
  late final _naam = TextEditingController(text: _ik.naam);
  late final _agendaNaam = TextEditingController(text: _ik.agendaNaam);
  late String? _kleur = _ik.agendaKleur;
  bool _bezig = false;

  @override
  void dispose() {
    _naam.dispose();
    _agendaNaam.dispose();
    super.dispose();
  }

  Future<void> _bewaar() async {
    setState(() => _bezig = true);
    try {
      await Db.werkProfielBij(_ik.id, {
        'naam': _naam.text.trim(),
        'agenda_naam': _agendaNaam.text.trim().isEmpty ? null : _agendaNaam.text.trim(),
        'agenda_kleur': _kleur,
      });
      if (mounted) {
        toonMelding(context, 'Profiel opgeslagen');
        Navigator.pop(context);
      }
    } catch (e) {
      final tekstje = e.toString().contains('agenda_kleur') ? 'Die kleur is al van iemand anders' : 'Opslaan mislukt: $e';
      if (mounted) toonMelding(context, tekstje, fout: true);
    } finally {
      if (mounted) setState(() => _bezig = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Mijn profiel', style: kop(20)), backgroundColor: K.achtergrond),
      body: FutureBuilder<List<Profiel>>(
        future: Db.profielen(),
        builder: (context, snap) {
          final bezet = {
            for (final p in snap.data ?? const <Profiel>[])
              if (p.id != _ik.id && p.agendaKleur != null) p.agendaKleur!: p.voornaam,
          };
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
            children: [
              TextField(controller: _naam, decoration: const InputDecoration(labelText: 'Volledige naam')),
              const SizedBox(height: 12),
              TextField(
                controller: _agendaNaam,
                decoration: const InputDecoration(
                  labelText: 'Naam in de agenda',
                  helperText: 'Zo komt je naam in de omschrijving van een dienst te staan.',
                ),
              ),
              const SizedBox(height: 24),
              Text('Mijn agendakleur', style: kop(17)),
              const SizedBox(height: 4),
              Text('Neem dezelfde kleur die je nu in Google Agenda gebruikt.', style: tekst(13, color: K.grijs)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 12,
                children: [
                  for (final e in googleKleuren.entries)
                    _KleurKeuze(
                      naam: e.value.$1,
                      kleur: e.value.$2,
                      gekozen: _kleur == e.key,
                      vanWie: bezet[e.key],
                      onTap: bezet.containsKey(e.key) ? null : () => setState(() => _kleur = e.key),
                    ),
                ],
              ),
              const SizedBox(height: 28),
              FilledButton(
                onPressed: _bezig ? null : _bewaar,
                child: _bezig ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: K.wit)) : const Text('Opslaan'),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () async {
                  Navigator.of(context).popUntil((r) => r.isFirst);
                  await sb.auth.signOut();
                },
                child: const Text('Uitloggen'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _KleurKeuze extends StatelessWidget {
  final String naam;
  final Color kleur;
  final bool gekozen;
  final String? vanWie;
  final VoidCallback? onTap;
  const _KleurKeuze({required this.naam, required this.kleur, required this.gekozen, this.vanWie, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: gekozen,
      label: vanWie == null ? naam : '$naam, al gekozen door $vanWie',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 64,
          child: Column(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: vanWie == null ? kleur : kleur.withAlpha(90),
                shape: BoxShape.circle,
                border: Border.all(color: gekozen ? K.tekst : Colors.transparent, width: 3),
              ),
              child: gekozen ? const Icon(Icons.check_rounded, color: K.wit) : null,
            ),
            const SizedBox(height: 4),
            Text(vanWie ?? naam, style: tekst(11, color: vanWie == null ? K.tekst : K.grijs), overflow: TextOverflow.ellipsis),
          ]),
        ),
      ),
    );
  }
}

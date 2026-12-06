import 'package:flutter/material.dart';

import '../db.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

/// Alle mensen op stal, met of zonder account. Alleen voor de beheerder.
class StalgenotenScherm extends StatelessWidget {
  const StalgenotenScherm({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: K.achtergrond,
      appBar: AppBar(title: const Text('Stalgenoten'), backgroundColor: Colors.transparent),
      body: Stack(children: [
        const Positioned.fill(child: GlasAchtergrond()),
        StreamBuilder<List<Stalgenoot>>(
          stream: Db.stalgenoten(),
          builder: (context, sg) => StreamBuilder<List<Paard>>(
            stream: Db.paarden(),
            builder: (context, ps) => StreamBuilder<Map<String, Set<String>>>(
              stream: Db.bijrijders(),
              builder: (context, bs) {
                if (!sg.hasData) return const Center(child: CircularProgressIndicator());
                final alle = sg.data!;
                final paarden = ps.data ?? const <Paard>[];
                final bijrijders = bs.data ?? const <String, Set<String>>{};
                final groepen = [
                  ('Beheer en agenda', alle.where((s) => s.rol == 'beheerder' || s.rol == 'agendabeheerder').toList()),
                  ('Stalgenoten', alle.where((s) => s.rol == 'stalgenoot').toList()),
                  ('Bijrijders', alle.where((s) => s.rol == 'bijrijder').toList()),
                ];
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
                  children: [
                    Text(
                      'Maak iedereen alvast aan. Logt iemand later in met Google, dan koppel je het account met één tik. '
                      'Met een Gmail-adres gaat dat vanzelf.',
                      style: tekst(13.5, color: K.grijs).copyWith(height: 1.45),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () => bewerkStalgenoot(context, null, alle, paarden, bijrijders),
                      icon: const Icon(Icons.person_add_alt_1_outlined),
                      label: const Text('Stalgenoot toevoegen'),
                    ),
                    for (final (titel, lijst) in groepen)
                      if (lijst.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
                          child: Text('$titel (${lijst.length})', style: kop(18, weight: FontWeight.w700)),
                        ),
                        GlasVlak(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Column(children: [
                            for (var i = 0; i < lijst.length; i++) ...[
                              if (i > 0) const Divider(height: 1, indent: 64, color: Color(0x1A111111)),
                              _Rij(
                                s: lijst[i],
                                eigen: paarden.where((p) => p.eigenaarId == lijst[i].id).map((p) => p.naam).toList(),
                                rijdt: paarden.where((p) => bijrijders[p.id]?.contains(lijst[i].id) ?? false).map((p) => p.naam).toList(),
                                onTap: () => bewerkStalgenoot(context, lijst[i], alle, paarden, bijrijders),
                              ),
                            ],
                          ]),
                        ),
                      ],
                  ],
                );
              },
            ),
          ),
        ),
      ]),
    );
  }
}

class _Rij extends StatelessWidget {
  final Stalgenoot s;
  final List<String> eigen, rijdt;
  final VoidCallback onTap;
  const _Rij({required this.s, required this.eigen, required this.rijdt, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final regels = [
      if (s.rol == 'beheerder' || s.rol == 'agendabeheerder') s.rolLabel,
      if (eigen.isNotEmpty) 'Eigenaar van ${eigen.join(', ')}',
      if (rijdt.isNotEmpty) 'Rijdt ${rijdt.join(', ')}',
      if (s.teltNietMee && !s.isBijrijder) 'Telt niet mee (uitzondering)',
      if (!s.isBijrijder && !s.teltNietMee && eigen.isEmpty) 'Nog geen paard: telt niet mee',
      if (s.bijnamen.isNotEmpty) 'Ook: ${s.bijnamen.join(', ')}',
    ];
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: s.isBijrijder ? K.lavendel : K.munt,
              shape: BoxShape.circle,
              border: Border.all(color: K.tekst, width: 1.5),
            ),
            child: Text(s.naam.isEmpty ? '?' : s.naam[0].toUpperCase(), style: kop(16, weight: FontWeight.w700)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(s.naam, overflow: TextOverflow.ellipsis, style: tekst(15, weight: FontWeight.w700))),
                const SizedBox(width: 6),
                if (s.profielId != null)
                  const Tooltip(message: 'Heeft een account', child: Icon(Icons.verified_user_outlined, size: 16, color: K.accent)),
              ]),
              Text(regels.join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis, style: tekst(12.5, color: K.grijs)),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: K.grijs),
        ]),
      ),
    );
  }
}

Future<void> bewerkStalgenoot(
    BuildContext context, Stalgenoot? s, List<Stalgenoot> alle, List<Paard> paarden, Map<String, Set<String>> bijrijders) {
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.9),
        child: _Bewerken(s: s, alle: alle, paarden: paarden, bijrijders: bijrijders),
      ),
    ),
  );
}

class _Bewerken extends StatefulWidget {
  final Stalgenoot? s;
  final List<Stalgenoot> alle;
  final List<Paard> paarden;
  final Map<String, Set<String>> bijrijders;
  const _Bewerken({required this.s, required this.alle, required this.paarden, required this.bijrijders});
  @override
  State<_Bewerken> createState() => _BewerkenState();
}

class _BewerkenState extends State<_Bewerken> {
  late final _naam = TextEditingController(text: widget.s?.naam);
  late final _bijnamen = TextEditingController(text: widget.s?.bijnamen.join(', '));
  late final _email = TextEditingController(text: widget.s?.email);
  late String _rol = widget.s?.rol ?? 'stalgenoot';
  late bool _teltNietMee = widget.s?.teltNietMee ?? false;
  late final Set<String> _eigen = {for (final p in widget.paarden) if (widget.s != null && p.eigenaarId == widget.s!.id) p.id};
  late final Set<String> _rijdt = {
    for (final p in widget.paarden)
      if (widget.s != null && (widget.bijrijders[p.id]?.contains(widget.s!.id) ?? false)) p.id
  };
  bool _bezig = false;

  @override
  void dispose() {
    _naam.dispose();
    _bijnamen.dispose();
    _email.dispose();
    super.dispose();
  }

  String? _eigenaarNaam(Paard p) {
    if (p.eigenaarId == null || p.eigenaarId == widget.s?.id) return null;
    return widget.alle.where((x) => x.id == p.eigenaarId).firstOrNull?.naam;
  }

  Future<void> _bewaar() async {
    final naam = _naam.text.trim();
    if (naam.isEmpty) {
      toonMelding(context, 'Vul een naam in', fout: true);
      return;
    }
    final email = _email.text.trim();
    if (email.isNotEmpty && !email.contains('@')) {
      toonMelding(context, 'Dit e-mailadres klopt niet', fout: true);
      return;
    }
    setState(() => _bezig = true);
    try {
      final bijnamen = _bijnamen.text.split(',').map((b) => b.trim()).where((b) => b.isNotEmpty).toList();
      final id = await Db.bewaarStalgenoot(widget.s?.id, {
        'naam': naam,
        'bijnamen': bijnamen,
        'rol': _rol,
        'email': email.isEmpty ? null : email,
        'telt_niet_mee': _rol != 'bijrijder' && _teltNietMee,
      });
      final eigen = _rol == 'bijrijder' ? <String>{} : _eigen;
      for (final p in widget.paarden) {
        final nu = p.eigenaarId == id;
        if (eigen.contains(p.id) && !nu) await Db.zetEigenaar(p.id, id);
        if (!eigen.contains(p.id) && nu) await Db.zetEigenaar(p.id, null);
        final rijders = {...?widget.bijrijders[p.id]};
        final was = rijders.contains(id);
        final wordt = _rijdt.contains(p.id) && !eigen.contains(p.id);
        if (was != wordt) {
          wordt ? rijders.add(id) : rijders.remove(id);
          await Db.zetBijrijders(p.id, rijders);
        }
      }
      if (mounted) {
        Navigator.pop(context);
        toonMelding(context, '$naam is opgeslagen');
      }
    } catch (e) {
      if (mounted) toonMelding(context, 'Opslaan mislukt: $e', fout: true);
    } finally {
      if (mounted) setState(() => _bezig = false);
    }
  }

  Future<void> _verwijder() async {
    final s = widget.s!;
    final ok = await bevestig(
      context,
      '${s.naam} verwijderen?',
      s.profielId == null
          ? 'De koppelingen met paarden verdwijnen ook.'
          : '${s.naam} heeft een account. Het account blijft bestaan maar is daarna niet meer gekoppeld.',
      ja: 'Verwijderen',
    );
    if (!ok) return;
    try {
      await Db.verwijderStalgenoot(s.id);
      if (mounted) {
        Navigator.pop(context);
        toonMelding(context, '${s.naam} is verwijderd');
      }
    } catch (e) {
      if (mounted) toonMelding(context, 'Verwijderen mislukt: $e', fout: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final ikZelf = s?.profielId != null && s?.profielId == Db.profiel.value?.id;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(s == null ? 'Nieuwe stalgenoot' : s.naam, style: kop(24, weight: FontWeight.w700)),
          if (s != null) ...[
            const SizedBox(height: 4),
            Text(s.profielId == null ? 'Nog geen account gekoppeld' : 'Account gekoppeld',
                style: tekst(13, color: s.profielId == null ? K.grijs : K.accent, weight: FontWeight.w600)),
          ],
          const SizedBox(height: 16),
          TextField(controller: _naam, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Naam')),
          const SizedBox(height: 12),
          TextField(
            controller: _bijnamen,
            decoration: const InputDecoration(
              labelText: 'Andere schrijfwijzen in de agenda (optioneel)',
              hintText: 'Bijv. Linds, Lin',
              helperText: 'Scheid met komma\'s. Zo herkent de app ook "Linds" als Lindsey.',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'Gmail-adres (optioneel)',
              helperText: 'Als je dit invult, wordt het account bij de eerste Google-login vanzelf gekoppeld.',
              helperMaxLines: 2,
            ),
          ),
          const SizedBox(height: 16),
          Text('Rol', style: tekst(13, weight: FontWeight.w700, color: K.grijs)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (r, label) in const [
              ('stalgenoot', 'Stalgenoot'),
              ('bijrijder', 'Bijrijder'),
              ('agendabeheerder', 'Agendabeheerder'),
              ('beheerder', 'Beheerder'),
            ])
              ChoiceChip(
                label: Text(label),
                selected: _rol == r,
                onSelected: ikZelf && r != 'beheerder' ? null : (_) => setState(() => _rol = r),
              ),
          ]),
          const SizedBox(height: 4),
          Text(
            switch (_rol) {
              'bijrijder' => 'Kan de app gebruiken, doet geen diensten en telt niet mee in de verdeling.',
              'agendabeheerder' => 'Ziet ook de verdeling, het maandoverzicht en de agendalog. Telt mee als hij of zij een paard heeft.',
              'beheerder' => 'Mag alles in de app.',
              _ => 'Telt mee in de verdeling naar verhouding van het aantal paarden.',
            },
            style: tekst(12.5, color: K.grijs),
          ),
          if (_rol != 'bijrijder') ...[
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _teltNietMee,
              onChanged: (v) => setState(() => _teltNietMee = v),
              title: Text('Telt niet mee voor de weidediensten', style: tekst(14.5, weight: FontWeight.w700)),
              subtitle: Text('Voor uitzonderlijke situaties. Zet dit weer uit als het voorbij is.', style: tekst(12.5, color: K.grijs)),
            ),
            const SizedBox(height: 10),
            Text('Eigenaar van', style: tekst(13, weight: FontWeight.w700, color: K.grijs)),
            const SizedBox(height: 6),
            if (widget.paarden.isEmpty) Text('Er staan nog geen paarden in de app.', style: tekst(13, color: K.grijs)),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final p in widget.paarden)
                FilterChip(
                  label: Text(_eigenaarNaam(p) == null || _eigen.contains(p.id) ? p.naam : '${p.naam} (nu ${_eigenaarNaam(p)})'),
                  selected: _eigen.contains(p.id),
                  onSelected: (aan) => setState(() => aan ? _eigen.add(p.id) : _eigen.remove(p.id)),
                ),
            ]),
          ],
          const SizedBox(height: 18),
          Text('Bijrijder van', style: tekst(13, weight: FontWeight.w700, color: K.grijs)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final p in widget.paarden.where((p) => !_eigen.contains(p.id) || _rol == 'bijrijder'))
              FilterChip(
                label: Text(p.naam),
                selected: _rijdt.contains(p.id),
                onSelected: (aan) => setState(() => aan ? _rijdt.add(p.id) : _rijdt.remove(p.id)),
              ),
          ]),
          const SizedBox(height: 22),
          FilledButton(
            onPressed: _bezig ? null : _bewaar,
            child: _bezig ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: K.wit)) : const Text('Opslaan'),
          ),
          if (s != null && !ikZelf) ...[
            const SizedBox(height: 6),
            TextButton(
              onPressed: _verwijder,
              style: TextButton.styleFrom(foregroundColor: K.oranje),
              child: const Text('Verwijderen'),
            ),
          ],
        ]),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../adres.dart';
import '../db.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

/// Platformpagina (alleen platformbeheerder): stallen aanmaken en per stal functies aan- of uitzetten.
class PlatformScherm extends StatefulWidget {
  const PlatformScherm({super.key});
  @override
  State<PlatformScherm> createState() => _PlatformSchermState();
}

class _PlatformSchermState extends State<PlatformScherm> {
  late Future<List<Functie>> _functies = Db.alleFuncties();
  List<Locatie> _stallen = Db.mijnLocaties;

  Future<void> _herlaad() async {
    await Db.laadLocaties(Db.locatie?.slug);
    if (Db.locatie != null) await Db.kiesLocatie(Db.locatie!);
    if (mounted) setState(() => _stallen = Db.mijnLocaties);
  }

  Future<void> _nieuw() async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => Padding(padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom), child: const _NieuweStal()),
    );
    if (ok == true) await _herlaad();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: K.achtergrond,
      appBar: AppBar(title: const Text('Platform'), backgroundColor: Colors.transparent),
      body: Stack(children: [
        const Positioned.fill(child: GlasAchtergrond()),
        FutureBuilder<List<Functie>>(
          future: _functies,
          builder: (context, fs) {
            if (fs.hasError) {
              return Center(
                child: TextButton(onPressed: () => setState(() => _functies = Db.alleFuncties()), child: Text('Laden mislukt: ${fs.error}')),
              );
            }
            if (!fs.hasData) return const Center(child: CircularProgressIndicator());
            final functies = fs.data!;
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
              children: [
                Text('Alle stallen op Stalplan. Tik op een stal om de naam, het adres en de functies in te stellen.',
                    style: tekst(13.5, color: K.grijs).copyWith(height: 1.45)),
                const SizedBox(height: 12),
                FilledButton.icon(onPressed: _nieuw, icon: const Icon(Icons.add_home_outlined), label: const Text('Nieuwe stal')),
                const SizedBox(height: 16),
                for (final l in _stallen) ...[
                  _StalRij(locatie: l, functies: functies, opnieuw: _herlaad),
                  const SizedBox(height: 10),
                ],
                const SizedBox(height: 16),
                Text('Functies', style: kop(20, weight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('"In ontwikkeling" kun je alleen aanzetten in een teststal. "Gepland" bestaat nog niet.',
                    style: tekst(12.5, color: K.grijs)),
                const SizedBox(height: 8),
                GlasVlak(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(children: [
                    for (final f in functies)
                      ListTile(
                        dense: true,
                        title: Text(f.naam, style: tekst(14, weight: FontWeight.w700)),
                        subtitle: f.omschrijving == null ? null : Text(f.omschrijving!, style: tekst(12, color: K.grijs)),
                        trailing: _StatusPil(f.status),
                      ),
                  ]),
                ),
              ],
            );
          },
        ),
      ]),
    );
  }
}

class _StatusPil extends StatelessWidget {
  final String status;
  const _StatusPil(this.status);

  @override
  Widget build(BuildContext context) => switch (status) {
        'klaar' => const Pil('Klaar', achter: K.munt),
        'ontwikkeling' => const Pil('In ontwikkeling', achter: K.lavendel),
        _ => const Pil('Gepland', achter: K.vlak),
      };
}

class _StalRij extends StatefulWidget {
  final Locatie locatie;
  final List<Functie> functies;
  final Future<void> Function() opnieuw;
  const _StalRij({required this.locatie, required this.functies, required this.opnieuw});
  @override
  State<_StalRij> createState() => _StalRijState();
}

class _StalRijState extends State<_StalRij> {
  late Future<Set<String>> _aan = Db.functiesVan(widget.locatie.id);

  Future<void> _bewerk(Set<String> aan) async {
    await showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.9),
          child: _StalBewerken(locatie: widget.locatie, functies: widget.functies, aan: aan),
        ),
      ),
    );
    setState(() => _aan = Db.functiesVan(widget.locatie.id));
    await widget.opnieuw();
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.locatie;
    return FutureBuilder<Set<String>>(
      future: _aan,
      builder: (context, snap) {
        final aan = snap.data ?? const <String>{};
        final namen = widget.functies.where((f) => aan.contains(f.code)).map((f) => f.naam).toList();
        return Semantics(
          button: true,
          label: 'Stal ${l.naam} instellen',
          excludeSemantics: true,
          child: Material(
            color: const Color(0xB3FFFFFF),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: const BorderSide(color: Color(0xD9FFFFFF))),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: snap.hasData ? () => _bewerk(aan) : null,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                child: Row(children: [
                  const RingIcoon(Icons.house_siding_outlined, grootte: 42),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Flexible(child: Text(l.naam, overflow: TextOverflow.ellipsis, style: tekst(16, weight: FontWeight.w700))),
                        if (l.isTest) ...[const SizedBox(width: 8), const Pil('test', achter: K.lavendel)],
                      ]),
                      Text('stalplan.nl/${l.slug}', style: tekst(12.5, color: K.grijs)),
                      const SizedBox(height: 2),
                      Text(namen.isEmpty ? 'Nog geen functies aan' : namen.join(' · '),
                          maxLines: 2, overflow: TextOverflow.ellipsis, style: tekst(12, color: K.accent, weight: FontWeight.w600)),
                    ]),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: K.grijs),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _StalBewerken extends StatefulWidget {
  final Locatie locatie;
  final List<Functie> functies;
  final Set<String> aan;
  const _StalBewerken({required this.locatie, required this.functies, required this.aan});
  @override
  State<_StalBewerken> createState() => _StalBewerkenState();
}

class _StalBewerkenState extends State<_StalBewerken> {
  late final _naam = TextEditingController(text: widget.locatie.naam);
  late final _slug = TextEditingController(text: widget.locatie.slug);
  late bool _test = widget.locatie.isTest;
  late final Set<String> _aan = {...widget.aan};
  bool _bezig = false;

  bool _mag(Functie f) => f.status == 'klaar' || (f.status == 'ontwikkeling' && _test);

  Future<void> _wissel(Functie f, bool aan) async {
    setState(() => aan ? _aan.add(f.code) : _aan.remove(f.code));
    try {
      await Db.zetFunctie(widget.locatie.id, f.code, aan);
    } catch (e) {
      if (mounted) {
        setState(() => aan ? _aan.remove(f.code) : _aan.add(f.code));
        toonMelding(context, 'Mislukt: $e', fout: true);
      }
    }
  }

  Future<void> _bewaar() async {
    final naam = _naam.text.trim();
    final slug = _slug.text.trim().toLowerCase();
    if (naam.isEmpty) {
      toonMelding(context, 'Vul een naam in', fout: true);
      return;
    }
    if (!RegExp(r'^[a-z0-9][a-z0-9-]{1,40}$').hasMatch(slug)) {
      {
      toonMelding(context, 'Adres: alleen kleine letters, cijfers en streepjes', fout: true);
      return;
    }
    }
    setState(() => _bezig = true);
    try {
      await Db.werkLocatieBij(widget.locatie.id, {'naam': naam, 'slug': slug, 'is_test': _test});
      if (mounted) {
        Navigator.pop(context);
        toonMelding(context, '$naam opgeslagen');
      }
    } catch (e) {
      if (mounted) toonMelding(context, 'Opslaan mislukt: $e', fout: true);
    } finally {
      if (mounted) setState(() => _bezig = false);
    }
  }

  @override
  void dispose() {
    _naam.dispose();
    _slug.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.locatie.naam, style: kop(24, weight: FontWeight.w700)),
          const SizedBox(height: 14),
          TextField(controller: _naam, decoration: const InputDecoration(labelText: 'Naam van de stal')),
          const SizedBox(height: 10),
          TextField(
            controller: _slug,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Adres', prefixText: 'stalplan.nl/'),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _test,
            onChanged: (v) => setState(() => _test = v),
            title: Text('Teststal', style: tekst(14.5, weight: FontWeight.w700)),
            subtitle: Text('Hier kun je functies die nog in ontwikkeling zijn aanzetten.', style: tekst(12.5, color: K.grijs)),
          ),
          const SizedBox(height: 6),
          Text('Functies', style: tekst(13, weight: FontWeight.w700, color: K.grijs)),
          for (final f in widget.functies)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _aan.contains(f.code),
              onChanged: _mag(f) || _aan.contains(f.code) ? (v) => _wissel(f, v) : null,
              title: Row(children: [
                Flexible(child: Text(f.naam, style: tekst(14.5, weight: FontWeight.w600))),
                const SizedBox(width: 8),
                _StatusPil(f.status),
              ]),
              subtitle: f.omschrijving == null ? null : Text(f.omschrijving!, style: tekst(12, color: K.grijs)),
            ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _bezig ? null : _bewaar,
            child: _bezig ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: K.wit)) : const Text('Opslaan'),
          ),
          const SizedBox(height: 6),
          OutlinedButton.icon(
            onPressed: () => gaNaarStal(widget.locatie.slug),
            icon: const Icon(Icons.open_in_new_rounded),
            label: const Text('Deze stal openen'),
          ),
        ]),
      ),
    );
  }
}

class _NieuweStal extends StatefulWidget {
  const _NieuweStal();
  @override
  State<_NieuweStal> createState() => _NieuweStalState();
}

class _NieuweStalState extends State<_NieuweStal> {
  final _naam = TextEditingController();
  final _slug = TextEditingController();
  bool _test = false;
  bool _slugZelf = false;
  bool _bezig = false;

  String _maakSlug(String naam) => naam
      .toLowerCase()
      .replaceAll(RegExp(r'^stal\s+'), '')
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');

  Future<void> _maak() async {
    final naam = _naam.text.trim();
    final slug = _slug.text.trim().toLowerCase();
    if (naam.isEmpty) {
      toonMelding(context, 'Vul een naam in', fout: true);
      return;
    }
    if (!RegExp(r'^[a-z0-9][a-z0-9-]{1,40}$').hasMatch(slug)) {
      {
      toonMelding(context, 'Adres: alleen kleine letters, cijfers en streepjes', fout: true);
      return;
    }
    }
    setState(() => _bezig = true);
    try {
      await Db.nieuweLocatie(naam, slug, _test);
      if (mounted) {
        Navigator.pop(context, true);
        toonMelding(context, '$naam is aangemaakt');
      }
    } catch (e) {
      if (mounted) toonMelding(context, 'Aanmaken mislukt: $e', fout: true);
    } finally {
      if (mounted) setState(() => _bezig = false);
    }
  }

  @override
  void dispose() {
    _naam.dispose();
    _slug.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Nieuwe stal', style: kop(24, weight: FontWeight.w700)),
          const SizedBox(height: 14),
          TextField(
            controller: _naam,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Naam', hintText: 'Bijv. Stal De Linde'),
            onChanged: (v) {
              if (!_slugZelf) _slug.text = _maakSlug(v);
            },
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _slug,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Adres', prefixText: 'stalplan.nl/'),
            onChanged: (_) => _slugZelf = true,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _test,
            onChanged: (v) => setState(() => _test = v),
            title: Text('Teststal', style: tekst(14.5, weight: FontWeight.w700)),
          ),
          Text('Weidediensten staat meteen aan. Andere functies zet je daarna aan.', style: tekst(12.5, color: K.grijs)),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _bezig ? null : _maak,
            child: _bezig ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: K.wit)) : const Text('Aanmaken'),
          ),
        ]),
      ),
    );
  }
}

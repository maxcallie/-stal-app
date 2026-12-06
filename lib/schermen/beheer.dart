import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../db.dart';
import '../models.dart';
import '../theme.dart';
import '../verdeling.dart';
import '../widgets.dart';
import 'agendalog.dart';
import 'indeling.dart';
import 'overzicht.dart';
import 'paard.dart';
import 'platform.dart';
import 'stalgenoten.dart';

/// Beheer. De beheerder ziet alles; de agendabeheerder alleen de verdeling,
/// het maandoverzicht en de agendalog.
class BeheerScherm extends StatefulWidget {
  const BeheerScherm({super.key});
  @override
  State<BeheerScherm> createState() => _BeheerSchermState();
}

class _BeheerSchermState extends State<BeheerScherm> {
  DateTime _maand = DateTime(DateTime.now().year, DateTime.now().month);
  late Future<List<Profiel>> _profielen = Db.profielen();

  void _herlaadLeden() => setState(() => _profielen = Db.profielen());

  @override
  Widget build(BuildContext context) {
    final ik = Db.profiel.value!;
    return FutureBuilder<List<Profiel>>(
      future: _profielen,
      builder: (context, profSnap) {
        final profielen = profSnap.data ?? const <Profiel>[];
        return StreamBuilder<List<Dienst>>(
          stream: Db.diensten(),
          builder: (context, dienstSnap) => StreamBuilder<List<Stalgenoot>>(
            stream: Db.stalgenoten(),
            builder: (context, sgSnap) => StreamBuilder<List<Paard>>(
              stream: Db.paarden(),
              builder: (context, paardSnap) {
                final diensten = dienstSnap.data ?? const <Dienst>[];
                final stalgenoten = sgSnap.data ?? const <Stalgenoot>[];
                final paarden = paardSnap.data ?? const <Paard>[];
                final nu = DateTime.now();
                final open = diensten.where((d) => d.open && d.begintOp.isAfter(nu) && d.begintOp.isBefore(nu.add(const Duration(days: 7)))).length;
                final stand = maandStand(_maand, diensten, stalgenoten, paarden);
                final gekoppeld = {for (final s in stalgenoten) if (s.profielId != null) s.profielId!};
                final wachtend = profielen.where((p) => !p.goedgekeurd).toList();
                // Alleen accounts die bij deze stal horen
                final accounts = profielen.where((p) => p.goedgekeurd && gekoppeld.contains(p.id)).toList();
                final weide = Db.heeft('weidediensten');

                return ListView(
                  padding: EdgeInsets.fromLTRB(14, 48, 14, isBreed(context) ? 40 : 120),
                  children: [
                    Row(children: [
                      Expanded(child: Text('Beheer', style: kop(34))),
                      if (ik.isPlatform)
                        IconButton(
                          tooltip: 'Platform',
                          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PlatformScherm())),
                          icon: const Icon(Icons.hub_outlined),
                        ),
                      Pil(ik.isPlatform ? 'Platform' : (ik.isAdmin ? 'Beheerder' : 'Agendabeheerder'), achter: K.groen, voor: K.wit),
                    ]),
                    const SizedBox(height: 2),
                    Text(Db.locatie?.naam ?? '', style: tekst(14, color: K.grijs, weight: FontWeight.w600)),
                    if (weide) ...[
                    const SizedBox(height: 16),
                    Row(children: [
                      _tegel('$open', 'open deze week', kleur: open == 0 ? K.tekst : K.oranjeTekst),
                      const SizedBox(width: 8),
                      _tegel(getal(stand.perPaard), 'diensten per paard'),
                      const SizedBox(width: 8),
                      _tegel('${stand.mensen.where((p) => p.telt).length}', 'tellen mee'),
                    ]),
                    const SizedBox(height: 16),
                    _verdelingKaart(stand),
                    ],
                    if (ik.isAdmin) ...[
                      const SizedBox(height: 14),
                      Kolommen(
                        links: [
                          _StalgenotenKaart(stalgenoten: stalgenoten, paarden: paarden),
                          const SizedBox(height: 14),
                          const _PaardenBeheer(),
                          const SizedBox(height: 14),
                        ],
                        rechts: [
                          if (wachtend.isNotEmpty) ...[
                            _WachtendKaart(wachtend: wachtend, stalgenoten: stalgenoten, opnieuw: _herlaadLeden),
                            const SizedBox(height: 14),
                          ],
                          _ledenKaart('Accounts', accounts, stalgenoten),
                          if (!weide) ...[
                            const SizedBox(height: 14),
                            Kaart(child: Text('Weidediensten staat uit voor deze stal. Zet het aan op de platformpagina.', style: tekst(13.5, color: K.grijs))),
                          ],
                          const SizedBox(height: 14),
                          const _Instellingen(),
                        ],
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _tegel(String getal, String label, {Color kleur = K.tekst}) => Expanded(
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: const Color(0x99FFFFFF), borderRadius: BorderRadius.circular(22), border: Border.all(color: const Color(0xD9FFFFFF))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(getal, style: kop(24, color: kleur)),
            Text(label, style: tekst(12, color: K.grijs)),
          ]),
        ),
      );

  Widget _verdelingKaart(MaandStand stand) {
    final mensen = stand.mensen;
    final schaal = mensen.fold<double>(1, (a, p) => math.max(a, math.max(p.gedaan, p.verwacht * 1.2)));
    return Kaart(
      kleur: K.munt,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('Verdeling ${DateFormat('MMMM', 'nl').format(_maand)}', style: kop(17))),
          IconButton(
            tooltip: 'Vorige maand',
            onPressed: () => setState(() => _maand = DateTime(_maand.year, _maand.month - 1)),
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          IconButton(
            tooltip: 'Volgende maand',
            onPressed: () => setState(() => _maand = DateTime(_maand.year, _maand.month + 1)),
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ]),
        const SizedBox(height: 6),
        if (mensen.isEmpty)
          Text(
            stand.paardenTotaal == 0
                ? 'Koppel eerst paarden aan hun eigenaar, dan rekent de app het eerlijke deel per persoon uit.'
                : 'Nog geen diensten in deze maand.',
            style: tekst(14, color: K.grijs),
          ),
        for (final p in mensen)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                SizedBox(
                  width: 84,
                  child: Text(p.stalgenoot.naam, style: tekst(13.5, weight: FontWeight.w700), overflow: TextOverflow.ellipsis),
                ),
                Expanded(
                  child: LayoutBuilder(builder: (context, c) {
                    final kleur = _kleur(p);
                    return SizedBox(
                      height: 20,
                      child: Stack(alignment: Alignment.centerLeft, children: [
                        Container(height: 12, decoration: BoxDecoration(color: const Color(0x99FFFFFF), borderRadius: BorderRadius.circular(99))),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 500),
                          curve: Curves.easeOutCubic,
                          height: 12,
                          width: c.maxWidth * (p.gedaan / schaal),
                          decoration: BoxDecoration(color: kleur.$1, borderRadius: BorderRadius.circular(99)),
                        ),
                        if (p.verwacht > 0)
                          Positioned(
                            left: c.maxWidth * (p.verwacht / schaal) - 1,
                            child: Container(width: 2, height: 20, color: const Color(0x8C111111)),
                          ),
                      ]),
                    );
                  }),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 62,
                  child: Text(p.telt ? '${getal(p.gedaan)} / ${getal(p.verwacht)}' : getal(p.gedaan),
                      textAlign: TextAlign.right, maxLines: 1, style: tekst(13, weight: FontWeight.w700)),
                ),
              ]),
              Padding(
                padding: const EdgeInsets.only(left: 84, top: 2),
                child: Row(children: [
                  Text(p.telt ? '${p.paarden} paard${p.paarden == 1 ? '' : 'en'}' : 'telt niet mee', style: tekst(11.5, color: K.grijs)),
                  const Spacer(),
                  if (p.telt)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                      decoration: BoxDecoration(color: _kleur(p).$2, borderRadius: BorderRadius.circular(99)),
                      child: Text(p.label.tekst, style: tekst(11.5, weight: FontWeight.w700)),
                    ),
                ]),
              ),
              for (final n in p.notities)
                Padding(
                  padding: const EdgeInsets.only(left: 84, top: 3),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Padding(padding: EdgeInsets.only(top: 1), child: Icon(Icons.info_outline_rounded, size: 13, color: Color(0xFF2F8C7B))),
                    const SizedBox(width: 4),
                    Expanded(child: Text(n, style: tekst(11.5, color: const Color(0xFF2F6B5E), weight: FontWeight.w600))),
                  ]),
                ),
            ]),
          ),
        if (stand.onbekend.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text('Niet herkend in de agenda: ${stand.onbekend.entries.map((e) => '${e.key} (${getal(e.value)})').join(', ')}',
              style: tekst(12, color: K.oranjeTekst).copyWith(height: 1.4)),
        ],
        const SizedBox(height: 8),
        Text('Gedaan / doel. Het doel (streepje) is je eerlijke deel naar verhouding van je paarden, naar boven afgerond. '
            'Wie later instapt, telt mee vanaf de datum bij het paard. Een gedeelde dienst telt voor ieder als hele dienst.',
            style: tekst(12, color: K.grijs).copyWith(height: 1.4)),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MaandOverzicht(maand: _maand))),
          icon: const Icon(Icons.insights_rounded),
          label: const Text('Volledig maandoverzicht'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AgendaLogScherm())),
          icon: const Icon(Icons.history_rounded),
          label: const Text('Agendalog: alle wijzigingen'),
        ),
      ]),
    );
  }

  /// (balkkleur, labelachtergrond)
  (Color, Color) _kleur(PersoonStand p) => switch (p.label) {
        Label.teWeinig => (const Color(0xFFD9822B), K.perzik),
        Label.onder => (const Color(0xFFE5B36A), const Color(0xFFFBEBD0)),
        Label.gemiddeld => (K.paneel, K.wit),
        Label.boven => (const Color(0xFF8B79C9), const Color(0xFFEDE6FA)),
        Label.teVeel => (const Color(0xFF6A55B8), K.lavendel),
      };

  Widget _ledenKaart(String titel, List<Profiel> lijst, List<Stalgenoot> stalgenoten) {
    final ik = Db.profiel.value!;
    final perProfiel = {for (final s in stalgenoten) if (s.profielId != null) s.profielId!: s};
    String rolNaam(Profiel p) => switch (p.rol) {
          'admin' => 'Beheerder',
          'agendabeheerder' => 'Agendabeheerder',
          'bijrijder' => 'Bijrijder',
          _ => 'Stalgenoot',
        };
    return Kaart(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(titel, style: kop(17)),
        const SizedBox(height: 2),
        Text('Mensen van deze stal die kunnen inloggen. De rol stel je in bij Stalgenoten.', style: tekst(12.5, color: K.grijs)),
        const SizedBox(height: 6),
        if (lijst.isEmpty) Text('Nog niemand.', style: tekst(14, color: K.grijs)),
        for (final p in lijst)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(
              backgroundColor: googleKleuren[p.agendaKleur]?.$2 ?? const Color(0xFFE3E3E3),
              child: Text(p.voornaam.isEmpty ? '?' : p.voornaam[0].toUpperCase(), style: tekst(14, color: p.agendaKleur == null ? K.tekst : K.wit, weight: FontWeight.w700)),
            ),
            title: Text(p.naam),
            subtitle: Text('${rolNaam(p)}${perProfiel[p.id] == null ? ' · niet gekoppeld' : ' · ${perProfiel[p.id]!.naam}'}'),
            trailing: p.id == ik.id
                ? null
                : PopupMenuButton<String>(
                    tooltip: 'Opties',
                    onSelected: (k) async {
                      try {
                        if (k == 'ontkoppel' && perProfiel[p.id] != null) {
                          await Db.bewaarStalgenoot(perProfiel[p.id]!.id, {'profiel_id': null});
                        }
                        if (k == 'blokkeer') await Db.werkProfielBij(p.id, {'goedgekeurd': false});
                      } catch (e) {
                        if (mounted) toonMelding(context, 'Mislukt: $e', fout: true);
                      }
                      _herlaadLeden();
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(value: 'ontkoppel', child: Text('Toegang tot deze stal intrekken')),
                      if (ik.isPlatform) const PopupMenuItem(value: 'blokkeer', child: Text('Toegang overal intrekken')),
                    ],
                  ),
          ),
      ]),
    );
  }
}

/// Nieuwe accounts die nog bij een stalgenoot horen te worden gezet.
class _WachtendKaart extends StatelessWidget {
  final List<Profiel> wachtend;
  final List<Stalgenoot> stalgenoten;
  final VoidCallback opnieuw;
  const _WachtendKaart({required this.wachtend, required this.stalgenoten, required this.opnieuw});

  Future<void> _koppel(BuildContext context, Profiel p) async {
    final vrij = stalgenoten.where((s) => s.profielId == null).toList();
    final keuze = await showModalBottomSheet<Object>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.75),
        child: SafeArea(
          child: ListView(shrinkWrap: true, children: [
            Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 8), child: Text('Wie is ${p.naam}?', style: kop(20))),
            ListTile(
              leading: const CircleAvatar(backgroundColor: K.munt, child: Icon(Icons.person_add_alt_1_outlined, color: K.tekst)),
              title: const Text('Nieuwe stalgenoot aanmaken'),
              subtitle: Text('Met de naam ${p.voornaam}'),
              onTap: () => Navigator.pop(c, 'nieuw'),
            ),
            for (final s in vrij)
              ListTile(
                leading: CircleAvatar(backgroundColor: K.wit, child: Text(s.naam[0].toUpperCase(), style: tekst(14, weight: FontWeight.w700))),
                title: Text(s.naam),
                subtitle: Text(s.rolLabel),
                onTap: () => Navigator.pop(c, s),
              ),
          ]),
        ),
      ),
    );
    if (keuze == null || !context.mounted) return;
    try {
      final id = keuze is Stalgenoot ? keuze.id : await Db.bewaarStalgenoot(null, {'naam': p.voornaam, 'rol': 'stalgenoot'});
      await Db.koppelStalgenoot(id, p.id);
      opnieuw();
      if (context.mounted) toonMelding(context, '${p.naam} heeft nu toegang');
    } catch (e) {
      if (context.mounted) toonMelding(context, 'Koppelen mislukt: $e', fout: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Kaart(
      kleur: K.perzik,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Wachten op toegang', style: kop(17)),
        const SizedBox(height: 2),
        Text('Kies bij wie dit account hoort. Rol, paarden en diensten komen dan vanzelf mee.', style: tekst(12.5, color: K.grijs)),
        const SizedBox(height: 6),
        for (final p in wachtend)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(backgroundColor: K.wit, child: Text(p.voornaam.isEmpty ? '?' : p.voornaam[0].toUpperCase())),
            title: Text(p.naam),
            subtitle: const Text('Nieuw account'),
            trailing: FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(44, 40)),
              onPressed: () => _koppel(context, p),
              child: const Text('Koppelen'),
            ),
          ),
      ]),
    );
  }
}

/// Korte stand van de stalgenoten met een knop naar de lijst.
class _StalgenotenKaart extends StatelessWidget {
  final List<Stalgenoot> stalgenoten;
  final List<Paard> paarden;
  const _StalgenotenKaart({required this.stalgenoten, required this.paarden});

  @override
  Widget build(BuildContext context) {
    final metAccount = stalgenoten.where((s) => s.profielId != null).length;
    final bijrijders = stalgenoten.where((s) => s.isBijrijder).length;
    final zonderEigenaar = paarden.where((p) => p.eigenaarId == null).length;
    return Kaart(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('Stalgenoten', style: kop(17))),
          Text('${stalgenoten.length}', style: kop(22, weight: FontWeight.w700)),
        ]),
        const SizedBox(height: 4),
        Text(
          '$metAccount met account · $bijrijders bijrijder${bijrijders == 1 ? '' : 's'}'
          '${zonderEigenaar > 0 ? ' · $zonderEigenaar paard${zonderEigenaar == 1 ? '' : 'en'} zonder eigenaar' : ''}',
          style: tekst(13, color: zonderEigenaar > 0 ? K.oranjeTekst : K.grijs),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StalgenotenScherm())),
          icon: const Icon(Icons.people_outline_rounded),
          label: const Text('Stalgenoten beheren'),
        ),
      ]),
    );
  }
}

class _Instellingen extends StatefulWidget {
  const _Instellingen();
  @override
  State<_Instellingen> createState() => _InstellingenState();
}

class _InstellingenState extends State<_Instellingen> {
  final _inst = Db.instellingen.value;
  late final _stalNaam = TextEditingController(text: _inst?.stalNaam);
  late final _agenda = TextEditingController(text: _inst?.agendaId);
  late final _buiten = TextEditingController(text: _inst?.woordenBuiten ?? 'buiten');
  late final _binnen = TextEditingController(text: _inst?.woordenBinnen ?? 'binnen');
  late bool _alleenLezen = _inst?.alleenLezen ?? true;
  final _ical = TextEditingController();
  bool _icalZien = false;
  bool _bezig = false;

  @override
  void initState() {
    super.initState();
    Db.laadIcal().then((u) {
      if (mounted && u != null) setState(() => _ical.text = u);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    for (final c in [_stalNaam, _agenda, _buiten, _binnen, _ical]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _bewaarEnSync() async {
    setState(() => _bezig = true);
    try {
      final ical = _ical.text.trim();
      if (ical.isNotEmpty && !RegExp(r'^(https|webcal)://', caseSensitive: false).hasMatch(ical)) {
        throw 'Het iCal-adres moet met https:// beginnen';
      }
      await Db.bewaarIcal(ical.isEmpty ? null : ical);
      await Db.bewaarInstellingen({
        'stal_naam': _stalNaam.text.trim().isEmpty ? 'Onze stal' : _stalNaam.text.trim(),
        'agenda_id': _agenda.text.trim().isEmpty ? null : _agenda.text.trim(),
        'woorden_buiten': _buiten.text.trim(),
        'woorden_binnen': _binnen.text.trim(),
        'agenda_alleen_lezen': _alleenLezen,
      });
      if (Db.heeft('weidediensten') && (ical.isNotEmpty || _agenda.text.trim().isNotEmpty)) {
        final r = await Db.agenda('sync', forceer: true);
        if (mounted) toonMelding(context, 'Opgeslagen · ${r['aantal'] ?? 0} diensten uit de agenda gehaald');
      } else if (mounted) {
        toonMelding(context, 'Opgeslagen');
      }
    } catch (e) {
      if (mounted) toonMelding(context, e.toString(), fout: true);
    } finally {
      if (mounted) setState(() => _bezig = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Kaart(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Instellingen', style: kop(17)),
        const SizedBox(height: 12),
        TextField(controller: _stalNaam, decoration: const InputDecoration(labelText: 'Naam van de stal')),
        const SizedBox(height: 12),
        if (Db.heeft('weidediensten')) ...[
        TextField(
          controller: _ical,
          obscureText: !_icalZien,
          autocorrect: false,
          decoration: InputDecoration(
            labelText: 'Geheim iCal-adres (.ics)',
            helperText: 'Google Agenda › Instellingen van de agenda › Agenda integreren › Geheim adres in iCal-indeling. Alleen beheerders zien dit.',
            helperMaxLines: 3,
            suffixIcon: IconButton(
              tooltip: _icalZien ? 'Verbergen' : 'Tonen',
              onPressed: () => setState(() => _icalZien = !_icalZien),
              icon: Icon(_icalZien ? Icons.visibility_off_outlined : Icons.visibility_outlined),
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _agenda,
          decoration: const InputDecoration(
            labelText: 'Agenda-ID (alleen nodig zonder iCal-adres)',
            helperText: 'Google Agenda › Instellingen van de agenda › Agenda integreren',
            hintText: 'iets@group.calendar.google.com',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _buiten,
          decoration: const InputDecoration(labelText: 'Titel bevat (buitenzetten)', helperText: 'Meerdere woorden scheiden met een komma'),
        ),
        const SizedBox(height: 12),
        TextField(controller: _binnen, decoration: const InputDecoration(labelText: 'Titel bevat (binnenzetten)')),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _alleenLezen,
          onChanged: (v) => setState(() => _alleenLezen = v),
          title: Text('Agenda alleen lezen', style: tekst(15, weight: FontWeight.w700)),
          subtitle: Text(
            _alleenLezen
                ? 'De app leest de diensten alleen. Er verandert niets in Google Agenda en aanmelden via de app staat uit.'
                : 'Stalgenoten kunnen zich via de app aanmelden: hun naam en kleur komen dan in Google Agenda.',
            style: tekst(12.5, color: K.grijs),
          ),
        ),
        ],
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: _bezig ? null : _bewaarEnSync,
          icon: _bezig
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: K.wit))
              : const Icon(Icons.sync_rounded),
          label: Text(Db.heeft('weidediensten') ? 'Opslaan en agenda ophalen' : 'Opslaan'),
        ),
      ]),
    );
  }
}

/// Alle paarden met stal en gekoppelde accounts; tik om te bewerken.
class _PaardenBeheer extends StatelessWidget {
  const _PaardenBeheer();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Paard>>(
      stream: Db.paarden(),
      builder: (context, ps) => StreamBuilder<List<Stal>>(
        stream: Db.stallen(),
        builder: (context, ss) => StreamBuilder<List<Stalgenoot>>(
          stream: Db.stalgenoten(),
          builder: (context, sg) {
            final paarden = ps.data ?? const <Paard>[];
            final stalNr = {for (final s in ss.data ?? const <Stal>[]) s.id: s.nummer};
            final naamVan = {for (final s in sg.data ?? const <Stalgenoot>[]) s.id: s.naam};
            return Kaart(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: Text('Paarden', style: kop(17))),
                  IconButton(
                    tooltip: 'Stal indelen',
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const IndelingScherm())),
                    icon: const Icon(Icons.grid_view_rounded, color: K.groen),
                  ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size(44, 40)),
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PaardFormulier())),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Nieuw paard'),
                  ),
                ]),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const IndelingScherm())),
                  icon: const Icon(Icons.grid_view_rounded, size: 18),
                  label: Text('Stal indelen · ${ss.data?.length ?? 0} boxen'),
                ),
                const SizedBox(height: 6),
                if (paarden.isEmpty) Text('Nog geen paarden. Voeg het eerste paard toe.', style: tekst(14, color: K.grijs)),
                for (final p in paarden)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: PaardAvatar(p, grootte: 42),
                    title: Text(p.naam, style: tekst(15, weight: FontWeight.w600)),
                    subtitle: Text(
                      [
                        p.stalId == null || stalNr[p.stalId] == null ? 'Geen stal' : 'Stal ${stalNr[p.stalId]}',
                        naamVan[p.eigenaarId] ?? 'nog geen eigenaar',
                      ].join(' · '),
                      style: tekst(13, color: naamVan[p.eigenaarId] == null ? K.oranjeTekst : K.grijs),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PaardFormulier(paard: p))),
                  ),
              ]),
            );
          },
        ),
      ),
    );
  }
}

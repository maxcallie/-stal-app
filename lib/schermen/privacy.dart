import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets.dart';

/// Privacyverklaring (concept). Laat de definitieve tekst eventueel juridisch nakijken.
class PrivacyScherm extends StatelessWidget {
  const PrivacyScherm({super.key});

  static const _delen = <(String, String)>[
    ('Wie zijn wij',
        'Stalplan is een app waarmee stallen samen hun diensten plannen. Elke stal is zelf verantwoordelijk voor de gegevens van haar stalgenoten. Stalplan verwerkt die gegevens in opdracht van de stal.'),
    ('Welke gegevens',
        'Je naam, je e-mailadres en (als je met Google inlogt) je Google-account-ID. Verder de gegevens die je stal bijhoudt: je rol, de paarden waarvan je eigenaar of bijrijder bent, en welke diensten je hebt gedaan. Geen bijzondere persoonsgegevens.'),
    ('Waarvoor',
        'Om in te loggen, om de diensten van je stal te plannen en eerlijk te verdelen, en om je stal te laten zien wie wat heeft gedaan. We gebruiken je gegevens nergens anders voor en verkopen ze niet.'),
    ('Waar staan ze',
        'In een database in Frankfurt (Duitsland) bij Supabase. De app zelf wordt geleverd via Cloudflare; daar staan geen persoonsgegevens. Met beide partijen zijn afspraken gemaakt over de verwerking van gegevens.'),
    ('Wie kan ze zien',
        'Alleen mensen van je eigen stal, en alleen wat bij hun rol past. Beheerders van de stal zien meer, bijvoorbeeld de verdeling van de diensten en de agendalog.'),
    ('Hoe lang',
        'Zolang je bij de stal hoort. De agendalog wordt na 13 maanden automatisch opgeschoond. Verwijder je je account, dan wordt je account verwijderd en is het niet meer gekoppeld aan je stal.'),
    ('Cookies en tracking',
        'Stalplan gebruikt geen tracking of advertenties. De app bewaart alleen wat nodig is om ingelogd te blijven.'),
    ('Jouw rechten',
        'Je kunt je gegevens inzien en downloaden (Mijn profiel > Mijn gegevens downloaden), laten aanpassen of je account verwijderen. Vragen? Neem contact op met de beheerder van je stal.'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: K.achtergrond,
      appBar: AppBar(title: const Text('Privacy'), backgroundColor: Colors.transparent),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
        children: [
          const Align(alignment: Alignment.centerLeft, child: StalplanMerk(grootte: 24)),
          const SizedBox(height: 16),
          Text('Privacyverklaring', style: kop(28, weight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('Concept, versie december 2026', style: tekst(12.5, color: K.grijs)),
          for (final (kopje, tekstje) in _delen) ...[
            const SizedBox(height: 18),
            Text(kopje, style: kop(17, weight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(tekstje, style: tekst(14.5).copyWith(height: 1.5)),
          ],
        ],
      ),
    );
  }
}

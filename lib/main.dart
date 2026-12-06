import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'adres.dart';
import 'config.dart';
import 'db.dart';
import 'demo.dart';
import 'models.dart';
import 'schermen/beheer.dart';
import 'schermen/diensten.dart';
import 'schermen/home.dart';
import 'schermen/privacy.dart';
import 'schermen/profiel.dart';
import 'schermen/stal_keuze.dart';
import 'schermen/stalbord.dart';
import 'theme.dart';
import 'widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('nl');
  await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
  if (isDemo) {
    Db.profiel.value = DemoData.profiel;
    Db.instellingen.value = DemoData.instellingen;
    final l = await Db.laadLocaties(slugUitAdres());
    if (l == null) await Db.kiesLocatie(DemoData.locaties.first);
    // Toegankelijkheidslaag aan, zodat schermlezers (en de automatische tests) de knoppen vinden
    SemanticsBinding.instance.ensureSemantics();
  }
  runApp(const StalApp());
}

class StalApp extends StatelessWidget {
  const StalApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Stalplan',
        debugShowCheckedModeBanner: false,
        theme: bouwThema(),
        locale: const Locale('nl'),
        supportedLocales: const [Locale('nl')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const AuthPoort(),
      );
}

/// Kiest tussen inloggen, wachten op goedkeuring en de app zelf.
class AuthPoort extends StatefulWidget {
  const AuthPoort({super.key});
  @override
  State<AuthPoort> createState() => _AuthPoortState();
}

class _AuthPoortState extends State<AuthPoort> {
  late final StreamSubscription<AuthState> _sub;
  bool _laden = true;

  @override
  void initState() {
    super.initState();
    _sub = sb.auth.onAuthStateChange.listen((_) => _herlaad());
    if (!isDemo) _herlaad();
  }

  Future<void> _herlaad() async {
    if (isDemo) return;
    if (sb.auth.currentSession != null) {
      try {
        final p = await Db.laadProfiel();
        if (p != null && p.goedgekeurd) {
          final l = await Db.laadLocaties(slugUitAdres());
          if (l != null && slugUitAdres() != l.slug) zetAdres(l.slug);
        }
      } catch (_) {}
    } else {
      Db.profiel.value = null;
      Db.resetLive();
    }
    if (mounted) setState(() => _laden = false);
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (isDemo) return const Shell();
    if (_laden) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (sb.auth.currentSession == null) return const LoginScherm();
    return ValueListenableBuilder<Profiel?>(
      valueListenable: Db.profiel,
      builder: (context, p, _) {
        if (p == null || !p.goedgekeurd) return WachtScherm(onOpnieuw: _herlaad);
        if (Db.locatie == null) {
          // Nog geen stal gekozen: geen stal (wachten), of meerdere (kiezen)
          if (Db.mijnLocaties.isEmpty && !p.isPlatform) return WachtScherm(onOpnieuw: _herlaad);
          return const StalKeuzeScherm();
        }
        return const Shell();
      },
    );
  }
}

class LoginScherm extends StatefulWidget {
  const LoginScherm({super.key});
  @override
  State<LoginScherm> createState() => _LoginSchermState();
}

class _LoginSchermState extends State<LoginScherm> {
  final _naam = TextEditingController();
  final _email = TextEditingController();
  final _wachtwoord = TextEditingController();
  bool _nieuw = false;
  bool _bezig = false;

  @override
  void dispose() {
    _naam.dispose();
    _email.dispose();
    _wachtwoord.dispose();
    super.dispose();
  }

  Future<void> _google() async {
    try {
      await sb.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: kIsWeb ? Uri.base.toString().split('#').first : null,
      );
    } catch (e) {
      if (mounted) toonMelding(context, 'Inloggen met Google lukt nog niet: $e', fout: true);
    }
  }

  Future<void> _metEmail() async {
    final email = _email.text.trim();
    final ww = _wachtwoord.text;
    if (email.isEmpty || ww.length < 6 || (_nieuw && _naam.text.trim().isEmpty)) {
      toonMelding(context, _nieuw ? 'Vul je naam, e-mail en een wachtwoord van minstens 6 tekens in' : 'Vul je e-mail en wachtwoord in', fout: true);
      return;
    }
    setState(() => _bezig = true);
    try {
      if (_nieuw) {
        final res = await sb.auth.signUp(
          email: email,
          password: ww,
          data: {'full_name': _naam.text.trim(), 'given_name': _naam.text.trim().split(' ').first},
          emailRedirectTo: kIsWeb ? Uri.base.toString().split('#').first : null,
        );
        if (res.session == null && mounted) {
          toonMelding(context, 'Account gemaakt. Bevestig je e-mailadres via de mail en log daarna hier in.');
          setState(() => _nieuw = false);
        }
      } else {
        await sb.auth.signInWithPassword(email: email, password: ww);
      }
    } on AuthException catch (e) {
      if (mounted) toonMelding(context, _vertaal(e.message), fout: true);
    } catch (e) {
      if (mounted) toonMelding(context, 'Er ging iets mis: $e', fout: true);
    } finally {
      if (mounted) setState(() => _bezig = false);
    }
  }

  String _vertaal(String m) {
    final l = m.toLowerCase();
    if (l.contains('invalid login')) return 'E-mail of wachtwoord klopt niet';
    if (l.contains('not confirmed')) return 'Bevestig eerst je e-mailadres via de mail';
    if (l.contains('already registered')) return 'Dit e-mailadres heeft al een account';
    return m;
  }

  @override
  Widget build(BuildContext context) {
    const licht = K.grijs;
    InputDecoration veld(String label) => InputDecoration(labelText: label);
    return Scaffold(
      backgroundColor: K.achtergrond,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const StalplanLogo(grootte: 72),
                    const SizedBox(height: 24),
                    Text('Welkom bij Stalplan', style: kop(36)),
                    const SizedBox(height: 10),
                    Text('Het stalbord, de paarden en de binnen- en buitenzetdiensten van de stal, op één plek.', style: tekst(16, color: licht)),
                    const SizedBox(height: 28),
                    if (_nieuw) ...[
                      TextField(controller: _naam, decoration: veld('Je naam'), autofillHints: const [AutofillHints.name]),
                      const SizedBox(height: 12),
                    ],
                    TextField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: veld('E-mailadres'),
                      autofillHints: const [AutofillHints.email],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _wachtwoord,
                      obscureText: true,
                      decoration: veld('Wachtwoord'),
                      autofillHints: [_nieuw ? AutofillHints.newPassword : AutofillHints.password],
                      onSubmitted: (_) => _metEmail(),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: K.groen, foregroundColor: K.wit, minimumSize: const Size(44, 52)),
                        onPressed: _bezig ? null : _metEmail,
                        child: _bezig
                            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: K.wit))
                            : Text(_nieuw ? 'Account maken' : 'Inloggen'),
                      ),
                    ),
                    Center(
                      child: TextButton(
                        onPressed: () => setState(() => _nieuw = !_nieuw),
                        child: Text(_nieuw ? 'Ik heb al een account' : 'Nog geen account? Maak er een', style: tekst(14, color: K.accentDonker, weight: FontWeight.w700)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Divider(color: K.lijn),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: K.wit, foregroundColor: K.tekst, minimumSize: const Size(44, 52), side: const BorderSide(color: K.lijn)),
                        onPressed: _google,
                        icon: const Icon(Icons.login_rounded),
                        label: const Text('Inloggen met Google'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Center(
                      child: TextButton(
                        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PrivacyScherm())),
                        child: Text('Privacyverklaring', style: tekst(13, color: K.grijs, weight: FontWeight.w600)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class WachtScherm extends StatelessWidget {
  final Future<void> Function() onOpnieuw;
  const WachtScherm({super.key, required this.onOpnieuw});

  @override
  Widget build(BuildContext context) {
    final p = Db.profiel.value;
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const StalplanLogo(grootte: 64),
                const SizedBox(height: 16),
                Text('Bijna klaar${p == null ? '' : ', ${p.voornaam}'}', style: kop(26), textAlign: TextAlign.center),
                const SizedBox(height: 8),
                Text('Een beheerder van de stal moet je account nog goedkeuren. Daarna kun je meteen aan de slag.',
                    style: tekst(15, color: K.grijs), textAlign: TextAlign.center),
                const SizedBox(height: 24),
                FilledButton(onPressed: onOpnieuw, child: const Text('Opnieuw controleren')),
                const SizedBox(height: 8),
                TextButton(onPressed: () => sb.auth.signOut(), child: const Text('Uitloggen')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Hoofdscherm met de zwevende glazen menubalk.
class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _index = isDemo ? (int.tryParse(Uri.base.queryParameters['tab'] ?? '') ?? 0) : 0;

  @override
  void initState() {
    super.initState();
    // Bij openen de agenda bijwerken; fouten hier zijn niet erg.
    if (!isDemo && Db.heeft('weidediensten')) Db.agenda('sync').catchError((_) => <String, dynamic>{});
  }

  void ga(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    final admin = Db.profiel.value?.isAgendaBeheer ?? false;
    final weide = Db.heeft('weidediensten');
    final paginas = <Widget>[
      HomeScherm(naarTab: ga),
      const StalbordScherm(),
      if (weide) const DienstenScherm(),
      if (admin) const BeheerScherm(),
    ];
    final iconen = <(IconData, String)>[
      (Icons.home_outlined, 'Home'),
      (Icons.grid_view_outlined, 'Stalbord'),
      if (weide) (Icons.calendar_today_outlined, 'Diensten'),
      if (admin) (Icons.insights_rounded, 'Beheer'),
    ];
    if (_index >= paginas.length) _index = 0;

    if (isBreed(context)) {
      return Scaffold(
        backgroundColor: K.achtergrond,
        body: Stack(children: [
          const Positioned.fill(child: GlasAchtergrond()),
          SafeArea(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 0, 20),
                child: _Zijbalk(iconen: iconen, index: _index, ga: ga),
              ),
              Expanded(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1180),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: IndexedStack(index: _index, children: paginas),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ]),
      );
    }

    return Scaffold(
      backgroundColor: K.achtergrond,
      body: Stack(children: [
        const Positioned.fill(child: GlasAchtergrond()),
        Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Stack(
            children: [
              Positioned.fill(child: IndexedStack(index: _index, children: paginas)),
              Positioned(
                left: 0,
                right: 0,
                bottom: 22,
                child: Center(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(40),
                      boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 24, offset: Offset(0, 8))],
                    ),
                    child: Glas(
                    donker: true,
                    padding: const EdgeInsets.all(6),
                    radius: BorderRadius.circular(40),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < iconen.length; i++)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Tooltip(
                              message: iconen[i].$2,
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: () => ga(i),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  width: 56,
                                  height: 56,
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(color: i == _index ? K.wit : Colors.transparent, shape: BoxShape.circle),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(color: i == _index ? K.paneel : Colors.transparent, width: 1.5),
                                    ),
                                    child: Icon(iconen[i].$1, size: 24, color: i == _index ? K.tekst : K.wit, semanticLabel: iconen[i].$2),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      ]),
    );
  }
}

/// Vaste zijbalk op een laptop: woordmerk, stal wisselen, tabbladen en profiel.
class _Zijbalk extends StatelessWidget {
  final List<(IconData, String)> iconen;
  final int index;
  final void Function(int) ga;
  const _Zijbalk({required this.iconen, required this.index, required this.ga});

  @override
  Widget build(BuildContext context) {
    final p = Db.profiel.value!;
    final rol = p.isPlatform ? 'Platformbeheerder' : (p.isAdmin ? 'Beheerder' : (p.isAgendaBeheer ? 'Agendabeheerder' : (p.isBijrijder ? 'Bijrijder' : 'Stalgenoot')));
    return SizedBox(
      width: 240,
      child: Glas(
        radius: BorderRadius.circular(30),
        padding: const EdgeInsets.fromLTRB(16, 26, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Align(alignment: Alignment.centerLeft, child: StalplanMerk(grootte: 28))),
          const SizedBox(height: 22),
          Material(
            color: K.wit,
            shape: const StadiumBorder(side: BorderSide(color: Color(0xFFDADADA))),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: (Db.mijnLocaties.length > 1 || Db.isPlatform) ? () => kiesAndereStal(context) : null,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                child: Row(children: [
                  Expanded(child: Text(Db.locatie?.naam ?? 'Stal', maxLines: 1, overflow: TextOverflow.ellipsis, style: tekst(14, weight: FontWeight.w700))),
                  if (Db.locatie?.isTest ?? false) ...[const Pil('test', achter: K.lavendel), const SizedBox(width: 4)],
                  if (Db.mijnLocaties.length > 1 || Db.isPlatform) const Icon(Icons.expand_more_rounded, size: 18),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 22),
          for (var i = 0; i < iconen.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Material(
                color: i == index ? K.paneel : Colors.transparent,
                shape: const StadiumBorder(),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: () => ga(i),
                  child: Semantics(
                    selected: i == index,
                    button: true,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                      child: Row(children: [
                        Icon(iconen[i].$1, size: 21, color: i == index ? K.wit : K.tekst),
                        const SizedBox(width: 14),
                        Text(iconen[i].$2, style: tekst(15, weight: FontWeight.w700, color: i == index ? K.wit : K.tekst)),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          const Spacer(),
          Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => openPaneel(context, const ProfielScherm()),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Row(children: [
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: K.munt, shape: BoxShape.circle, border: Border.all(color: K.tekst, width: 1.5)),
                    child: Text(p.voornaam.isEmpty ? '?' : p.voornaam[0].toUpperCase(), style: kop(18, weight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p.voornaam, maxLines: 1, overflow: TextOverflow.ellipsis, style: tekst(15, weight: FontWeight.w700)),
                      Text(rol, style: tekst(12.5, color: K.grijs)),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

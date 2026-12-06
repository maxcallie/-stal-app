import 'package:web/web.dart' as web;

import 'demo.dart';

/// Adressen per stal: stalplan.nl/<slug>.
/// In de demo gaat de stal via ?stal=<slug>, omdat de testserver geen losse paden kent.

String basisPad() {
  final b = Uri.parse(web.document.baseURI).path;
  return b.endsWith('/') ? b : '$b/';
}

String? slugUitAdres() {
  if (isDemo) return Uri.base.queryParameters['stal'];
  final pad = Uri.base.path;
  final basis = basisPad();
  if (!pad.startsWith(basis)) return null;
  final delen = pad.substring(basis.length).split('/').where((s) => s.isNotEmpty).toList();
  return delen.isEmpty ? null : delen.first.toLowerCase();
}

/// Zet het adres op de gekozen stal, zonder te herladen.
void zetAdres(String slug) {
  if (isDemo) return;
  web.window.history.replaceState(null, '', '${basisPad()}$slug');
}

/// Naar een andere stal: opnieuw laden, zodat alle gegevens van die stal komen.
void gaNaarStal(String slug) {
  if (isDemo) {
    final q = Map<String, String>.from(Uri.base.queryParameters)..['stal'] = slug;
    web.window.location.href = Uri.base.replace(queryParameters: q).toString();
    return;
  }
  web.window.location.href = '${basisPad()}$slug';
}

/// Naar de stalkeuze (zonder stal in het adres).
void gaNaarKeuze() {
  if (isDemo) {
    final q = Map<String, String>.from(Uri.base.queryParameters)..remove('stal');
    web.window.location.href = Uri.base.replace(queryParameters: q).toString();
    return;
  }
  web.window.location.href = basisPad();
}

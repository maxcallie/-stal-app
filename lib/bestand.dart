import 'dart:convert';

import 'package:web/web.dart' as web;

/// Laat de browser een bestand downloaden.
void downloadBestand(String naam, List<int> bytes, String type) {
  final a = web.HTMLAnchorElement()
    ..href = 'data:$type;base64,${base64Encode(bytes)}'
    ..download = naam;
  web.document.body!.append(a);
  a.click();
  a.remove();
}

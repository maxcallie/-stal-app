# Stalplan

Flutter-webapp voor de stal: paarden, een 3D-plattegrond, binnen- en buitenzetdiensten (gekoppeld aan Google Agenda) en mededelingen.

- **Database en inloggen:** Supabase-project `stal-app` (Frankfurt), `https://fzpiubeopquomseszqro.supabase.co`
- **Agendakoppeling:** Edge Function `agenda` (broncode in `supabase/functions/agenda/index.ts`, staat al online)

## 1. App starten op je computer

1. Installeer Flutter: https://docs.flutter.dev/get-started/install
2. In deze map:

   ```bash
   flutter create --project-name stal_app --platforms web .
   flutter pub get
   flutter run -d chrome --web-port 3000
   ```

   `flutter create` vult alleen de ontbrekende bestanden aan (de map `web/`). Je eigen code blijft staan.

## 2. Inloggen met Google aanzetten (eenmalig, ±10 min)

1. Ga naar https://console.cloud.google.com en maak een project aan, bijvoorbeeld "Stal-app".
2. **OAuth-toestemmingsscherm**: kies "Extern" en vul de app-naam en je e-mailadres in. Zolang de app in testmodus staat, voeg je de stalgenoten toe als testgebruikers. Je kunt hem ook publiceren.
3. **Inloggegevens › OAuth-client-ID aanmaken**: kies type "Webapplicatie".
   - Geautoriseerde omleidings-URI: `https://fzpiubeopquomseszqro.supabase.co/auth/v1/callback`
4. Kopieer de client-ID en het client-geheim naar Supabase: **Authentication › Sign In / Providers › Google** (zet hem aan).
5. Ga in Supabase naar **Authentication › URL Configuration**:
   - Site URL: het adres waar de app straks online staat
   - Redirect URLs: `http://localhost:3000` en het online adres

**De eerste persoon die inlogt, wordt automatisch beheerder.** Iedereen daarna keurt de beheerder goed via Beheer › Wachten op goedkeuring.

## 3. Google Agenda koppelen (eenmalig, ±10 min)

Werkwijze op stal: de agendabeheerder zet de diensten klaar. Wie een dienst neemt, zet de afspraak op zijn eigen kleur en zet zijn naam in de omschrijving. De app doet precies hetzelfde.

1. Zet in hetzelfde Google Cloud-project de **Google Calendar API** aan (API's en services › Bibliotheek).
2. Maak een **service-account** aan: IAM en beheer › Service-accounts › Maken. Je hoeft geen rollen toe te kennen.
3. Open het service-account › Sleutels › Sleutel toevoegen › JSON. Er wordt een bestand gedownload.
4. Open in Google Agenda de instellingen van de stalagenda › **Delen met specifieke personen**. Voeg het e-mailadres van het service-account toe (eindigt op `iam.gserviceaccount.com`) met het recht **"Wijzigingen aanbrengen in afspraken"**.
5. Zet in Supabase bij **Edge Functions › Secrets** een secret `GOOGLE_SERVICE_ACCOUNT`. Plak als waarde de volledige inhoud van het JSON-bestand.
6. Ga in de app naar **Beheer › Instellingen** en vul in:
   - **Agenda-ID**: te vinden in Google Agenda › Instellingen van de agenda › Agenda integreren
   - **Titelwoorden**: aan welke woorden in de titel de app buitenzetten en binnenzetten herkent (standaard `buiten` en `binnen`)
   - Klik daarna op **Opslaan en agenda ophalen**.
7. Iedereen kiest bij **Mijn profiel** (het poppetje rechtsboven op Home) zijn agendakleur en de naam die in de agenda moet komen.

Hoe de app de agenda leest:
- Een dienst met een lege omschrijving is **open**.
- De eerste regel van de omschrijving is de naam van wie de dienst heeft.
- De app koppelt een dienst aan een stalgenoot op basis van kleur, en anders op naam. Dat telt mee in de verdeling op de beheerpagina.
- Bij openen haalt de app de agenda opnieuw op, hoogstens om de 2 minuten. Op het dienstenscherm kun je omlaag trekken om te verversen.
- Bij aanmelden leest de app de afspraak eerst opnieuw uit. Was iemand je net voor, dan krijg je een melding.

## 4. Online zetten

```bash
flutter build web --release
```

Zet de inhoud van `build/web` online, bijvoorbeeld door de map naar https://app.netlify.com/drop te slepen. Firebase Hosting of Vercel kan ook. Voeg het adres daarna toe aan de Redirect URLs in Supabase (stap 2.5).

## Wat zit waar

| Map | Inhoud |
|---|---|
| `lib/main.dart` | Opstarten, inloggen, wachten op goedkeuring, menubalk van glas |
| `lib/schermen/home.dart` | Begroeting, diensten van vandaag, mededelingen, paarden |
| `lib/schermen/plattegrond.dart` | 3D-plattegrond (slepen = draaien, knijpen = zoomen). Beheerders bouwen hier de kaart: stallen, weides, paddocks, rijbak, ruimtes, schuren, gangpaden, de ingang en parkeerplekken toevoegen, verslepen, van maat veranderen, hernoemen, draaien, kopiëren en verwijderen |
| `lib/schermen/paard.dart` | Paardenkaart en formulier (inclusief foto) |
| `lib/schermen/diensten.dart` | Week-overzicht en aanmelden/afmelden |
| `lib/schermen/beheer.dart` | Verdeling, mededelingen, leden, instellingen |
| `lib/schermen/profiel.dart` | Eigen naam en agendakleur |
| `lib/db.dart` | Alle database-aanroepen (realtime) |
| `supabase/functions/agenda` | Koppeling met Google Agenda |

## Beveiliging

- Alle tabellen zijn afgeschermd met Row Level Security.
- Alleen goedgekeurde stalgenoten zien gegevens.
- Stallen, kaart, mededelingen en instellingen kan alleen een beheerder wijzigen.
- Alleen een beheerder maakt paarden aan, wijst ze aan een stal toe en koppelt ze aan accounts. Gekoppelde accounts mogen de gegevens van hun eigen paard aanpassen (dekens, voer, foto, ras, leeftijd). Verwijderen mag alleen een beheerder.
- Foto's staan in een afgeschermde opslagplek en worden alleen met tijdelijke links getoond.

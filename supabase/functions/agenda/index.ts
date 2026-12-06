// Edge Function "agenda": koppeling tussen de stal-app en de gedeelde Google Agenda.
//
// Werkwijze op stal: de agendabeheerder zet de diensten klaar. Wie een dienst neemt,
// zet de afspraak op zijn eigen kleur en zet zijn naam bij de locatie (of in de omschrijving).
// Deze functie doet precies hetzelfde namens de ingelogde stalgenoot.
//
// POST body: { "actie": "sync" | "aanmelden" | "afmelden" | "kleuren" | "verwijder_account",
//              "locatie_id"?: string, "dienst_id"?: string, "forceer"?: boolean }
// Alles werkt per stal (locatie). Zonder locatie_id kiest de functie de stal van de gebruiker.
// Een geplande taak (pg_cron) roept sync aan met header x-planner (sleutel uit systeem_geheim).
//
// Benodigde secrets: GOOGLE_SERVICE_ACCOUNT (de volledige JSON-sleutel van het service-account)
// en optioneel GOOGLE_CALENDAR_ID (anders instellingen.agenda_id).
//
// Is er een geheim iCal-adres ingesteld (tabel agenda_geheim, alleen voor beheerders),
// dan leest sync de diensten uit die .ics-link. Dat kan alleen lezen, nooit schrijven.
//
// Staat instellingen.agenda_alleen_lezen aan (standaard), dan vraagt de functie bij Google
// alleen leesrechten aan en weigert ze aanmelden en afmelden. Er wordt dan nooit iets
// in de Google Agenda veranderd.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient, SupabaseClient } from "npm:@supabase/supabase-js@2";
import ICAL from "npm:ical.js@1.5.0";

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...CORS, "Content-Type": "application/json" } });

class Fout extends Error {
  constructor(public status: number, message: string) { super(message); }
}

// ---------- Google: token via service-account (RS256-JWT) ----------
const tokenCache = new Map<string, { token: string; verloopt: number }>();
let alleenLezen = true;

function b64url(data: Uint8Array | string): string {
  const bytes = typeof data === "string" ? new TextEncoder().encode(data) : data;
  let s = "";
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

async function googleToken(): Promise<string> {
  const scope = alleenLezen ? "https://www.googleapis.com/auth/calendar.readonly" : "https://www.googleapis.com/auth/calendar";
  const cached = tokenCache.get(scope);
  if (cached && cached.verloopt > Date.now() + 60_000) return cached.token;
  const raw = Deno.env.get("GOOGLE_SERVICE_ACCOUNT");
  if (!raw) throw new Fout(500, "GOOGLE_SERVICE_ACCOUNT ontbreekt in de secrets");
  const sa = JSON.parse(raw);
  const nu = Math.floor(Date.now() / 1000);
  const kop = b64url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claims = b64url(JSON.stringify({
    iss: sa.client_email,
    scope,
    aud: sa.token_uri ?? "https://oauth2.googleapis.com/token",
    iat: nu,
    exp: nu + 3600,
  }));
  const pem = String(sa.private_key).replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const sleutel = await crypto.subtle.importKey(
    "pkcs8", der, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"],
  );
  const handtekening = new Uint8Array(
    await crypto.subtle.sign("RSASSA-PKCS1-v1_5", sleutel, new TextEncoder().encode(`${kop}.${claims}`)),
  );
  const res = await fetch(sa.token_uri ?? "https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: `${kop}.${claims}.${b64url(handtekening)}`,
    }),
  });
  if (!res.ok) throw new Fout(502, `Google-token mislukt: ${await res.text()}`);
  const data = await res.json();
  tokenCache.set(scope, { token: data.access_token, verloopt: Date.now() + data.expires_in * 1000 });
  return data.access_token;
}

async function google(pad: string, init: RequestInit = {}): Promise<any> {
  // Extra slot: in de leesstand gaat er nooit een wijziging naar Google
  if (alleenLezen && init.method && init.method !== "GET") {
    throw new Fout(403, "De agenda staat op alleen lezen: er wordt niets in Google Agenda veranderd");
  }
  const token = await googleToken();
  const res = await fetch(`https://www.googleapis.com/calendar/v3${pad}`, {
    ...init,
    headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json", ...(init.headers ?? {}) },
  });
  if (!res.ok) throw new Fout(res.status === 404 ? 404 : 502, `Google Agenda: ${res.status} ${await res.text()}`);
  return res.status === 204 ? null : res.json();
}

// ---------- Hulpjes ----------
function platteTekst(html?: string | null): string {
  if (!html) return "";
  return html
    .replace(/<br\s*\/?>/gi, "\n")
    .replace(/<[^>]+>/g, "")
    .replace(/&nbsp;/g, " ")
    .replace(/&amp;/g, "&")
    .replace(/&lt;/g, "<")
    .replace(/&gt;/g, ">")
    .trim();
}

function soortVan(titel: string, buiten: string[], binnen: string[]): "buiten" | "binnen" | null {
  const t = titel.toLowerCase();
  if (buiten.some((w) => w && t.includes(w))) return "buiten";
  if (binnen.some((w) => w && t.includes(w))) return "binnen";
  return null;
}

// Wie de dienst doet: staat bij de locatie, anders de eerste regel van de omschrijving
function wieDoetHet(locatie: string, omschrijving: string): string {
  const l = platteTekst(locatie).split("\n")[0].trim();
  return l || omschrijving.split("\n")[0].trim();
}

const woorden = (s: string) => s.split(",").map((w) => w.trim().toLowerCase()).filter(Boolean);

type Profiel = { id: string; naam: string; agenda_naam: string | null; agenda_kleur: string | null; rol: string; goedgekeurd: boolean };


type Genoot = { naam: string; bijnamen: string[] | null; profiel_id: string | null };

// Koppelt een agendanaam aan het account van een stalgenoot (alleen de eerste persoon bij "X en Y")
function profielVoorNaam(genoten: Genoot[], naam: string): string | null {
  const eerste = naam.split(/\s+(?:en|and)\s+|\s*[&+\/,]\s*/i)[0]?.trim().toLowerCase();
  if (!eerste) return null;
  for (const g of genoten) {
    const namen = [g.naam, ...(g.bijnamen ?? []), g.naam.split(" ")[0]].map((n) => n.trim().toLowerCase());
    if (namen.includes(eerste)) return g.profiel_id;
  }
  return null;
}

async function agendaId(admin: SupabaseClient, loc: string): Promise<string> {
  const { data } = await admin.from("instellingen").select("agenda_id").eq("locatie_id", loc).single();
  const id = data?.agenda_id || Deno.env.get("GOOGLE_CALENDAR_ID");
  if (!id) throw new Fout(500, "Er is nog geen agenda ingesteld (instellingen.agenda_id)");
  return id;
}

// ---------- iCal (.ics) lezen, inclusief herhalende afspraken en uitzonderingen ----------
type IcalAfspraak = { id: string; titel: string; omschrijving: string; locatie: string; begin: string; eind: string | null };

function leesIcal(tekst: string, van: Date, tot: Date): IcalAfspraak[] {
  const comp = new ICAL.Component(ICAL.parse(tekst));
  for (const tz of comp.getAllSubcomponents("vtimezone")) {
    try { ICAL.TimezoneService.register(tz); } catch (_) { /* al bekend */ }
  }
  const hoofd = new Map<string, any>();
  const uitzonderingen: any[] = [];
  for (const ve of comp.getAllSubcomponents("vevent")) {
    const ev = new ICAL.Event(ve);
    if (ev.isRecurrenceException()) uitzonderingen.push(ev);
    else hoofd.set(ev.uid, ev);
  }
  const losse: any[] = [];
  for (const ex of uitzonderingen) {
    const m = hoofd.get(ex.uid);
    if (m) m.relateException(ex); else losse.push(ex);
  }
  // Zelfde id's als Google gebruikt, zodat aanmelden later via de Google-koppeling kan
  const basisId = (uid: string) => String(uid).replace(/@google\.com$/, "");
  const compact = (t: any) => {
    if (t.isDate) return t.toString().replace(/-/g, "");
    let s = t.convertToZone(ICAL.Timezone.utcTimezone).toString().replace(/[-:]/g, "").replace(/\.\d+/, "");
    if (!s.endsWith("Z")) s += "Z";
    return s;
  };
  const uit: IcalAfspraak[] = [];
  const voegToe = (item: any, start: any, eind: any, id: string) => {
    const b = start.toJSDate();
    if (b < van || b > tot) return;
    if (String(item.component.getFirstPropertyValue("status") ?? "").toUpperCase() === "CANCELLED") return;
    uit.push({
      id,
      titel: item.summary ?? "",
      omschrijving: item.description ?? "",
      locatie: item.location ?? "",
      begin: b.toISOString(),
      eind: eind ? eind.toJSDate().toISOString() : null,
    });
  };
  for (const ev of [...hoofd.values(), ...losse]) {
    if (ev.isRecurring() && !ev.isRecurrenceException()) {
      const it = ev.iterator();
      let volgende: any;
      let n = 0;
      while ((volgende = it.next()) && n++ < 5000) {
        if (volgende.toJSDate() > tot) break;
        const d = ev.getOccurrenceDetails(volgende);
        voegToe(d.item, d.startDate, d.endDate, `${basisId(ev.uid)}_${compact(d.recurrenceId)}`);
      }
    } else if (ev.isRecurrenceException()) {
      voegToe(ev, ev.startDate, ev.endDate, `${basisId(ev.uid)}_${compact(ev.recurrenceId)}`);
    } else {
      voegToe(ev, ev.startDate, ev.endDate, basisId(ev.uid));
    }
  }
  return uit;
}

async function icalAdres(admin: SupabaseClient, loc: string): Promise<string | null> {
  const { data } = await admin.from("agenda_geheim").select("ical_url").eq("locatie_id", loc).maybeSingle();
  const url = (data?.ical_url ?? "").trim();
  return url || null;
}

// ---------- Acties ----------
async function sync(admin: SupabaseClient, loc: string, forceer: boolean) {
  const { data: inst } = await admin.from("instellingen").select("*").eq("locatie_id", loc).single();
  alleenLezen = inst?.agenda_alleen_lezen !== false;
  if (!forceer && inst?.laatste_sync && Date.now() - new Date(inst.laatste_sync).getTime() < 120_000) {
    return { overgeslagen: true, laatste_sync: inst.laatste_sync };
  }
  // Claim deze ronde, zodat twee mensen die tegelijk de app openen niet dubbel loggen
  if (!forceer) {
    const grens = new Date(Date.now() - 120_000).toISOString();
    const { data: claim } = await admin.from("instellingen").update({ laatste_sync: new Date().toISOString() })
      .eq("locatie_id", loc).or(`laatste_sync.is.null,laatste_sync.lt.${grens}`).select("id");
    if (!claim || claim.length === 0) return { overgeslagen: true, laatste_sync: inst?.laatste_sync };
  }
  const ical = await icalAdres(admin, loc);
  const van = new Date(); van.setDate(1); van.setMonth(van.getMonth() - 12); van.setHours(0, 0, 0, 0);
  const tot = new Date(Date.now() + 60 * 24 * 3600 * 1000);
  const buiten = woorden(inst?.woorden_buiten ?? "buiten");
  const binnen = woorden(inst?.woorden_binnen ?? "binnen");
  const { data: genotenData } = await admin.from("stalgenoten").select("naam, bijnamen, profiel_id").eq("locatie_id", loc);
  const genoten = (genotenData ?? []) as Genoot[];

  const rijen: any[] = [];
  const syncTijd = new Date().toISOString();
  if (ical) {
    const adres = ical.replace(/^webcal:/i, "https:");
    if (!/^https:\/\//i.test(adres)) throw new Fout(400, "Het iCal-adres moet met https:// beginnen");
    const res = await fetch(adres);
    if (!res.ok) throw new Fout(502, `iCal-adres gaf ${res.status}. Klopt de link nog?`);
    const tekst = await res.text();
    if (!tekst.includes("BEGIN:VCALENDAR")) throw new Fout(502, "De link geeft geen agenda terug. Gebruik het geheime adres in iCal-indeling (.ics).");
    for (const a of leesIcal(tekst, van, tot)) {
      const soort = soortVan(a.titel, buiten, binnen);
      if (!soort) continue;
      const omschrijving = platteTekst(a.omschrijving);
      const naam = wieDoetHet(a.locatie, omschrijving);
      rijen.push({
        locatie_id: loc,
        google_event_id: a.id,
        soort,
        titel: a.titel,
        begint_op: a.begin,
        eindigt_op: a.eind,
        naam: naam || null,
        omschrijving: omschrijving || null,
        kleur_id: null,
        profiel_id: naam ? profielVoorNaam(genoten, naam) : null,
        gesynct_op: syncTijd,
      });
    }
  } else {
  const kalender = encodeURIComponent(await agendaId(admin, loc));
  let pageToken: string | undefined;
  do {
    const q = new URLSearchParams({
      timeMin: van.toISOString(), timeMax: tot.toISOString(),
      singleEvents: "true", orderBy: "startTime", maxResults: "2500",
    });
    if (pageToken) q.set("pageToken", pageToken);
    const res = await google(`/calendars/${kalender}/events?${q}`);
    for (const ev of res.items ?? []) {
      if (ev.status === "cancelled") continue;
      const soort = soortVan(ev.summary ?? "", buiten, binnen);
      if (!soort) continue;
      const omschrijving = platteTekst(ev.description);
      const naam = wieDoetHet(ev.location ?? "", omschrijving);
      rijen.push({
        locatie_id: loc,
        google_event_id: ev.id,
        soort,
        titel: ev.summary ?? "",
        begint_op: ev.start?.dateTime ?? ev.start?.date,
        eindigt_op: ev.end?.dateTime ?? ev.end?.date ?? null,
        naam: naam || null,
        omschrijving: omschrijving || null,
        kleur_id: ev.colorId ?? null,
        profiel_id: naam ? profielVoorNaam(genoten, naam) : null,
        gesynct_op: syncTijd,
      });
    }
    pageToken = res.nextPageToken;
  } while (pageToken);
  }

  // Transactielog: vergelijk met wat er al stond, vóór het bijwerken
  await logWijzigingen(admin, loc, van, tot, rijen);

  if (rijen.length) {
    const { error } = await admin.from("diensten").upsert(rijen, { onConflict: "locatie_id,google_event_id" });
    if (error) throw new Fout(500, error.message);
  }
  // Diensten in dit venster die niet meer in de agenda staan: weg
  // (alles wat deze ronde niet is bijgewerkt)
  await admin.from("diensten").delete()
    .eq("locatie_id", loc)
    .gte("begint_op", van.toISOString()).lte("begint_op", tot.toISOString())
    .or(`gesynct_op.is.null,gesynct_op.lt.${syncTijd}`);
  const nu = new Date().toISOString();
  await admin.from("instellingen").update({ laatste_sync: nu, agenda_bron: ical ? "ical" : "google" }).eq("locatie_id", loc);
  return { aantal: rijen.length, laatste_sync: nu, bron: ical ? "ical" : "google" };
}

// Vergelijkt de nieuwe agenda met de diensten die al in de database stonden en
// schrijft elke verandering weg in agenda_log. We zien alleen het verschil tussen
// twee ophaalmomenten, niet wie het in Google heeft veranderd.
async function logWijzigingen(admin: SupabaseClient, loc: string, van: Date, tot: Date, rijen: any[]) {
  const oud = new Map<string, any>();
  for (let vanaf = 0; ; vanaf += 1000) {
    const { data, error } = await admin.from("diensten")
      .select("google_event_id, soort, titel, begint_op, naam")
      .eq("locatie_id", loc)
      .gte("begint_op", van.toISOString()).lte("begint_op", tot.toISOString())
      .range(vanaf, vanaf + 999);
    if (error) throw new Fout(500, error.message);
    for (const d of data ?? []) oud.set(d.google_event_id, d);
    if (!data || data.length < 1000) break;
  }
  if (oud.size === 0) return; // eerste keer ophalen: niets om mee te vergelijken

  const vandaag = new Date(); vandaag.setHours(0, 0, 0, 0);
  const log: any[] = [];
  const regel = (soort: string, d: any, o: string | null, n: string | null) =>
    log.push({ locatie_id: loc, soort, google_event_id: d.google_event_id, dienst_soort: d.soort, dienst_titel: d.titel, dienst_begin: d.begint_op, oud: o, nieuw: n });
  const zelfde = (a: string, b: string) => new Date(a).getTime() === new Date(b).getTime();

  for (const r of rijen) {
    const o = oud.get(r.google_event_id);
    if (!o) {
      // Nieuwe afspraak; oude data die alleen door een groter venster binnenkomt slaan we over
      if (new Date(r.begint_op) >= vandaag) regel("nieuw", r, null, r.naam);
      continue;
    }
    oud.delete(r.google_event_id);
    const a = (o.naam ?? "").trim(), b = (r.naam ?? "").trim();
    if (a.toLowerCase() !== b.toLowerCase()) {
      if (!a) regel("genomen", r, null, b);
      else if (!b) regel("vrijgegeven", r, a, null);
      else regel("overgenomen", r, a, b);
    }
    if (!zelfde(o.begint_op, r.begint_op)) regel("verschoven", r, o.begint_op, r.begint_op);
    if ((o.titel ?? "") !== (r.titel ?? "")) regel("gewijzigd", r, o.titel, r.titel);
  }
  // Wat over is, staat niet meer in de agenda
  for (const o of oud.values()) regel("verwijderd", o, o.naam, null);

  for (let i = 0; i < log.length; i += 500) {
    await admin.from("agenda_log").insert(log.slice(i, i + 500));
  }
}

async function aanmelden(admin: SupabaseClient, ik: Profiel, dienstId: string) {
  const { data: d } = await admin.from("diensten").select("*").eq("id", dienstId).single();
  if (!d) throw new Fout(404, "Dienst niet gevonden");
  const kalender = encodeURIComponent(await agendaId(admin, d.locatie_id));
  // Altijd eerst de actuele afspraak lezen: misschien was iemand je net voor
  const ev = await google(`/calendars/${kalender}/events/${encodeURIComponent(d.google_event_id)}`);
  if (wieDoetHet(ev.location ?? "", platteTekst(ev.description))) throw new Fout(409, "Deze dienst is net door iemand anders genomen");
  const naam = ik.agenda_naam?.trim() || ik.naam.split(" ")[0];
  const patch: Record<string, unknown> = { location: naam };
  if (ik.agenda_kleur) patch.colorId = ik.agenda_kleur;
  const nieuw = await google(`/calendars/${kalender}/events/${encodeURIComponent(d.google_event_id)}`, {
    method: "PATCH", body: JSON.stringify(patch),
  });
  await admin.from("diensten").update({
    naam, kleur_id: nieuw.colorId ?? null, profiel_id: ik.id, gesynct_op: new Date().toISOString(),
  }).eq("id", dienstId);
  await admin.from("agenda_log").insert({
    locatie_id: d.locatie_id, soort: "genomen", google_event_id: d.google_event_id, dienst_soort: d.soort, dienst_titel: d.titel, dienst_begin: d.begint_op, nieuw: naam,
  });
  return { ok: true };
}

async function afmelden(admin: SupabaseClient, ik: Profiel, dienstId: string) {
  const { data: d } = await admin.from("diensten").select("*").eq("id", dienstId).single();
  if (!d) throw new Fout(404, "Dienst niet gevonden");
  if (d.profiel_id !== ik.id && ik.rol !== "admin") throw new Fout(403, "Je kunt alleen je eigen dienst afmelden");
  const kalender = encodeURIComponent(await agendaId(admin, d.locatie_id));
  await google(`/calendars/${kalender}/events/${encodeURIComponent(d.google_event_id)}`, {
    method: "PATCH", body: JSON.stringify({ location: "", colorId: null }),
  });
  await admin.from("diensten").update({
    naam: null, kleur_id: null, profiel_id: null, gesynct_op: new Date().toISOString(),
  }).eq("id", dienstId);
  await admin.from("agenda_log").insert({
    locatie_id: d.locatie_id, soort: "vrijgegeven", google_event_id: d.google_event_id, dienst_soort: d.soort, dienst_titel: d.titel, dienst_begin: d.begint_op, oud: d.naam,
  });
  return { ok: true };
}

async function kleuren() {
  const res = await google("/colors");
  return { kleuren: res.event };
}

// Alle stallen met weidediensten ophalen (geplande taak)
async function syncAlleStallen(admin: SupabaseClient) {
  const { data: aan } = await admin.from("locatie_functies").select("locatie_id").eq("functie_code", "weidediensten");
  const uitslag: Record<string, unknown> = {};
  for (const { locatie_id } of aan ?? []) {
    const ical = await icalAdres(admin, locatie_id);
    const { data: inst } = await admin.from("instellingen").select("agenda_id").eq("locatie_id", locatie_id).maybeSingle();
    if (!ical && !inst?.agenda_id) continue;
    try {
      uitslag[locatie_id] = await sync(admin, locatie_id, false);
    } catch (e) {
      uitslag[locatie_id] = { fout: (e as Error).message };
    }
  }
  return uitslag;
}

// Welke stal, en mag deze gebruiker daar iets?
async function stalVoor(admin: SupabaseClient, ik: Profiel, gevraagd?: string): Promise<{ loc: string; rol: string | null }> {
  if (gevraagd) {
    const { data: s } = await admin.from("stalgenoten").select("rol").eq("locatie_id", gevraagd).eq("profiel_id", ik.id).maybeSingle();
    if (!s && ik.rol !== "admin") throw new Fout(403, "Je hoort niet bij deze stal");
    return { loc: gevraagd, rol: s?.rol ?? null };
  }
  const { data: eigen } = await admin.from("stalgenoten").select("locatie_id, rol").eq("profiel_id", ik.id).limit(1).maybeSingle();
  if (eigen) return { loc: eigen.locatie_id, rol: eigen.rol };
  if (ik.rol === "admin") {
    const { data: l } = await admin.from("locaties").select("id").order("aangemaakt_op").limit(1).single();
    return { loc: l!.id, rol: null };
  }
  throw new Fout(403, "Je hoort nog bij geen enkele stal");
}

// Account verwijderen (AVG): koppelingen los, daarna het account zelf
async function verwijderAccount(admin: SupabaseClient, ik: Profiel) {
  if (ik.rol === "admin") throw new Fout(400, "Het platformbeheerdersaccount kun je hier niet verwijderen");
  await admin.from("stalgenoten").update({ profiel_id: null }).eq("profiel_id", ik.id);
  const { error } = await admin.auth.admin.deleteUser(ik.id);
  if (error) throw new Fout(500, error.message);
  return { ok: true };
}

// ---------- Handler ----------
Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  try {
    const url = Deno.env.get("SUPABASE_URL")!;
    const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);

    // Geplande taak in Supabase (elke 15 minuten): mag alleen ophalen, met de geheime plannersleutel
    const planner = req.headers.get("x-planner");
    if (planner) {
      const { data: g } = await admin.from("systeem_geheim").select("planner_token").eq("id", 1).single();
      if (!g?.planner_token || planner !== g.planner_token) throw new Fout(401, "Ongeldige plannersleutel");
      return json(await syncAlleStallen(admin));
    }

    const jwt = (req.headers.get("Authorization") ?? "").replace("Bearer ", "");
    const { data: userData, error: userErr } = await admin.auth.getUser(jwt);
    if (userErr || !userData.user) throw new Fout(401, "Niet ingelogd");
    const { data: ik } = await admin.from("profielen").select("*").eq("id", userData.user.id).single();
    const body = await req.json().catch(() => ({}));
    if (body.actie === "verwijder_account" && ik) return json(await verwijderAccount(admin, ik));
    if (!ik?.goedgekeurd) throw new Fout(403, "Je account is nog niet goedgekeurd door een beheerder");

    const { loc, rol } = await stalVoor(admin, ik, body.locatie_id);
    const { data: inst } = await admin.from("instellingen").select("agenda_alleen_lezen").eq("locatie_id", loc).maybeSingle();
    alleenLezen = inst?.agenda_alleen_lezen !== false;
    const beheer = ik.rol === "admin" || rol === "beheerder" || rol === "agendabeheerder";

    if (alleenLezen && (body.actie === "aanmelden" || body.actie === "afmelden")) {
      throw new Fout(403, "De agenda staat op alleen lezen. Aanmelden kan nog niet via de app.");
    }
    switch (body.actie) {
      case "sync": return json(await sync(admin, loc, body.forceer === true && beheer));
      case "aanmelden":
      case "afmelden": {
        const { data: d } = await admin.from("diensten").select("locatie_id").eq("id", body.dienst_id).maybeSingle();
        if (!d || d.locatie_id !== loc) throw new Fout(404, "Dienst niet gevonden in deze stal");
        return json(body.actie === "aanmelden" ? await aanmelden(admin, ik, body.dienst_id) : await afmelden(admin, ik, body.dienst_id));
      }
      case "kleuren": return json(await kleuren());
      default: throw new Fout(400, "Onbekende actie");
    }
  } catch (e) {
    const status = e instanceof Fout ? e.status : 500;
    return json({ fout: (e as Error).message }, status);
  }
});

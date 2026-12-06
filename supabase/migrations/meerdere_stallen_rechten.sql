-- Rechten per stal. is_admin() blijft "platformbeheerder" (profielen.rol = 'admin').

create or replace function public.lid_van(p_loc uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select public.is_admin() or exists (
    select 1 from stalgenoten s join profielen p on p.id = s.profiel_id
    where s.locatie_id = p_loc and s.profiel_id = auth.uid() and p.goedgekeurd);
$$;

create or replace function public.beheer_van(p_loc uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select public.is_admin() or exists (
    select 1 from stalgenoten s join profielen p on p.id = s.profiel_id
    where s.locatie_id = p_loc and s.profiel_id = auth.uid() and p.goedgekeurd and s.rol = 'beheerder');
$$;

create or replace function public.agendabeheer_van(p_loc uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select public.is_admin() or exists (
    select 1 from stalgenoten s join profielen p on p.id = s.profiel_id
    where s.locatie_id = p_loc and s.profiel_id = auth.uid() and p.goedgekeurd
      and s.rol in ('beheerder', 'agendabeheerder'));
$$;

create or replace function public.beheert_iets() returns boolean
language sql stable security definer set search_path = public as $$
  select public.is_admin() or exists (
    select 1 from stalgenoten s join profielen p on p.id = s.profiel_id
    where s.profiel_id = auth.uid() and p.goedgekeurd and s.rol = 'beheerder');
$$;

create or replace function public.paard_locatie(p_paard text) returns uuid
language sql stable security definer set search_path = public as $$
  select locatie_id from paarden where id::text = p_paard;
$$;

-- Alle oude regels weg
do $$
declare r record;
begin
  for r in select tablename, policyname from pg_policies where schemaname = 'public' loop
    execute format('drop policy %I on public.%I', r.policyname, r.tablename);
  end loop;
  for r in select policyname from pg_policies
           where schemaname = 'storage' and tablename = 'objects'
             and policyname in ('beheerder of eigenaar uploadt', 'beheerder of eigenaar vervangt',
                                'beheerder of eigenaar verwijdert', 'leden lezen fotos') loop
    execute format('drop policy %I on storage.objects', r.policyname);
  end loop;
end $$;

-- Platform
create policy "leden lezen hun stal" on locaties for select using (lid_van(id));
create policy "platform beheert stallen" on locaties for all using (is_admin()) with check (is_admin());
create policy "iedereen leest functies" on functies for select to authenticated using (true);
create policy "platform beheert functies" on functies for all using (is_admin()) with check (is_admin());
create policy "leden lezen functies van stal" on locatie_functies for select using (lid_van(locatie_id));
create policy "platform zet functies" on locatie_functies for all using (is_admin()) with check (is_admin());

-- Stal
create policy "leden lezen boxen" on stallen for select using (lid_van(locatie_id));
create policy "beheer beheert boxen" on stallen for all using (beheer_van(locatie_id)) with check (beheer_van(locatie_id));

create policy "leden lezen paarden" on paarden for select using (lid_van(locatie_id));
create policy "beheer maakt paarden" on paarden for insert with check (beheer_van(locatie_id));
create policy "beheer of eigenaar werkt bij" on paarden for update
  using (beheer_van(locatie_id) or is_eigenaar(id::text))
  with check (beheer_van(locatie_id) or is_eigenaar(id::text));
create policy "beheer verwijdert paarden" on paarden for delete using (beheer_van(locatie_id));

create policy "leden lezen stalgenoten" on stalgenoten for select using (lid_van(locatie_id));
create policy "beheer beheert stalgenoten" on stalgenoten for all using (beheer_van(locatie_id)) with check (beheer_van(locatie_id));

create policy "leden lezen bijrijders" on paard_bijrijders for select using (lid_van(paard_locatie(paard_id::text)));
create policy "beheer beheert bijrijders" on paard_bijrijders for all
  using (beheer_van(paard_locatie(paard_id::text))) with check (beheer_van(paard_locatie(paard_id::text)));

create policy "leden lezen diensten" on diensten for select using (lid_van(locatie_id));

create policy "leden lezen instellingen" on instellingen for select using (lid_van(locatie_id));
create policy "beheer wijzigt instellingen" on instellingen for update using (beheer_van(locatie_id)) with check (beheer_van(locatie_id));
create policy "platform maakt instellingen" on instellingen for insert with check (is_admin());

create policy "beheer leest agendalink" on agenda_geheim for select using (beheer_van(locatie_id));
create policy "beheer maakt agendalink" on agenda_geheim for insert with check (beheer_van(locatie_id));
create policy "beheer wijzigt agendalink" on agenda_geheim for update using (beheer_van(locatie_id)) with check (beheer_van(locatie_id));

create policy "agendabeheer leest log" on agenda_log for select using (agendabeheer_van(locatie_id));

-- Oude onderdelen: alleen nog voor het platform
create policy "platform" on kaart_elementen for all using (is_admin()) with check (is_admin());
create policy "platform" on ronde_vinkjes for all using (is_admin()) with check (is_admin());
create policy "platform" on paard_eigenaren for all using (is_admin()) with check (is_admin());

-- Profielen: jezelf, mensen uit je stal, en voor een beheerder ook nieuwe aanmeldingen die nog nergens gekoppeld zijn
create policy "profielen lezen" on profielen for select using (
  id = auth.uid() or is_admin()
  or exists (select 1 from stalgenoten s where s.profiel_id = profielen.id and lid_van(s.locatie_id))
  or (beheert_iets() and not exists (select 1 from stalgenoten s where s.profiel_id = profielen.id)));
create policy "eigen profiel bijwerken" on profielen for update
  using (id = auth.uid() or is_admin()) with check (id = auth.uid() or is_admin());

-- Foto's: map = paard-id
create policy "leden lezen fotos" on storage.objects for select
  using (bucket_id = 'paardenfotos' and lid_van(paard_locatie((storage.foldername(name))[1])));
create policy "beheer of eigenaar uploadt" on storage.objects for insert
  with check (bucket_id = 'paardenfotos' and (beheer_van(paard_locatie((storage.foldername(name))[1])) or is_eigenaar((storage.foldername(name))[1])));
create policy "beheer of eigenaar vervangt" on storage.objects for update
  using (bucket_id = 'paardenfotos' and (beheer_van(paard_locatie((storage.foldername(name))[1])) or is_eigenaar((storage.foldername(name))[1])));
create policy "beheer of eigenaar verwijdert" on storage.objects for delete
  using (bucket_id = 'paardenfotos' and (beheer_van(paard_locatie((storage.foldername(name))[1])) or is_eigenaar((storage.foldername(name))[1])));

-- Bewaking
create or replace function public.bescherm_stal() returns trigger
language plpgsql set search_path = public as $$
begin
  if auth.uid() is not null and new.locatie_id is distinct from old.locatie_id and not public.is_admin() then
    raise exception 'Een paard kan niet naar een andere stal verhuizen';
  end if;
  if (new.stal_id is distinct from old.stal_id or new.eigenaar_stalgenoot_id is distinct from old.eigenaar_stalgenoot_id)
     and auth.uid() is not null and not public.beheer_van(new.locatie_id) then
    raise exception 'Alleen een beheerder mag stal of eigenaar van een paard wijzigen';
  end if;
  return new;
end $$;

create or replace function public.bescherm_rol() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is not null and new.rol is distinct from old.rol and not public.is_admin() then
    raise exception 'Alleen de platformbeheerder mag dit wijzigen';
  end if;
  if auth.uid() is not null and new.goedgekeurd is distinct from old.goedgekeurd
     and not public.is_admin() and not (new.goedgekeurd and public.beheert_iets()) then
    raise exception 'Alleen een beheerder mag toegang geven';
  end if;
  return new;
end $$;

-- De rol staat nu per stal bij de stalgenoot; koppelen geeft alleen toegang
create or replace function public.stalgenoot_rol_door() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.profiel_id is not null then
    update profielen set goedgekeurd = true where id = new.profiel_id and not goedgekeurd;
  end if;
  return new;
end $$;

create or replace function public.koppel_stalgenoot(p_stalgenoot uuid, p_profiel uuid) returns void
language plpgsql security definer set search_path = public as $$
declare loc uuid;
begin
  select locatie_id into loc from stalgenoten where id = p_stalgenoot;
  if loc is null or not beheer_van(loc) then raise exception 'Alleen een beheerder van deze stal mag koppelen'; end if;
  update stalgenoten set profiel_id = null where profiel_id = p_profiel and locatie_id = loc and id <> p_stalgenoot;
  update stalgenoten set profiel_id = p_profiel where id = p_stalgenoot;
end $$;

create or replace function public.koppel_op_email() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  update stalgenoten s set profiel_id = new.id
  where s.profiel_id is null and s.email is not null and lower(trim(s.email)) = lower(new.email)
    and not exists (select 1 from stalgenoten o where o.locatie_id = s.locatie_id and o.profiel_id = new.id);
  return new;
end $$;

update profielen set rol = 'lid' where rol in ('agendabeheerder', 'bijrijder');

drop function if exists public.stal_indeling(integer[]);

select cron.schedule('agendalog-opschonen', '17 3 * * *',
  $$delete from public.agenda_log where tijd < now() - interval '13 months'$$);

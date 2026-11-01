-- =========================================================
-- INERGO · Categoría CASA DE CALA (v2.5.0)
-- ---------------------------------------------------------
-- Categoría privada para jugar en grupo en casa de Cala.
-- Cronómetro, +30 XP. Solo sale si se elige su chip:
-- NO entra en «Todos» ni en «Sorpréndeme».
-- · Admite 'casacala' en challenges y draws.
-- · draw_challenge, my_stats e import_legacy_progress la conocen
--   (se parchea la definición viva para no pisar otros cambios).
-- · Inserta los 2 retos.
-- =========================================================

alter table public.challenges drop constraint challenges_category;
alter table public.challenges add constraint challenges_category
  check (category in ('espontanea','experiencia','reflexion','conocimiento','extreme','casacala'));

alter table public.challenges drop constraint challenges_type_matches_category;
alter table public.challenges add constraint challenges_type_matches_category check (
  (category = 'experiencia'  and duration_type = 'pending')  or
  (category = 'conocimiento' and duration_type = 'research') or
  (category in ('espontanea','reflexion','extreme','casacala') and duration_type = 'timer')
);

alter table public.draws drop constraint draws_category;
alter table public.draws add constraint draws_category
  check (category in ('espontanea','experiencia','reflexion','conocimiento','extreme','casacala'));

do $patch$
declare v_def text; v_new text;
begin
  -- draw_challenge: aceptar 'casacala' y dejarla fuera de «Todos».
  v_def := pg_get_functiondef('public.draw_challenge(text)'::regprocedure);
  v_new := replace(v_def, $s$'conocimiento','extreme')$s$, $s$'conocimiento','extreme','casacala')$s$);
  if v_new = v_def then raise exception 'draw_challenge: patrón de categorías no encontrado'; end if;
  v_def := v_new;
  v_new := replace(v_def, $s$(p_category = 'todos' or c.category = p_category)$s$,
                          $s$((p_category = 'todos' and c.category <> 'casacala') or c.category = p_category)$s$);
  if v_new = v_def then raise exception 'draw_challenge: patrón de todos no encontrado'; end if;
  execute v_new;

  -- my_stats: contar los CASA DE CALA completados.
  v_def := pg_get_functiondef('public.my_stats()'::regprocedure);
  v_new := replace(v_def,
    $s$coalesce((select (stats->>'extreme')::int from legacy), 0))$s$,
    $s$coalesce((select (stats->>'extreme')::int from legacy), 0),
       'casacala',     (select count(*) from mine where category = 'casacala')     + coalesce((select (stats->>'casacala')::int from legacy), 0))$s$);
  if v_new = v_def then raise exception 'my_stats: patrón no encontrado'; end if;
  execute v_new;

  -- import_legacy_progress: conservar el contador CASA DE CALA del móvil.
  v_def := pg_get_functiondef('public.import_legacy_progress(integer, integer, jsonb)'::regprocedure);
  v_new := replace(v_def,
    $s$least(greatest(coalesce((p_stats->>'extreme')::int, 0), 0), 2000))$s$,
    $s$least(greatest(coalesce((p_stats->>'extreme')::int, 0), 0), 2000),
    'casacala',     least(greatest(coalesce((p_stats->>'casacala')::int, 0), 0), 2000))$s$);
  if v_new = v_def then raise exception 'import_legacy_progress: patrón no encontrado'; end if;
  execute v_new;
end
$patch$;

insert into public.challenges (id, text, category, duration_type, duration_seconds, research_seconds, talk_seconds, points, active, sort_order) values
  ('casacala-001', 'Partida de cartas semidesnudos. Nadie se vuelve a vestir hasta que termine la partida.', 'casacala', 'timer', 1800, null, null, 30, true, 1310),
  ('casacala-002', 'Partido de FIFA. Quien pierda invita a pizza a todos esta noche. Sin revancha y sin excusas.', 'casacala', 'timer', 1800, null, null, 30, true, 1320)
on conflict (id) do nothing;

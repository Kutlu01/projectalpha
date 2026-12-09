-- Satır düzeyi güvenlik: istemciler (anon, authenticated) yalnızca okur.
-- Yazma politikası yoktur; editörler service role ile (Supabase Studio) çalışır.

do $$ declare t text; begin
  foreach t in array array[
    'brand','model','generation','engine_family','engine','category','media','tool',
    'guide','guide_step','guide_tool','guide_part','guide_applicability','spec',
    'warning_light','warning_light_variant','symptom','diag_node','handover_item','content_release'
  ] loop
    execute format('alter table public.%I enable row level security', t);
  end loop;

  -- Herkese açık başvuru tabloları
  foreach t in array array[
    'brand','model','generation','engine_family','engine','category','media','tool','spec',
    'warning_light','warning_light_variant','symptom','diag_node','handover_item','content_release'
  ] loop
    execute format('create policy read_all on public.%I for select to anon, authenticated using (true)', t);
  end loop;

  -- Rehbere bağlı tablolar: yalnızca yayındaki rehberin satırları
  foreach t in array array['guide_step','guide_tool','guide_part','guide_applicability'] loop
    execute format($f$create policy read_published on public.%I for select to anon, authenticated
      using (exists (select 1 from public.guide g where g.id = guide_id and g.status = 'published'))$f$, t);
  end loop;
end $$;

create policy read_published on public.guide for select to anon, authenticated
  using (status = 'published');

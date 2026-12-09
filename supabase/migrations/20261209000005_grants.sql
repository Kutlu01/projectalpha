-- Açık yetkiler. Proje "yeni tablolara otomatik API yetkisi" kapalı olarak açıldı.
-- İstemciler (anon, authenticated) yalnızca okur ve içerik RPC'lerini çağırır; yazma,
-- silme ve TRUNCATE yetkisi yoktur. Satır düzeyinde ayrıca RLS uygulanır.

grant usage on schema public to anon, authenticated, service_role;

revoke all on all tables in schema public from anon, authenticated;
grant select on all tables in schema public to anon, authenticated;
grant all on all tables in schema public to service_role;
grant usage, select on all sequences in schema public to service_role;

revoke execute on all functions in schema public from public, anon, authenticated;
grant execute on function public.applicable_guide_ids(bigint), public.get_content_release(),
  public.get_catalog(), public.get_vehicle_bundle(text) to anon, authenticated;
grant execute on all functions in schema public to service_role;

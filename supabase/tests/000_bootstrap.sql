-- Yalnızca yerel test: Supabase'in hazır rol ve izinlerini taklit eder.
-- Supabase'de eklentiler public dışındaki şemalarda durur; pgTAP'i de ayrı şemaya kuruyoruz.
create schema if not exists tap;
create extension if not exists pgtap schema tap;
do $$ begin
  create role anon nologin;
  create role authenticated nologin;
  create role service_role nologin bypassrls;
exception when duplicate_object then null; end $$;
grant usage on schema public to anon, authenticated, service_role;
-- Proje "Grant API access to new tables automatically" KAPALI açıldı: yeni tablolara otomatik
-- yetki verilmez. Yetkiler migration'larda açıkça tanımlanır. Fonksiyonlar Postgres
-- varsayılanıyla PUBLIC'e çalıştırılabilir; bunu da kaldırıyoruz ki migration açıkça versin.
alter default privileges in schema public revoke execute on functions from public;
grant usage on schema tap to anon, authenticated, service_role;
grant execute on all functions in schema tap to public;
do $$ begin execute format('alter database %I set search_path = public, tap', current_database()); end $$;

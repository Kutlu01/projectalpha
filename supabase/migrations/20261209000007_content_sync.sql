-- İçerik aracının (tools/content) yayın kaydı: hangi öğe hangi içerik özetiyle yayınlandı.
-- Yalnızca service_role erişir; istemcilere açılmaz ve uygulama JSON'una girmez.

create table public.content_sync (
  tur text not null check (tur in ('arac_agaci','aletler','rehber','isik','belirti')),
  anahtar text not null,
  ozet text not null,
  yayinlandi timestamptz not null default now(),
  primary key (tur, anahtar)
);

alter table public.content_sync enable row level security;
revoke all on public.content_sync from anon, authenticated;
grant all on public.content_sync to service_role;

-- İçerik aracının büyük yayınları için geçici parça tablosu. Management API tek istekte ~3 MB üstünü
-- kabul etmediği için yayın SQL'i buraya parça parça yüklenir, sonra tek işlemde uygulanıp silinir.
-- Yalnızca service_role erişir; istemcilere açılmaz.

create table public.content_publish_chunk (
  yayin_id text not null,
  sira int not null,
  sql text not null,
  olusturuldu timestamptz not null default now(),
  primary key (yayin_id, sira)
);

alter table public.content_publish_chunk enable row level security;
revoke all on public.content_publish_chunk from anon, authenticated;
grant all on public.content_publish_chunk to service_role;

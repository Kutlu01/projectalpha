-- Araç ağacı: marka > model > nesil > motor, ayrıca kategori, medya ve alet tabloları.

create or replace function public.set_updated_at() returns trigger
language plpgsql as $$ begin new.updated_at = now(); return new; end $$;

create table public.brand (
  id bigint generated always as identity primary key,
  slug text not null unique,
  name text not null,
  sort int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.model (
  id bigint generated always as identity primary key,
  brand_id bigint not null references public.brand on delete cascade,
  slug text not null,
  name text not null,
  sort int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (brand_id, slug)
);

create table public.generation (
  id bigint generated always as identity primary key,
  model_id bigint not null references public.model on delete cascade,
  slug text not null,
  name text not null,
  year_from int not null,
  year_to int,
  body_types text[] not null default '{}',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (model_id, slug),
  check (year_to is null or year_to >= year_from)
);

create table public.engine_family (
  id bigint generated always as identity primary key,
  code text not null unique,
  name text not null,
  fuel text not null check (fuel in ('benzin','dizel','hibrit','elektrik','lpg')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.engine (
  id bigint generated always as identity primary key,
  generation_id bigint not null references public.generation on delete cascade,
  engine_family_id bigint not null references public.engine_family on delete restrict,
  slug text not null unique,
  display_name text not null,
  power_hp int,
  transmission text check (transmission in ('manuel','otomatik','cvt','edc')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.category (
  id bigint generated always as identity primary key,
  slug text not null unique,
  name text not null,
  icon text not null,
  sort int not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.media (
  id bigint generated always as identity primary key,
  kind text not null check (kind in ('svg','lottie','photo')),
  path text not null unique,
  width int,
  height int,
  alt_text text not null,
  license text not null,
  credit text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.tool (
  id bigint generated always as identity primary key,
  name text not null unique,
  icon text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index on public.model (brand_id);
create index on public.generation (model_id);
create index on public.engine (generation_id);
create index on public.engine (engine_family_id);

do $$ declare t text; begin
  foreach t in array array['brand','model','generation','engine_family','engine','category','media','tool'] loop
    execute format('create trigger set_updated_at before update on public.%I for each row execute function public.set_updated_at()', t);
  end loop;
end $$;

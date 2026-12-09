-- İçerik: rehberler, teknik veriler, uyarı ışıkları, arıza tespit ağacı, yayın sayacı.

create table public.guide (
  id bigint generated always as identity primary key,
  slug text not null unique,
  category_id bigint not null references public.category on delete restrict,
  title text not null,
  summary text not null,
  difficulty smallint not null check (difficulty between 1 and 3),  -- 1 kolay, 2 orta, 3 ustaya bırak
  duration_min int not null check (duration_min > 0),
  diy_allowed bool not null,
  safety_notes text,
  status text not null default 'draft' check (status in ('draft','review','published')),
  version int not null default 1,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.guide_step (
  id bigint generated always as identity primary key,
  guide_id bigint not null references public.guide on delete cascade,
  step_no int not null,
  title text not null,
  body_md text not null,
  media_id bigint references public.media on delete set null,
  warning text,
  unique (guide_id, step_no)
);

create table public.guide_tool (
  guide_id bigint not null references public.guide on delete cascade,
  tool_id bigint not null references public.tool on delete restrict,
  note text,
  primary key (guide_id, tool_id)
);

create table public.guide_part (
  id bigint generated always as identity primary key,
  guide_id bigint not null references public.guide on delete cascade,
  part_type text not null,
  spec text not null,
  quantity text
);

create table public.guide_applicability (
  guide_id bigint not null references public.guide on delete cascade,
  scope text not null check (scope in ('all','brand','model','generation','engine','engine_family')),
  scope_id bigint,
  check ((scope = 'all') = (scope_id is null)),
  unique nulls not distinct (guide_id, scope, scope_id)
);

create table public.spec (
  id bigint generated always as identity primary key,
  engine_id bigint not null references public.engine on delete cascade,
  key text not null,
  value text not null,
  unit text,
  source_note text,
  unique (engine_id, key)
);

create table public.warning_light (
  id bigint generated always as identity primary key,
  iso_code text not null unique,
  name text not null,
  color text not null check (color in ('kirmizi','sari','yesil','mavi')),
  severity smallint not null check (severity between 1 and 3),  -- 3 = hemen dur
  meaning text not null,
  what_to_do text not null,
  can_drive bool not null,
  svg_media_id bigint references public.media on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.warning_light_variant (
  id bigint generated always as identity primary key,
  warning_light_id bigint not null references public.warning_light on delete cascade,
  scope text not null check (scope in ('brand','model','generation','engine','engine_family')),
  scope_id bigint not null,
  note text not null
);

create table public.symptom (
  id bigint generated always as identity primary key,
  slug text not null unique,
  title text not null,
  category_id bigint not null references public.category on delete restrict
);

create table public.diag_node (
  id bigint generated always as identity primary key,
  symptom_id bigint not null references public.symptom on delete cascade,
  parent_id bigint references public.diag_node on delete cascade,
  sort int not null default 0,
  question text,
  answer_label text,
  check_text text,
  result_guide_id bigint references public.guide on delete set null,
  escalate bool not null default false
);

create table public.handover_item (
  id bigint generated always as identity primary key,
  symptom_id bigint references public.symptom on delete cascade,
  label text not null,
  hint text,
  sort int not null default 0
);

create table public.content_release (
  id bigint generated always as identity primary key,
  note text,
  published_at timestamptz not null default now()
);

create index on public.guide (category_id);
create index on public.guide_applicability (scope, scope_id);
create index on public.warning_light_variant (scope, scope_id);
create index on public.diag_node (symptom_id);

create trigger set_updated_at before update on public.guide for each row execute function public.set_updated_at();
create trigger set_updated_at before update on public.warning_light for each row execute function public.set_updated_at();

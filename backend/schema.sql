create table dishes (
  id uuid primary key default gen_random_uuid(),
  canonical_name text not null,
  reviewed boolean not null default false,
  created_at timestamptz not null default now()
);

create table dish_aliases (
  dish_id uuid not null references dishes on delete cascade,
  normalized_name text not null,
  language text not null,
  unique (normalized_name, language, dish_id)  -- also serves as the lookup index
);

create table dish_texts (
  dish_id uuid not null references dishes on delete cascade,
  language text not null,
  name text not null,
  description text not null,
  ingredients text[] not null default '{}',
  unique (dish_id, language)
);

create table dish_flags (
  dish_id uuid not null references dishes on delete cascade,
  code text not null,
  likelihood text not null check (likelihood in ('listed', 'common', 'possible')),
  source text not null check (source in ('menu', 'reviewed', 'ai')),
  unique (dish_id, code)
);

create table dish_images (
  id uuid primary key default gen_random_uuid(),
  dish_id uuid not null references dishes on delete cascade,
  source text not null check (source in ('library', 'ai')),
  status text not null check (status in ('ready', 'pending', 'failed')),
  url text,
  license text,
  author text,
  source_page text,
  created_at timestamptz not null default now()
);
create unique index one_ai_image_per_dish on dish_images (dish_id) where source = 'ai';
create index dish_images_dish on dish_images (dish_id);

create table devices (
  key_id text primary key,
  public_key bytea not null,
  sign_count bigint not null default 0,
  created_at timestamptz not null default now()
);

-- RLS with no policies blocks Supabase's public API; only the server connects
alter table dishes enable row level security;
alter table dish_aliases enable row level security;
alter table dish_texts enable row level security;
alter table dish_flags enable row level security;
alter table dish_images enable row level security;
alter table devices enable row level security;

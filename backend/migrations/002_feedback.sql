-- Run once in the Supabase SQL Editor if schema.sql was already run before feedback was added
create table feedback (
  id uuid primary key default gen_random_uuid(),
  report_id text not null,
  device_id text not null,
  dish_id uuid references dishes on delete set null,
  item_name text,
  language text not null,
  category text not null check (category in ('translation', 'ai_image', 'description', 'allergen')),
  note text,
  status text not null default 'new' check (status in ('new', 'reviewed', 'fixed', 'dismissed')),
  created_at timestamptz not null default now(),
  unique (device_id, report_id)
);
alter table feedback enable row level security;

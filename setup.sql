-- Jalankan di Supabase: SQL Editor > New query > Run

create table if not exists overrides (
  date text primary key,          -- contoh: 2026-12-22
  names jsonb not null,           -- contoh: ["Rafi","Fabian"]
  updated_at timestamptz default now()
);

create table if not exists config (
  id int primary key default 1,
  anchor_monday text,
  anchor_week int
);

alter table overrides enable row level security;
alter table config enable row level security;

create policy "overrides all" on overrides for all to anon using (true) with check (true);
create policy "config all" on config for all to anon using (true) with check (true);

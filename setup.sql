-- Jalankan SELURUH isi file ini di Supabase: SQL Editor > New query > Run
-- Aman dijalankan ulang, dan aman walau setup sebelumnya sudah pernah dijalankan.

create table if not exists overrides (
  date text primary key,
  names jsonb not null,
  updated_at timestamptz default now()
);
create table if not exists config (
  id int primary key default 1,
  anchor_monday text,
  anchor_week int
);
create table if not exists app_secret (
  id int primary key default 1,
  pw_hash text not null
);

alter table overrides enable row level security;
alter table config enable row level security;
alter table app_secret enable row level security;  -- tanpa policy = tidak bisa dibaca dari luar

-- Semua orang boleh MELIHAT. Tidak ada yang boleh menulis langsung.
drop policy if exists "overrides all" on overrides;
drop policy if exists "config all" on config;
drop policy if exists "overrides read" on overrides;
drop policy if exists "config read" on config;
create policy "overrides read" on overrides for select to anon using (true);
create policy "config read" on config for select to anon using (true);

-- PASSWORD awal: piketyeu (untuk mengganti, pakai perintah update di bagian paling bawah)
insert into app_secret (id, pw_hash)
values (1, encode(sha256(convert_to('piketyeu','utf8')),'hex'))
on conflict (id) do nothing;  -- tidak menimpa password yang sudah pernah diganti

create or replace function verify_pw(pw text) returns boolean
language sql security definer set search_path = public as $$
  select exists(select 1 from app_secret
    where id = 1 and pw_hash = encode(sha256(convert_to(coalesce(pw,''),'utf8')),'hex'));
$$;

create or replace function set_override(pw text, d text, n jsonb) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not verify_pw(pw) then raise exception 'password salah' using errcode = '28000'; end if;
  if d !~ '^\d{4}-\d{2}-\d{2}$' or jsonb_typeof(n) <> 'array' then raise exception 'data tidak valid'; end if;
  insert into overrides (date, names) values (d, n)
  on conflict (date) do update set names = excluded.names, updated_at = now();
end $$;

create or replace function del_override(pw text, d text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not verify_pw(pw) then raise exception 'password salah' using errcode = '28000'; end if;
  delete from overrides where date = d;
end $$;

create or replace function set_config(pw text, mon text, wk int) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not verify_pw(pw) then raise exception 'password salah' using errcode = '28000'; end if;
  insert into config (id, anchor_monday, anchor_week) values (1, mon, wk)
  on conflict (id) do update set anchor_monday = excluded.anchor_monday, anchor_week = excluded.anchor_week;
end $$;

-- Untuk mengganti password nanti, jalankan ini saja:
-- update app_secret set pw_hash = encode(sha256(convert_to('PASSWORD_BARU','utf8')),'hex') where id = 1;


-- ===== Penilaian piket =====
create table if not exists statuses (
  date text not null,
  name text not null,
  status text not null check (status in ('selesai','kotor','absen')),
  primary key (date, name)
);
alter table statuses enable row level security;
drop policy if exists "statuses read" on statuses;
create policy "statuses read" on statuses for select to anon using (true);

create or replace function set_status(pw text, d text, n text, s text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not verify_pw(pw) then raise exception 'password salah' using errcode = '28000'; end if;
  if d !~ '^\d{4}-\d{2}-\d{2}$' or length(coalesce(n,'')) = 0 or length(n) > 30 then
    raise exception 'data tidak valid';
  end if;
  if s is null or s = '' then
    delete from statuses where date = d and name = n;
  elsif s in ('selesai','kotor','absen') then
    insert into statuses (date, name, status) values (d, n, s)
    on conflict (date, name) do update set status = excluded.status;
  else
    raise exception 'status tidak valid';
  end if;
end $$;

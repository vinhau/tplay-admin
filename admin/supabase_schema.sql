-- TPlay Auto Admin - Supabase Schema
-- Chạy toàn bộ script này trong Supabase Dashboard -> SQL Editor -> New query

create table if not exists public.app_users (
  uid text primary key default gen_random_uuid()::text,
  identifier text not null,
  plan text not null default 'trial',
  expires_at bigint,
  dashboards text[] not null default '{}',
  free_dash_standard int not null default 0,
  free_dash_any int not null default 0,
  paid bigint not null default 0,
  device_name text,
  device_since bigint,
  referral text,
  referred int not null default 0,
  trial_denied boolean not null default false,
  clock_skew bigint not null default 0,
  clock_skew_at bigint,
  created_at bigint not null default (extract(epoch from now()) * 1000)::bigint
);

create index if not exists idx_app_users_identifier on public.app_users (identifier);

create table if not exists public.orders (
  id bigserial primary key,
  code text unique not null,
  uid text,
  identifier text,
  type text not null default 'plan',
  plan text not null,
  amount bigint not null default 0,
  received bigint not null default 0,
  usd numeric,
  currency text not null default 'VND',
  promo text,
  has_referrer boolean not null default false,
  status text not null default 'pending',
  paid_at bigint,
  created_at bigint not null default (extract(epoch from now()) * 1000)::bigint
);

create index if not exists idx_orders_created_at on public.orders (created_at desc);

create table if not exists public.promos (
  code text primary key,
  percent int not null default 0,
  bonus_days int not null default 0,
  used int not null default 0,
  max_uses int not null default 0,
  expires_at bigint,
  plans text[] not null default '{}',
  active boolean not null default true,
  created_at bigint not null default (extract(epoch from now()) * 1000)::bigint
);

create table if not exists public.app_config (
  key text primary key,
  value jsonb not null default '{}'::jsonb,
  updated_at bigint not null default (extract(epoch from now()) * 1000)::bigint
);

insert into public.app_config (key, value) values
  ('plan_promos', '{"enabled": false}'::jsonb),
  ('popup', '{"enabled": false}'::jsonb)
on conflict (key) do nothing;

create table if not exists public.app_logs (
  id text primary key default gen_random_uuid()::text,
  ref text,
  uid text,
  identifier text,
  app text,
  device text,
  note text,
  text text,
  at bigint not null default (extract(epoch from now()) * 1000)::bigint
);

create table if not exists public.app_crashes (
  id bigserial primary key,
  app text,
  device text,
  android text,
  trace text,
  crashed_at bigint not null default (extract(epoch from now()) * 1000)::bigint
);

create table if not exists public.drive_stats (
  day text primary key,
  drives int not null default 0,
  bad int not null default 0,
  problems jsonb not null default '{}'::jsonb,
  audio jsonb not null default '{}'::jsonb,
  phones jsonb not null default '{}'::jsonb,
  cars jsonb not null default '{}'::jsonb
);

create table if not exists public.drive_bad_reports (
  id bigserial primary key,
  phone text,
  car text,
  app text,
  dur_s int not null default 0,
  problems text[] not null default '{}',
  audio text,
  err text,
  at bigint not null default (extract(epoch from now()) * 1000)::bigint
);

create table if not exists public.push_notifications (
  id bigserial primary key,
  target text not null,
  query text,
  title text not null,
  body text not null,
  action text not null default 'home',
  url text,
  created_at bigint not null default (extract(epoch from now()) * 1000)::bigint
);

-- Danh sách email có quyền admin
create table if not exists public.admin_emails (
  email text primary key
);

insert into public.admin_emails (email) values
  ('ausoi1998@gmail.com')
on conflict (email) do nothing;

alter table public.admin_emails enable row level security;
drop policy if exists "admin_read_self" on public.admin_emails;
create policy "admin_read_self" on public.admin_emails
  for select to authenticated
  using (lower(email) = lower(coalesce(auth.jwt() ->> 'email', '')));

-- RLS: chỉ email nằm trong public.admin_emails mới có toàn quyền quản trị
do $$
declare
  t text;
begin
  for t in select unnest(array[
    'app_users', 'orders', 'promos', 'app_config',
    'app_logs', 'app_crashes', 'drive_stats', 'drive_bad_reports', 'push_notifications'
  ])
  loop
    execute format('alter table public.%I enable row level security;', t);
    execute format('drop policy if exists "admin_all_%I" on public.%I;', t, t);
    execute format(
      'create policy "admin_all_%I" on public.%I for all to authenticated ' ||
      'using (exists (select 1 from public.admin_emails a where lower(a.email) = lower(coalesce(auth.jwt() ->> ''email'', '''')))) ' ||
      'with check (exists (select 1 from public.admin_emails a where lower(a.email) = lower(coalesce(auth.jwt() ->> ''email'', ''''))));',
      t, t
    );
  end loop;
end $$;

grant usage on schema public to authenticated;
grant select, insert, update, delete on
  public.app_users,
  public.orders,
  public.promos,
  public.app_config,
  public.app_logs,
  public.app_crashes,
  public.drive_stats,
  public.drive_bad_reports,
  public.push_notifications
to authenticated;
grant select on public.admin_emails to authenticated;
grant usage, select on all sequences in schema public to authenticated;

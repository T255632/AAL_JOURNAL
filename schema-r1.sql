-- =====================================================================
-- Formidable Workspace, Release 1: database setup
-- Run once in Supabase > SQL Editor > New query > Run. Safe to re-run.
-- Works with the existing table journal_workspaces (your current data is kept).
-- =====================================================================

-- 1) The journal itself (already exists in your project; created here if missing)
create table if not exists public.journal_workspaces (
  user_id    uuid primary key references auth.users(id) on delete cascade,
  payload    jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);
alter table public.journal_workspaces enable row level security;

drop policy if exists jw_select on public.journal_workspaces;
drop policy if exists jw_insert on public.journal_workspaces;
drop policy if exists jw_update on public.journal_workspaces;
drop policy if exists jw_delete on public.journal_workspaces;
create policy jw_select on public.journal_workspaces for select using (auth.uid() = user_id);
create policy jw_insert on public.journal_workspaces for insert with check (auth.uid() = user_id);
create policy jw_update on public.journal_workspaces for update using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy jw_delete on public.journal_workspaces for delete using (auth.uid() = user_id);
-- IMPORTANT: after running, check that no older policy lets everyone read the table:
--   select policyname, cmd, qual from pg_policies where tablename = 'journal_workspaces';
-- Delete any policy whose "qual" is just true.

-- 2) Screenshots, one row per trade and slot, private to the owner
create table if not exists public.trade_files (
  user_id    uuid not null references auth.users(id) on delete cascade,
  trade_id   text not null,
  slot       text not null,
  data       text not null,
  updated_at timestamptz not null default now(),
  primary key (user_id, trade_id, slot)
);
alter table public.trade_files enable row level security;
drop policy if exists tf_select on public.trade_files;
drop policy if exists tf_insert on public.trade_files;
drop policy if exists tf_update on public.trade_files;
drop policy if exists tf_delete on public.trade_files;
create policy tf_select on public.trade_files for select using (auth.uid() = user_id);
create policy tf_insert on public.trade_files for insert with check (auth.uid() = user_id);
create policy tf_update on public.trade_files for update using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy tf_delete on public.trade_files for delete using (auth.uid() = user_id);

-- 3) Plans (users read their own row; only the server changes it)
create table if not exists public.subscriptions (
  user_id            uuid primary key references auth.users(id) on delete cascade,
  plan               text not null default 'trial' check (plan in ('trial','free','core','pro','cohort')),
  status             text not null default 'active' check (status in ('active','expired','cancelled')),
  trial_ends_at      timestamptz,
  current_period_end timestamptz,
  source             text,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now()
);
alter table public.subscriptions enable row level security;
drop policy if exists sub_select on public.subscriptions;
create policy sub_select on public.subscriptions for select using (auth.uid() = user_id);

-- 4) Access codes (merchandise bundles, promotions)
create table if not exists public.access_codes (
  code        text primary key,
  plan        text not null default 'core' check (plan in ('core','pro','cohort')),
  days        integer not null default 90 check (days > 0),
  max_uses    integer not null default 1 check (max_uses > 0),
  used_count  integer not null default 0,
  label       text,
  created_at  timestamptz not null default now()
);
create table if not exists public.code_redemptions (
  code        text references public.access_codes(code) on delete cascade,
  user_id     uuid references auth.users(id) on delete cascade,
  redeemed_at timestamptz not null default now(),
  primary key (code, user_id)
);
alter table public.access_codes enable row level security;
alter table public.code_redemptions enable row level security;

-- 5) Cohorts (TFX and other education partners)
create table if not exists public.cohorts (
  id          uuid primary key default gen_random_uuid(),
  name        text not null,
  code        text not null unique,
  plan_days   integer not null default 180 check (plan_days > 0),
  max_members integer not null default 500,
  created_at  timestamptz not null default now()
);
create table if not exists public.cohort_members (
  cohort_id   uuid not null references public.cohorts(id) on delete cascade,
  user_id     uuid not null references auth.users(id) on delete cascade,
  share_stats boolean not null default true,
  joined_at   timestamptz not null default now(),
  primary key (cohort_id, user_id)
);
create unique index if not exists cohort_members_one_per_user on public.cohort_members(user_id);
create table if not exists public.cohort_coaches (
  cohort_id   uuid not null references public.cohorts(id) on delete cascade,
  user_id     uuid not null references auth.users(id) on delete cascade,
  primary key (cohort_id, user_id)
);
create table if not exists public.member_stats (
  user_id        uuid primary key references auth.users(id) on delete cascade,
  cohort_id      uuid not null references public.cohorts(id) on delete cascade,
  display_name   text,
  score          integer not null default 0,
  compliance     numeric not null default 0,
  trades_30d     integer not null default 0,
  active_days_14 integer not null default 0,
  streak         integer not null default 0,
  challenge_day  integer not null default 0,
  certified      boolean not null default false,
  last_active    timestamptz,
  updated_at     timestamptz not null default now()
);
alter table public.cohorts        enable row level security;
alter table public.cohort_members enable row level security;
alter table public.cohort_coaches enable row level security;
alter table public.member_stats   enable row level security;

drop policy if exists cohorts_select on public.cohorts;
create policy cohorts_select on public.cohorts for select using (
  exists (select 1 from public.cohort_members m where m.cohort_id = cohorts.id and m.user_id = auth.uid())
  or exists (select 1 from public.cohort_coaches c where c.cohort_id = cohorts.id and c.user_id = auth.uid()));

drop policy if exists cm_select on public.cohort_members;
drop policy if exists cm_update on public.cohort_members;
create policy cm_select on public.cohort_members for select using (
  auth.uid() = user_id
  or exists (select 1 from public.cohort_coaches c where c.cohort_id = cohort_members.cohort_id and c.user_id = auth.uid()));
create policy cm_update on public.cohort_members for update using (auth.uid() = user_id) with check (auth.uid() = user_id);

drop policy if exists cc_select on public.cohort_coaches;
create policy cc_select on public.cohort_coaches for select using (auth.uid() = user_id);

drop policy if exists ms_select on public.member_stats;
drop policy if exists ms_insert on public.member_stats;
drop policy if exists ms_update on public.member_stats;
drop policy if exists ms_delete on public.member_stats;
create policy ms_select on public.member_stats for select using (
  auth.uid() = user_id
  or exists (select 1 from public.cohort_coaches c where c.cohort_id = member_stats.cohort_id and c.user_id = auth.uid()));
create policy ms_insert on public.member_stats for insert with check (
  auth.uid() = user_id
  and exists (select 1 from public.cohort_members m where m.cohort_id = member_stats.cohort_id and m.user_id = auth.uid() and m.share_stats));
create policy ms_update on public.member_stats for update using (auth.uid() = user_id) with check (
  auth.uid() = user_id
  and exists (select 1 from public.cohort_members m where m.cohort_id = member_stats.cohort_id and m.user_id = auth.uid() and m.share_stats));
create policy ms_delete on public.member_stats for delete using (auth.uid() = user_id);

-- ---------------------------------------------------------------------
-- Server-side timestamps
-- ---------------------------------------------------------------------
create or replace function public.touch_updated_at() returns trigger
language plpgsql as $$
begin new.updated_at := now(); return new; end $$;

drop trigger if exists trg_jw_touch on public.journal_workspaces;
create trigger trg_jw_touch before insert or update on public.journal_workspaces
  for each row execute function public.touch_updated_at();
drop trigger if exists trg_tf_touch on public.trade_files;
create trigger trg_tf_touch before insert or update on public.trade_files
  for each row execute function public.touch_updated_at();
drop trigger if exists trg_ms_touch on public.member_stats;
create trigger trg_ms_touch before insert or update on public.member_stats
  for each row execute function public.touch_updated_at();

-- ---------------------------------------------------------------------
-- 7-day trial for every new sign-up, and for everyone who already exists
-- ---------------------------------------------------------------------
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.subscriptions (user_id, plan, status, trial_ends_at, source)
  values (new.id, 'trial', 'active', now() + interval '7 days', coalesce(new.raw_user_meta_data->>'ref', 'signup'))
  on conflict (user_id) do nothing;
  return new;
end $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

insert into public.subscriptions (user_id, plan, status, trial_ends_at, source)
select id, 'trial', 'active', now() + interval '7 days', 'backfill' from auth.users
on conflict (user_id) do nothing;

create or replace function public.ensure_subscription() returns public.subscriptions
language plpgsql security definer set search_path = public as $$
declare r public.subscriptions;
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  insert into public.subscriptions (user_id, plan, status, trial_ends_at, source)
  values (auth.uid(), 'trial', 'active', now() + interval '7 days', 'ensure')
  on conflict (user_id) do nothing;
  select * into r from public.subscriptions where user_id = auth.uid();
  return r;
end $$;

-- ---------------------------------------------------------------------
-- Redeem an access code (tee bundle, promotion)
-- ---------------------------------------------------------------------
create or replace function public.redeem_code(p_code text) returns public.subscriptions
language plpgsql security definer set search_path = public as $$
declare c public.access_codes; s public.subscriptions; base timestamptz; r public.subscriptions;
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  select * into c from public.access_codes where upper(code) = upper(trim(p_code)) for update;
  if not found or c.used_count >= c.max_uses then raise exception 'invalid code'; end if;
  if exists (select 1 from public.code_redemptions where code = c.code and user_id = auth.uid()) then
    raise exception 'invalid code';
  end if;
  select * into s from public.subscriptions where user_id = auth.uid();
  base := greatest(now(), coalesce(case when s.plan in ('core','pro','cohort') and s.status = 'active' then s.current_period_end end, now()));
  insert into public.subscriptions (user_id, plan, status, current_period_end, source)
  values (auth.uid(), c.plan, 'active', base + make_interval(days => c.days), 'code:' || c.code)
  on conflict (user_id) do update
    set plan = excluded.plan, status = 'active', current_period_end = excluded.current_period_end,
        source = excluded.source, updated_at = now();
  update public.access_codes set used_count = used_count + 1 where code = c.code;
  insert into public.code_redemptions (code, user_id) values (c.code, auth.uid());
  select * into r from public.subscriptions where user_id = auth.uid();
  return r;
end $$;

-- ---------------------------------------------------------------------
-- Join a cohort with its code: gives cohort access and lets the coach see discipline stats
-- ---------------------------------------------------------------------
create or replace function public.join_cohort(p_code text) returns public.cohorts
language plpgsql security definer set search_path = public as $$
declare c public.cohorts; n integer; base timestamptz; s public.subscriptions;
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  select * into c from public.cohorts where upper(code) = upper(trim(p_code));
  if not found then raise exception 'invalid code'; end if;
  select count(*) into n from public.cohort_members where cohort_id = c.id;
  if n >= c.max_members and not exists (select 1 from public.cohort_members where cohort_id = c.id and user_id = auth.uid()) then
    raise exception 'invalid code';
  end if;
  insert into public.cohort_members (cohort_id, user_id) values (c.id, auth.uid())
    on conflict (user_id) do update set cohort_id = excluded.cohort_id;
  select * into s from public.subscriptions where user_id = auth.uid();
  base := greatest(now(), coalesce(case when s.plan in ('core','pro','cohort') and s.status = 'active' then s.current_period_end end, now()));
  insert into public.subscriptions (user_id, plan, status, current_period_end, source)
  values (auth.uid(), 'cohort', 'active', base + make_interval(days => c.plan_days), 'cohort:' || c.code)
  on conflict (user_id) do update
    set plan = 'cohort', status = 'active', current_period_end = excluded.current_period_end,
        source = excluded.source, updated_at = now();
  return c;
end $$;

-- ---------------------------------------------------------------------
-- Delete my own account and every row I own
-- ---------------------------------------------------------------------
create or replace function public.delete_my_account() returns void
language plpgsql security definer set search_path = public, auth as $$
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  delete from auth.users where id = auth.uid();
end $$;

revoke all on function public.ensure_subscription() from public, anon;
revoke all on function public.redeem_code(text)      from public, anon;
revoke all on function public.join_cohort(text)      from public, anon;
revoke all on function public.delete_my_account()    from public, anon;
grant execute on function public.ensure_subscription() to authenticated;
grant execute on function public.redeem_code(text)      to authenticated;
grant execute on function public.join_cohort(text)      to authenticated;
grant execute on function public.delete_my_account()    to authenticated;

-- ---------------------------------------------------------------------
-- RUNNING THE BUSINESS FROM THE SQL EDITOR
-- ---------------------------------------------------------------------
-- Create the TFX cohort (200 learners, 6 months of full access):
--   insert into cohorts (name, code, plan_days, max_members) values ('TFX Cohort 1', 'TFX-COHORT-1', 180, 200);
-- Make a coach (after they have signed up):
--   insert into cohort_coaches (cohort_id, user_id)
--   select c.id, u.id from cohorts c, auth.users u where c.code = 'TFX-COHORT-1' and u.email = 'coach@example.com';
-- Tee-bundle codes (3 months of Core, one use each):
--   insert into access_codes (code, plan, days, max_uses, label) values ('FT-TEE-0001','core',90,1,'Drop 001 bundle');
-- Activate a customer who paid (1 month of Core):
--   update subscriptions set plan='core', status='active',
--          current_period_end = greatest(now(), coalesce(current_period_end, now())) + interval '30 days',
--          source='manual', updated_at=now()
--   where user_id = (select id from auth.users where email = 'customer@example.com');
-- Sign-ups by source:
--   select raw_user_meta_data->>'ref' as source, count(*) from auth.users group by 1 order by 2 desc;
-- Who is on which plan:
--   select u.email, s.plan, s.status, s.trial_ends_at, s.current_period_end
--   from subscriptions s join auth.users u on u.id = s.user_id order by s.created_at desc;

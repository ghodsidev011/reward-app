-- ============================================================================
-- جایزک — Migration: قوانین، برداشت با نام صاحب حساب، قفل درخواست تأییدشده،
-- سقف درخواست کمپین و محدودسازی دسترسی‌ها
--
-- این فایل را بعد از `supabase/admin_panel.sql` در Supabase → SQL Editor اجرا کنید.
-- اجرای دوباره‌اش هم بی‌خطر است (idempotent).
--
-- چه چیزی می‌سازد؟
--   1) ستون‌های terms_version و terms_accepted_at در profiles + RPC accept_terms
--   2) ستون account_holder در payouts + RPC request_payout_v2 (نام صاحب حساب)
--   3) ستون max_approved در campaigns + RPC campaign_capacities
--   4) تریگر روی applications: جلوگیری از درخواست دوباره بعد از تأیید،
--      جلوگیری از درخواست وقتی سقف کمپین پر است، و اجازه ارسال دوباره بعد از رد
--   5) سیاست‌های RLS سخت‌گیرانه: کاربر عادی فقط ردیف‌های خودش را می‌بیند/
--      می‌سازد؛ تغییر وضعیت درخواست، برداشت‌ها و سرویس‌ها فقط از پنل ادمین
--   6) محدود کردن RPCهای ادمین به نقش authenticated (خود تابع‌ها ادمین را چک می‌کنند)
-- ============================================================================

-- 0) زیرساخت ادمین (اگر admin_panel.sql قبلاً اجرا شده باشد، تغییری نمی‌کند)
create table if not exists public.admin_users (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);
alter table public.admin_users enable row level security;

drop policy if exists "jaizek_admin_users_read_self" on public.admin_users;
create policy "jaizek_admin_users_read_self"
on public.admin_users for select to authenticated
using (user_id = auth.uid());

create or replace function public.jaizek_is_admin()
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1 from public.admin_users a where a.user_id = auth.uid()
  );
$$;

revoke all on function public.jaizek_is_admin() from public;
revoke all on function public.jaizek_is_admin() from anon;
grant execute on function public.jaizek_is_admin() to authenticated;

-- 1) قوانین و شرایط در پروفایل ------------------------------------------------
alter table public.profiles add column if not exists terms_version integer;
alter table public.profiles add column if not exists terms_accepted_at timestamptz;

-- پذیرش قوانین: زمان پذیرش سمت سرور ثبت می‌شود (نه از سمت کاربر).
-- فقط نسخهٔ جاری قوانین (همین حالا ۱) پذیرفته می‌شود؛ با بالا رفتن نسخه در
-- اپ (lib/terms.dart) باید این تابع هم با migration به‌روز شود.
create or replace function public.accept_terms(p_version integer)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null then
    raise exception 'not authenticated' using errcode = 'P0001';
  end if;
  if p_version is null or p_version <> 1 then
    raise exception 'invalid terms version' using errcode = 'P0001';
  end if;

  -- اجازهٔ عبور از تریگر محافظ ستون‌های قوانین فقط در همین تراکنش.
  perform set_config('jaizek.terms_update', 'on', true);
  insert into public.profiles (id, terms_version, terms_accepted_at)
  values (auth.uid(), p_version, now())
  on conflict (id) do update
    set terms_version = excluded.terms_version,
        terms_accepted_at = now();
  perform set_config('jaizek.terms_update', '', true);
end;
$$;

revoke all on function public.accept_terms(integer) from public;
revoke all on function public.accept_terms(integer) from anon;
grant execute on function public.accept_terms(integer) to authenticated;

-- کاربر عادی نمی‌تواند terms_version یا terms_accepted_at را مستقیم از API
-- تغییر دهد؛ فقط RPC accept_terms این کار را انجام می‌دهد. ویرایش از SQL Editor
-- (بدون کاربر لاگین‌شده) آزاد است.
create or replace function public.jaizek_protect_terms_columns()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null then
    return new;
  end if;
  if current_setting('jaizek.terms_update', true) = 'on' then
    return new;
  end if;

  if tg_op = 'INSERT' then
    new.terms_version := null;
    new.terms_accepted_at := null;
    return new;
  end if;

  if new.terms_version is distinct from old.terms_version
     or new.terms_accepted_at is distinct from old.terms_accepted_at then
    raise exception 'terms_change_not_allowed' using errcode = '42501';
  end if;

  return new;
end;
$$;

drop trigger if exists jaizek_protect_terms_columns on public.profiles;
create trigger jaizek_protect_terms_columns
before insert or update on public.profiles
for each row execute function public.jaizek_protect_terms_columns();

-- 2) برداشت: نام صاحب حساب ---------------------------------------------------
alter table public.payouts add column if not exists account_holder text;

-- نسخه جدید درخواست برداشت: نام صاحب حساب را اجباری می‌گیرد و ذخیره می‌کند.
-- منطق اصلی برداشت همان RPC موجود request_payout(p_card) است؛ این تابع آن را
-- صدا می‌زند و سپس نام صاحب حساب را روی همان ردیف برداشت می‌نویسد.
create or replace function public.request_payout_v2(p_card text, p_holder_name text)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_name text := btrim(coalesce(p_holder_name, ''));
  v_payout_id uuid;
begin
  if auth.uid() is null then
    raise exception 'not authenticated' using errcode = 'P0001';
  end if;
  if length(v_name) < 2 then
    raise exception 'holder_name_required' using errcode = 'P0001';
  end if;

  perform public.request_payout(p_card);

  select po.id into v_payout_id
  from public.payouts po
  where po.user_id = auth.uid()
  order by po.created_at desc, po.id desc
  limit 1;

  if v_payout_id is not null then
    update public.payouts po
    set account_holder = left(v_name, 120)
    where po.id = v_payout_id;
  end if;
end;
$$;

revoke all on function public.request_payout_v2(text, text) from public;
revoke all on function public.request_payout_v2(text, text) from anon;
grant execute on function public.request_payout_v2(text, text) to authenticated;

-- 3) سقف تعداد درخواست تأییدشده هر کمپین -------------------------------------
alter table public.campaigns add column if not exists max_approved integer;
alter table public.campaigns drop constraint if exists campaigns_max_approved_check;
alter table public.campaigns
  add constraint campaigns_max_approved_check
  check (max_approved is null or max_approved >= 0);

-- 4) قوانین درخواست‌ها در سطح دیتابیس ----------------------------------------
-- وضعیت‌های شمرده‌شده به عنوان «تأییدشده»:
-- approved, ready_for_payment, paid
create or replace function public.jaizek_enforce_application_rules()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_service uuid;
  v_cap integer;
  v_count integer;
begin
  if tg_op = 'INSERT' then
    -- کاربر عادی فقط می‌تواند درخواست جدید ثبت کند؛ وضعیت و یادداشت را
    -- سرور تعیین می‌کند نه ورودی کاربر.
    new.status := 'submitted';
    new.review_note := null;
    new.reviewed_at := null;
  else
    -- تغییرات غیرمرتبط با تأیید (مثلاً under_review یا rejected) آزاد است.
    if not (new.status in ('approved', 'ready_for_payment', 'paid')) then
      return new;
    end if;
    -- تغییر وضعیت یک ردیف تأییدشده در همان کمپین/کاربر دوباره شمرده نشود.
    if old.status in ('approved', 'ready_for_payment', 'paid')
       and old.campaign_id = new.campaign_id
       and old.user_id = new.user_id then
      return new;
    end if;
  end if;

  select c.service_id, c.max_approved
    into v_service, v_cap
  from public.campaigns c
  where c.id = new.campaign_id;

  if not found then
    return new;
  end if;

  -- ۴-الف) پاداش دوباره برای همان سرویس یا همان کمپین ممنوع است.
  -- (پس از رد شدن درخواست، چون وضعیت rejected شمرده نمی‌شود، ارسال دوباره آزاد است.)
  if exists (
    select 1
    from public.applications a
    join public.campaigns c2 on c2.id = a.campaign_id
    where a.user_id = new.user_id
      and a.id <> new.id
      and a.status in ('approved', 'ready_for_payment', 'paid')
      and (a.campaign_id = new.campaign_id or c2.service_id = v_service)
  ) then
    raise exception 'already_approved' using errcode = 'P0001';
  end if;

  -- ۴-ب) سقف درخواست‌های تأییدشده کمپین.
  if v_cap is not null and v_cap > 0 then
    select count(*)
      into v_count
    from public.applications a
    where a.campaign_id = new.campaign_id
      and a.status in ('approved', 'ready_for_payment', 'paid')
      and a.id <> new.id;
    if v_count >= v_cap then
      raise exception 'campaign_full' using errcode = 'P0001';
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists jaizek_applications_rules on public.applications;
create trigger jaizek_applications_rules
before insert or update on public.applications
for each row execute function public.jaizek_enforce_application_rules();

-- اجازه ارسال دوباره بعد از رد شدن: قید یکتای کامل (user_id, campaign_id) را
-- برمی‌داریم و به جای آن یک ایندکس یکتای جزئی می‌گذاریم که ردیف‌های rejected/
-- cancelled را شمرده نمی‌شود.
do $$
declare
  r record;
  v_cols text[];
begin
  for r in
    select con.conname
    from pg_constraint con
    join pg_class rel on rel.oid = con.conrelid
    join pg_namespace n on n.oid = rel.relnamespace
    where n.nspname = 'public'
      and rel.relname = 'applications'
      and con.contype = 'u'
      and (
        select array_agg(att.attname::text order by att.attname)
        from unnest(con.conkey) k
        join pg_attribute att on att.attrelid = con.conrelid and att.attnum = k
      ) = array['campaign_id', 'user_id']
  loop
    execute format('alter table public.applications drop constraint %I', r.conname);
  end loop;

  for r in
    select idx.relname as index_name
    from pg_index i
    join pg_class idx on idx.oid = i.indexrelid
    join pg_class tbl on tbl.oid = i.indrelid
    join pg_namespace n on n.oid = tbl.relnamespace
    where n.nspname = 'public'
      and tbl.relname = 'applications'
      and i.indisunique
      and not i.indisprimary
      and (
        select array_agg(att.attname::text order by att.attname)
        from unnest(i.indkey::int2[]) k
        join pg_attribute att on att.attrelid = i.indrelid and att.attnum = k
      ) = array['campaign_id', 'user_id']
  loop
    execute format('drop index if exists public.%I', r.index_name);
  end loop;
end $$;

create unique index if not exists jaizek_applications_active_unique
on public.applications (user_id, campaign_id)
where status not in ('rejected', 'cancelled');

-- 5) ظرفیت کمپین‌ها برای اپ (فقط خواندنی) -------------------------------------
create or replace function public.campaign_capacities()
returns jsonb
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'campaign_id', c.id,
        'max_approved', c.max_approved,
        'approved_count', coalesce(cnt.n, 0),
        'is_full',
          (c.max_approved is not null
           and c.max_approved > 0
           and coalesce(cnt.n, 0) >= c.max_approved)
      )
      order by c.created_at nulls last
    ),
    '[]'::jsonb
  )
  from public.campaigns c
  left join lateral (
    select count(*)::int as n
    from public.applications a
    where a.campaign_id = c.id
      and a.status in ('approved', 'ready_for_payment', 'paid')
  ) cnt on true;
$$;

revoke all on function public.campaign_capacities() from public;
revoke all on function public.campaign_capacities() from anon;
grant execute on function public.campaign_capacities() to authenticated;

-- 6) سخت‌گیری RLS -----------------------------------------------------------
-- سیاست‌های restrictive در کنار سیاست‌های permissive موجود اعمال می‌شوند؛
-- یعنی هر سیاست قدیمی‌تری که به کاربر عادی اجازه نوشتن بدهد هم بی‌اثر می‌شود.

-- profiles
 drop policy if exists "jaizek_restrict_profiles_insert" on public.profiles;
create policy "jaizek_restrict_profiles_insert"
on public.profiles as restrictive for insert to authenticated
with check (id = auth.uid());

 drop policy if exists "jaizek_restrict_profiles_update" on public.profiles;
create policy "jaizek_restrict_profiles_update"
on public.profiles as restrictive for update to authenticated
using (id = auth.uid())
with check (id = auth.uid());

 drop policy if exists "jaizek_restrict_profiles_delete" on public.profiles;
create policy "jaizek_restrict_profiles_delete"
on public.profiles as restrictive for delete to authenticated
using (id = auth.uid());

-- applications: کاربر فقط درخواست خودش را ثبت می‌کند؛ تغییر/حذف مستقیم ممنوع
 drop policy if exists "jaizek_restrict_applications_insert" on public.applications;
create policy "jaizek_restrict_applications_insert"
on public.applications as restrictive for insert to authenticated
with check (user_id = auth.uid());

 drop policy if exists "jaizek_restrict_applications_update" on public.applications;
create policy "jaizek_restrict_applications_update"
on public.applications as restrictive for update to authenticated
using (false)
with check (false);

 drop policy if exists "jaizek_restrict_applications_delete" on public.applications;
create policy "jaizek_restrict_applications_delete"
on public.applications as restrictive for delete to authenticated
using (false);

-- documents: فقط ثبت مدرک برای خود؛ تغییر/حذف مستقیم ممنوع
drop policy if exists "jaizek_restrict_documents_insert" on public.documents;
create policy "jaizek_restrict_documents_insert"
on public.documents as restrictive for insert to authenticated
with check (
  user_id = auth.uid()
  and application_id in (
    select a.id from public.applications a where a.user_id = auth.uid()
  )
);

drop policy if exists "jaizek_restrict_documents_update" on public.documents;
create policy "jaizek_restrict_documents_update"
on public.documents as restrictive for update to authenticated
using (false)
with check (false);

drop policy if exists "jaizek_restrict_documents_delete" on public.documents;
create policy "jaizek_restrict_documents_delete"
on public.documents as restrictive for delete to authenticated
using (false);

-- payouts: فقط ثبت برای خود؛ تغییر وضعیت/حذف مستقیم ممنوع (فقط RPC ادمین)
drop policy if exists "jaizek_restrict_payouts_insert" on public.payouts;
create policy "jaizek_restrict_payouts_insert"
on public.payouts as restrictive for insert to authenticated
with check (user_id = auth.uid());

drop policy if exists "jaizek_restrict_payouts_update" on public.payouts;
create policy "jaizek_restrict_payouts_update"
on public.payouts as restrictive for update to authenticated
using (false)
with check (false);

drop policy if exists "jaizek_restrict_payouts_delete" on public.payouts;
create policy "jaizek_restrict_payouts_delete"
on public.payouts as restrictive for delete to authenticated
using (false);

-- admin_users: هیچ کاربر عادی (و حتی ادمین از طریق API) نمی‌تواند عضویت را
-- تغییر دهد؛ افزودن/حذف ادمین فقط از SQL Editor انجام می‌شود.
drop policy if exists "jaizek_restrict_admin_users_insert" on public.admin_users;
create policy "jaizek_restrict_admin_users_insert"
on public.admin_users as restrictive for insert to authenticated
with check (false);

drop policy if exists "jaizek_restrict_admin_users_update" on public.admin_users;
create policy "jaizek_restrict_admin_users_update"
on public.admin_users as restrictive for update to authenticated
using (false)
with check (false);

drop policy if exists "jaizek_restrict_admin_users_delete" on public.admin_users;
create policy "jaizek_restrict_admin_users_delete"
on public.admin_users as restrictive for delete to authenticated
using (false);

-- services / campaigns: خواندن برای همه، نوشتن فقط برای ادمین
-- (هم سیاست permissive برای ادمین، هم restrictive برای غیرادمین)
drop policy if exists "jaizek_admin_all_services" on public.services;
create policy "jaizek_admin_all_services"
on public.services for all to authenticated
using (public.jaizek_is_admin())
with check (public.jaizek_is_admin());

drop policy if exists "jaizek_restrict_write_services" on public.services;
drop policy if exists "jaizek_restrict_insert_services" on public.services;
create policy "jaizek_restrict_insert_services"
on public.services as restrictive for insert to authenticated
with check (public.jaizek_is_admin());
drop policy if exists "jaizek_restrict_update_services" on public.services;
create policy "jaizek_restrict_update_services"
on public.services as restrictive for update to authenticated
using (public.jaizek_is_admin())
with check (public.jaizek_is_admin());
drop policy if exists "jaizek_restrict_delete_services" on public.services;
create policy "jaizek_restrict_delete_services"
on public.services as restrictive for delete to authenticated
using (public.jaizek_is_admin());

drop policy if exists "jaizek_admin_all_campaigns" on public.campaigns;
create policy "jaizek_admin_all_campaigns"
on public.campaigns for all to authenticated
using (public.jaizek_is_admin())
with check (public.jaizek_is_admin());

drop policy if exists "jaizek_restrict_write_campaigns" on public.campaigns;
drop policy if exists "jaizek_restrict_insert_campaigns" on public.campaigns;
create policy "jaizek_restrict_insert_campaigns"
on public.campaigns as restrictive for insert to authenticated
with check (public.jaizek_is_admin());
drop policy if exists "jaizek_restrict_update_campaigns" on public.campaigns;
create policy "jaizek_restrict_update_campaigns"
on public.campaigns as restrictive for update to authenticated
using (public.jaizek_is_admin())
with check (public.jaizek_is_admin());
drop policy if exists "jaizek_restrict_delete_campaigns" on public.campaigns;
create policy "jaizek_restrict_delete_campaigns"
on public.campaigns as restrictive for delete to authenticated
using (public.jaizek_is_admin());

-- 7) محدود کردن RPCها ---------------------------------------------------------
-- کاربران بدون لاگین (anon) و public اجازه صدا زدن توابع ادمین را ندارند.
-- توابع دوباره فقط برای نقش authenticated قابل فراخوانی‌اند و خودشان
-- jaizek_is_admin() را چک می‌کنند.
do $$
declare
  r record;
begin
  for r in
    select p.oid::regprocedure as sig
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and (
        p.proname like 'admin\_%' escape '\'
        or p.proname in ('jaizek_is_admin', 'accept_terms', 'request_payout_v2',
                         'campaign_capacities')
      )
  loop
    execute format('revoke all on function %s from public, anon', r.sig);
    execute format('grant execute on function %s to authenticated', r.sig);
  end loop;
end $$;


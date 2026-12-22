-- ============================================================================
-- جایزک — SQL لازم برای پنل مدیریت (admin/index.html)
-- این فایل را یک بار در Supabase → SQL Editor اجرا کنید. اجرای دوباره‌اش هم بی‌خطر است.
--
-- چه چیزی می‌سازد؟
--   1) جدول admin_users (اگر نبود) و تابع کمکی jaizek_is_admin()
--   2) RPCهای امن admin_application_details()، admin_payout_details()،
--      admin_get_card()، admin_set_status() و admin_mark_paid()
--      (security definer؛ فقط اگر کاربر فعلی در admin_users باشد جواب می‌دهند)
--      که همه فیلدهای profiles / applications / payouts + شماره موبایل از
--      auth.users + فهرست مدارک را برمی‌گردانند و تغییر وضعیت/ثبت پرداخت را
--      انجام می‌دهند.
--   3) سیاست‌های RLS برای خواندن جدول‌ها و باکت user-documents توسط ادمین
--      تا ساخت لینک امضاشده (createSignedUrl) و نمایش عکس مدارک کار کند.
--
-- بعد از اجرا، حساب مدیر را اضافه کنید (پایین فایل نمونه دارد).
-- ============================================================================

-- 1) جدول ادمین‌ها ----------------------------------------------------------
create table if not exists public.admin_users (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

alter table public.admin_users enable row level security;

drop policy if exists "jaizek_admin_users_read_self" on public.admin_users;
create policy "jaizek_admin_users_read_self"
on public.admin_users
for select
to authenticated
using (user_id = auth.uid());

-- 2) تابع کمکی: آیا کاربر فعلی ادمین است؟ -----------------------------------
-- security definer تا از RLS جدول admin_users عبور کند و قابل سوءاستفاده نباشد.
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

-- 3) RLS: ادمین بتواند پروفایل، درخواست، مدرک و برداشت همه کاربران را بخواند
-- (اگر سیاست دیگری از قبل دارید، این‌ها اضافه می‌شوند و تداخلی ندارند)
drop policy if exists "jaizek_admin_select_profiles" on public.profiles;
create policy "jaizek_admin_select_profiles"
on public.profiles for select to authenticated
using (public.jaizek_is_admin());

drop policy if exists "jaizek_admin_select_applications" on public.applications;
create policy "jaizek_admin_select_applications"
on public.applications for select to authenticated
using (public.jaizek_is_admin());

drop policy if exists "jaizek_admin_select_documents" on public.documents;
create policy "jaizek_admin_select_documents"
on public.documents for select to authenticated
using (public.jaizek_is_admin());

drop policy if exists "jaizek_admin_select_payouts" on public.payouts;
create policy "jaizek_admin_select_payouts"
on public.payouts for select to authenticated
using (public.jaizek_is_admin());

-- 4) Storage: ادمین بتواند مدرک کاربران را در باکت خصوصی ببیند/لینک امضاشده بسازد
drop policy if exists "jaizek_admin_read_user_documents" on storage.objects;
create policy "jaizek_admin_read_user_documents"
on storage.objects for select to authenticated
using (bucket_id = 'user-documents' and public.jaizek_is_admin());

-- 5) RPC: جزئیات کامل درخواست‌ها برای پنل ادمین ----------------------------
-- خروجی: آرایه JSON از { application, profile, account, campaign, documents, payouts_summary }
--   application    = همه ستون‌های جدول applications (to_jsonb)
--   profile        = همه ستون‌های جدول profiles (اگر ستون جدید اضافه شود، خودکار می‌آید)
--   account        = شماره موبایل/ایمیل/تاریخ‌ها از auth.users
--   campaign       = نام سرویس، پاداش، کد معرف و اطلاعات کمپین
--   documents      = همه ستون‌های ردیف‌های documents این درخواست
--   payouts_summary= جمع پرداخت‌شده/در انتظار این کاربر
create or replace function public.admin_application_details()
returns jsonb
language plpgsql
stable
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_result jsonb;
begin
  if not public.jaizek_is_admin() then
    raise exception 'not allowed' using errcode = 'P0001';
  end if;

  select coalesce(jsonb_agg(item), '[]'::jsonb)
  into v_result
  from (
    select jsonb_build_object(
      'application', to_jsonb(a),
      'profile', coalesce(to_jsonb(p), '{}'::jsonb),
      'account', jsonb_build_object(
        'phone', u.phone,
        'email', u.email,
        'created_at', u.created_at,
        'phone_confirmed_at', u.phone_confirmed_at,
        'last_sign_in_at', u.last_sign_in_at
      ),
      'campaign', case when c.id is null then null else jsonb_build_object(
        'id', c.id,
        'service_id', c.service_id,
        'service_name', s.name,
        'referral_code', c.referral_code,
        'referral_link', c.referral_link,
        'user_reward', c.user_reward,
        'conditions', c.conditions,
        'proof_instructions', c.proof_instructions,
        'is_active', c.is_active
      ) end,
      'documents', coalesce((
        select jsonb_agg(to_jsonb(d) order by d.created_at)
        from public.documents d
        where d.application_id = a.id
      ), '[]'::jsonb),
      'payouts_summary', coalesce((
        select jsonb_build_object(
          'count', count(*),
          'paid_total', coalesce(sum(po.amount) filter (where po.status = 'paid'), 0),
          'pending_total', coalesce(sum(po.amount) filter (where po.status in ('pending', 'processing')), 0)
        )
        from public.payouts po
        where po.user_id = a.user_id
      ), '{}'::jsonb)
    ) as item
    from public.applications a
    left join public.profiles p on p.id = a.user_id
    left join auth.users u on u.id = a.user_id
    left join public.campaigns c on c.id = a.campaign_id
    left join public.services s on s.id = c.service_id
    order by a.created_at desc
  ) sub;

  return v_result;
end;
$$;

revoke all on function public.admin_application_details() from public;
revoke all on function public.admin_application_details() from anon;
grant execute on function public.admin_application_details() to authenticated;

-- 6) RPC: جزئیات کامل برداشت‌ها برای پنل ادمین ------------------------------
-- خروجی: آرایه JSON از { payout, profile, account }
-- شماره کامل کارت مثل قبل با RPC موجود admin_get_card(p_payout) گرفته می‌شود.
create or replace function public.admin_payout_details()
returns jsonb
language plpgsql
stable
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_result jsonb;
begin
  if not public.jaizek_is_admin() then
    raise exception 'not allowed' using errcode = 'P0001';
  end if;

  select coalesce(jsonb_agg(item), '[]'::jsonb)
  into v_result
  from (
    select jsonb_build_object(
      'payout', to_jsonb(po),
      'profile', coalesce(to_jsonb(p), '{}'::jsonb),
      'account', jsonb_build_object(
        'phone', u.phone,
        'email', u.email,
        'created_at', u.created_at
      )
    ) as item
    from public.payouts po
    left join public.profiles p on p.id = po.user_id
    left join auth.users u on u.id = po.user_id
    order by po.created_at desc
  ) sub;

  return v_result;
end;
$$;

revoke all on function public.admin_payout_details() from public;
revoke all on function public.admin_payout_details() from anon;
grant execute on function public.admin_payout_details() to authenticated;

-- 7) RPC: دریافت شماره کامل کارت یک برداشت (فقط ادمین) ----------------------
-- خروجی: شماره کارت به صورت متن، یا null اگر پیدا نشد.
-- چون ممکن است ستون شماره کارت در payouts یا profiles باشد، از to_jsonb استفاده
-- می‌شود تا وابستگی به نام دقیق ستون نداشته باشد.
create or replace function public.admin_get_card(p_payout uuid)
returns text
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
declare
  v_card text;
begin
  if not public.jaizek_is_admin() then
    raise exception 'not allowed' using errcode = 'P0001';
  end if;
  if p_payout is null then
    return null;
  end if;

  select coalesce(
    nullif(btrim(to_jsonb(po) ->> 'card_number'), ''),
    nullif(btrim(to_jsonb(po) ->> 'card'), ''),
    nullif(btrim(to_jsonb(po) ->> 'bank_card'), ''),
    nullif(btrim(to_jsonb(po) ->> 'card_pan'), ''),
    nullif(btrim(to_jsonb(po) ->> 'card_no'), ''),
    nullif(btrim(to_jsonb(po) ->> 'full_card'), ''),
    nullif(btrim(to_jsonb(po) ->> 'card_full'), ''),
    nullif(btrim(to_jsonb(po) ->> 'card_full_number'), ''),
    nullif(btrim(to_jsonb(po) ->> 'card_number_full'), ''),
    (
      select coalesce(
        nullif(btrim(to_jsonb(p) ->> 'card_number'), ''),
        nullif(btrim(to_jsonb(p) ->> 'card'), ''),
        nullif(btrim(to_jsonb(p) ->> 'bank_card'), ''),
        nullif(btrim(to_jsonb(p) ->> 'card_pan'), ''),
        nullif(btrim(to_jsonb(p) ->> 'card_no'), ''),
        nullif(btrim(to_jsonb(p) ->> 'full_card'), ''),
        nullif(btrim(to_jsonb(p) ->> 'card_full'), ''),
        nullif(btrim(to_jsonb(p) ->> 'card_full_number'), ''),
        nullif(btrim(to_jsonb(p) ->> 'card_number_full'), '')
      )
      from public.profiles p
      where p.id = po.user_id
    )
  )
  into v_card
  from public.payouts po
  where po.id = p_payout;

  return nullif(btrim(v_card), '');
end;
$$;

revoke all on function public.admin_get_card(uuid) from public;
revoke all on function public.admin_get_card(uuid) from anon;
grant execute on function public.admin_get_card(uuid) to authenticated;

-- 8) RPC: تغییر وضعیت درخواست از پنل ادمین --------------------------------
-- تریگر jaizek_enforce_application_rules قوانین تأیید/سقف کمپین را همین‌جا
-- اعمال می‌کند و در صورت تخلف خطای already_approved یا campaign_full می‌دهد.
create or replace function public.admin_set_status(
  p_application uuid,
  p_status text,
  p_note text default null
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_status text := lower(btrim(coalesce(p_status, '')));
  v_note text := nullif(btrim(coalesce(p_note, '')), '');
begin
  if not public.jaizek_is_admin() then
    raise exception 'not allowed' using errcode = 'P0001';
  end if;
  if p_application is null then
    raise exception 'application_required' using errcode = 'P0001';
  end if;
  if v_status not in (
    'submitted', 'under_review', 'needs_correction', 'approved',
    'rejected', 'ready_for_payment', 'paid', 'cancelled'
  ) then
    raise exception 'invalid status' using errcode = 'P0001';
  end if;

  update public.applications
     set status = v_status,
         review_note = left(v_note, 1000),
         reviewed_at = now()
   where id = p_application;

  if not found then
    raise exception 'application_not_found' using errcode = 'P0001';
  end if;
end;
$$;

revoke all on function public.admin_set_status(uuid, text, text) from public;
revoke all on function public.admin_set_status(uuid, text, text) from anon;
grant execute on function public.admin_set_status(uuid, text, text) to authenticated;

-- 9) RPC: ثبت پرداخت یک برداشت از پنل ادمین --------------------------------
create or replace function public.admin_mark_paid(
  p_payout uuid,
  p_ref text
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_ref text := nullif(btrim(coalesce(p_ref, '')), '');
  v_status text;
begin
  if not public.jaizek_is_admin() then
    raise exception 'not allowed' using errcode = 'P0001';
  end if;
  if p_payout is null then
    raise exception 'payout_required' using errcode = 'P0001';
  end if;
  if v_ref is null then
    raise exception 'payment_reference_required' using errcode = 'P0001';
  end if;

  select po.status into v_status
  from public.payouts po
  where po.id = p_payout
  for update;

  if not found then
    raise exception 'payout_not_found' using errcode = 'P0001';
  end if;
  if v_status = 'paid' then
    raise exception 'payout_already_paid' using errcode = 'P0001';
  end if;

  update public.payouts
     set status = 'paid',
         payment_reference = left(v_ref, 200),
         paid_at = now()
   where id = p_payout;
end;
$$;

revoke all on function public.admin_mark_paid(uuid, text) from public;
revoke all on function public.admin_mark_paid(uuid, text) from anon;
grant execute on function public.admin_mark_paid(uuid, text) to authenticated;

-- ============================================================================
-- افزودن حساب مدیر (یک بار انجام دهید)
-- ----------------------------------------------------------------------------
-- الف) در داشبورد Supabase → Authentication → Users → Add user → Create new user
--     یک کاربر با ایمیل و رمز بسازید و گزینه Auto Confirm را روشن کنید.
--     (اگر قبلاً کاربری با ایمیل و رمز ساخته‌اید، همان را استفاده کنید.)
-- ب) شناسه همان کاربر را پیدا کنید:
--
--     select id, email, created_at
--     from auth.users
--     where email = 'ADMIN_EMAIL@example.com';
--
-- ج) شناسه را در admin_users ثبت کنید:
--
--     insert into public.admin_users (user_id)
--     values ('USER_ID_HERE')
--     on conflict (user_id) do nothing;
--
-- نکته: حسابی که با شماره موبایل در اپ ثبت‌نام می‌کند (auth.users بدون ایمیل)
-- فقط وقتی ادمین می‌شود که user_id او هم در admin_users باشد؛ ولی ورود پنل با
-- ایمیل و رمز عبور است، پس همان کاربر ایمیلی را ادمین کنید.
-- ============================================================================

-- ============================================================================
-- جایزک — Migration: جست‌وجو و جزئیات کاربران برای پنل ادمین
--
-- پیش‌نیاز: فایل supabase/admin_panel.sql اجرا شده باشد (برای jaizek_is_admin
-- و admin_get_card). این فایل را در Supabase → SQL Editor اجرا کنید. اجرای
-- دوباره‌اش بی‌خطر است.
--
-- چه چیزی می‌سازد؟
--   1) RPC امن admin_search_users(p_query): جست‌وجو با نام کاربری، نام نمایشی
--      یا شماره موبایل (فقط ادمین). خروجی: فهرست کاربران با نام کاربری، نام
--      نمایشی، موبایل، وضعیت قوانین و خلاصهٔ مالی.
--   2) RPC امن admin_user_details(p_user): جزئیات کامل یک کاربر شامل پروفایل،
--      حساب کاربری، وضعیت پذیرش قوانین، خلاصهٔ مالی، همهٔ درخواست‌ها، همهٔ
--      برداشت‌ها (با شماره کارت) و مدارک آپلودشده.
--
-- هر دو تابع security definer هستند و فقط اگر کاربر فعلی در admin_users باشد
-- جواب می‌دهند. کاربر عادی و anon اجازهٔ اجرای آن‌ها را ندارند.
-- ============================================================================

-- 1) جست‌وجوی کاربران -------------------------------------------------------
create or replace function public.admin_search_users(p_query text default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_query text := lower(btrim(coalesce(p_query, '')));
  v_digits text := regexp_replace(coalesce(p_query, ''), '[^0-9]', '', 'g');
  v_result jsonb;
begin
  if not public.jaizek_is_admin() then
    raise exception 'not allowed' using errcode = 'P0001';
  end if;

  if length(v_digits) >= 3 and left(v_digits, 1) = '0' then
    v_digits := '98' || substr(v_digits, 2);
  end if;

  select coalesce(jsonb_agg(item), '[]'::jsonb)
  into v_result
  from (
    select jsonb_build_object(
      'user_id', u.id,
      'username', p.username,
      'display_name', coalesce(nullif(btrim(p.full_name), ''), 'کاربر'),
      'phone', u.phone,
      'terms_accepted', (p.terms_accepted_at is not null and coalesce(p.terms_version, 0) >= 1),
      'total_income', coalesce(inc.total_income, 0),
      'paid_total', coalesce(ps.paid_total, 0),
      'pending_total', coalesce(ps.pending_total, 0),
      'available_balance', greatest(
        coalesce(inc.total_income, 0) - coalesce(ps.paid_total, 0) - coalesce(ps.pending_total, 0),
        0
      )
    ) as item
    from auth.users u
    left join public.profiles p on p.id = u.id
    left join lateral (
      select coalesce(sum(c.user_reward), 0) as total_income
      from public.applications a
      join public.campaigns c on c.id = a.campaign_id
      where a.user_id = u.id
        and a.status in ('approved', 'ready_for_payment', 'paid')
    ) inc on true
    left join lateral (
      select
        coalesce(sum(po.amount) filter (where po.status = 'paid'), 0) as paid_total,
        coalesce(sum(po.amount) filter (where po.status in ('pending', 'processing')), 0) as pending_total
      from public.payouts po
      where po.user_id = u.id
    ) ps on true
    where v_query = ''
       or position(v_query in lower(coalesce(p.username, ''))) > 0
       or position(v_query in lower(coalesce(p.full_name, ''))) > 0
       or (
         length(v_digits) >= 3
         and position(v_digits in regexp_replace(coalesce(u.phone, ''), '[^0-9]', '', 'g')) > 0
       )
    order by u.created_at desc nulls last, u.id
    limit 100
  ) sub;

  return v_result;
end;
$$;

revoke all on function public.admin_search_users(text) from public;
revoke all on function public.admin_search_users(text) from anon;
grant execute on function public.admin_search_users(text) to authenticated;

-- 2) جزئیات کامل یک کاربر ----------------------------------------------------
create or replace function public.admin_user_details(p_user uuid)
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
  if p_user is null then
    raise exception 'user_required' using errcode = 'P0001';
  end if;

  select jsonb_build_object(
    'profile', coalesce(to_jsonb(p), '{}'::jsonb),
    'account', jsonb_build_object(
      'phone', u.phone,
      'email', u.email,
      'created_at', u.created_at,
      'phone_confirmed_at', u.phone_confirmed_at,
      'last_sign_in_at', u.last_sign_in_at
    ),
    'username', p.username,
    'display_name', coalesce(nullif(btrim(p.full_name), ''), 'کاربر'),
    'terms', jsonb_build_object(
      'accepted', (p.terms_accepted_at is not null and coalesce(p.terms_version, 0) >= 1),
      'version', p.terms_version,
      'accepted_at', p.terms_accepted_at
    ),
    'balance', jsonb_build_object(
      'total_income', coalesce(inc.total_income, 0),
      'paid_total', coalesce(ps.paid_total, 0),
      'pending_total', coalesce(ps.pending_total, 0),
      'available_balance', greatest(
        coalesce(inc.total_income, 0) - coalesce(ps.paid_total, 0) - coalesce(ps.pending_total, 0),
        0
      )
    ),
    'applications', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', a.id,
        'campaign_id', a.campaign_id,
        'status', a.status,
        'review_note', a.review_note,
        'created_at', a.created_at,
        'reviewed_at', a.reviewed_at,
        'service_name', s.name,
        'referral_code', c.referral_code,
        'reward', c.user_reward
      ) order by a.created_at desc)
      from public.applications a
      left join public.campaigns c on c.id = a.campaign_id
      left join public.services s on s.id = c.service_id
      where a.user_id = u.id
    ), '[]'::jsonb),
    'payouts', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', po.id,
        'amount', po.amount,
        'status', po.status,
        'card_last4', po.card_last4,
        'card_number', public.admin_get_card(po.id),
        'account_holder', po.account_holder,
        'payment_reference', po.payment_reference,
        'created_at', po.created_at,
        'paid_at', po.paid_at
      ) order by po.created_at desc)
      from public.payouts po
      where po.user_id = u.id
    ), '[]'::jsonb),
    'documents', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', d.id,
        'application_id', d.application_id,
        'storage_path', d.storage_path,
        'sha256', d.sha256,
        'created_at', d.created_at
      ) order by d.created_at desc)
      from public.documents d
      where d.user_id = u.id
    ), '[]'::jsonb)
  )
  into v_result
  from auth.users u
  left join public.profiles p on p.id = u.id
  left join lateral (
    select coalesce(sum(c.user_reward), 0) as total_income
    from public.applications a
    join public.campaigns c on c.id = a.campaign_id
    where a.user_id = u.id
      and a.status in ('approved', 'ready_for_payment', 'paid')
  ) inc on true
  left join lateral (
    select
      coalesce(sum(po.amount) filter (where po.status = 'paid'), 0) as paid_total,
      coalesce(sum(po.amount) filter (where po.status in ('pending', 'processing')), 0) as pending_total
    from public.payouts po
    where po.user_id = u.id
  ) ps on true
  where u.id = p_user;

  if v_result is null then
    raise exception 'user_not_found' using errcode = 'P0001';
  end if;

  return v_result;
end;
$$;

revoke all on function public.admin_user_details(uuid) from public;
revoke all on function public.admin_user_details(uuid) from anon;
grant execute on function public.admin_user_details(uuid) to authenticated;

-- 3) بررسی سریع بعد از اجرا (اختیاری) ----------------------------------------
-- select proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
-- where n.nspname = 'public' and proname in ('admin_search_users','admin_user_details');

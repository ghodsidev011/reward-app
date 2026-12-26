-- ============================================================================
-- جایزک — Migration: قفل ستون‌های پذیرش قوانین و سخت‌گیری نسخهٔ قوانین
--
-- این فایل را در Supabase → SQL Editor اجرا کنید. اجرای دوباره‌اش هم بی‌خطر
-- است (idempotent). اگر فایل migration_terms_payouts_campaigns.sql را قبلاً
-- اجرا کرده‌اید، فقط همین فایل کافی است.
--
-- چه چیزی درست می‌کند؟
--   1) accept_terms فقط نسخهٔ جاری قوانین (همین حالا ۲) را قبول می‌کند؛
--      قبلاً هر عدد بزرگ‌تر یا مساوی ۱ پذیرفته می‌شد.
--   2) تریگر jaizek_protect_terms_columns روی profiles جلوی تغییر مستقیم
--      terms_version و terms_accepted_at از API توسط کاربر را می‌گیرد.
--      فقط RPC accept_terms (با یک پرچم محلی تراکنش) و SQL Editor می‌توانند
--      این دو ستون را تغییر دهند.
--
-- نکته برای آینده: اگر kTermsVersion در اپ (lib/terms.dart) را زیاد کردید،
-- عدد ۱ داخل accept_terms را هم با یک migration به نسخهٔ جدید تغییر دهید.
-- ============================================================================

-- 0) پیش‌نیاز: ستون‌ها و زیرساخت ادمین (اگر قبلاً اجرا شده، تغییری نمی‌کند)
alter table public.profiles add column if not exists terms_version integer;
alter table public.profiles add column if not exists terms_accepted_at timestamptz;

-- 1) پذیرش قوانین: فقط نسخهٔ معتبر و ثبت زمان سمت سرور -------------------------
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
  if p_version is null or p_version <> 2 then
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

-- 2) محافظت از ستون‌های قوانین در برابر تغییر مستقیم از API -------------------
create or replace function public.jaizek_protect_terms_columns()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  -- SQL Editor / service role (بدون کاربر لاگین‌شده) آزاد است.
  if auth.uid() is null then
    return new;
  end if;
  -- فقط داخل accept_terms مجاز است.
  if current_setting('jaizek.terms_update', true) = 'on' then
    return new;
  end if;

  -- درج اولیهٔ پروفایل توسط کاربر: این دو ستون باید خالی بمانند تا
  -- پذیرش قوانین فقط از RPC ثبت شود.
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

revoke all on function public.jaizek_protect_terms_columns() from public;
revoke all on function public.jaizek_protect_terms_columns() from anon;

-- 3) بررسی سریع بعد از اجرا (اختیاری) ----------------------------------------
-- select tgname, tgrelid::regclass
-- from pg_trigger where tgname = 'jaizek_protect_terms_columns';
-- select proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
-- where n.nspname = 'public' and proname = 'accept_terms';

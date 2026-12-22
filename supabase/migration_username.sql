-- ============================================================================
-- جایزک — Migration: نام کاربری اختیاری و یکتا در پروفایل
--
-- این فایل را در Supabase → SQL Editor اجرا کنید. اجرای دوباره‌اش بی‌خطر است.
--
-- چه چیزی می‌سازد؟
--   1) ستون profiles.username (اختیاری) با ایندکس یکتا روی lower(username)
--      و CHECK قالب: ۳ تا ۳۰ کاراکتر از حروف انگلیسی کوچک، عدد و _
--   2) تریگر نرمال‌سازی نام کاربری (حروف کوچک و حذف فاصلهٔ اضافه)
--   3) RPC امن set_username(p_username) برای ذخیره/تغییر/پاک کردن نام کاربری
--      توسط خود کاربر؛ اگر تکراری باشد خطای username_taken می‌دهد و اگر
--      قالب درست نباشد خطای invalid_username.
--
-- نام نمایشی همان profiles.full_name است و از نام کاربری جداست. اگر خالی
-- باشد، اپ و پنل «کاربر» نشان می‌دهند.
-- ============================================================================

-- 1) ستون و یکتایی -----------------------------------------------------------
alter table public.profiles add column if not exists username text;

-- پاک‌سازی مقادیر قدیمی (اگر ستون از قبل داده داشته باشد)
update public.profiles
set username = nullif(lower(btrim(username)), '')
where username is not null
  and (btrim(username) = '' or username <> lower(btrim(username)));

update public.profiles
set username = null
where username is not null
  and username !~ '^[a-z0-9_]{3,30}$';

create unique index if not exists jaizek_profiles_username_unique
on public.profiles (lower(username))
where username is not null;

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'jaizek_profiles_username_format'
      and conrelid = 'public.profiles'::regclass
  ) then
    alter table public.profiles
      add constraint jaizek_profiles_username_format
      check (username is null or username ~ '^[a-z0-9_]{3,30}$');
  end if;
end $$;

-- 2) نرمال‌سازی نام کاربری ---------------------------------------------------
create or replace function public.jaizek_normalize_username()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if new.username is not null then
    new.username := lower(btrim(new.username));
    if new.username = '' then
      new.username := null;
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists jaizek_normalize_username on public.profiles;
create trigger jaizek_normalize_username
before insert or update on public.profiles
for each row execute function public.jaizek_normalize_username();

revoke all on function public.jaizek_normalize_username() from public;
revoke all on function public.jaizek_normalize_username() from anon;

-- 3) RPC ذخیرهٔ نام کاربری ---------------------------------------------------
create or replace function public.set_username(p_username text)
returns text
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_username text := lower(btrim(coalesce(p_username, '')));
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'not authenticated' using errcode = 'P0001';
  end if;

  -- خالی یعنی پاک کردن نام کاربری (اختیاری بودن آن).
  if v_username = '' then
    insert into public.profiles (id, username)
    values (v_uid, null)
    on conflict (id) do update set username = null;
    return null;
  end if;

  if v_username !~ '^[a-z0-9_]{3,30}$' then
    raise exception 'invalid_username' using errcode = 'P0001';
  end if;

  if exists (
    select 1
    from public.profiles p
    where lower(p.username) = v_username
      and p.id <> v_uid
  ) then
    raise exception 'username_taken' using errcode = 'P0001';
  end if;

  begin
    insert into public.profiles (id, username)
    values (v_uid, v_username)
    on conflict (id) do update set username = excluded.username;
  exception when unique_violation then
    raise exception 'username_taken' using errcode = 'P0001';
  end;

  return v_username;
end;
$$;

revoke all on function public.set_username(text) from public;
revoke all on function public.set_username(text) from anon;
grant execute on function public.set_username(text) to authenticated;

-- 4) بررسی سریع بعد از اجرا (اختیاری) ----------------------------------------
-- select indexname from pg_indexes
-- where schemaname = 'public' and indexname = 'jaizek_profiles_username_unique';
-- select proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
-- where n.nspname = 'public' and proname in ('set_username','jaizek_normalize_username');

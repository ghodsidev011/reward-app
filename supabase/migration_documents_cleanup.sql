-- =====================================================================
-- جایزک — سقف ۳ مدرک برای هر درخواست + پاک‌سازی خودکار مدارک بررسی‌شده
-- =====================================================================
-- این فایل را در Supabase → SQL Editor کامل اجرا کن. اجرای دوباره بی‌خطر است.
--
-- پیش‌نیازهای پاک‌سازی خودکار (فقط در داشبورد Supabase، نه در اپ):
--   1) Database → Extensions → افزونهٔ «pg_net» را فعال کن.
--      (برای صدا زدن Storage API لازم است؛ حذف مستقیم از storage.objects
--       فایل فیزیکی را پاک نمی‌کند و فایل یتیم می‌ماند.)
--   2) Integrations → Cron (یا Database → Extensions) → «pg_cron» را فعال کن.
--   3) کلید service_role را در Vault ذخیره کن (هرگز در اپ یا مخزن نگذار):
--        select vault.create_secret('SERVICE_ROLE_KEY_HERE', 'jaizek_service_role_key', 'Jaizek document cleanup');
--      اگر قبلاً ساخته شده:
--        select vault.update_secret((select id from vault.secrets where name = 'jaizek_service_role_key'), 'SERVICE_ROLE_KEY_HERE');
--      (کلید را از Project Settings → API → service_role بردار.)
--   4) اگر بعد از فعال کردن pg_cron این فایل را دوباره اجرا کنی، job روزانه
--      خودکار ساخته می‌شود. اگر pg_cron فعال نبود، در داشبورد:
--        Integrations → Cron → Create job
--        نام: jaizek_cleanup_reviewed_documents
--        زمان: 0 3 * * *  (هر روز ساعت ۳ بامداد)
--        SQL:  select public.jaizek_cleanup_reviewed_documents();
--
-- قاعدهٔ حذف: فقط درخواست‌هایی که وضعیت بررسی‌شده دارند
-- (approved / rejected / ready_for_payment / paid) و reviewed_at آن‌ها
-- حداقل ۴ روز گذشته است. همهٔ مدارک آن درخواست با هم (فایل باکت + ردیف
-- جدول documents) حذف می‌شوند. مدارک درخواست‌های بررسی‌نشده یا
-- نیازمند اصلاح هرگز حذف نمی‌شوند.
-- =====================================================================

-- ---------------------------------------------------------------------
-- ۱) اطمینان از وجود ستون reviewed_at (اگر از قبل هست، کاری نمی‌کند)
-- ---------------------------------------------------------------------
alter table public.applications
  add column if not exists reviewed_at timestamptz;

-- ---------------------------------------------------------------------
-- ۲) سقف حداکثر ۳ مدرک برای هر درخواست (اعمال سمت سرور)
-- ---------------------------------------------------------------------
create or replace function public.jaizek_limit_documents_per_application()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_count integer;
begin
  if new.application_id is null then
    return new;
  end if;

  -- قفل کوتاه برای جلوگیری از درج هم‌زمان بیش از ۳ ردیف
  perform pg_advisory_xact_lock(
    hashtext('jaizek_docs:' || new.application_id::text)::bigint
  );

  select count(*) into v_count
  from public.documents d
  where d.application_id = new.application_id;

  if v_count >= 3 then
    raise exception 'too_many_documents'
      using errcode = 'P0001',
            hint = 'Each application can have at most 3 documents.';
  end if;

  return new;
end;
$$;

drop trigger if exists jaizek_documents_limit on public.documents;
create trigger jaizek_documents_limit
  before insert on public.documents
  for each row
  execute function public.jaizek_limit_documents_per_application();

revoke all on function public.jaizek_limit_documents_per_application() from public;
revoke all on function public.jaizek_limit_documents_per_application() from anon;
revoke all on function public.jaizek_limit_documents_per_application() from authenticated;

-- ---------------------------------------------------------------------
-- ۳) تابع پاک‌سازی مدارک بررسی‌شده (فایل باکت + ردیف دیتابیس)
-- ---------------------------------------------------------------------
create or replace function public.jaizek_cleanup_reviewed_documents()
returns jsonb
language plpgsql
security definer
set search_path = public, net, vault, pg_temp
as $$
declare
  v_service_key text;
  v_base_url text;
  v_app record;
  v_doc record;
  v_apps integer := 0;
  v_docs integer := 0;
begin
  -- کلید service_role از Vault خوانده می‌شود؛ در کد اپ نیست.
  select ds.decrypted_secret
    into v_service_key
  from vault.decrypted_secrets ds
  where ds.name = 'jaizek_service_role_key'
  order by ds.created_at desc
  limit 1;

  if v_service_key is null or btrim(v_service_key) = '' then
    raise exception 'missing_service_role_key: secret "jaizek_service_role_key" is not set in Supabase Vault';
  end if;

  if not exists (
    select 1
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'net' and p.proname = 'http_delete'
  ) then
    raise exception 'pg_net_not_enabled: enable the pg_net extension in Supabase Dashboard -> Database -> Extensions';
  end if;

  -- آدرس پروژه؛ در صورت تمایل می‌توانی secret به نام jaizek_project_url در Vault بگذاری.
  select coalesce(
    (
      select ds.decrypted_secret
      from vault.decrypted_secrets ds
      where ds.name = 'jaizek_project_url'
      order by ds.created_at desc
      limit 1
    ),
    'https://yusqzyavmteuzrnqmbhl.supabase.co'
  )
  into v_base_url;
  v_base_url := rtrim(v_base_url, '/');

  for v_app in
    select a.id
    from public.applications a
    where a.status in ('approved', 'rejected', 'ready_for_payment', 'paid')
      and a.reviewed_at is not null
      and a.reviewed_at <= now() - interval '4 days'
      and exists (
        select 1 from public.documents d where d.application_id = a.id
      )
    order by a.reviewed_at asc
    for update skip locked
  loop
    v_apps := v_apps + 1;

    -- همهٔ عکس‌های یک درخواست با هم حذف می‌شوند.
    for v_doc in
      select d.id, d.storage_path
      from public.documents d
      where d.application_id = v_app.id
    loop
      if v_doc.storage_path is not null and btrim(v_doc.storage_path) <> '' then
        -- حذف فایل از طریق Storage API (نه حذف مستقیم از storage.objects)
        perform net.http_delete(
          url := v_base_url || '/storage/v1/object/user-documents/'
                 || ltrim(v_doc.storage_path, '/'),
          headers := jsonb_build_object(
            'Authorization', 'Bearer ' || v_service_key,
            'apikey', v_service_key
          )
        );
      end if;
      v_docs := v_docs + 1;
    end loop;

    delete from public.documents d where d.application_id = v_app.id;
  end loop;

  return jsonb_build_object(
    'applications_cleaned', v_apps,
    'documents_cleaned', v_docs,
    'ran_at', now()
  );
end;
$$;

-- فقط نقش‌های مدیریتی/کرون می‌توانند این تابع را اجرا کنند؛ کاربر اپ دسترسی ندارد.
revoke all on function public.jaizek_cleanup_reviewed_documents() from public;
revoke all on function public.jaizek_cleanup_reviewed_documents() from anon;
revoke all on function public.jaizek_cleanup_reviewed_documents() from authenticated;

-- ---------------------------------------------------------------------
-- ۴) زمان‌بندی روزانه با pg_cron (اگر pg_cron فعال باشد)
-- ---------------------------------------------------------------------
do $$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    if exists (
      select 1 from cron.job where jobname = 'jaizek_cleanup_reviewed_documents'
    ) then
      perform cron.unschedule('jaizek_cleanup_reviewed_documents');
    end if;

    perform cron.schedule(
      'jaizek_cleanup_reviewed_documents',
      '0 3 * * *',
      $$select public.jaizek_cleanup_reviewed_documents();$$
    );
    raise notice 'pg_cron job jaizek_cleanup_reviewed_documents scheduled daily at 03:00 UTC.';
  else
    raise notice 'pg_cron is NOT enabled. Enable it in Dashboard -> Integrations -> Cron (or Database -> Extensions), then rerun this file or create the cron job from the Dashboard with SQL: select public.jaizek_cleanup_reviewed_documents();';
  end if;
end;
$$;

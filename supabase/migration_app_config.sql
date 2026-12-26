-- =====================================================================
-- جایزک — تنظیمات لحظه‌ای سرور: قفل موقت اپ و آپدیت اجباری نسخه‌های قدیمی
-- =====================================================================
-- این فایل را در Supabase → SQL Editor کامل اجرا کن. اجرای دوباره بی‌خطر است.
-- بعد از اجرا، فقط با UPDATE همین یک ردیف (id = 1) از داشبورد Supabase
-- می‌توانی اپ را بدون انتشار نسخه جدید قفل کنی یا نسخه‌های قدیمی را مجبور
-- به آپدیت کنی.
--
-- نمونه‌ها:
--   قفل کردن اپ با پیام دلخواه:
--     update public.app_config
--     set locked = true,
--         lock_message = 'اپ برای تعمیرات موقتاً قفل است. لطفاً بعداً سر بزن.'
--     where id = 1;
--
--   باز کردن اپ:
--     update public.app_config set locked = false where id = 1;
--
--   آپدیت اجباری نسخه‌های قدیمی‌تر از 1.1.6:
--     update public.app_config
--     set min_version = '1.1.6',
--         update_message = 'برای ادامه، نسخهٔ جدید جایزک را نصب کن.',
--         download_url = 'https://github.com/ghodsidev011/reward-app/releases/download/v1.1.6/app-release.apk'
--     where id = 1;
--
--   خاموش کردن آپدیت اجباری (min_version خالی):
--     update public.app_config set min_version = '' where id = 1;
-- =====================================================================

create table if not exists public.app_config (
  id integer primary key default 1 check (id = 1),
  locked boolean not null default false,
  lock_message text not null default '',
  min_version text not null default '',
  update_message text not null default '',
  download_url text not null default '',
  updated_at timestamptz not null default now()
);

-- همیشه دقیقاً یک ردیف با شناسهٔ 1 وجود دارد.
insert into public.app_config (id) values (1)
on conflict (id) do nothing;

-- زمان به‌روزرسانی خودکار
create or replace function public.jaizek_touch_app_config()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists jaizek_app_config_touch on public.app_config;
create trigger jaizek_app_config_touch
  before update on public.app_config
  for each row
  execute function public.jaizek_touch_app_config();

revoke all on function public.jaizek_touch_app_config() from public;
revoke all on function public.jaizek_touch_app_config() from anon;
revoke all on function public.jaizek_touch_app_config() from authenticated;

-- RLS: کاربران اپ (بدون ورود و با ورود) فقط می‌توانند بخوانند؛
-- هیچ کاربری از طریق اپ نمی‌تواند این ردیف را تغییر دهد. تغییر فقط از
-- داشبورد Supabase / SQL Editor یا کلید service_role ممکن است.
alter table public.app_config enable row level security;

drop policy if exists "app_config_read_all" on public.app_config;
create policy "app_config_read_all"
  on public.app_config
  for select
  to anon, authenticated
  using (true);

revoke all on public.app_config from public;
revoke all on public.app_config from anon;
revoke all on public.app_config from authenticated;

grant select on public.app_config to anon;
grant select on public.app_config to authenticated;
grant select, insert, update, delete on public.app_config to service_role;

-- بررسی:
-- select * from public.app_config;

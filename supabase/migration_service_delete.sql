-- حذف امن سرویس/کمپین توسط ادمین
-- سرویس یا کمپینی که درخواست کاربران به آن وابسته است حذف فیزیکی نمی‌شود؛
-- به‌جای آن از فهرست اپ و پنل مخفی (بایگانی) می‌شود تا درخواست‌ها، مدارک و
-- سوابق مالی کاربران دست‌نخورده بمانند.
-- اجرای دوبارهٔ این فایل بی‌خطر است.

alter table public.services add column if not exists deleted_at timestamptz;
alter table public.campaigns add column if not exists deleted_at timestamptz;

create or replace function public.admin_delete_service(p_service_id uuid)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $$
declare
  v_campaigns integer := 0;
begin
  if not public.jaizek_is_admin() then
    raise exception 'not_admin' using errcode = 'P0001';
  end if;

  if not exists (select 1 from public.services where id = p_service_id) then
    raise exception 'service_not_found' using errcode = 'P0001';
  end if;

  update public.services
     set is_active = false,
         deleted_at = coalesce(deleted_at, now())
   where id = p_service_id;

  update public.campaigns
     set is_active = false,
         deleted_at = coalesce(deleted_at, now())
   where service_id = p_service_id;

  get diagnostics v_campaigns = row_count;

  return jsonb_build_object('ok', true, 'hidden_campaigns', v_campaigns);
end;
$$;

revoke all on function public.admin_delete_service(uuid) from public;
revoke all on function public.admin_delete_service(uuid) from anon;
grant execute on function public.admin_delete_service(uuid) to authenticated;

create or replace function public.admin_delete_campaign(p_campaign_id uuid)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $$
begin
  if not public.jaizek_is_admin() then
    raise exception 'not_admin' using errcode = 'P0001';
  end if;

  if not exists (select 1 from public.campaigns where id = p_campaign_id) then
    raise exception 'campaign_not_found' using errcode = 'P0001';
  end if;

  update public.campaigns
     set is_active = false,
         deleted_at = coalesce(deleted_at, now())
   where id = p_campaign_id;

  return jsonb_build_object('ok', true);
end;
$$;

revoke all on function public.admin_delete_campaign(uuid) from public;
revoke all on function public.admin_delete_campaign(uuid) from anon;
grant execute on function public.admin_delete_campaign(uuid) to authenticated;

-- اگر نسخهٔ قدیمی پنل مستقیماً DELETE بزند، به‌جای خطای کلید خارجی، ردیف بایگانی می‌شود.
create or replace function public.jaizek_soft_delete_service_row()
returns trigger
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $$
begin
  update public.services set is_active = false, deleted_at = coalesce(deleted_at, now()) where id = old.id;
  update public.campaigns set is_active = false, deleted_at = coalesce(deleted_at, now()) where service_id = old.id;
  return null;
end;
$$;

drop trigger if exists jaizek_soft_delete_service on public.services;
create trigger jaizek_soft_delete_service
before delete on public.services for each row execute function public.jaizek_soft_delete_service_row();

create or replace function public.jaizek_soft_delete_campaign_row()
returns trigger
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $$
begin
  update public.campaigns set is_active = false, deleted_at = coalesce(deleted_at, now()) where id = old.id;
  return null;
end;
$$;

drop trigger if exists jaizek_soft_delete_campaign on public.campaigns;
create trigger jaizek_soft_delete_campaign
before delete on public.campaigns for each row execute function public.jaizek_soft_delete_campaign_row();

-- سیاست‌های SELECT: موارد بایگانی‌شده حتی برای ادمین در فهرست‌های عادی دیده نمی‌شوند.
drop policy if exists "services_select" on public.services;
create policy "services_select"
on public.services for select to authenticated
using (deleted_at is null and (is_active or is_admin()));

drop policy if exists "campaigns_select" on public.campaigns;
create policy "campaigns_select"
on public.campaigns for select to authenticated
using (deleted_at is null and (is_active or is_admin()));

drop policy if exists "jaizek_hide_deleted_services" on public.services;
create policy "jaizek_hide_deleted_services"
on public.services as restrictive for select to authenticated
using (deleted_at is null);

drop policy if exists "jaizek_hide_deleted_campaigns" on public.campaigns;
create policy "jaizek_hide_deleted_campaigns"
on public.campaigns as restrictive for select to authenticated
using (deleted_at is null);
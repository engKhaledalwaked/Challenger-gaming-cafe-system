create or replace function public.ensure_app_settings_row()
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  v_id text;
begin
  select id
    into v_id
  from public.app_settings
  limit 1;

  if v_id is null then
    v_id := 'settings-' || replace(replace(clock_timestamp()::text, ' ', '-'), ':', '-');

    insert into public.app_settings (
      id,
      ps4_hourly_price,
      ps5_hourly_price,
      zero_cash,
      admin_password_hash
    )
    values (
      v_id,
      1.5,
      2.0,
      0,
      'b15a5c6797a1394b8f3765ce8e5e7be36ae42169b77b3eea582f866cdc8361c7'
    );
  end if;

  return v_id;
end;
$$;

grant execute on function public.ensure_app_settings_row() to anon, authenticated;

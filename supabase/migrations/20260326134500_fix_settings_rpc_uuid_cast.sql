create or replace function public.ensure_app_settings_row()
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  v_id uuid;
begin
  select id
    into v_id
  from public.app_settings
  limit 1;

  if v_id is null then
    insert into public.app_settings (
      ps4_hourly_price,
      ps5_hourly_price,
      zero_cash,
      admin_password_hash
    )
    values (
      1.5,
      2.0,
      0,
      'b15a5c6797a1394b8f3765ce8e5e7be36ae42169b77b3eea582f866cdc8361c7'
    )
    returning id into v_id;
  end if;

  return v_id::text;
end;
$$;

grant execute on function public.ensure_app_settings_row() to anon, authenticated;

create or replace function public.get_app_settings_json()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row jsonb;
begin
  perform public.ensure_app_settings_row();

  select to_jsonb(t)
    into v_row
  from (
    select id, ps4_hourly_price, ps5_hourly_price, zero_cash
    from public.app_settings
    limit 1
  ) t;

  return coalesce(v_row, '{}'::jsonb);
end;
$$;

grant execute on function public.get_app_settings_json() to anon, authenticated;

create or replace function public.set_hourly_prices_json(p_ps4 numeric, p_ps5 numeric)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_id uuid;
  v_row jsonb;
begin
  v_id := public.ensure_app_settings_row()::uuid;

  update public.app_settings
  set
    ps4_hourly_price = p_ps4,
    ps5_hourly_price = p_ps5
  where id = v_id;

  select to_jsonb(t)
    into v_row
  from (
    select id, ps4_hourly_price, ps5_hourly_price, zero_cash
    from public.app_settings
    where id = v_id
    limit 1
  ) t;

  return coalesce(v_row, '{}'::jsonb);
end;
$$;

grant execute on function public.set_hourly_prices_json(numeric, numeric) to anon, authenticated;

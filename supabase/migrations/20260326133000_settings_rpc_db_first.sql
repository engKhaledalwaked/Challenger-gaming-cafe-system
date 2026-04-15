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
  v_id text;
  v_row jsonb;
begin
  perform public.ensure_app_settings_row();

  select id
    into v_id
  from public.app_settings
  limit 1;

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

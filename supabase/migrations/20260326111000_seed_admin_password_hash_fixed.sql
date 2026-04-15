insert into app_settings (ps4_hourly_price, ps5_hourly_price, zero_cash)
select 1.50, 2.00, 0
where not exists (select 1 from app_settings);

update app_settings
set admin_password_hash = 'b15a5c6797a1394b8f3765ce8e5e7be36ae42169b77b3eea582f866cdc8361c7',
    updated_at = now();

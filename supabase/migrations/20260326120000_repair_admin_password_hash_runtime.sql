alter table if exists app_settings
  add column if not exists admin_password_hash text;

insert into app_settings (ps4_hourly_price, ps5_hourly_price, zero_cash, admin_password_hash)
select 1.0, 1.0, 0.0, 'b15a5c6797a1394b8f3765ce8e5e7be36ae42169b77b3eea582f866cdc8361c7'
where not exists (select 1 from app_settings);

update app_settings
set admin_password_hash = 'b15a5c6797a1394b8f3765ce8e5e7be36ae42169b77b3eea582f866cdc8361c7'
where admin_password_hash is null or btrim(admin_password_hash) = '';

alter table if exists app_settings
  alter column admin_password_hash set default 'b15a5c6797a1394b8f3765ce8e5e7be36ae42169b77b3eea582f866cdc8361c7';

alter table if exists app_settings
  alter column admin_password_hash set not null;

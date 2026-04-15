alter table if exists app_settings
  add column if not exists admin_password_hash text;

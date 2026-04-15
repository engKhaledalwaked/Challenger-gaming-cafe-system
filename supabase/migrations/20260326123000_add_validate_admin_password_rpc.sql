create or replace function public.validate_admin_password_hash(input_hash text)
returns boolean
language sql
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.app_settings
    where admin_password_hash is not null
      and btrim(admin_password_hash) <> ''
      and admin_password_hash = input_hash
  );
$$;

grant execute on function public.validate_admin_password_hash(text) to anon, authenticated;

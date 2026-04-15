-- Allow the mobile app (anon key) to read/write Challenger tables.
-- This project is a trusted internal app, so RLS is disabled for simplicity.

alter table if exists app_settings disable row level security;
alter table if exists devices disable row level security;
alter table if exists bookings disable row level security;
alter table if exists products disable row level security;
alter table if exists cart_lines disable row level security;
alter table if exists invoices disable row level security;
alter table if exists expenses disable row level security;
alter table if exists withdrawals disable row level security;
alter table if exists report_snapshots disable row level security;

grant usage on schema public to anon, authenticated;

grant select, insert, update, delete on table app_settings to anon, authenticated;
grant select, insert, update, delete on table devices to anon, authenticated;
grant select, insert, update, delete on table bookings to anon, authenticated;
grant select, insert, update, delete on table products to anon, authenticated;
grant select, insert, update, delete on table cart_lines to anon, authenticated;
grant select, insert, update, delete on table invoices to anon, authenticated;
grant select, insert, update, delete on table expenses to anon, authenticated;
grant select, insert, update, delete on table withdrawals to anon, authenticated;
grant select, insert, update, delete on table report_snapshots to anon, authenticated;

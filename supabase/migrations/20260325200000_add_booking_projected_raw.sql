alter table if exists bookings
  add column if not exists projected_jod_raw numeric(10,2);

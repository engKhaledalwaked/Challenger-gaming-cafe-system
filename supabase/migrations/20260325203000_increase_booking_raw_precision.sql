alter table if exists bookings
  alter column accrued_jod type numeric(10,4),
  alter column projected_jod_raw type numeric(10,4);

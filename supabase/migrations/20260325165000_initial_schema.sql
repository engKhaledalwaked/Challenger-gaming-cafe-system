create extension if not exists pgcrypto;

create type console_type as enum ('ps4', 'ps5');
create type booking_mode as enum ('timed', 'open');
create type invoice_type as enum ('booking', 'cashier');

create table if not exists app_settings (
  id uuid primary key default gen_random_uuid(),
  ps4_hourly_price numeric(10,2) not null default 1.50,
  ps5_hourly_price numeric(10,2) not null default 2.00,
  zero_cash numeric(10,2) not null default 0,
  updated_at timestamptz not null default now()
);

create table if not exists devices (
  id uuid primary key default gen_random_uuid(),
  sort_no int not null,
  name text not null,
  type console_type not null,
  is_active bool not null default true,
  unique(sort_no)
);

create table if not exists bookings (
  id uuid primary key default gen_random_uuid(),
  device_id uuid not null references devices(id) on delete cascade,
  mode booking_mode not null,
  controllers_count int not null check (controllers_count between 1 and 4),
  started_at timestamptz not null,
  planned_end_at timestamptz,
  is_paused bool not null default false,
  accrued_jod numeric(10,2) not null default 0,
  last_rate_settle_at timestamptz not null,
  status text not null default 'active',
  created_at timestamptz not null default now()
);

create unique index if not exists ux_active_booking_per_device
  on bookings(device_id)
  where status = 'active';

create table if not exists products (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  price_jod numeric(10,2) not null,
  initial_qty int not null,
  current_qty int not null,
  updated_at timestamptz not null default now()
);

create table if not exists invoices (
  id uuid primary key default gen_random_uuid(),
  invoice_no int not null,
  type invoice_type not null,
  title text not null,
  details text not null,
  total_jod numeric(10,2) not null,
  is_deleted bool not null default false,
  created_at timestamptz not null default now(),
  deleted_at timestamptz
);

create unique index if not exists ux_invoice_type_no on invoices(type, invoice_no);

create table if not exists expenses (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  amount_jod numeric(10,2) not null,
  created_at timestamptz not null default now()
);

create table if not exists withdrawals (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  amount_jod numeric(10,2) not null,
  created_at timestamptz not null default now()
);

create or replace function prevent_more_than_two_withdrawals()
returns trigger
language plpgsql
as $$
begin
  if (select count(*) from withdrawals) >= 2 then
    raise exception 'Only two withdrawals are allowed';
  end if;
  return new;
end;
$$;

drop trigger if exists trg_two_withdrawals on withdrawals;
create trigger trg_two_withdrawals
before insert on withdrawals
for each row
execute function prevent_more_than_two_withdrawals();

do $$
begin
  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime' and tablename = 'devices'
  ) then
    alter publication supabase_realtime add table devices;
  end if;

  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime' and tablename = 'bookings'
  ) then
    alter publication supabase_realtime add table bookings;
  end if;

  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime' and tablename = 'products'
  ) then
    alter publication supabase_realtime add table products;
  end if;

  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime' and tablename = 'invoices'
  ) then
    alter publication supabase_realtime add table invoices;
  end if;

  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime' and tablename = 'app_settings'
  ) then
    alter publication supabase_realtime add table app_settings;
  end if;
end
$$;

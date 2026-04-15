-- Challenger initial schema
-- Apply in Supabase SQL editor.

create extension if not exists pgcrypto;

create type console_type as enum ('ps4', 'ps5');
create type booking_mode as enum ('timed', 'open');
create type invoice_type as enum ('booking', 'cashier');

create table if not exists app_settings (
  id uuid primary key default gen_random_uuid(),
  ps4_hourly_price numeric(10,2) not null default 1.50,
  ps5_hourly_price numeric(10,2) not null default 2.00,
  zero_cash numeric(10,2) not null default 0,
  admin_password_hash text not null default 'b15a5c6797a1394b8f3765ce8e5e7be36ae42169b77b3eea582f866cdc8361c7',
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
  accrued_jod numeric(10,4) not null default 0,
  projected_jod_raw numeric(10,4),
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

create table if not exists cart_lines (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references products(id) on delete cascade,
  quantity int not null check (quantity > 0),
  updated_at timestamptz not null default now(),
  unique(product_id)
);

create sequence if not exists booking_invoice_seq start 1;
create sequence if not exists cashier_invoice_seq start 1;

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

create table if not exists report_snapshots (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  saved_at timestamptz not null default now(),
  payload jsonb not null default '{}'::jsonb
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

alter publication supabase_realtime add table devices;
alter publication supabase_realtime add table bookings;
alter publication supabase_realtime add table products;
alter publication supabase_realtime add table cart_lines;
alter publication supabase_realtime add table invoices;
alter publication supabase_realtime add table expenses;
alter publication supabase_realtime add table withdrawals;
alter publication supabase_realtime add table app_settings;
alter publication supabase_realtime add table report_snapshots;

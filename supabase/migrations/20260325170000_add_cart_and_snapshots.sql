create table if not exists cart_lines (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references products(id) on delete cascade,
  quantity int not null check (quantity > 0),
  updated_at timestamptz not null default now(),
  unique(product_id)
);

create table if not exists report_snapshots (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  saved_at timestamptz not null default now(),
  payload jsonb not null default '{}'::jsonb
);

do $$
begin
  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime' and tablename = 'cart_lines'
  ) then
    alter publication supabase_realtime add table cart_lines;
  end if;

  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime' and tablename = 'report_snapshots'
  ) then
    alter publication supabase_realtime add table report_snapshots;
  end if;
end
$$;

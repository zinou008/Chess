create table public.wallets (
  user_id uuid primary key references auth.users on delete cascade,
  daily_credits int not null default 100 check (daily_credits >= 0),
  paid_credits int not null default 0 check (paid_credits >= 0),
  daily_date date not null default current_date
);
create table public.credit_transactions (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users on delete cascade,
  amount int not null,
  kind text not null check (kind in ('fast','pro','ad','purchase')),
  external_id text not null unique,
  created_at timestamptz not null default now()
);
alter table public.wallets enable row level security;
alter table public.credit_transactions enable row level security;
create policy own on public.wallets for select to authenticated using ((select auth.uid()) = user_id);
create policy own on public.credit_transactions for select to authenticated using ((select auth.uid()) = user_id);
create index credit_transactions_user_idx on public.credit_transactions (user_id, kind, created_at);
revoke all on public.wallets, public.credit_transactions from anon, authenticated;
grant select on public.wallets, public.credit_transactions to authenticated;
grant all on public.wallets, public.credit_transactions to service_role;


create function public.lock_wallet(p_user uuid) returns public.wallets
language plpgsql security definer set search_path = '' as $$
declare w public.wallets;
begin
  insert into public.wallets (user_id) values (p_user) on conflict do nothing;
  select * into w from public.wallets where user_id = p_user for update;
  if w.daily_date < current_date then
    update public.wallets set daily_credits = greatest(daily_credits, 100), daily_date = current_date
      where user_id = p_user returning * into w;
  end if;
  return w;
end $$;

create function public.spend_credits(p_kind text, p_request_id text) returns public.wallets
language plpgsql security definer set search_path = '' as $$
declare
  w public.wallets;
  uid uuid := auth.uid();
  cost int := case p_kind when 'fast' then 10 when 'pro' then 50 end;
  key text := 'spend:' || auth.uid() || ':' || p_request_id;
begin
  if uid is null or cost is null or key is null then raise exception 'invalid request'; end if;
  w := public.lock_wallet(uid);
  if exists (select 1 from public.credit_transactions where external_id = key) then return w; end if;
  if w.daily_credits + w.paid_credits < cost then raise exception 'insufficient credits'; end if;
  update public.wallets set
    daily_credits = daily_credits - least(daily_credits, cost),
    paid_credits = paid_credits - (cost - least(daily_credits, cost))
    where user_id = uid returning * into w;
  insert into public.credit_transactions (user_id, amount, kind, external_id)
    values (uid, -cost, p_kind, key);
  return w;
end $$;


create function public.grant_credits(p_user uuid, p_kind text, p_external_id text, p_amount int default null)
returns public.wallets
language plpgsql security definer set search_path = '' as $$
declare
  w public.wallets;
  key text := p_kind || ':' || p_external_id;
  n int := case when p_kind = 'ad' then 30 else p_amount end;
begin
  if p_kind is null or p_kind not in ('ad','purchase') or key is null or n is null or n <= 0 then
    raise exception 'invalid request';
  end if;
  w := public.lock_wallet(p_user);
  if exists (select 1 from public.credit_transactions where external_id = key) then return w; end if;
  if p_kind = 'ad' and (select count(*) from public.credit_transactions
      where user_id = p_user and kind = 'ad' and created_at >= current_date) >= 5 then
    raise exception 'ad limit reached';
  end if;
  update public.wallets set
    daily_credits = daily_credits + case when p_kind = 'ad' then n else 0 end,
    paid_credits = paid_credits + case when p_kind = 'purchase' then n else 0 end
    where user_id = p_user returning * into w;
  insert into public.credit_transactions (user_id, amount, kind, external_id)
    values (p_user, n, p_kind, key);
  return w;
end $$;

revoke execute on function public.lock_wallet, public.spend_credits, public.grant_credits
  from public, anon, authenticated;
grant execute on function public.spend_credits to authenticated;
grant execute on function public.grant_credits to service_role;

-- Current balance: creates the wallet and applies the daily refill.
create function public.get_wallet() returns public.wallets
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  return public.lock_wallet(auth.uid());
end $$;
revoke execute on function public.get_wallet() from public, anon;
grant execute on function public.get_wallet() to authenticated;

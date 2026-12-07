-- Run in Supabase SQL Editor. Review before production deployment.
create extension if not exists pgcrypto;
create table if not exists public.profiles (
 id uuid primary key references auth.users(id) on delete cascade,
 display_name text not null default 'Friend',
 bio text not null default '',
 avatar_url text,
 token_balance integer not null default 0 check(token_balance >= 0),
 created_at timestamptz not null default now()
);
create table if not exists public.messages (
 id uuid primary key default gen_random_uuid(),
 sender_id uuid not null references public.profiles(id) on delete cascade,
 receiver_id uuid not null references public.profiles(id) on delete cascade,
 body text not null check(char_length(body) between 1 and 2000),
 created_at timestamptz not null default now()
);
create table if not exists public.payment_orders (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references public.profiles(id) on delete cascade,
 razorpay_order_id text unique not null,
 razorpay_payment_id text,
 amount_paise integer not null check(amount_paise > 0),
 tokens integer not null check(tokens > 0),
 status text not null default 'created',
 created_at timestamptz not null default now()
);
create table if not exists public.token_ledger (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references public.profiles(id) on delete cascade,
 order_id uuid references public.payment_orders(id),
 delta integer not null,
 reason text not null,
 created_at timestamptz not null default now()
);
create unique index if not exists token_ledger_one_purchase_per_order on public.token_ledger(order_id) where order_id is not null and reason='purchase';
create or replace function public.new_profile() returns trigger language plpgsql security definer set search_path=public as $$
begin
 insert into public.profiles(id,display_name) values(new.id,coalesce(new.raw_user_meta_data->>'display_name','Friend')) on conflict do nothing;
 return new;
end; $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users for each row execute procedure public.new_profile();
create or replace function public.credit_tokens(p_user_id uuid,p_tokens integer,p_order_id uuid) returns integer
language plpgsql security definer set search_path=public as $$
declare new_balance integer;
begin
 if p_tokens <= 0 then raise exception 'Invalid token amount'; end if;
 -- A unique ledger index makes concurrent retries safe.
 insert into public.token_ledger(user_id,order_id,delta,reason)
 values(p_user_id,p_order_id,p_tokens,'purchase')
 on conflict (order_id) where order_id is not null and reason='purchase' do nothing;
 if not found then
   select token_balance into new_balance from public.profiles where id=p_user_id;
   return new_balance;
 end if;
 update public.profiles set token_balance=token_balance+p_tokens where id=p_user_id returning token_balance into new_balance;
 if new_balance is null then raise exception 'Profile not found'; end if;
 return new_balance;
end; $$;
revoke all on function public.credit_tokens(uuid,integer,uuid) from public,anon,authenticated;
grant execute on function public.credit_tokens(uuid,integer,uuid) to service_role;
alter table public.profiles enable row level security;
alter table public.messages enable row level security;
alter table public.payment_orders enable row level security;
alter table public.token_ledger enable row level security;
create policy "profiles visible to signed in users" on public.profiles for select to authenticated using (true);
create policy "users update own profile" on public.profiles for update to authenticated using (auth.uid()=id) with check (auth.uid()=id);
create policy "participants read messages" on public.messages for select to authenticated using (auth.uid()=sender_id or auth.uid()=receiver_id);
create policy "sender inserts own message" on public.messages for insert to authenticated with check (auth.uid()=sender_id and sender_id<>receiver_id);
-- No client-side policies for payments or ledger: service role only.


-- VIDEO CALL BILLING: text messages remain free; caller pays 5 tokens per
-- started minute. The browser never supplies a price, duration or balance.
create table if not exists public.video_calls (
 id uuid primary key default gen_random_uuid(),
 caller_id uuid not null references public.profiles(id) on delete cascade,
 callee_id uuid not null references public.profiles(id) on delete cascade,
 room_name text unique not null,
 status text not null default 'ringing'
   check(status in ('ringing','active','ended','insufficient_tokens','declined')),
 started_at timestamptz,
 last_heartbeat_at timestamptz,
 ended_at timestamptz,
 billed_minutes integer not null default 0 check(billed_minutes >= 0),
 end_reason text,
 created_at timestamptz not null default now(),
 check(caller_id <> callee_id)
);
alter table public.token_ledger
 add column if not exists call_id uuid references public.video_calls(id),
 add column if not exists billing_minute integer;
create unique index if not exists token_ledger_one_video_charge_per_minute
 on public.token_ledger(call_id,billing_minute)
 where call_id is not null and billing_minute is not null;
alter table public.video_calls enable row level security;
create policy "call participants can view their calls" on public.video_calls
 for select to authenticated using (auth.uid()=caller_id or auth.uid()=callee_id);
-- No direct client writes to video_calls or token_ledger.

create or replace function public.bill_video_call(p_call_id uuid,p_user_id uuid)
returns jsonb language plpgsql security definer set search_path=public as $$
declare c public.video_calls%rowtype;
        target_minutes integer;
        next_minute integer;
        new_balance integer;
begin
 select * into c from public.video_calls where id=p_call_id for update;
 if not found then raise exception 'Call not found'; end if;
 if c.caller_id <> p_user_id then raise exception 'Only the caller pays'; end if;
 if c.status <> 'active' then
   return jsonb_build_object('status',c.status,'billed_minutes',c.billed_minutes);
 end if;
 -- If the client disappears, stop billing after a short heartbeat timeout.
 if c.last_heartbeat_at is not null and now()-c.last_heartbeat_at > interval '60 seconds' then
   update public.video_calls set status='ended',ended_at=now(),end_reason='heartbeat_timeout' where id=p_call_id;
   select token_balance into new_balance from public.profiles where id=p_user_id;
   return jsonb_build_object('status','ended','reason','heartbeat_timeout','balance',new_balance,'billed_minutes',c.billed_minutes);
 end if;
 -- First started minute is charged on acceptance. At 60 seconds, minute 2 is due.
 target_minutes := floor(extract(epoch from (now()-c.started_at))/60)::integer + 1;
 target_minutes := greatest(1,target_minutes);
 for next_minute in (c.billed_minutes+1)..target_minutes loop
   new_balance := null;
   update public.profiles
      set token_balance=token_balance-5
    where id=p_user_id and token_balance >= 5
    returning token_balance into new_balance;
   if new_balance is null then
     update public.video_calls set status='insufficient_tokens',ended_at=now(),end_reason='insufficient_tokens'
       where id=p_call_id;
     select token_balance into new_balance from public.profiles where id=p_user_id;
     return jsonb_build_object('status','insufficient_tokens','balance',new_balance,'billed_minutes',c.billed_minutes);
   end if;
   insert into public.token_ledger(user_id,call_id,billing_minute,delta,reason)
     values(p_user_id,p_call_id,next_minute,-5,'video_call_minute');
 end loop;
 update public.video_calls
    set billed_minutes=greatest(billed_minutes,target_minutes),last_heartbeat_at=now()
  where id=p_call_id;
 select token_balance into new_balance from public.profiles where id=p_user_id;
 return jsonb_build_object('status','active','balance',new_balance,'billed_minutes',greatest(c.billed_minutes,target_minutes));
end; $$;

create or replace function public.accept_video_call(p_call_id uuid,p_user_id uuid)
returns jsonb language plpgsql security definer set search_path=public as $$
declare c public.video_calls%rowtype; result jsonb;
begin
 select * into c from public.video_calls where id=p_call_id for update;
 if not found then raise exception 'Call not found'; end if;
 if c.callee_id <> p_user_id then raise exception 'Only the invited participant can accept'; end if;
 if c.status <> 'ringing' then raise exception 'Call is not waiting for acceptance'; end if;
 update public.video_calls set status='active',started_at=now(),last_heartbeat_at=now() where id=p_call_id;
 result := public.bill_video_call(p_call_id,c.caller_id);
 return result;
end; $$;

create or replace function public.end_video_call(p_call_id uuid,p_user_id uuid)
returns jsonb language plpgsql security definer set search_path=public as $$
declare c public.video_calls%rowtype; new_balance integer;
begin
 select * into c from public.video_calls where id=p_call_id for update;
 if not found then raise exception 'Call not found'; end if;
 if p_user_id not in (c.caller_id,c.callee_id) then raise exception 'Not a call participant'; end if;
 if c.status in ('ringing','active') then
   update public.video_calls set status='ended',ended_at=now(),end_reason='participant_ended' where id=p_call_id;
 end if;
 select token_balance into new_balance from public.profiles where id=c.caller_id;
 return jsonb_build_object('status','ended','caller_balance',new_balance);
end; $$;

revoke all on function public.bill_video_call(uuid,uuid) from public,anon,authenticated;
revoke all on function public.accept_video_call(uuid,uuid) from public,anon,authenticated;
revoke all on function public.end_video_call(uuid,uuid) from public,anon,authenticated;
grant execute on function public.bill_video_call(uuid,uuid) to service_role;
grant execute on function public.accept_video_call(uuid,uuid) to service_role;
grant execute on function public.end_video_call(uuid,uuid) to service_role;

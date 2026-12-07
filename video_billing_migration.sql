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
do $$ begin
 if not exists (select 1 from pg_policies where schemaname='public' and tablename='video_calls' and policyname='call participants can view their calls') then
  create policy "call participants can view their calls" on public.video_calls
   for select to authenticated using (auth.uid()=caller_id or auth.uid()=callee_id);
 end if;
end $$;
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

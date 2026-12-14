create role anon;create role authenticated;create role service_role;
create schema auth;create schema bowen_private;
create function auth.uid() returns uuid language sql stable as
$$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
grant usage on schema auth,bowen_private to authenticated,anon,service_role;
create table auth.users(id uuid primary key,email_confirmed_at timestamptz);
create table profiles(id uuid primary key,username text);
create table bowen_private.credit_accounts(user_id uuid primary key,balance bigint,
 tool_fraction_quanta numeric not null default 0);
create table bowen_private.credit_events(user_id uuid references bowen_private.credit_accounts(user_id) on delete cascade,
 delta bigint,kind text,note text,delta_quanta numeric,
 constraint credit_events_kind_check check(kind in ('welcome','calendar_sync','transfer_in','owner_set')));
create table bowen_private.precise_tool_jobs(user_id uuid,held numeric,status text);
create function bowen_private.precise_account_limit()
returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.balance::numeric*360000000000+new.tool_fraction_quanta+
   (select coalesce(sum(j.held),0) from bowen_private.precise_tool_jobs j
     where j.user_id=new.user_id and j.status='in_progress')>360000000000000000000000
 then raise numeric_value_out_of_range using message='account amount plus pending holds exceeds limit'; end if;
 return new;
end$$;
create trigger bowen_precise_account_limit before update of balance,tool_fraction_quanta on bowen_private.credit_accounts
for each row execute function bowen_private.precise_account_limit();
insert into auth.users values('11111111-1111-1111-1111-111111111111',now()),
 ('22222222-2222-2222-2222-222222222222',now()),
 ('33333333-3333-3333-3333-333333333333',null),
 ('44444444-4444-4444-4444-444444444444',now());
insert into profiles values('11111111-1111-1111-1111-111111111111','a'),
 ('22222222-2222-2222-2222-222222222222','b'),
 ('33333333-3333-3333-3333-333333333333','c'),
 ('44444444-4444-4444-4444-444444444444','d');
insert into bowen_private.credit_accounts values
 ('11111111-1111-1111-1111-111111111111',0,123),
 ('22222222-2222-2222-2222-222222222222',999999999999,1),
 ('33333333-3333-3333-3333-333333333333',0,0);

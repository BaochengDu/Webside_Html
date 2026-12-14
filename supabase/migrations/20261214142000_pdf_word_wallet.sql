begin;
set local lock_timeout='5s';
set local statement_timeout='45s';
do $$
declare old_check text;
begin
 select pg_get_expr(conbin,conrelid) into strict old_check from pg_constraint
 where conrelid='bowen_private.credit_events'::regclass and conname='credit_events_kind_check';
 alter table bowen_private.credit_events drop constraint credit_events_kind_check;
 execute 'alter table bowen_private.credit_events add constraint credit_events_kind_check check (('||old_check||') or kind=''pdf_word'')';
end $$;
create table bowen_private.pdf_word_sales (
 user_id uuid not null references public.profiles(id) on delete cascade,
 request_id uuid not null,
 cost integer not null check(cost between 20 and 240 and cost%20=0),
 created_at timestamptz not null default now(),
 primary key(user_id,request_id)
);
alter table bowen_private.pdf_word_sales enable row level security;
revoke all on bowen_private.pdf_word_sales from public,anon,authenticated;

create function public.bowen_pdf_word_charge(
 p_user uuid,p_request uuid,p_pages integer,p_many_images boolean,
 p_structured boolean,p_expected integer
) returns jsonb language plpgsql security definer set search_path='' as $$
declare cents integer; available bigint; prior integer;
begin
 if p_user is null or p_request is null or p_pages is null or p_pages not between 1 and 100
    or p_many_images is null or p_structured is null or p_expected is null then
   return jsonb_build_object('status','invalid');
 end if;
 cents:=20*(((p_pages+9)/10)+p_many_images::integer+p_structured::integer);
 if p_expected<>cents then return jsonb_build_object('status','quote_changed','cost_cents',cents); end if;
 select a.balance into available from bowen_private.credit_accounts a where a.user_id=p_user for update;
 if not found then return jsonb_build_object('status','insufficient'); end if;
 select s.cost into prior from bowen_private.pdf_word_sales s where s.user_id=p_user and s.request_id=p_request;
 if found then
   if prior<>cents then return jsonb_build_object('status','conflict'); end if;
   return jsonb_build_object('status','paid','cost_cents',prior,'replayed',true);
 end if;
 if available<cents then return jsonb_build_object('status','insufficient'); end if;
 insert into bowen_private.pdf_word_sales(user_id,request_id,cost) values(p_user,p_request,cents);
 update bowen_private.credit_accounts set balance=balance-cents where user_id=p_user;
 insert into bowen_private.credit_events(user_id,delta,kind,actor,note)
 values(p_user,-cents,'pdf_word',p_user,'PDF 转 Word');
 return jsonb_build_object('status','paid','cost_cents',cents,'replayed',false);
end $$;
revoke all on function public.bowen_pdf_word_charge(uuid,uuid,integer,boolean,boolean,integer)
 from public,anon,authenticated,service_role;
grant execute on function public.bowen_pdf_word_charge(uuid,uuid,integer,boolean,boolean,integer)
 to service_role;
commit;

-- Eligibility depends on signup time, even when the email is verified later.
create or replace function bowen_private.grant_verified_welcome(p_uid uuid,p_registered timestamptz)
returns void language plpgsql security definer set search_path='' as $$
declare eligible boolean:=coalesce(p_registered<timestamptz '2027-07-01 00:00:00+08',false);
begin
  insert into bowen_private.credit_accounts(user_id,balance)
    values(p_uid,case when eligible then 10000 else 0 end) on conflict do nothing;
  if not found or not eligible then return; end if;
  insert into bowen_private.credit_events(user_id,delta,kind)
    values(p_uid,10000,'welcome');
  insert into public.memberships(user_id,active_from,expires_at)
    values(p_uid,now(),'infinity') on conflict(user_id) do nothing;
end
$$;
revoke all on function bowen_private.grant_verified_welcome(uuid,timestamptz) from public,anon,authenticated;

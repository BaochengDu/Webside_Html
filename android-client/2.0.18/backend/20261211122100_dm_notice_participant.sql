-- Expose only the sender handle for inbox DM events already visible to this recipient.
-- Leave all existing authorization, counts, pagination and acknowledgements untouched.
begin;
alter function public.bowen_app_events_op(text,jsonb) set schema bowen_private;
alter function bowen_private.bowen_app_events_op(text,jsonb) rename to bowen_app_events_op_without_dm_username;
revoke all on function bowen_private.bowen_app_events_op_without_dm_username(text,jsonb) from public,anon,authenticated,service_role;
create function public.bowen_app_events_op(op text,p jsonb)
returns jsonb language plpgsql security definer set search_path='' as $body$
declare response jsonb; enriched jsonb;
begin
 response=bowen_private.bowen_app_events_op_without_dm_username(op,p);
 if op is distinct from 'list' or p->>'view' is distinct from 'inbox'
    or response->>'status' is distinct from 'ok' or auth.uid() is null then return response; end if;
 select coalesce(jsonb_agg(
   case when target.username is not null then j.value||jsonb_build_object('dm_username',target.username)
        else j.value end order by j.ord),'[]'::jsonb)
 into enriched
 from jsonb_array_elements(response->'items') with ordinality j(value,ord)
 left join lateral (
   select candidate.username
   from bowen_private.app_events e join public.profiles candidate on candidate.id=e.actor
   where j.value->>'type'='dm' and e.kind='dm' and e.id=(j.value->>'id')::uuid and e.recipient=auth.uid()
     and bowen_private.app_event_visible(e)
 ) as target on true;
 return jsonb_set(response,'{items}',enriched,false);
end $body$;
revoke all on function public.bowen_app_events_op(text,jsonb) from public,anon,service_role;
grant execute on function public.bowen_app_events_op(text,jsonb) to authenticated;
commit;

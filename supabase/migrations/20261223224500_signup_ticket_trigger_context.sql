begin;
-- Preserve the normal one-use CAPTCHA ticket check. Include the newly
-- created identity's email and id so owner-issued address-bound proofs
-- and the existing referral proof can be checked by the same hook.
CREATE OR REPLACE FUNCTION bowen_signup_private.require_signup_ticket() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $function$
declare verdict jsonb;
begin
 if coalesce(new.raw_app_meta_data->>'provider','email') <> 'email' then return new; end if;
 verdict := public.bowen_signup_captcha_hook(pg_catalog.jsonb_build_object('user',pg_catalog.jsonb_build_object('id',new.id,'email',new.email,'user_metadata',coalesce(new.raw_user_meta_data,'{}'::jsonb))));
 if verdict ? 'error' then raise sqlstate 'PT403' using message = '请先完成注册页的图形验证。'; end if;
 new.raw_user_meta_data := new.raw_user_meta_data - 'bowen_signup_ticket'; return new;
end; $function$;
commit;

-- Apply as the DB owner only during an authorized release. Do not activate the feature here.
create extension if not exists pg_cron with schema pg_catalog;
select cron.schedule('tongchat-calendar-renew', '* * * * *', 'select bowen_private.calendar_renew_due()');
select cron.schedule('tongchat-calendar-reminders', '* * * * *', 'select bowen_private.calendar_send_expiry_notices()');
-- After verifying scheduler privileges/run and client disclosure, separately turn on reminders_enabled, renewal_enabled and enabled.

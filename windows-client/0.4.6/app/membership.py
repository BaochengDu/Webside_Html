"""Display server-confirmed membership on the signed-in account's own profile."""
from datetime import date, datetime, timedelta, timezone

from service import ServiceError


def fetch(api, username):
    """Read only the signed-in account; common older API rejections may fall back."""
    try:
        return api.rpc('membership_status')
    except ServiceError as error:
        if error.status not in (400, 404, 405, 501):
            raise
        account=api.account()
        if isinstance(account,dict) and account.get('username')==username:
            # Older account output has no reliable expiration. Never invent it.
            return {k:account.get(k) for k in ('member','permanent_member')}
        return None


def account_badge_text(account, username):
    # The authenticated account RPC has these fields, unlike the offline snapshot
    # or the public profile. Expiration requires the dedicated membership endpoint.
    if isinstance(account,dict) and account.get('username')==username:
        return badge_text({k:account.get(k) for k in ('member','permanent_member')})
    return None


def badge_text(payload, now=None):
    """No inference from role, cached profile, or text. Expiry is shown only from real date."""
    if not isinstance(payload,dict) or payload.get('member') is not True:
        return None
    if payload.get('permanent_member') is True:
        return '会员 · 永久'
    raw=payload.get('expires_at')
    if isinstance(raw,str):
        try:
            expiry=datetime.fromisoformat(raw.replace('Z','+00:00'))
            if expiry.tzinfo is not None:
                if expiry<=(now or datetime.now(timezone.utc)):
                    return None
                return '会员 · '+expiry.astimezone().date().isoformat()+' 到期'
        except (ValueError,OverflowError,OSError):
            pass
    return '会员'


def profile_badge_text(profile, username, today=None):
    """Render public profile membership; don't infer it from owner/admin."""
    if not isinstance(profile,dict) or profile.get('username')!=username or profile.get('is_member') is not True:
        return None
    detail=profile.get('membership')
    if not isinstance(detail,dict):
        return '会员'
    if detail.get('permanent') is True and detail.get('expires_on') is None:
        return '会员 · 永久'
    raw=detail.get('expires_on')
    if detail.get('permanent') is False and isinstance(raw,str):
        try:
            expires=date.fromisoformat(raw)
            if expires.isoformat()==raw:
                day=today or datetime.now(timezone(timedelta(hours=8))).date()
                return '会员 · '+raw+' 到期' if expires>=day else None
        except ValueError:
            pass
    return '会员'

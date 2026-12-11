package com.dubaocheng.toolkit;

import android.graphics.drawable.GradientDrawable;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.TextView;
import org.json.JSONObject;

final class SiteOwnerBadge {
    private SiteOwnerBadge() {}

    static boolean owner(String expected, JSONObject data) {
        return "bowen".equals(expected) && data != null
            && expected.equals(data.optString("username", ""))
            && Boolean.TRUE.equals(data.opt("is_site_owner"));
    }

    static void bindSelf(MainActivity a, LinearLayout identity) {
        if (a.api != null) bind(a, identity, a.api.username());
    }

    static void bindVisitor(MainActivity a, LinearLayout profile, String handle) {
        if (!"bowen".equals(handle)) return;
        // ChatUi.showProfile's first child is the header; its second child is the identity column.
        View header = profile.getChildAt(0);
        if (!(header instanceof LinearLayout)) return;
        View identity = ((LinearLayout)header).getChildAt(1);
        if (identity instanceof LinearLayout) bind(a, (LinearLayout)identity, handle);
    }

    private static void bind(MainActivity a, LinearLayout identity, String handle) {
        Api api = a.api;
        if (!"bowen".equals(handle) || api == null || !a.loggedIn()) return;
        long session = api.subtitleCloudSession();
        String viewer = api.username();
        TextView badge = a.label("站长", 13, 0xffffffff, true);
        badge.setTextColor(0xffffffff);
        badge.setPadding(a.dp(9), a.dp(4), a.dp(9), a.dp(4));
        GradientDrawable fill = new GradientDrawable();
        fill.setColor(0xffd60b39);
        fill.setCornerRadius(a.dp(8));
        badge.setBackground(fill);
        LinearLayout.LayoutParams params = new LinearLayout.LayoutParams(-2, -2);
        params.topMargin = a.dp(5);
        badge.setVisibility(View.GONE);
        identity.addView(badge, Math.min(2, identity.getChildCount()), params);
        api.get("/api/social-profile?user=bowen", (profile, error) -> {
            if (a.isFinishing() || a.isDestroyed() || !badge.isAttachedToWindow()) return;
            boolean current = api == a.api && a.loggedIn() && viewer != null
                && viewer.equals(api.username()) && session == api.subtitleCloudSession();
            badge.setVisibility(current && error == null && owner(handle, profile) ? View.VISIBLE : View.GONE);
        });
    }
}

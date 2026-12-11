package com.dubaocheng.toolkit;

import android.view.View;
import android.view.ViewTreeObserver;
import android.widget.ScrollView;
import org.json.JSONArray;
import org.json.JSONObject;
import java.util.HashSet;
import java.util.Set;

/** Latest-page policy for an existing conversation viewport. */
final class LatestChat {
    private LatestChat() {}

    static boolean hasNewTail(JSONArray previous, JSONArray latest) {
        Set<String> previousIds = new HashSet<>();
        long newestStamp = Long.MIN_VALUE;
        String newestId = "";
        for (int i = 0; i < previous.length(); i++) {
            JSONObject message = previous.optJSONObject(i);
            if (message == null) continue;
            String id = message.optString("id", "");
            if (id.isEmpty()) continue;
            previousIds.add(id);
            long stamp = ChatHistory.millis(message.optString("created_at", ""));
            if (stamp > newestStamp || (stamp == newestStamp && id.compareTo(newestId) > 0)) {
                newestStamp = stamp;
                newestId = id;
            }
        }
        for (int i = latest.length() - 1; i >= 0; i--) {
            JSONObject message = latest.optJSONObject(i);
            if (message == null) continue;
            String id = message.optString("id", "");
            if (id.isEmpty() || previousIds.contains(id)) continue;
            long stamp = ChatHistory.millis(message.optString("created_at", ""));
            if (stamp > newestStamp || (stamp == newestStamp && id.compareTo(newestId) > 0)) return true;
        }
        return false;
    }

    static void afterLayout(ScrollView scroll) {
        if (scroll != null) new Bottom(scroll).awaitLayout();
    }

    private static final class Bottom implements ViewTreeObserver.OnPreDrawListener, View.OnAttachStateChangeListener {
        private final ScrollView view;
        private ViewTreeObserver observer;

        Bottom(ScrollView view) {
            this.view = view;
        }

        void awaitLayout() {
            view.addOnAttachStateChangeListener(this);
            if (view.isAttachedToWindow()) onViewAttachedToWindow(view);
        }

        @Override public void onViewAttachedToWindow(View ignored) {
            observer = view.getViewTreeObserver();
            observer.addOnPreDrawListener(this);
        }

        @Override public void onViewDetachedFromWindow(View ignored) {
            finish();
        }

        @Override public boolean onPreDraw() {
            finish();
            if (view.isAttachedToWindow() && view.getChildCount() != 0) {
                view.scrollTo(0, view.getChildAt(0).getBottom());
            }
            return true;
        }

        private void finish() {
            if (observer != null && observer.isAlive()) observer.removeOnPreDrawListener(this);
            else if (view.getViewTreeObserver().isAlive()) view.getViewTreeObserver().removeOnPreDrawListener(this);
            view.removeOnAttachStateChangeListener(this);
            observer = null;
        }
    }
}

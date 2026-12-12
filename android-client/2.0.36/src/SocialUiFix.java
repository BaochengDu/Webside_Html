package com.dubaocheng.toolkit;

import android.graphics.*;
import android.graphics.drawable.Drawable;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.widget.ImageView;
import android.widget.TextView;
import org.json.JSONObject;
import java.io.File;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.WeakHashMap;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

final class SocialUiFix {
    private static final Handler UI = new Handler(Looper.getMainLooper());
    private static final ExecutorService PORTRAITS = Executors.newSingleThreadExecutor();
    private static final WeakHashMap<Api, LinkedHashMap<String, Long>> ownRefresh = new WeakHashMap<>();

    private static boolean handle(String value) {
        return value != null && value.matches("[a-z0-9_]{3,32}");
    }

    static String cachedName(ChatUi chat, String peer, String fallback) {
        if (!handle(peer)) return fallback;
        JSONObject p = PeerProfileCache.read(chat.a, peer, "profile");
        if (p == null || !peer.equals(p.optString("username", peer))) return fallback;
        String name = p.isNull("nickname") ? "" : p.optString("nickname", "").trim();
        return name.isEmpty() ? fallback : name;
    }

    static void submitPortrait(Runnable request) { PORTRAITS.execute(request); }

    static void refreshSelfOnChat(ChatUi chat) {
        Api api = chat.a.api;
        String owner = api.username();
        if (!handle(owner)) return;
        LinkedHashMap<String, Long> times = ownRefresh.get(api);
        if (times == null) { times = new LinkedHashMap<>(); ownRefresh.put(api, times); }
        long now = SystemClock.elapsedRealtime();
        String key = owner + "/" + api.chatGeneration();
        Long last = times.get(key);
        if (last != null && now - last < 60000L) return;
        if (times.size() >= 16) times.clear();
        times.put(key, now);
        api.refreshAvatar(owner);
    }

    // Kept on the same queue as portrait requests, so a late old download cannot replace
    // a newly refreshed image. Keep a working disk portrait even if the refresh fails.
    static void refresh(Api api, String target, File avatarRoot, Map<String,Long> tried,
                        Map<ImageView,String> bindings) {
        String owner = api.username();
        if (!handle(owner) || !handle(target)) return;
        long generation = api.chatGeneration();
        String key = owner + "/" + target;
        PORTRAITS.execute(() -> {
            if (generation != api.chatGeneration() || !owner.equals(api.username())) return;
            File old = new File(new File(avatarRoot, owner), target + ".jpg");
            if (old.isFile()) old.setLastModified(1L);
            synchronized (tried) { tried.remove(key); }
            UI.post(() -> {
                if (generation != api.chatGeneration() || !owner.equals(api.username())) return;
                // If no view is bound, the next avatar bind revalidates the cached file.
                for (Map.Entry<ImageView,String> entry : bindings.entrySet()) {
                    if (key.equals(entry.getValue()) && entry.getKey() != null) {
                        api.avatar(entry.getKey(), target);
                        return;
                    }
                }
            });
        });
    }

    static void publishPortrait(Api api, Map<ImageView,String> bindings, String key,
                                Bitmap image, long generation) {
        UI.post(() -> {
            if (generation != api.chatGeneration() || !api.signedIn()) return;
            ArrayList<ImageView> matches = new ArrayList<>();
            for (Map.Entry<ImageView,String> e : bindings.entrySet()) {
                ImageView view = e.getKey();
                if (view != null && key.equals(e.getValue())) matches.add(view);
            }
            for (ImageView view : matches) view.setImageBitmap(image);
        });
    }

    static void bell(TextView button, int count) {
        float density = button.getResources().getDisplayMetrics().density;
        int size = Math.round(22f * density);
        Drawable icon = new Bell(button.getCurrentTextColor(), count > 0);
        icon.setBounds(0, 0, size, size);
        button.setCompoundDrawablesRelative(icon, null, null, null);
        button.setCompoundDrawablePadding(Math.round(7f * density));
        button.setText("互动消息");
        button.setContentDescription(count > 0 ? "互动消息，" + count + " 条未读" : "互动消息");
    }

    private static final class Bell extends Drawable {
        private final Paint ink = new Paint(Paint.ANTI_ALIAS_FLAG);
        private final int color;
        private final boolean unread;
        Bell(int color, boolean unread) { this.color = color; this.unread = unread; }
        @Override public void draw(Canvas canvas) {
            int saved = canvas.save();
            Rect box = getBounds();
            canvas.translate(box.left, box.top);
            canvas.scale(box.width()/24f, box.height()/24f);
            ink.setColor(color);
            ink.setStyle(Paint.Style.STROKE);
            ink.setStrokeWidth(1.55f);
            ink.setStrokeCap(Paint.Cap.ROUND);
            ink.setStrokeJoin(Paint.Join.ROUND);
            Path p = new Path();
            p.moveTo(12,4); p.cubicTo(8.6f,4,7,6.5f,7,10);
            p.cubicTo(7,13,6.4f,14.5f,5,16.2f);
            p.lineTo(19,16.2f);
            p.cubicTo(17.6f,14.5f,17,13,17,10);
            p.cubicTo(17,6.5f,15.4f,4,12,4);
            p.close();
            canvas.drawPath(p, ink);
            canvas.drawLine(12,2.5f,12,4,ink);
            canvas.drawArc(10,16,14,20,10,160,false,ink);
            if (unread) {
                ink.setStyle(Paint.Style.FILL); ink.setColor(0xffd83050);
                canvas.drawCircle(20,4,3,ink);
            }
            canvas.restoreToCount(saved);
        }
        @Override public void setAlpha(int alpha) { ink.setAlpha(alpha); }
        @Override public void setColorFilter(ColorFilter filter) { ink.setColorFilter(filter); }
        @Override public int getOpacity() { return PixelFormat.TRANSLUCENT; }
    }
}

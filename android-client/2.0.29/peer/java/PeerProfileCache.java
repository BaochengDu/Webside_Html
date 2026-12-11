package com.dubaocheng.toolkit;

import android.content.Context;
import android.content.SharedPreferences;
import java.util.Calendar;
import java.util.Map;
import org.json.JSONArray;
import org.json.JSONObject;

/** Persist only validated visitor-profile fields in app-private, viewer-scoped storage. */
final class PeerProfileCache {
    private static final String PREF = "tongchat_peer_profile_v1";
    private static final String LEGACY = "bowen_chat_v2";
    private static final int MAX_BYTES = 24576;
    private static final String[] PROFILE = {"username","nickname","is_member","is_site_owner","posts","likes","liked","membership"};
    private static final String[] NETWORK = {"username","nickname","following_count","follower_count","following","follows_you","friend","blocked"};
    private static int sweptDay;
    private static boolean sweeping;
    private PeerProfileCache() {}

    private static boolean id(String s) {
        return s != null && s.matches("[a-z0-9_]{3,32}");
    }

    static int localDay(long time) {
        Calendar c = Calendar.getInstance();
        c.setTimeInMillis(time);
        return c.get(Calendar.YEAR) * 10000 + (c.get(Calendar.MONTH)+1) * 100 + c.get(Calendar.DAY_OF_MONTH);
    }

    private static SharedPreferences prefs(Context app) { return app.getSharedPreferences(PREF,Context.MODE_PRIVATE); }

    private static JSONObject parse(Object raw) {
        if (!(raw instanceof String) || ((String)raw).length() > MAX_BYTES) return null;
        try { return new JSONObject((String)raw); }
        catch (Exception e) { return null; }
    }

    private static String viewer(MainActivity activity) {
        if (!activity.loggedIn() || activity.api == null) return null;
        return activity.api.username();
    }

    private static boolean expired(JSONObject entry,int day) {
        if (entry == null) return true;
        JSONObject net = entry.optJSONObject("network");
        return !(net != null && net.optBoolean("friend") && !net.optBoolean("blocked")) && entry.optInt("day") != day;
    }

    private static synchronized void sweep(Context app,int day) {
        if (sweptDay == day) return;
        try {
            SharedPreferences db = prefs(app);
            SharedPreferences.Editor editor = db.edit();
            for (Map.Entry<String,?> item : db.getAll().entrySet()) {
                if (expired(parse(item.getValue()),day)) editor.remove(item.getKey());
            }
            editor.apply();
            // v2.0.28 had a permanent profile-only cache without any age/friend metadata.
            // Remove just those ambiguous entries; leave all other chat/contact/cache keys alone.
            SharedPreferences legacy = app.getSharedPreferences(LEGACY,Context.MODE_PRIVATE);
            editor = legacy.edit();
            for (String key : legacy.getAll().keySet()) {
                if (key.matches("[a-z0-9_]{3,32}:profile:[a-z0-9_]{3,32}")) editor.remove(key);
            }
            editor.apply();
            sweptDay = day;
        } catch (RuntimeException ignored) {}
    }

    static synchronized void onResume(Context context) {
        if (sweeping) return;
        Context app = context.getApplicationContext();
        int day = localDay(System.currentTimeMillis());
        if (sweptDay == day) return;
        sweeping = true;
        try {
            new Thread(() -> {
                try { sweep(app,localDay(System.currentTimeMillis())); }
                finally { finishedSweep(); }
            },"peer-profile-prune").start();
        } catch (RuntimeException ignored) { sweeping = false; }
    }

    private static synchronized void finishedSweep() { sweeping = false; }

    static JSONObject read(MainActivity activity,String subject,String field) {
        return readAt(activity,viewer(activity),subject,field,System.currentTimeMillis());
    }

    static synchronized JSONObject readAt(Context app,String viewer,String subject,String field,long now) {
        if (!id(viewer) || !id(subject) || viewer.equals(subject)) return null;
        try {
            int day = localDay(now);
            sweep(app,day);
            SharedPreferences db = prefs(app);
            String key = viewer + ":" + subject;
            JSONObject entry = parse(db.getString(key,""));
            if (expired(entry,day)) {
                if (entry != null) db.edit().remove(key).apply();
                return null;
            }
            return entry.optJSONObject(field);
        } catch (RuntimeException ignored) { return null; }
    }

    static void saveProfile(MainActivity activity,String subject,JSONObject value) {
        storeAt(activity,viewer(activity),subject,"profile",value,System.currentTimeMillis());
    }

    static void saveNetwork(MainActivity activity,String subject,JSONObject value) {
        storeAt(activity,viewer(activity),subject,"network",value,System.currentTimeMillis());
    }

    static synchronized void storeAt(Context app,String viewer,String subject,String field,JSONObject value,long now) {
        if (!id(viewer) || !id(subject) || viewer.equals(subject) || value == null) return;
        if (!subject.equals(value.optString("username")) || value.optBoolean("self")) return;
        boolean network = "network".equals(field);
        if (network && (!(value.opt("friend") instanceof Boolean) || !value.has("following_count") || !value.has("follower_count"))) return;
        try {
            int day = localDay(now);
            sweep(app,day);
            SharedPreferences db = prefs(app);
            String key = viewer + ":" + subject;
            JSONObject entry = parse(db.getString(key,""));
            if (expired(entry,day)) entry = new JSONObject();
            JSONObject clean = new JSONObject();
            for (String name : network ? NETWORK : PROFILE) {
                if (value.has(name) && !value.isNull(name)) clean.put(name,value.get(name));
            }
            entry.put(field,clean).put("day",day);
            if (network && clean.optBoolean("blocked")) entry.remove("preview");
            String raw = entry.toString();
            if (raw.length() <= MAX_BYTES) db.edit().putString(key,raw).apply();
        } catch (Exception ignored) {}
    }

    static JSONArray readPreview(MainActivity activity,String subject) {
        JSONObject preview = read(activity,subject,"preview");
        return preview == null ? null : preview.optJSONArray("items");
    }

    static synchronized void savePreview(MainActivity activity,String subject,JSONArray items) {
        String viewer = viewer(activity);
        if (!id(viewer) || !id(subject) || viewer.equals(subject) || items == null) return;
        try {
            int day = localDay(System.currentTimeMillis());
            sweep(activity,day);
            SharedPreferences db = prefs(activity);
            String key = viewer + ":" + subject;
            JSONObject entry = parse(db.getString(key,""));
            if (expired(entry,day)) entry = new JSONObject();
            JSONObject net = entry.optJSONObject("network");
            if (net != null && net.optBoolean("blocked")) return;
            entry.put("preview",new JSONObject().put("items",items)).put("day",day);
            String raw=entry.toString();
            if (raw.length() <= MAX_BYTES) db.edit().putString(key,raw).apply();
        } catch (Exception ignored) {}
    }
}

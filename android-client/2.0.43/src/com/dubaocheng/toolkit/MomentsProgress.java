package com.dubaocheng.toolkit;

import android.view.View;
import android.view.ViewParent;
import android.widget.ScrollView;
import java.util.WeakHashMap;
import java.util.HashMap;
import java.util.Iterator;
import org.json.JSONArray;
import org.json.JSONObject;

/** Controls visible main feed cards only. Core loading, caching and actions remain native Moments. */
final class MomentsProgress {
    static final int INITIAL = 5, CAP = 120;
    static final long TTL = 48L*60*60*1000;
    private static final String LOCAL_STAMP = "_tongchat_native_feed_seen_at";
    private static final WeakHashMap<ScrollView, Budget> FEEDS = new WeakHashMap<>();

    static final class Budget {
        int target = INITIAL;
        int shown, crossed;
        int networkTarget = INITIAL;
        boolean posted, restoring, pagingPosted, stalled;
        final HashMap<String,Long> confirmed = new HashMap<>();
        final HashMap<String,Long> saved = new HashMap<>();
        int renderStep(int available) {
            int max = Math.min(target, available);
            shown = Math.min(shown, max);
            if (shown < max) shown++;
            return shown;
        }
        boolean canRender(int available) { return shown < Math.min(target, available); }
        boolean buffered(int available) {return target < available && target < CAP;}
        boolean demand(int available, boolean next, boolean busy) {
            if (target >= CAP || (target >= available && (!next || busy))) return false;
            target++;
            networkTarget = Math.min(CAP, networkTarget+1);
            return true;
        }
        boolean advanced(int after, int before) {
            if (restoring || after <= before || after <= crossed) return false;
            crossed = after;
            return true;
        }
    }

    static String query(Moments.Screen s, String path) {
        return s.parent.isEmpty() ? path + (path.indexOf('?')>=0 ? "&" : "?") + "limit=1" : path;
    }

    static boolean fresh(long now,long stamp) {return stamp>0 && stamp<=now && now-stamp<TTL;}
    private static JSONObject copy(JSONObject original, long stamp, boolean tagged) {
        JSONObject cloned=new JSONObject();
        try {
            Iterator<String> it=original.keys();
            while(it.hasNext()){
                String name=it.next();
                if(!LOCAL_STAMP.equals(name)) cloned.put(name,original.get(name));
            }
            if(tagged)cloned.put(LOCAL_STAMP,stamp);
            return cloned;
        } catch(org.json.JSONException impossible) {return null;}
    }
    // Worker path. Migrate a legacy untagged cache using the original file mtime,
    // never the read time. Existing per-item refresh times are not extended.
    static JSONArray validateCache(Moments.Screen s, MomentCache cache, JSONArray raw) {
        if(!s.parent.isEmpty())return raw;
        JSONArray clean=new JSONArray();
        long now=System.currentTimeMillis(),legacy=cache.progressStamp(s.parent);
        for(int i=0;i<raw.length();i++){
            JSONObject item=raw.optJSONObject(i);
            if(item==null)continue;
            long stamp=item.optLong(LOCAL_STAMP,legacy);
            if(fresh(now,stamp)) {
                JSONObject row=copy(item,stamp,true);
                if(row!=null)clean.put(row);
            }
        }
        return clean;
    }
    // UI path: remove internal metadata before existing MomentCache merge
    // and the card renderer see the objects.
    static JSONArray cacheReady(Moments m,Moments.Screen s,JSONArray raw) {
        if(!s.parent.isEmpty())return raw;
        ScrollView sv=scroll(s);
        if(sv==null) return raw;
        Budget b=install(m,s,sv);
        JSONArray clean=new JSONArray();
        for(int i=0;i<raw.length();i++){
            JSONObject item=raw.optJSONObject(i);
            if(item==null)continue;
            JSONObject row=copy(item,0,false);
            if(row==null)continue;
            String id=MomentCache.id(row);
            if(!id.isEmpty())b.saved.put(id,item.optLong(LOCAL_STAMP));
            clean.put(row);
        }
        return clean;
    }

    // This off-screen edit callback uses the existing preserve-file-age save.
    // Carry the edited item's individual stamp too; a local edit is not a refresh.
    static JSONObject carryStamp(JSONObject old,JSONObject replacement) {
        if(old==null||replacement==null)return replacement;
        long stamp=old.optLong(LOCAL_STAMP);
        if(stamp<=0)return replacement;
        JSONObject withStamp=copy(replacement,stamp,true);
        return withStamp==null?replacement:withStamp;
    }

    static JSONArray persisted(Moments.Screen s,JSONArray all) {
        if(!s.parent.isEmpty())return all;
        ScrollView sv=scroll(s);
        Budget b=sv==null?null:FEEDS.get(sv);
        if(b==null)return new JSONArray();
        long now=System.currentTimeMillis();
        JSONArray saved=new JSONArray();
        for(int i=0;i<all.length()&&saved.length()<CAP;i++){
            JSONObject item=all.optJSONObject(i);
            if(item==null)continue;
            String id=MomentCache.id(item);
            Long prev=b.saved.get(id),latest=b.confirmed.get(id);
            // Do not eagerly write unseen fallback buffer rows. A previously
            // visited cached row keeps its original age unless verified again.
            long stamp=prev==null?0:prev;
            if(latest!=null&&i<b.target)stamp=Math.max(stamp,latest);
            if(!fresh(now,stamp))continue;
            JSONObject row=copy(item,stamp,true);
            if(row!=null){saved.put(row);b.saved.put(id,stamp);}
        }
        return saved;
    }

    static void accepted(Moments m,Moments.Screen s,MomentCache.Cursor requested,JSONArray rows) {
        if(!s.parent.isEmpty())return;
        ScrollView sv=scroll(s);
        if(sv==null)return;
        Budget b=install(m,s,sv);
        if(requested==null){
            b.confirmed.clear();
            b.networkTarget=INITIAL;
            b.stalled=false;
        }
        int before=b.confirmed.size();
        long now=System.currentTimeMillis();
        for(int i=0;i<rows.length();i++){
            JSONObject row=rows.optJSONObject(i);
            if(row==null)continue;
            String id=MomentCache.id(row);
            if(!id.isEmpty())b.confirmed.put(id,now);
        }
        if(s.next!=null && ((requested!=null && requested.compare(s.next)<=0)
                || b.confirmed.size()==before)) b.stalled=true;
        schedule(m,s,sv,b);
    }

    private static void schedule(Moments m,Moments.Screen s,ScrollView view,Budget b) {
        if(b.pagingPosted||b.stalled||s.next==null||b.confirmed.size()>=b.networkTarget)return;
        b.pagingPosted=true;
        view.postOnAnimation(()->{
            b.pagingPosted=false;
            if(view.isAttachedToWindow()&&m.progressActive(s)&&!s.busy&&!b.stalled
                    &&s.next!=null&&b.confirmed.size()<b.networkTarget)m.progressOlder(s);
        });
    }

    private static ScrollView scroll(Moments.Screen s) {
        ViewParent p = s.list.getParent();
        return p instanceof ScrollView ? (ScrollView)p : null;
    }
    private static Budget install(Moments m, Moments.Screen s, ScrollView view) {
        Budget b = FEEDS.get(view);
        if (b != null) return b;
        Budget fresh = new Budget();
        FEEDS.put(view, fresh);
        view.setOnScrollChangeListener((v,x,y,oldX,oldY)-> {
            if (y <= oldY || fresh.restoring || !m.progressActive(s)) return;
            int offset = s.rows.getTop() + s.list.getTop();
            int newer = passed(s, y-offset), older = passed(s, oldY-offset);
            if (fresh.advanced(newer, older)) request(m,s,fresh);
        });
        return fresh;
    }
    private static int passed(Moments.Screen s, int y) {
        int low = 0, high = s.rows.getChildCount();
        while (low < high) {
            int mid = (low+high)/2;
            View row = s.rows.getChildAt(mid);
            if (row.getHeight() > 0 && row.getBottom() <= y) low = mid+1;
            else high = mid;
        }
        return low;
    }

    static JSONArray visible(Moments m, Moments.Screen s) {
        if (!s.parent.isEmpty()) return s.items; // Replies keep original behavior.
        ScrollView sv = scroll(s);
        int available = s.items.length();
        if (sv == null) return limit(s.items, INITIAL);
        Budget b = install(m,s,sv);
        int count = b.renderStep(available);
        s.older.setVisibility(b.buffered(available) || (s.next != null && !b.stalled && available < CAP) ? View.VISIBLE : View.GONE);
        if (b.canRender(available) && !b.posted) {
            b.posted = true;
            sv.postOnAnimation(()-> {
                b.posted = false;
                if (m.progressActive(s) && sv.isAttachedToWindow() && b.canRender(s.items.length())) m.progressPaint(s);
            });
        }
        return count >= available ? s.items : limit(s.items,count);
    }

    private static JSONArray limit(JSONArray all,int n) {
        JSONArray only = new JSONArray();
        for (int i=0;i<all.length() && only.length()<n;i++) {
            JSONObject item = all.optJSONObject(i);
            if (item!=null) only.put(item);
        }
        return only;
    }

    static void more(Moments m, Moments.Screen s) {
        if (!s.parent.isEmpty()) {m.progressOlder(s);return;}
        ScrollView sv = scroll(s);
        if (sv == null) {m.progressOlder(s);return;}
        request(m,s,install(m,s,sv));
    }

    private static void request(Moments m, Moments.Screen s, Budget b) {
        int available=s.items.length();
        // Offline cursor errors can be retried without creating extra display slots.
        if (b.target > available && available >= INITIAL) {
            if (s.next != null && !s.busy && !b.stalled) m.progressOlder(s);
            return;
        }
        if (!b.demand(available,s.next!=null,s.busy)) return;
        if (b.target <= available) {
            m.progressPaint(s);
            m.progressStore(s);
        }
        ScrollView sv=scroll(s);
        if(sv!=null)schedule(m,s,sv,b);
    }

    static void restore(ScrollView view,int x,int y) {
        Budget b=FEEDS.get(view);
        if (b==null) {view.scrollTo(x,y);return;}
        boolean before=b.restoring;
        b.restoring=true;
        try {view.scrollTo(x,y);}finally {b.restoring=before;}
    }
}

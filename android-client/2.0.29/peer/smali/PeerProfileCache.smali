.class final Lcom/dubaocheng/toolkit/PeerProfileCache;
.super Ljava/lang/Object;
.source "PeerProfileCache.java"


# static fields
.field private static final LEGACY:Ljava/lang/String; = "bowen_chat_v2"

.field private static final MAX_BYTES:I = 0x6000

.field private static final NETWORK:[Ljava/lang/String;

.field private static final PREF:Ljava/lang/String; = "tongchat_peer_profile_v1"

.field private static final PROFILE:[Ljava/lang/String;

.field private static sweeping:Z

.field private static sweptDay:I


# direct methods
.method static constructor <clinit>()V
    .locals 9

    .line 15
    const-string v6, "liked"

    const-string v7, "membership"

    const-string v0, "username"

    const-string v1, "nickname"

    const-string v2, "is_member"

    const-string v3, "is_site_owner"

    const-string v4, "posts"

    const-string v5, "likes"

    filled-new-array/range {v0 .. v7}, [Ljava/lang/String;

    move-result-object v0

    sput-object v0, Lcom/dubaocheng/toolkit/PeerProfileCache;->PROFILE:[Ljava/lang/String;

    .line 16
    const-string v7, "friend"

    const-string v8, "blocked"

    const-string v1, "username"

    const-string v2, "nickname"

    const-string v3, "following_count"

    const-string v4, "follower_count"

    const-string v5, "following"

    const-string v6, "follows_you"

    filled-new-array/range {v1 .. v8}, [Ljava/lang/String;

    move-result-object v0

    sput-object v0, Lcom/dubaocheng/toolkit/PeerProfileCache;->NETWORK:[Ljava/lang/String;

    .line 18
    return-void
.end method

.method private constructor <init>()V
    .locals 0

    .line 19
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    return-void
.end method

.method private static expired(Lorg/json/JSONObject;I)Z
    .locals 3

    .line 45
    const/4 v0, 0x1

    if-nez p0, :cond_0

    return v0

    .line 46
    :cond_0
    const-string v1, "network"

    invoke-virtual {p0, v1}, Lorg/json/JSONObject;->optJSONObject(Ljava/lang/String;)Lorg/json/JSONObject;

    move-result-object v1

    .line 47
    if-eqz v1, :cond_1

    const-string v2, "friend"

    invoke-virtual {v1, v2}, Lorg/json/JSONObject;->optBoolean(Ljava/lang/String;)Z

    move-result v2

    if-eqz v2, :cond_1

    const-string v2, "blocked"

    invoke-virtual {v1, v2}, Lorg/json/JSONObject;->optBoolean(Ljava/lang/String;)Z

    move-result v1

    if-eqz v1, :cond_2

    :cond_1
    const-string v1, "day"

    invoke-virtual {p0, v1}, Lorg/json/JSONObject;->optInt(Ljava/lang/String;)I

    move-result p0

    if-eq p0, p1, :cond_2

    return v0

    :cond_2
    const/4 p0, 0x0

    return p0
.end method

.method private static declared-synchronized finishedSweep()V
    .locals 2

    const-class v0, Lcom/dubaocheng/toolkit/PeerProfileCache;

    monitor-enter v0

    .line 85
    const/4 v1, 0x0

    :try_start_0
    sput-boolean v1, Lcom/dubaocheng/toolkit/PeerProfileCache;->sweeping:Z
    :try_end_0
    .catchall {:try_start_0 .. :try_end_0} :catchall_0

    monitor-exit v0

    return-void

    .line 85
    :catchall_0
    move-exception v1

    monitor-exit v0

    throw v1
.end method

.method private static id(Ljava/lang/String;)Z
    .locals 1

    .line 22
    if-eqz p0, :cond_0

    const-string v0, "[a-z0-9_]{3,32}"

    invoke-virtual {p0, v0}, Ljava/lang/String;->matches(Ljava/lang/String;)Z

    move-result p0

    if-eqz p0, :cond_0

    const/4 p0, 0x1

    return p0

    :cond_0
    const/4 p0, 0x0

    return p0
.end method

.method static synthetic lambda$0(Landroid/content/Context;)V
    .locals 2

    .line 79
    :try_start_0
    invoke-static {}, Ljava/lang/System;->currentTimeMillis()J

    move-result-wide v0

    invoke-static {v0, v1}, Lcom/dubaocheng/toolkit/PeerProfileCache;->localDay(J)I

    move-result v0

    invoke-static {p0, v0}, Lcom/dubaocheng/toolkit/PeerProfileCache;->sweep(Landroid/content/Context;I)V
    :try_end_0
    .catchall {:try_start_0 .. :try_end_0} :catchall_0

    .line 80
    invoke-static {}, Lcom/dubaocheng/toolkit/PeerProfileCache;->finishedSweep()V

    .line 81
    return-void

    .line 80
    :catchall_0
    move-exception p0

    invoke-static {}, Lcom/dubaocheng/toolkit/PeerProfileCache;->finishedSweep()V

    throw p0
.end method

.method static localDay(J)I
    .locals 2

    .line 26
    invoke-static {}, Ljava/util/Calendar;->getInstance()Ljava/util/Calendar;

    move-result-object v0

    .line 27
    invoke-virtual {v0, p0, p1}, Ljava/util/Calendar;->setTimeInMillis(J)V

    .line 28
    const/4 p0, 0x1

    invoke-virtual {v0, p0}, Ljava/util/Calendar;->get(I)I

    move-result p1

    mul-int/lit16 p1, p1, 0x2710

    const/4 v1, 0x2

    invoke-virtual {v0, v1}, Ljava/util/Calendar;->get(I)I

    move-result v1

    add-int/2addr v1, p0

    mul-int/lit8 v1, v1, 0x64

    add-int/2addr p1, v1

    const/4 p0, 0x5

    invoke-virtual {v0, p0}, Ljava/util/Calendar;->get(I)I

    move-result p0

    add-int/2addr p1, p0

    return p1
.end method

.method static declared-synchronized onResume(Landroid/content/Context;)V
    .locals 3

    const-class v0, Lcom/dubaocheng/toolkit/PeerProfileCache;

    monitor-enter v0

    .line 72
    :try_start_0
    sget-boolean v1, Lcom/dubaocheng/toolkit/PeerProfileCache;->sweeping:Z
    :try_end_0
    .catchall {:try_start_0 .. :try_end_0} :catchall_0

    if-eqz v1, :cond_0

    monitor-exit v0

    return-void

    .line 73
    :cond_0
    :try_start_1
    invoke-virtual {p0}, Landroid/content/Context;->getApplicationContext()Landroid/content/Context;

    move-result-object p0

    .line 74
    invoke-static {}, Ljava/lang/System;->currentTimeMillis()J

    move-result-wide v1

    invoke-static {v1, v2}, Lcom/dubaocheng/toolkit/PeerProfileCache;->localDay(J)I

    move-result v1

    .line 75
    sget v2, Lcom/dubaocheng/toolkit/PeerProfileCache;->sweptDay:I
    :try_end_1
    .catchall {:try_start_1 .. :try_end_1} :catchall_0

    if-ne v2, v1, :cond_1

    monitor-exit v0

    return-void

    .line 76
    :cond_1
    const/4 v1, 0x1

    :try_start_2
    sput-boolean v1, Lcom/dubaocheng/toolkit/PeerProfileCache;->sweeping:Z
    :try_end_2
    .catchall {:try_start_2 .. :try_end_2} :catchall_0

    .line 78
    :try_start_3
    new-instance v1, Ljava/lang/Thread;

    new-instance v2, Lcom/dubaocheng/toolkit/PeerProfileCache$$ExternalSyntheticLambda0;

    invoke-direct {v2, p0}, Lcom/dubaocheng/toolkit/PeerProfileCache$$ExternalSyntheticLambda0;-><init>(Landroid/content/Context;)V

    .line 81
    const-string p0, "peer-profile-prune"

    .line 78
    invoke-direct {v1, v2, p0}, Ljava/lang/Thread;-><init>(Ljava/lang/Runnable;Ljava/lang/String;)V

    .line 81
    invoke-virtual {v1}, Ljava/lang/Thread;->start()V
    :try_end_3
    .catch Ljava/lang/RuntimeException; {:try_start_3 .. :try_end_3} :catch_0
    .catchall {:try_start_3 .. :try_end_3} :catchall_0

    goto :goto_0

    .line 82
    :catch_0
    move-exception p0

    const/4 p0, 0x0

    :try_start_4
    sput-boolean p0, Lcom/dubaocheng/toolkit/PeerProfileCache;->sweeping:Z
    :try_end_4
    .catchall {:try_start_4 .. :try_end_4} :catchall_0

    :goto_0
    nop

    .line 83
    monitor-exit v0

    return-void

    .line 71
    :catchall_0
    move-exception p0

    monitor-exit v0

    throw p0
.end method

.method private static parse(Ljava/lang/Object;)Lorg/json/JSONObject;
    .locals 3

    .line 34
    instance-of v0, p0, Ljava/lang/String;

    const/4 v1, 0x0

    if-eqz v0, :cond_1

    move-object v0, p0

    check-cast v0, Ljava/lang/String;

    invoke-virtual {v0}, Ljava/lang/String;->length()I

    move-result v0

    const/16 v2, 0x6000

    if-le v0, v2, :cond_0

    goto :goto_0

    .line 35
    :cond_0
    :try_start_0
    new-instance v0, Lorg/json/JSONObject;

    check-cast p0, Ljava/lang/String;

    invoke-direct {v0, p0}, Lorg/json/JSONObject;-><init>(Ljava/lang/String;)V
    :try_end_0
    .catch Ljava/lang/Exception; {:try_start_0 .. :try_end_0} :catch_0

    return-object v0

    .line 36
    :catch_0
    move-exception p0

    return-object v1

    .line 34
    :cond_1
    :goto_0
    return-object v1
.end method

.method private static prefs(Landroid/content/Context;)Landroid/content/SharedPreferences;
    .locals 2

    .line 31
    const-string v0, "tongchat_peer_profile_v1"

    const/4 v1, 0x0

    invoke-virtual {p0, v0, v1}, Landroid/content/Context;->getSharedPreferences(Ljava/lang/String;I)Landroid/content/SharedPreferences;

    move-result-object p0

    return-object p0
.end method

.method static read(Lcom/dubaocheng/toolkit/MainActivity;Ljava/lang/String;Ljava/lang/String;)Lorg/json/JSONObject;
    .locals 6

    .line 88
    invoke-static {p0}, Lcom/dubaocheng/toolkit/PeerProfileCache;->viewer(Lcom/dubaocheng/toolkit/MainActivity;)Ljava/lang/String;

    move-result-object v1

    invoke-static {}, Ljava/lang/System;->currentTimeMillis()J

    move-result-wide v4

    move-object v0, p0

    move-object v2, p1

    move-object v3, p2

    invoke-static/range {v0 .. v5}, Lcom/dubaocheng/toolkit/PeerProfileCache;->readAt(Landroid/content/Context;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;J)Lorg/json/JSONObject;

    move-result-object p0

    return-object p0
.end method

.method static declared-synchronized readAt(Landroid/content/Context;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;J)Lorg/json/JSONObject;
    .locals 3

    const-class v0, Lcom/dubaocheng/toolkit/PeerProfileCache;

    monitor-enter v0

    .line 92
    :try_start_0
    invoke-static {p1}, Lcom/dubaocheng/toolkit/PeerProfileCache;->id(Ljava/lang/String;)Z

    move-result v1

    const/4 v2, 0x0

    if-eqz v1, :cond_3

    invoke-static {p2}, Lcom/dubaocheng/toolkit/PeerProfileCache;->id(Ljava/lang/String;)Z

    move-result v1

    if-eqz v1, :cond_3

    invoke-virtual {p1, p2}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v1
    :try_end_0
    .catchall {:try_start_0 .. :try_end_0} :catchall_0

    if-eqz v1, :cond_0

    goto :goto_0

    .line 94
    :cond_0
    :try_start_1
    invoke-static {p4, p5}, Lcom/dubaocheng/toolkit/PeerProfileCache;->localDay(J)I

    move-result p4

    .line 95
    invoke-static {p0, p4}, Lcom/dubaocheng/toolkit/PeerProfileCache;->sweep(Landroid/content/Context;I)V

    .line 96
    invoke-static {p0}, Lcom/dubaocheng/toolkit/PeerProfileCache;->prefs(Landroid/content/Context;)Landroid/content/SharedPreferences;

    move-result-object p0

    .line 97
    new-instance p5, Ljava/lang/StringBuilder;

    invoke-static {p1}, Ljava/lang/String;->valueOf(Ljava/lang/Object;)Ljava/lang/String;

    move-result-object p1

    invoke-direct {p5, p1}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    const-string p1, ":"

    invoke-virtual {p5, p1}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object p1

    invoke-virtual {p1, p2}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object p1

    invoke-virtual {p1}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object p1

    .line 98
    const-string p2, ""

    invoke-interface {p0, p1, p2}, Landroid/content/SharedPreferences;->getString(Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;

    move-result-object p2

    invoke-static {p2}, Lcom/dubaocheng/toolkit/PeerProfileCache;->parse(Ljava/lang/Object;)Lorg/json/JSONObject;

    move-result-object p2

    .line 99
    invoke-static {p2, p4}, Lcom/dubaocheng/toolkit/PeerProfileCache;->expired(Lorg/json/JSONObject;I)Z

    move-result p4

    if-eqz p4, :cond_2

    .line 100
    if-eqz p2, :cond_1

    invoke-interface {p0}, Landroid/content/SharedPreferences;->edit()Landroid/content/SharedPreferences$Editor;

    move-result-object p0

    invoke-interface {p0, p1}, Landroid/content/SharedPreferences$Editor;->remove(Ljava/lang/String;)Landroid/content/SharedPreferences$Editor;

    move-result-object p0

    invoke-interface {p0}, Landroid/content/SharedPreferences$Editor;->apply()V
    :try_end_1
    .catch Ljava/lang/RuntimeException; {:try_start_1 .. :try_end_1} :catch_0
    .catchall {:try_start_1 .. :try_end_1} :catchall_0

    .line 101
    :cond_1
    monitor-exit v0

    return-object v2

    .line 103
    :cond_2
    :try_start_2
    invoke-virtual {p2, p3}, Lorg/json/JSONObject;->optJSONObject(Ljava/lang/String;)Lorg/json/JSONObject;

    move-result-object p0
    :try_end_2
    .catch Ljava/lang/RuntimeException; {:try_start_2 .. :try_end_2} :catch_0
    .catchall {:try_start_2 .. :try_end_2} :catchall_0

    monitor-exit v0

    return-object p0

    .line 104
    :catch_0
    move-exception p0

    monitor-exit v0

    return-object v2

    .line 92
    :cond_3
    :goto_0
    monitor-exit v0

    return-object v2

    .line 91
    :catchall_0
    move-exception p0

    monitor-exit v0

    throw p0
.end method

.method static readPreview(Lcom/dubaocheng/toolkit/MainActivity;Ljava/lang/String;)Lorg/json/JSONArray;
    .locals 1

    .line 139
    const-string v0, "preview"

    invoke-static {p0, p1, v0}, Lcom/dubaocheng/toolkit/PeerProfileCache;->read(Lcom/dubaocheng/toolkit/MainActivity;Ljava/lang/String;Ljava/lang/String;)Lorg/json/JSONObject;

    move-result-object p0

    .line 140
    if-nez p0, :cond_0

    const/4 p0, 0x0

    goto :goto_0

    :cond_0
    const-string p1, "items"

    invoke-virtual {p0, p1}, Lorg/json/JSONObject;->optJSONArray(Ljava/lang/String;)Lorg/json/JSONArray;

    move-result-object p0

    :goto_0
    return-object p0
.end method

.method static saveNetwork(Lcom/dubaocheng/toolkit/MainActivity;Ljava/lang/String;Lorg/json/JSONObject;)V
    .locals 7

    .line 112
    invoke-static {p0}, Lcom/dubaocheng/toolkit/PeerProfileCache;->viewer(Lcom/dubaocheng/toolkit/MainActivity;)Ljava/lang/String;

    move-result-object v1

    const-string v3, "network"

    invoke-static {}, Ljava/lang/System;->currentTimeMillis()J

    move-result-wide v5

    move-object v0, p0

    move-object v2, p1

    move-object v4, p2

    invoke-static/range {v0 .. v6}, Lcom/dubaocheng/toolkit/PeerProfileCache;->storeAt(Landroid/content/Context;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Lorg/json/JSONObject;J)V

    .line 113
    return-void
.end method

.method static declared-synchronized savePreview(Lcom/dubaocheng/toolkit/MainActivity;Ljava/lang/String;Lorg/json/JSONArray;)V
    .locals 6

    const-class v0, Lcom/dubaocheng/toolkit/PeerProfileCache;

    monitor-enter v0

    .line 144
    :try_start_0
    invoke-static {p0}, Lcom/dubaocheng/toolkit/PeerProfileCache;->viewer(Lcom/dubaocheng/toolkit/MainActivity;)Ljava/lang/String;

    move-result-object v1

    .line 145
    invoke-static {v1}, Lcom/dubaocheng/toolkit/PeerProfileCache;->id(Ljava/lang/String;)Z

    move-result v2

    if-eqz v2, :cond_4

    invoke-static {p1}, Lcom/dubaocheng/toolkit/PeerProfileCache;->id(Ljava/lang/String;)Z

    move-result v2

    if-eqz v2, :cond_4

    invoke-virtual {v1, p1}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v2
    :try_end_0
    .catchall {:try_start_0 .. :try_end_0} :catchall_0

    if-nez v2, :cond_4

    if-nez p2, :cond_0

    goto/16 :goto_1

    .line 147
    :cond_0
    :try_start_1
    invoke-static {}, Ljava/lang/System;->currentTimeMillis()J

    move-result-wide v2

    invoke-static {v2, v3}, Lcom/dubaocheng/toolkit/PeerProfileCache;->localDay(J)I

    move-result v2

    .line 148
    invoke-static {p0, v2}, Lcom/dubaocheng/toolkit/PeerProfileCache;->sweep(Landroid/content/Context;I)V

    .line 149
    invoke-static {p0}, Lcom/dubaocheng/toolkit/PeerProfileCache;->prefs(Landroid/content/Context;)Landroid/content/SharedPreferences;

    move-result-object p0

    .line 150
    new-instance v3, Ljava/lang/StringBuilder;

    invoke-static {v1}, Ljava/lang/String;->valueOf(Ljava/lang/Object;)Ljava/lang/String;

    move-result-object v1

    invoke-direct {v3, v1}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    const-string v1, ":"

    invoke-virtual {v3, v1}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v1

    invoke-virtual {v1, p1}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object p1

    invoke-virtual {p1}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object p1

    .line 151
    const-string v1, ""

    invoke-interface {p0, p1, v1}, Landroid/content/SharedPreferences;->getString(Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v1

    invoke-static {v1}, Lcom/dubaocheng/toolkit/PeerProfileCache;->parse(Ljava/lang/Object;)Lorg/json/JSONObject;

    move-result-object v1

    .line 152
    invoke-static {v1, v2}, Lcom/dubaocheng/toolkit/PeerProfileCache;->expired(Lorg/json/JSONObject;I)Z

    move-result v3

    if-eqz v3, :cond_1

    new-instance v1, Lorg/json/JSONObject;

    invoke-direct {v1}, Lorg/json/JSONObject;-><init>()V

    .line 153
    :cond_1
    const-string v3, "network"

    invoke-virtual {v1, v3}, Lorg/json/JSONObject;->optJSONObject(Ljava/lang/String;)Lorg/json/JSONObject;

    move-result-object v3

    .line 154
    if-eqz v3, :cond_2

    const-string v4, "blocked"

    invoke-virtual {v3, v4}, Lorg/json/JSONObject;->optBoolean(Ljava/lang/String;)Z

    move-result v3
    :try_end_1
    .catch Ljava/lang/Exception; {:try_start_1 .. :try_end_1} :catch_0
    .catchall {:try_start_1 .. :try_end_1} :catchall_0

    if-eqz v3, :cond_2

    monitor-exit v0

    return-void

    .line 155
    :cond_2
    :try_start_2
    const-string v3, "preview"

    new-instance v4, Lorg/json/JSONObject;

    invoke-direct {v4}, Lorg/json/JSONObject;-><init>()V

    const-string v5, "items"

    invoke-virtual {v4, v5, p2}, Lorg/json/JSONObject;->put(Ljava/lang/String;Ljava/lang/Object;)Lorg/json/JSONObject;

    move-result-object p2

    invoke-virtual {v1, v3, p2}, Lorg/json/JSONObject;->put(Ljava/lang/String;Ljava/lang/Object;)Lorg/json/JSONObject;

    move-result-object p2

    const-string v3, "day"

    invoke-virtual {p2, v3, v2}, Lorg/json/JSONObject;->put(Ljava/lang/String;I)Lorg/json/JSONObject;

    .line 156
    invoke-virtual {v1}, Lorg/json/JSONObject;->toString()Ljava/lang/String;

    move-result-object p2

    .line 157
    invoke-virtual {p2}, Ljava/lang/String;->length()I

    move-result v1

    const/16 v2, 0x6000

    if-gt v1, v2, :cond_3

    invoke-interface {p0}, Landroid/content/SharedPreferences;->edit()Landroid/content/SharedPreferences$Editor;

    move-result-object p0

    invoke-interface {p0, p1, p2}, Landroid/content/SharedPreferences$Editor;->putString(Ljava/lang/String;Ljava/lang/String;)Landroid/content/SharedPreferences$Editor;

    move-result-object p0

    invoke-interface {p0}, Landroid/content/SharedPreferences$Editor;->apply()V
    :try_end_2
    .catch Ljava/lang/Exception; {:try_start_2 .. :try_end_2} :catch_0
    .catchall {:try_start_2 .. :try_end_2} :catchall_0

    goto :goto_0

    .line 158
    :catch_0
    move-exception p0

    :goto_0
    nop

    .line 159
    :cond_3
    monitor-exit v0

    return-void

    .line 145
    :cond_4
    :goto_1
    monitor-exit v0

    return-void

    .line 143
    :catchall_0
    move-exception p0

    monitor-exit v0

    throw p0
.end method

.method static saveProfile(Lcom/dubaocheng/toolkit/MainActivity;Ljava/lang/String;Lorg/json/JSONObject;)V
    .locals 7

    .line 108
    invoke-static {p0}, Lcom/dubaocheng/toolkit/PeerProfileCache;->viewer(Lcom/dubaocheng/toolkit/MainActivity;)Ljava/lang/String;

    move-result-object v1

    const-string v3, "profile"

    invoke-static {}, Ljava/lang/System;->currentTimeMillis()J

    move-result-wide v5

    move-object v0, p0

    move-object v2, p1

    move-object v4, p2

    invoke-static/range {v0 .. v6}, Lcom/dubaocheng/toolkit/PeerProfileCache;->storeAt(Landroid/content/Context;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Lorg/json/JSONObject;J)V

    .line 109
    return-void
.end method

.method static declared-synchronized storeAt(Landroid/content/Context;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Lorg/json/JSONObject;J)V
    .locals 7

    const-class v0, Lcom/dubaocheng/toolkit/PeerProfileCache;

    monitor-enter v0

    .line 116
    :try_start_0
    invoke-static {p1}, Lcom/dubaocheng/toolkit/PeerProfileCache;->id(Ljava/lang/String;)Z

    move-result v1

    if-eqz v1, :cond_b

    invoke-static {p2}, Lcom/dubaocheng/toolkit/PeerProfileCache;->id(Ljava/lang/String;)Z

    move-result v1

    if-eqz v1, :cond_b

    invoke-virtual {p1, p2}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v1

    if-nez v1, :cond_b

    if-nez p4, :cond_0

    goto/16 :goto_4

    .line 117
    :cond_0
    const-string v1, "username"

    invoke-virtual {p4, v1}, Lorg/json/JSONObject;->optString(Ljava/lang/String;)Ljava/lang/String;

    move-result-object v1

    invoke-virtual {p2, v1}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v1

    if-eqz v1, :cond_a

    const-string v1, "self"

    invoke-virtual {p4, v1}, Lorg/json/JSONObject;->optBoolean(Ljava/lang/String;)Z

    move-result v1

    if-eqz v1, :cond_1

    goto/16 :goto_3

    .line 118
    :cond_1
    const-string v1, "network"

    invoke-virtual {v1, p3}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v1

    .line 119
    if-eqz v1, :cond_3

    const-string v2, "friend"

    invoke-virtual {p4, v2}, Lorg/json/JSONObject;->opt(Ljava/lang/String;)Ljava/lang/Object;

    move-result-object v2

    instance-of v2, v2, Ljava/lang/Boolean;

    if-eqz v2, :cond_2

    const-string v2, "following_count"

    invoke-virtual {p4, v2}, Lorg/json/JSONObject;->has(Ljava/lang/String;)Z

    move-result v2

    if-eqz v2, :cond_2

    const-string v2, "follower_count"

    invoke-virtual {p4, v2}, Lorg/json/JSONObject;->has(Ljava/lang/String;)Z

    move-result v2
    :try_end_0
    .catchall {:try_start_0 .. :try_end_0} :catchall_0

    if-nez v2, :cond_3

    :cond_2
    monitor-exit v0

    return-void

    .line 121
    :cond_3
    :try_start_1
    invoke-static {p5, p6}, Lcom/dubaocheng/toolkit/PeerProfileCache;->localDay(J)I

    move-result p5

    .line 122
    invoke-static {p0, p5}, Lcom/dubaocheng/toolkit/PeerProfileCache;->sweep(Landroid/content/Context;I)V

    .line 123
    invoke-static {p0}, Lcom/dubaocheng/toolkit/PeerProfileCache;->prefs(Landroid/content/Context;)Landroid/content/SharedPreferences;

    move-result-object p0

    .line 124
    new-instance p6, Ljava/lang/StringBuilder;

    invoke-static {p1}, Ljava/lang/String;->valueOf(Ljava/lang/Object;)Ljava/lang/String;

    move-result-object p1

    invoke-direct {p6, p1}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    const-string p1, ":"

    invoke-virtual {p6, p1}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object p1

    invoke-virtual {p1, p2}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object p1

    invoke-virtual {p1}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object p1

    .line 125
    const-string p2, ""

    invoke-interface {p0, p1, p2}, Landroid/content/SharedPreferences;->getString(Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;

    move-result-object p2

    invoke-static {p2}, Lcom/dubaocheng/toolkit/PeerProfileCache;->parse(Ljava/lang/Object;)Lorg/json/JSONObject;

    move-result-object p2

    .line 126
    invoke-static {p2, p5}, Lcom/dubaocheng/toolkit/PeerProfileCache;->expired(Lorg/json/JSONObject;I)Z

    move-result p6

    if-eqz p6, :cond_4

    new-instance p2, Lorg/json/JSONObject;

    invoke-direct {p2}, Lorg/json/JSONObject;-><init>()V

    .line 127
    :cond_4
    new-instance p6, Lorg/json/JSONObject;

    invoke-direct {p6}, Lorg/json/JSONObject;-><init>()V

    .line 128
    if-eqz v1, :cond_5

    sget-object v2, Lcom/dubaocheng/toolkit/PeerProfileCache;->NETWORK:[Ljava/lang/String;

    goto :goto_0

    :cond_5
    sget-object v2, Lcom/dubaocheng/toolkit/PeerProfileCache;->PROFILE:[Ljava/lang/String;

    :goto_0
    array-length v3, v2

    const/4 v4, 0x0

    :goto_1
    if-lt v4, v3, :cond_7

    .line 131
    invoke-virtual {p2, p3, p6}, Lorg/json/JSONObject;->put(Ljava/lang/String;Ljava/lang/Object;)Lorg/json/JSONObject;

    move-result-object p3

    const-string p4, "day"

    invoke-virtual {p3, p4, p5}, Lorg/json/JSONObject;->put(Ljava/lang/String;I)Lorg/json/JSONObject;

    .line 132
    if-eqz v1, :cond_6

    const-string p3, "blocked"

    invoke-virtual {p6, p3}, Lorg/json/JSONObject;->optBoolean(Ljava/lang/String;)Z

    move-result p3

    if-eqz p3, :cond_6

    const-string p3, "preview"

    invoke-virtual {p2, p3}, Lorg/json/JSONObject;->remove(Ljava/lang/String;)Ljava/lang/Object;

    .line 133
    :cond_6
    invoke-virtual {p2}, Lorg/json/JSONObject;->toString()Ljava/lang/String;

    move-result-object p2

    .line 134
    invoke-virtual {p2}, Ljava/lang/String;->length()I

    move-result p3

    const/16 p4, 0x6000

    if-gt p3, p4, :cond_9

    invoke-interface {p0}, Landroid/content/SharedPreferences;->edit()Landroid/content/SharedPreferences$Editor;

    move-result-object p0

    invoke-interface {p0, p1, p2}, Landroid/content/SharedPreferences$Editor;->putString(Ljava/lang/String;Ljava/lang/String;)Landroid/content/SharedPreferences$Editor;

    move-result-object p0

    invoke-interface {p0}, Landroid/content/SharedPreferences$Editor;->apply()V

    goto :goto_2

    .line 128
    :cond_7
    aget-object v5, v2, v4

    .line 129
    invoke-virtual {p4, v5}, Lorg/json/JSONObject;->has(Ljava/lang/String;)Z

    move-result v6

    if-eqz v6, :cond_8

    invoke-virtual {p4, v5}, Lorg/json/JSONObject;->isNull(Ljava/lang/String;)Z

    move-result v6

    if-nez v6, :cond_8

    invoke-virtual {p4, v5}, Lorg/json/JSONObject;->get(Ljava/lang/String;)Ljava/lang/Object;

    move-result-object v6

    invoke-virtual {p6, v5, v6}, Lorg/json/JSONObject;->put(Ljava/lang/String;Ljava/lang/Object;)Lorg/json/JSONObject;
    :try_end_1
    .catch Ljava/lang/Exception; {:try_start_1 .. :try_end_1} :catch_0
    .catchall {:try_start_1 .. :try_end_1} :catchall_0

    .line 128
    :cond_8
    add-int/lit8 v4, v4, 0x1

    goto :goto_1

    .line 135
    :catch_0
    move-exception p0

    :goto_2
    nop

    .line 136
    :cond_9
    monitor-exit v0

    return-void

    .line 117
    :cond_a
    :goto_3
    monitor-exit v0

    return-void

    .line 116
    :cond_b
    :goto_4
    monitor-exit v0

    return-void

    .line 115
    :catchall_0
    move-exception p0

    monitor-exit v0

    throw p0
.end method

.method private static declared-synchronized sweep(Landroid/content/Context;I)V
    .locals 5

    const-class v0, Lcom/dubaocheng/toolkit/PeerProfileCache;

    monitor-enter v0

    .line 51
    :try_start_0
    sget v1, Lcom/dubaocheng/toolkit/PeerProfileCache;->sweptDay:I
    :try_end_0
    .catchall {:try_start_0 .. :try_end_0} :catchall_0

    if-ne v1, p1, :cond_0

    monitor-exit v0

    return-void

    .line 53
    :cond_0
    :try_start_1
    invoke-static {p0}, Lcom/dubaocheng/toolkit/PeerProfileCache;->prefs(Landroid/content/Context;)Landroid/content/SharedPreferences;

    move-result-object v1

    .line 54
    invoke-interface {v1}, Landroid/content/SharedPreferences;->edit()Landroid/content/SharedPreferences$Editor;

    move-result-object v2

    .line 55
    invoke-interface {v1}, Landroid/content/SharedPreferences;->getAll()Ljava/util/Map;

    move-result-object v1

    invoke-interface {v1}, Ljava/util/Map;->entrySet()Ljava/util/Set;

    move-result-object v1

    invoke-interface {v1}, Ljava/util/Set;->iterator()Ljava/util/Iterator;

    move-result-object v1

    :cond_1
    :goto_0
    invoke-interface {v1}, Ljava/util/Iterator;->hasNext()Z

    move-result v3

    if-nez v3, :cond_4

    .line 58
    invoke-interface {v2}, Landroid/content/SharedPreferences$Editor;->apply()V

    .line 61
    const-string v1, "bowen_chat_v2"

    const/4 v2, 0x0

    invoke-virtual {p0, v1, v2}, Landroid/content/Context;->getSharedPreferences(Ljava/lang/String;I)Landroid/content/SharedPreferences;

    move-result-object p0

    .line 62
    invoke-interface {p0}, Landroid/content/SharedPreferences;->edit()Landroid/content/SharedPreferences$Editor;

    move-result-object v1

    .line 63
    invoke-interface {p0}, Landroid/content/SharedPreferences;->getAll()Ljava/util/Map;

    move-result-object p0

    invoke-interface {p0}, Ljava/util/Map;->keySet()Ljava/util/Set;

    move-result-object p0

    invoke-interface {p0}, Ljava/util/Set;->iterator()Ljava/util/Iterator;

    move-result-object p0

    :cond_2
    :goto_1
    invoke-interface {p0}, Ljava/util/Iterator;->hasNext()Z

    move-result v2

    if-nez v2, :cond_3

    .line 66
    invoke-interface {v1}, Landroid/content/SharedPreferences$Editor;->apply()V

    .line 67
    sput p1, Lcom/dubaocheng/toolkit/PeerProfileCache;->sweptDay:I

    goto :goto_2

    .line 63
    :cond_3
    invoke-interface {p0}, Ljava/util/Iterator;->next()Ljava/lang/Object;

    move-result-object v2

    check-cast v2, Ljava/lang/String;

    .line 64
    const-string v3, "[a-z0-9_]{3,32}:profile:[a-z0-9_]{3,32}"

    invoke-virtual {v2, v3}, Ljava/lang/String;->matches(Ljava/lang/String;)Z

    move-result v3

    if-eqz v3, :cond_2

    invoke-interface {v1, v2}, Landroid/content/SharedPreferences$Editor;->remove(Ljava/lang/String;)Landroid/content/SharedPreferences$Editor;

    goto :goto_1

    .line 55
    :cond_4
    invoke-interface {v1}, Ljava/util/Iterator;->next()Ljava/lang/Object;

    move-result-object v3

    check-cast v3, Ljava/util/Map$Entry;

    .line 56
    invoke-interface {v3}, Ljava/util/Map$Entry;->getValue()Ljava/lang/Object;

    move-result-object v4

    invoke-static {v4}, Lcom/dubaocheng/toolkit/PeerProfileCache;->parse(Ljava/lang/Object;)Lorg/json/JSONObject;

    move-result-object v4

    invoke-static {v4, p1}, Lcom/dubaocheng/toolkit/PeerProfileCache;->expired(Lorg/json/JSONObject;I)Z

    move-result v4

    if-eqz v4, :cond_1

    invoke-interface {v3}, Ljava/util/Map$Entry;->getKey()Ljava/lang/Object;

    move-result-object v3

    check-cast v3, Ljava/lang/String;

    invoke-interface {v2, v3}, Landroid/content/SharedPreferences$Editor;->remove(Ljava/lang/String;)Landroid/content/SharedPreferences$Editor;
    :try_end_1
    .catch Ljava/lang/RuntimeException; {:try_start_1 .. :try_end_1} :catch_0
    .catchall {:try_start_1 .. :try_end_1} :catchall_0

    goto :goto_0

    .line 68
    :catch_0
    move-exception p0

    :goto_2
    nop

    .line 69
    monitor-exit v0

    return-void

    .line 50
    :catchall_0
    move-exception p0

    monitor-exit v0

    throw p0
.end method

.method private static viewer(Lcom/dubaocheng/toolkit/MainActivity;)Ljava/lang/String;
    .locals 1

    .line 40
    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/MainActivity;->loggedIn()Z

    move-result v0

    if-eqz v0, :cond_1

    iget-object v0, p0, Lcom/dubaocheng/toolkit/MainActivity;->api:Lcom/dubaocheng/toolkit/Api;

    if-nez v0, :cond_0

    goto :goto_0

    .line 41
    :cond_0
    iget-object p0, p0, Lcom/dubaocheng/toolkit/MainActivity;->api:Lcom/dubaocheng/toolkit/Api;

    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/Api;->username()Ljava/lang/String;

    move-result-object p0

    return-object p0

    .line 40
    :cond_1
    :goto_0
    const/4 p0, 0x0

    return-object p0
.end method

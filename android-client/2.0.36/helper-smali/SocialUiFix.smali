.class final Lcom/dubaocheng/toolkit/SocialUiFix;
.super Ljava/lang/Object;
.source "SocialUiFix.java"


# annotations
.annotation system Ldalvik/annotation/MemberClasses;
    value = {
        Lcom/dubaocheng/toolkit/SocialUiFix$Bell;
    }
.end annotation


# static fields
.field private static final PORTRAITS:Ljava/util/concurrent/ExecutorService;

.field private static final UI:Landroid/os/Handler;

.field private static final ownRefresh:Ljava/util/WeakHashMap;
    .annotation system Ldalvik/annotation/Signature;
        value = {
            "Ljava/util/WeakHashMap<",
            "Lcom/dubaocheng/toolkit/Api;",
            "Ljava/util/LinkedHashMap<",
            "Ljava/lang/String;",
            "Ljava/lang/Long;",
            ">;>;"
        }
    .end annotation
.end field


# direct methods
.method static constructor <clinit>()V
    .locals 2

    .line 20
    new-instance v0, Landroid/os/Handler;

    invoke-static {}, Landroid/os/Looper;->getMainLooper()Landroid/os/Looper;

    move-result-object v1

    invoke-direct {v0, v1}, Landroid/os/Handler;-><init>(Landroid/os/Looper;)V

    sput-object v0, Lcom/dubaocheng/toolkit/SocialUiFix;->UI:Landroid/os/Handler;

    .line 21
    invoke-static {}, Ljava/util/concurrent/Executors;->newSingleThreadExecutor()Ljava/util/concurrent/ExecutorService;

    move-result-object v0

    sput-object v0, Lcom/dubaocheng/toolkit/SocialUiFix;->PORTRAITS:Ljava/util/concurrent/ExecutorService;

    .line 22
    new-instance v0, Ljava/util/WeakHashMap;

    invoke-direct {v0}, Ljava/util/WeakHashMap;-><init>()V

    sput-object v0, Lcom/dubaocheng/toolkit/SocialUiFix;->ownRefresh:Ljava/util/WeakHashMap;

    return-void
.end method

.method constructor <init>()V
    .locals 0

    .line 19
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    return-void
.end method

.method static bell(Landroid/widget/TextView;I)V
    .locals 6

    .line 93
    invoke-virtual {p0}, Landroid/widget/TextView;->getResources()Landroid/content/res/Resources;

    move-result-object v0

    invoke-virtual {v0}, Landroid/content/res/Resources;->getDisplayMetrics()Landroid/util/DisplayMetrics;

    move-result-object v0

    iget v0, v0, Landroid/util/DisplayMetrics;->density:F

    .line 94
    const/high16 v1, 0x41b00000    # 22.0f

    mul-float/2addr v1, v0

    invoke-static {v1}, Ljava/lang/Math;->round(F)I

    move-result v1

    .line 95
    new-instance v2, Lcom/dubaocheng/toolkit/SocialUiFix$Bell;

    invoke-virtual {p0}, Landroid/widget/TextView;->getCurrentTextColor()I

    move-result v3

    const/4 v4, 0x0

    if-lez p1, :cond_0

    const/4 v5, 0x1

    goto :goto_0

    :cond_0
    move v5, v4

    :goto_0
    invoke-direct {v2, v3, v5}, Lcom/dubaocheng/toolkit/SocialUiFix$Bell;-><init>(IZ)V

    .line 96
    invoke-virtual {v2, v4, v4, v1, v1}, Landroid/graphics/drawable/Drawable;->setBounds(IIII)V

    .line 97
    const/4 v1, 0x0

    invoke-virtual {p0, v2, v1, v1, v1}, Landroid/widget/TextView;->setCompoundDrawablesRelative(Landroid/graphics/drawable/Drawable;Landroid/graphics/drawable/Drawable;Landroid/graphics/drawable/Drawable;Landroid/graphics/drawable/Drawable;)V

    .line 98
    const/high16 v1, 0x40e00000    # 7.0f

    mul-float/2addr v0, v1

    invoke-static {v0}, Ljava/lang/Math;->round(F)I

    move-result v0

    invoke-virtual {p0, v0}, Landroid/widget/TextView;->setCompoundDrawablePadding(I)V

    .line 99
    const-string v0, "\u4e92\u52a8\u6d88\u606f"

    invoke-virtual {p0, v0}, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V

    .line 100
    if-lez p1, :cond_1

    new-instance v0, Ljava/lang/StringBuilder;

    const-string v1, "\u4e92\u52a8\u6d88\u606f\uff0c"

    invoke-direct {v0, v1}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    invoke-virtual {v0, p1}, Ljava/lang/StringBuilder;->append(I)Ljava/lang/StringBuilder;

    move-result-object p1

    const-string v0, " \u6761\u672a\u8bfb"

    invoke-virtual {p1, v0}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object p1

    invoke-virtual {p1}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v0

    :cond_1
    invoke-virtual {p0, v0}, Landroid/widget/TextView;->setContentDescription(Ljava/lang/CharSequence;)V

    .line 101
    return-void
.end method

.method static cachedName(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;
    .locals 2

    .line 29
    invoke-static {p1}, Lcom/dubaocheng/toolkit/SocialUiFix;->handle(Ljava/lang/String;)Z

    move-result v0

    if-nez v0, :cond_0

    return-object p2

    .line 30
    :cond_0
    iget-object p0, p0, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    const-string v0, "profile"

    invoke-static {p0, p1, v0}, Lcom/dubaocheng/toolkit/PeerProfileCache;->read(Lcom/dubaocheng/toolkit/MainActivity;Ljava/lang/String;Ljava/lang/String;)Lorg/json/JSONObject;

    move-result-object p0

    .line 31
    if-eqz p0, :cond_4

    const-string v0, "username"

    invoke-virtual {p0, v0, p1}, Lorg/json/JSONObject;->optString(Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v0

    invoke-virtual {p1, v0}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result p1

    if-nez p1, :cond_1

    goto :goto_2

    .line 32
    :cond_1
    const-string p1, "nickname"

    invoke-virtual {p0, p1}, Lorg/json/JSONObject;->isNull(Ljava/lang/String;)Z

    move-result v0

    const-string v1, ""

    if-eqz v0, :cond_2

    goto :goto_0

    :cond_2
    invoke-virtual {p0, p1, v1}, Lorg/json/JSONObject;->optString(Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;

    move-result-object p0

    invoke-virtual {p0}, Ljava/lang/String;->trim()Ljava/lang/String;

    move-result-object v1

    .line 33
    :goto_0
    invoke-virtual {v1}, Ljava/lang/String;->isEmpty()Z

    move-result p0

    if-eqz p0, :cond_3

    goto :goto_1

    :cond_3
    move-object p2, v1

    :goto_1
    return-object p2

    .line 31
    :cond_4
    :goto_2
    return-object p2
.end method

.method private static handle(Ljava/lang/String;)Z
    .locals 1

    .line 25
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

.method static synthetic lambda$0(JLcom/dubaocheng/toolkit/Api;Ljava/lang/String;Ljava/io/File;Ljava/lang/String;Ljava/util/Map;Ljava/lang/String;Ljava/util/Map;)V
    .locals 11

    .line 62
    move-object v0, p3

    invoke-virtual {p2}, Lcom/dubaocheng/toolkit/Api;->chatGeneration()J

    move-result-wide v1

    cmp-long v1, p0, v1

    if-nez v1, :cond_2

    invoke-virtual {p2}, Lcom/dubaocheng/toolkit/Api;->username()Ljava/lang/String;

    move-result-object v1

    invoke-virtual {p3, v1}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v1

    if-nez v1, :cond_0

    goto :goto_0

    .line 63
    :cond_0
    new-instance v1, Ljava/io/File;

    new-instance v2, Ljava/io/File;

    move-object v3, p4

    invoke-direct {v2, p4, p3}, Ljava/io/File;-><init>(Ljava/io/File;Ljava/lang/String;)V

    new-instance v3, Ljava/lang/StringBuilder;

    invoke-static/range {p5 .. p5}, Ljava/lang/String;->valueOf(Ljava/lang/Object;)Ljava/lang/String;

    move-result-object v4

    invoke-direct {v3, v4}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    const-string v4, ".jpg"

    invoke-virtual {v3, v4}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v3

    invoke-virtual {v3}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v3

    invoke-direct {v1, v2, v3}, Ljava/io/File;-><init>(Ljava/io/File;Ljava/lang/String;)V

    .line 64
    invoke-virtual {v1}, Ljava/io/File;->isFile()Z

    move-result v2

    if-eqz v2, :cond_1

    const-wide/16 v2, 0x1

    invoke-virtual {v1, v2, v3}, Ljava/io/File;->setLastModified(J)Z

    .line 65
    :cond_1
    monitor-enter p6

    :try_start_0
    invoke-interface/range {p6 .. p7}, Ljava/util/Map;->remove(Ljava/lang/Object;)Ljava/lang/Object;

    monitor-exit p6
    :try_end_0
    .catchall {:try_start_0 .. :try_end_0} :catchall_0

    .line 66
    sget-object v9, Lcom/dubaocheng/toolkit/SocialUiFix;->UI:Landroid/os/Handler;

    new-instance v10, Lcom/dubaocheng/toolkit/SocialUiFix$$ExternalSyntheticLambda2;

    move-object v1, v10

    move-wide v2, p0

    move-object v4, p2

    move-object v5, p3

    move-object/from16 v6, p8

    move-object/from16 v7, p7

    move-object/from16 v8, p5

    invoke-direct/range {v1 .. v8}, Lcom/dubaocheng/toolkit/SocialUiFix$$ExternalSyntheticLambda2;-><init>(JLcom/dubaocheng/toolkit/Api;Ljava/lang/String;Ljava/util/Map;Ljava/lang/String;Ljava/lang/String;)V

    invoke-virtual {v9, v10}, Landroid/os/Handler;->post(Ljava/lang/Runnable;)Z

    .line 76
    return-void

    .line 65
    :catchall_0
    move-exception v0

    :try_start_1
    monitor-exit p6
    :try_end_1
    .catchall {:try_start_1 .. :try_end_1} :catchall_0

    throw v0

    .line 62
    :cond_2
    :goto_0
    return-void
.end method

.method static synthetic lambda$1(JLcom/dubaocheng/toolkit/Api;Ljava/lang/String;Ljava/util/Map;Ljava/lang/String;Ljava/lang/String;)V
    .locals 2

    .line 67
    invoke-virtual {p2}, Lcom/dubaocheng/toolkit/Api;->chatGeneration()J

    move-result-wide v0

    cmp-long p0, p0, v0

    if-nez p0, :cond_3

    invoke-virtual {p2}, Lcom/dubaocheng/toolkit/Api;->username()Ljava/lang/String;

    move-result-object p0

    invoke-virtual {p3, p0}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result p0

    if-nez p0, :cond_0

    goto :goto_0

    .line 69
    :cond_0
    invoke-interface {p4}, Ljava/util/Map;->entrySet()Ljava/util/Set;

    move-result-object p0

    invoke-interface {p0}, Ljava/util/Set;->iterator()Ljava/util/Iterator;

    move-result-object p0

    :cond_1
    invoke-interface {p0}, Ljava/util/Iterator;->hasNext()Z

    move-result p1

    if-nez p1, :cond_2

    .line 75
    return-void

    .line 69
    :cond_2
    invoke-interface {p0}, Ljava/util/Iterator;->next()Ljava/lang/Object;

    move-result-object p1

    check-cast p1, Ljava/util/Map$Entry;

    .line 70
    invoke-interface {p1}, Ljava/util/Map$Entry;->getValue()Ljava/lang/Object;

    move-result-object p3

    invoke-virtual {p5, p3}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result p3

    if-eqz p3, :cond_1

    invoke-interface {p1}, Ljava/util/Map$Entry;->getKey()Ljava/lang/Object;

    move-result-object p3

    if-eqz p3, :cond_1

    .line 71
    invoke-interface {p1}, Ljava/util/Map$Entry;->getKey()Ljava/lang/Object;

    move-result-object p0

    check-cast p0, Landroid/widget/ImageView;

    invoke-virtual {p2, p0, p6}, Lcom/dubaocheng/toolkit/Api;->avatar(Landroid/widget/ImageView;Ljava/lang/String;)V

    .line 72
    return-void

    .line 67
    :cond_3
    :goto_0
    return-void
.end method

.method static synthetic lambda$2(JLcom/dubaocheng/toolkit/Api;Ljava/util/Map;Ljava/lang/String;Landroid/graphics/Bitmap;)V
    .locals 2

    .line 82
    invoke-virtual {p2}, Lcom/dubaocheng/toolkit/Api;->chatGeneration()J

    move-result-wide v0

    cmp-long p0, p0, v0

    if-nez p0, :cond_4

    invoke-virtual {p2}, Lcom/dubaocheng/toolkit/Api;->signedIn()Z

    move-result p0

    if-nez p0, :cond_0

    goto :goto_2

    .line 83
    :cond_0
    new-instance p0, Ljava/util/ArrayList;

    invoke-direct {p0}, Ljava/util/ArrayList;-><init>()V

    .line 84
    invoke-interface {p3}, Ljava/util/Map;->entrySet()Ljava/util/Set;

    move-result-object p1

    invoke-interface {p1}, Ljava/util/Set;->iterator()Ljava/util/Iterator;

    move-result-object p1

    :cond_1
    :goto_0
    invoke-interface {p1}, Ljava/util/Iterator;->hasNext()Z

    move-result p2

    if-nez p2, :cond_3

    .line 88
    invoke-virtual {p0}, Ljava/util/ArrayList;->iterator()Ljava/util/Iterator;

    move-result-object p2

    :goto_1
    invoke-interface {p2}, Ljava/util/Iterator;->hasNext()Z

    move-result p0

    if-nez p0, :cond_2

    .line 89
    return-void

    .line 88
    :cond_2
    invoke-interface {p2}, Ljava/util/Iterator;->next()Ljava/lang/Object;

    move-result-object p0

    check-cast p0, Landroid/widget/ImageView;

    invoke-virtual {p0, p5}, Landroid/widget/ImageView;->setImageBitmap(Landroid/graphics/Bitmap;)V

    goto :goto_1

    .line 84
    :cond_3
    invoke-interface {p1}, Ljava/util/Iterator;->next()Ljava/lang/Object;

    move-result-object p2

    check-cast p2, Ljava/util/Map$Entry;

    .line 85
    invoke-interface {p2}, Ljava/util/Map$Entry;->getKey()Ljava/lang/Object;

    move-result-object p3

    check-cast p3, Landroid/widget/ImageView;

    .line 86
    if-eqz p3, :cond_1

    invoke-interface {p2}, Ljava/util/Map$Entry;->getValue()Ljava/lang/Object;

    move-result-object p2

    invoke-virtual {p4, p2}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result p2

    if-eqz p2, :cond_1

    invoke-virtual {p0, p3}, Ljava/util/ArrayList;->add(Ljava/lang/Object;)Z

    goto :goto_0

    .line 82
    :cond_4
    :goto_2
    return-void
.end method

.method static publishPortrait(Lcom/dubaocheng/toolkit/Api;Ljava/util/Map;Ljava/lang/String;Landroid/graphics/Bitmap;J)V
    .locals 9
    .annotation system Ldalvik/annotation/Signature;
        value = {
            "(",
            "Lcom/dubaocheng/toolkit/Api;",
            "Ljava/util/Map<",
            "Landroid/widget/ImageView;",
            "Ljava/lang/String;",
            ">;",
            "Ljava/lang/String;",
            "Landroid/graphics/Bitmap;",
            "J)V"
        }
    .end annotation

    .line 81
    sget-object v0, Lcom/dubaocheng/toolkit/SocialUiFix;->UI:Landroid/os/Handler;

    new-instance v8, Lcom/dubaocheng/toolkit/SocialUiFix$$ExternalSyntheticLambda1;

    move-object v1, v8

    move-wide v2, p4

    move-object v4, p0

    move-object v5, p1

    move-object v6, p2

    move-object v7, p3

    invoke-direct/range {v1 .. v7}, Lcom/dubaocheng/toolkit/SocialUiFix$$ExternalSyntheticLambda1;-><init>(JLcom/dubaocheng/toolkit/Api;Ljava/util/Map;Ljava/lang/String;Landroid/graphics/Bitmap;)V

    invoke-virtual {v0, v8}, Landroid/os/Handler;->post(Ljava/lang/Runnable;)Z

    .line 90
    return-void
.end method

.method static refresh(Lcom/dubaocheng/toolkit/Api;Ljava/lang/String;Ljava/io/File;Ljava/util/Map;Ljava/util/Map;)V
    .locals 12
    .annotation system Ldalvik/annotation/Signature;
        value = {
            "(",
            "Lcom/dubaocheng/toolkit/Api;",
            "Ljava/lang/String;",
            "Ljava/io/File;",
            "Ljava/util/Map<",
            "Ljava/lang/String;",
            "Ljava/lang/Long;",
            ">;",
            "Ljava/util/Map<",
            "Landroid/widget/ImageView;",
            "Ljava/lang/String;",
            ">;)V"
        }
    .end annotation

    .line 57
    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/Api;->username()Ljava/lang/String;

    move-result-object v4

    .line 58
    invoke-static {v4}, Lcom/dubaocheng/toolkit/SocialUiFix;->handle(Ljava/lang/String;)Z

    move-result v0

    if-eqz v0, :cond_1

    invoke-static {p1}, Lcom/dubaocheng/toolkit/SocialUiFix;->handle(Ljava/lang/String;)Z

    move-result v0

    if-nez v0, :cond_0

    goto :goto_0

    .line 59
    :cond_0
    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/Api;->chatGeneration()J

    move-result-wide v1

    .line 60
    new-instance v0, Ljava/lang/StringBuilder;

    invoke-static {v4}, Ljava/lang/String;->valueOf(Ljava/lang/Object;)Ljava/lang/String;

    move-result-object v3

    invoke-direct {v0, v3}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    const-string v3, "/"

    invoke-virtual {v0, v3}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v0

    move-object v6, p1

    invoke-virtual {v0, p1}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v0

    invoke-virtual {v0}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v8

    .line 61
    sget-object v10, Lcom/dubaocheng/toolkit/SocialUiFix;->PORTRAITS:Ljava/util/concurrent/ExecutorService;

    new-instance v11, Lcom/dubaocheng/toolkit/SocialUiFix$$ExternalSyntheticLambda0;

    move-object v0, v11

    move-object v3, p0

    move-object v5, p2

    move-object v7, p3

    move-object/from16 v9, p4

    invoke-direct/range {v0 .. v9}, Lcom/dubaocheng/toolkit/SocialUiFix$$ExternalSyntheticLambda0;-><init>(JLcom/dubaocheng/toolkit/Api;Ljava/lang/String;Ljava/io/File;Ljava/lang/String;Ljava/util/Map;Ljava/lang/String;Ljava/util/Map;)V

    invoke-interface {v10, v11}, Ljava/util/concurrent/ExecutorService;->execute(Ljava/lang/Runnable;)V

    .line 77
    return-void

    .line 58
    :cond_1
    :goto_0
    return-void
.end method

.method static refreshSelfOnChat(Lcom/dubaocheng/toolkit/ChatUi;)V
    .locals 9

    .line 39
    iget-object p0, p0, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    iget-object p0, p0, Lcom/dubaocheng/toolkit/MainActivity;->api:Lcom/dubaocheng/toolkit/Api;

    .line 40
    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/Api;->username()Ljava/lang/String;

    move-result-object v0

    .line 41
    invoke-static {v0}, Lcom/dubaocheng/toolkit/SocialUiFix;->handle(Ljava/lang/String;)Z

    move-result v1

    if-nez v1, :cond_0

    return-void

    .line 42
    :cond_0
    sget-object v1, Lcom/dubaocheng/toolkit/SocialUiFix;->ownRefresh:Ljava/util/WeakHashMap;

    invoke-virtual {v1, p0}, Ljava/util/WeakHashMap;->get(Ljava/lang/Object;)Ljava/lang/Object;

    move-result-object v1

    check-cast v1, Ljava/util/LinkedHashMap;

    .line 43
    if-nez v1, :cond_1

    new-instance v1, Ljava/util/LinkedHashMap;

    invoke-direct {v1}, Ljava/util/LinkedHashMap;-><init>()V

    sget-object v2, Lcom/dubaocheng/toolkit/SocialUiFix;->ownRefresh:Ljava/util/WeakHashMap;

    invoke-virtual {v2, p0, v1}, Ljava/util/WeakHashMap;->put(Ljava/lang/Object;Ljava/lang/Object;)Ljava/lang/Object;

    .line 44
    :cond_1
    invoke-static {}, Landroid/os/SystemClock;->elapsedRealtime()J

    move-result-wide v2

    .line 45
    new-instance v4, Ljava/lang/StringBuilder;

    invoke-static {v0}, Ljava/lang/String;->valueOf(Ljava/lang/Object;)Ljava/lang/String;

    move-result-object v5

    invoke-direct {v4, v5}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    const-string v5, "/"

    invoke-virtual {v4, v5}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v4

    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/Api;->chatGeneration()J

    move-result-wide v5

    invoke-virtual {v4, v5, v6}, Ljava/lang/StringBuilder;->append(J)Ljava/lang/StringBuilder;

    move-result-object v4

    invoke-virtual {v4}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v4

    .line 46
    invoke-virtual {v1, v4}, Ljava/util/LinkedHashMap;->get(Ljava/lang/Object;)Ljava/lang/Object;

    move-result-object v5

    check-cast v5, Ljava/lang/Long;

    .line 47
    if-eqz v5, :cond_2

    invoke-virtual {v5}, Ljava/lang/Long;->longValue()J

    move-result-wide v5

    sub-long v5, v2, v5

    const-wide/32 v7, 0xea60

    cmp-long v5, v5, v7

    if-gez v5, :cond_2

    return-void

    .line 48
    :cond_2
    invoke-virtual {v1}, Ljava/util/LinkedHashMap;->size()I

    move-result v5

    const/16 v6, 0x10

    if-lt v5, v6, :cond_3

    invoke-virtual {v1}, Ljava/util/LinkedHashMap;->clear()V

    .line 49
    :cond_3
    invoke-static {v2, v3}, Ljava/lang/Long;->valueOf(J)Ljava/lang/Long;

    move-result-object v2

    invoke-virtual {v1, v4, v2}, Ljava/util/LinkedHashMap;->put(Ljava/lang/Object;Ljava/lang/Object;)Ljava/lang/Object;

    .line 50
    invoke-virtual {p0, v0}, Lcom/dubaocheng/toolkit/Api;->refreshAvatar(Ljava/lang/String;)V

    .line 51
    return-void
.end method

.method static submitPortrait(Ljava/lang/Runnable;)V
    .locals 1

    .line 36
    sget-object v0, Lcom/dubaocheng/toolkit/SocialUiFix;->PORTRAITS:Ljava/util/concurrent/ExecutorService;

    invoke-interface {v0, p0}, Ljava/util/concurrent/ExecutorService;->execute(Ljava/lang/Runnable;)V

    return-void
.end method

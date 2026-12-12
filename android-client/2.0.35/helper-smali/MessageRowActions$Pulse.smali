.class final Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;
.super Ljava/lang/Object;
.source "MessageRowActions.java"

# interfaces
.implements Ljava/lang/Runnable;


# annotations
.annotation system Ldalvik/annotation/EnclosingClass;
    value = Lcom/dubaocheng/toolkit/MessageRowActions;
.end annotation

.annotation system Ldalvik/annotation/InnerClass;
    accessFlags = 0x1a
    name = "Pulse"
.end annotation


# instance fields
.field final gen:J

.field final owner:Ljava/lang/String;

.field final peer:Ljava/lang/String;

.field final ui:Lcom/dubaocheng/toolkit/ChatUi;


# direct methods
.method constructor <init>(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;Ljava/lang/String;)V
    .locals 0

    .line 378
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    iput-object p1, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->ui:Lcom/dubaocheng/toolkit/ChatUi;

    iput-object p2, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->peer:Ljava/lang/String;

    iput-object p3, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->owner:Ljava/lang/String;

    iget-object p1, p1, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    iget-object p1, p1, Lcom/dubaocheng/toolkit/MainActivity;->api:Lcom/dubaocheng/toolkit/Api;

    invoke-virtual {p1}, Lcom/dubaocheng/toolkit/Api;->chatGeneration()J

    move-result-wide p1

    iput-wide p1, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->gen:J

    return-void
.end method

.method private later(J)V
    .locals 1

    .line 382
    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->active()Z

    move-result v0

    if-eqz v0, :cond_0

    invoke-static {}, Lcom/dubaocheng/toolkit/MessageRowActions;->access$2()Landroid/os/Handler;

    move-result-object v0

    invoke-virtual {v0, p0, p1, p2}, Landroid/os/Handler;->postDelayed(Ljava/lang/Runnable;J)Z

    goto :goto_0

    :cond_0
    invoke-static {}, Lcom/dubaocheng/toolkit/MessageRowActions;->access$0()Ljava/util/WeakHashMap;

    move-result-object p1

    iget-object p2, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->ui:Lcom/dubaocheng/toolkit/ChatUi;

    invoke-virtual {p1, p2}, Ljava/util/WeakHashMap;->get(Ljava/lang/Object;)Ljava/lang/Object;

    move-result-object p1

    if-ne p1, p0, :cond_1

    invoke-static {}, Lcom/dubaocheng/toolkit/MessageRowActions;->access$0()Ljava/util/WeakHashMap;

    move-result-object p1

    iget-object p2, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->ui:Lcom/dubaocheng/toolkit/ChatUi;

    invoke-virtual {p1, p2}, Ljava/util/WeakHashMap;->remove(Ljava/lang/Object;)Ljava/lang/Object;

    :cond_1
    :goto_0
    return-void
.end method


# virtual methods
.method active()Z
    .locals 4

    .line 379
    iget-object v0, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->ui:Lcom/dubaocheng/toolkit/ChatUi;

    invoke-virtual {v0}, Lcom/dubaocheng/toolkit/ChatUi;->actionsRoot()Landroid/view/View;

    move-result-object v0

    invoke-static {}, Lcom/dubaocheng/toolkit/MessageRowActions;->access$0()Ljava/util/WeakHashMap;

    move-result-object v1

    iget-object v2, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->ui:Lcom/dubaocheng/toolkit/ChatUi;

    invoke-virtual {v1, v2}, Ljava/util/WeakHashMap;->get(Ljava/lang/Object;)Ljava/lang/Object;

    move-result-object v1

    if-ne v1, p0, :cond_0

    if-eqz v0, :cond_0

    invoke-virtual {v0}, Landroid/view/View;->isAttachedToWindow()Z

    move-result v0

    if-eqz v0, :cond_0

    .line 380
    iget-object v0, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->ui:Lcom/dubaocheng/toolkit/ChatUi;

    invoke-virtual {v0}, Lcom/dubaocheng/toolkit/ChatUi;->actionsPaused()Z

    move-result v0

    if-nez v0, :cond_0

    iget-wide v0, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->gen:J

    iget-object v2, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->ui:Lcom/dubaocheng/toolkit/ChatUi;

    iget-object v2, v2, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    iget-object v2, v2, Lcom/dubaocheng/toolkit/MainActivity;->api:Lcom/dubaocheng/toolkit/Api;

    invoke-virtual {v2}, Lcom/dubaocheng/toolkit/Api;->chatGeneration()J

    move-result-wide v2

    cmp-long v0, v0, v2

    if-nez v0, :cond_0

    iget-object v0, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->owner:Ljava/lang/String;

    iget-object v1, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->ui:Lcom/dubaocheng/toolkit/ChatUi;

    invoke-static {v1}, Lcom/dubaocheng/toolkit/MessageRowActions;->access$1(Lcom/dubaocheng/toolkit/ChatUi;)Ljava/lang/String;

    move-result-object v1

    invoke-virtual {v0, v1}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v0

    if-eqz v0, :cond_0

    iget-object v0, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->peer:Ljava/lang/String;

    iget-object v1, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->ui:Lcom/dubaocheng/toolkit/ChatUi;

    iget-object v1, v1, Lcom/dubaocheng/toolkit/ChatUi;->activePeer:Ljava/lang/String;

    invoke-virtual {v0, v1}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v0

    if-eqz v0, :cond_0

    .line 381
    iget-object v0, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->ui:Lcom/dubaocheng/toolkit/ChatUi;

    iget-object v0, v0, Lcom/dubaocheng/toolkit/ChatUi;->detailMode:Ljava/lang/String;

    const-string v1, "chat"

    invoke-virtual {v1, v0}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v0

    if-eqz v0, :cond_0

    const/4 v0, 0x1

    return v0

    :cond_0
    const/4 v0, 0x0

    return v0
.end method

.method synthetic lambda$0$com-dubaocheng-toolkit-MessageRowActions$Pulse(Lorg/json/JSONObject;Ljava/lang/String;)V
    .locals 8

    .line 387
    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->active()Z

    move-result v0

    if-nez v0, :cond_0

    const-wide/16 p1, 0x0

    invoke-direct {p0, p1, p2}, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->later(J)V

    return-void

    .line 389
    :cond_0
    const/16 v0, 0x708

    const/16 v1, 0x1194

    if-nez p1, :cond_1

    const/4 v2, 0x0

    goto :goto_0

    :cond_1
    :try_start_0
    const-string v2, "messages"

    invoke-virtual {p1, v2}, Lorg/json/JSONObject;->optJSONArray(Ljava/lang/String;)Lorg/json/JSONArray;

    move-result-object v2

    .line 390
    :goto_0
    if-nez v2, :cond_2

    if-eqz p1, :cond_2

    const-string v2, "items"

    invoke-virtual {p1, v2}, Lorg/json/JSONObject;->optJSONArray(Ljava/lang/String;)Lorg/json/JSONArray;

    move-result-object v2

    move-object v5, v2

    goto :goto_1

    .line 391
    :cond_2
    move-object v5, v2

    :goto_1
    if-eqz v5, :cond_3

    .line 392
    iget-object v2, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->ui:Lcom/dubaocheng/toolkit/ChatUi;

    iget-object v2, v2, Lcom/dubaocheng/toolkit/ChatUi;->disk:Lcom/dubaocheng/toolkit/ChatHistory;

    iget-object v3, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->owner:Ljava/lang/String;

    iget-object v4, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->peer:Ljava/lang/String;

    const/4 v6, 0x1

    const/4 v7, 0x0

    invoke-virtual/range {v2 .. v7}, Lcom/dubaocheng/toolkit/ChatHistory;->ingest(Ljava/lang/String;Ljava/lang/String;Lorg/json/JSONArray;ZZ)V

    .line 393
    iget-object v2, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->ui:Lcom/dubaocheng/toolkit/ChatUi;

    iget-object v2, v2, Lcom/dubaocheng/toolkit/ChatUi;->disk:Lcom/dubaocheng/toolkit/ChatHistory;

    iget-object v3, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->owner:Ljava/lang/String;

    iget-object v4, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->peer:Ljava/lang/String;

    invoke-static {v2, v3, v4, p1}, Lcom/dubaocheng/toolkit/MessageRowActions;->stored(Lcom/dubaocheng/toolkit/ChatHistory;Ljava/lang/String;Ljava/lang/String;Lorg/json/JSONObject;)V

    .line 394
    iget-object v2, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->ui:Lcom/dubaocheng/toolkit/ChatUi;

    iget-boolean v2, v2, Lcom/dubaocheng/toolkit/ChatUi;->sending:Z

    if-nez v2, :cond_3

    iget-object v2, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->ui:Lcom/dubaocheng/toolkit/ChatUi;

    invoke-static {v2, p1}, Lcom/dubaocheng/toolkit/MessageRowActions;->reconcile(Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;)V

    iget-object p1, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->ui:Lcom/dubaocheng/toolkit/ChatUi;

    const/4 v2, 0x0

    invoke-virtual {p1, v2}, Lcom/dubaocheng/toolkit/ChatUi;->reloadHistory(Z)V
    :try_end_0
    .catchall {:try_start_0 .. :try_end_0} :catchall_0

    .line 396
    nop

    :cond_3
    if-nez p2, :cond_4

    goto :goto_2

    :cond_4
    move v0, v1

    :goto_2
    int-to-long p1, v0

    invoke-direct {p0, p1, p2}, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->later(J)V

    .line 397
    return-void

    .line 396
    :catchall_0
    move-exception p1

    if-nez p2, :cond_5

    goto :goto_3

    :cond_5
    move v0, v1

    :goto_3
    int-to-long v0, v0

    invoke-direct {p0, v0, v1}, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->later(J)V

    throw p1
.end method

.method public run()V
    .locals 3

    .line 384
    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->active()Z

    move-result v0

    if-nez v0, :cond_1

    invoke-static {}, Lcom/dubaocheng/toolkit/MessageRowActions;->access$0()Ljava/util/WeakHashMap;

    move-result-object v0

    iget-object v1, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->ui:Lcom/dubaocheng/toolkit/ChatUi;

    invoke-virtual {v0, v1}, Ljava/util/WeakHashMap;->get(Ljava/lang/Object;)Ljava/lang/Object;

    move-result-object v0

    if-ne v0, p0, :cond_0

    invoke-static {}, Lcom/dubaocheng/toolkit/MessageRowActions;->access$0()Ljava/util/WeakHashMap;

    move-result-object v0

    iget-object v1, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->ui:Lcom/dubaocheng/toolkit/ChatUi;

    invoke-virtual {v0, v1}, Ljava/util/WeakHashMap;->remove(Ljava/lang/Object;)Ljava/lang/Object;

    :cond_0
    return-void

    .line 385
    :cond_1
    iget-object v0, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->ui:Lcom/dubaocheng/toolkit/ChatUi;

    iget-boolean v0, v0, Lcom/dubaocheng/toolkit/ChatUi;->sending:Z

    if-eqz v0, :cond_2

    const-wide/16 v0, 0x1f4

    invoke-direct {p0, v0, v1}, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->later(J)V

    return-void

    .line 386
    :cond_2
    iget-object v0, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->ui:Lcom/dubaocheng/toolkit/ChatUi;

    iget-object v0, v0, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    iget-object v0, v0, Lcom/dubaocheng/toolkit/MainActivity;->api:Lcom/dubaocheng/toolkit/Api;

    new-instance v1, Ljava/lang/StringBuilder;

    const-string v2, "/api/direct-messages?ai_sessions=1&peer="

    invoke-direct {v1, v2}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    iget-object v2, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->peer:Ljava/lang/String;

    invoke-static {v2}, Lcom/dubaocheng/toolkit/MessageRowActions;->aiPeer(Ljava/lang/String;)Ljava/lang/String;

    move-result-object v2

    invoke-virtual {v1, v2}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v1

    invoke-virtual {v1}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v1

    new-instance v2, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse$$ExternalSyntheticLambda0;

    invoke-direct {v2, p0}, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse$$ExternalSyntheticLambda0;-><init>(Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;)V

    invoke-virtual {v0, v1, v2}, Lcom/dubaocheng/toolkit/Api;->get(Ljava/lang/String;Lcom/dubaocheng/toolkit/Api$Reply;)V

    .line 398
    return-void
.end method

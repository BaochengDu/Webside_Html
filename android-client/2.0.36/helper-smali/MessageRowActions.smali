.class final Lcom/dubaocheng/toolkit/MessageRowActions;
.super Ljava/lang/Object;
.source "MessageRowActions.java"


# annotations
.annotation system Ldalvik/annotation/MemberClasses;
    value = {
        Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;,
        Lcom/dubaocheng/toolkit/MessageRowActions$Quote;
    }
.end annotation


# static fields
.field private static final AI:Ljava/lang/String; = "/api/direct-messages?ai_sessions=1"

.field private static final DM:Ljava/lang/String; = "/api/direct-messages"

.field private static final DRAFT:Ljava/util/WeakHashMap;
    .annotation system Ldalvik/annotation/Signature;
        value = {
            "Ljava/util/WeakHashMap<",
            "Lcom/dubaocheng/toolkit/ChatUi;",
            "Lcom/dubaocheng/toolkit/MessageRowActions$Quote;",
            ">;"
        }
    .end annotation
.end field

.field private static final KEYS:[Ljava/lang/String;

.field private static final LATEST_JUMP:Ljava/util/WeakHashMap;
    .annotation system Ldalvik/annotation/Signature;
        value = {
            "Ljava/util/WeakHashMap<",
            "Lcom/dubaocheng/toolkit/ChatUi;",
            "Ljava/lang/Object;",
            ">;"
        }
    .end annotation
.end field

.field private static final MARKS:Ljava/util/WeakHashMap;
    .annotation system Ldalvik/annotation/Signature;
        value = {
            "Ljava/util/WeakHashMap<",
            "Landroid/view/View;",
            "Landroid/graphics/drawable/Drawable;",
            ">;"
        }
    .end annotation
.end field

.field private static final MESSAGE_TAG:I = 0x7e01058d

.field private static final PULSES:Ljava/util/WeakHashMap;
    .annotation system Ldalvik/annotation/Signature;
        value = {
            "Ljava/util/WeakHashMap<",
            "Lcom/dubaocheng/toolkit/ChatUi;",
            "Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;",
            ">;"
        }
    .end annotation
.end field

.field private static final QUOTE_LOOKUP:Ljava/util/concurrent/Executor;

.field private static final RECALL:Ljava/lang/String; = "\u6d88\u606f\u5df2\u64a4\u56de"

.field private static final UI:Landroid/os/Handler;


# direct methods
.method static constructor <clinit>()V
    .locals 4

    .line 38
    const-string v0, "edited_at"

    const-string v1, "recalled_at"

    const-string v2, "reply_to_id"

    const-string v3, "reply_preview"

    filled-new-array {v2, v3, v0, v1}, [Ljava/lang/String;

    move-result-object v0

    sput-object v0, Lcom/dubaocheng/toolkit/MessageRowActions;->KEYS:[Ljava/lang/String;

    .line 39
    new-instance v0, Ljava/util/WeakHashMap;

    invoke-direct {v0}, Ljava/util/WeakHashMap;-><init>()V

    sput-object v0, Lcom/dubaocheng/toolkit/MessageRowActions;->DRAFT:Ljava/util/WeakHashMap;

    .line 40
    new-instance v0, Ljava/util/WeakHashMap;

    invoke-direct {v0}, Ljava/util/WeakHashMap;-><init>()V

    sput-object v0, Lcom/dubaocheng/toolkit/MessageRowActions;->PULSES:Ljava/util/WeakHashMap;

    .line 41
    new-instance v0, Landroid/os/Handler;

    invoke-static {}, Landroid/os/Looper;->getMainLooper()Landroid/os/Looper;

    move-result-object v1

    invoke-direct {v0, v1}, Landroid/os/Handler;-><init>(Landroid/os/Looper;)V

    sput-object v0, Lcom/dubaocheng/toolkit/MessageRowActions;->UI:Landroid/os/Handler;

    .line 43
    invoke-static {}, Ljava/util/concurrent/Executors;->newSingleThreadExecutor()Ljava/util/concurrent/ExecutorService;

    move-result-object v0

    sput-object v0, Lcom/dubaocheng/toolkit/MessageRowActions;->QUOTE_LOOKUP:Ljava/util/concurrent/Executor;

    .line 44
    new-instance v0, Ljava/util/WeakHashMap;

    invoke-direct {v0}, Ljava/util/WeakHashMap;-><init>()V

    sput-object v0, Lcom/dubaocheng/toolkit/MessageRowActions;->LATEST_JUMP:Ljava/util/WeakHashMap;

    .line 45
    new-instance v0, Ljava/util/WeakHashMap;

    invoke-direct {v0}, Ljava/util/WeakHashMap;-><init>()V

    sput-object v0, Lcom/dubaocheng/toolkit/MessageRowActions;->MARKS:Ljava/util/WeakHashMap;

    return-void
.end method

.method constructor <init>()V
    .locals 0

    .line 34
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    return-void
.end method

.method static acceptedHuman(Lorg/json/JSONObject;Lorg/json/JSONObject;)V
    .locals 2

    .line 208
    const-string v0, "reply_to_id"

    invoke-static {p0, v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v1

    invoke-static {v1}, Lcom/dubaocheng/toolkit/ChatHistory;->id(Ljava/lang/String;)Z

    move-result v1

    if-eqz v1, :cond_2

    invoke-virtual {p1, v0}, Lorg/json/JSONObject;->has(Ljava/lang/String;)Z

    move-result v0

    if-eqz v0, :cond_0

    goto :goto_0

    .line 209
    :cond_0
    invoke-static {p0, p1}, Lcom/dubaocheng/toolkit/MessageRowActions;->copyReply(Lorg/json/JSONObject;Lorg/json/JSONObject;)V

    .line 210
    const-string v0, "reply_preview"

    invoke-static {p0, v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v1

    invoke-virtual {v1}, Ljava/lang/String;->isEmpty()Z

    move-result v1

    if-nez v1, :cond_1

    invoke-static {p0, v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object p0

    invoke-static {p1, v0, p0}, Lcom/dubaocheng/toolkit/MessageRowActions;->put(Lorg/json/JSONObject;Ljava/lang/String;Ljava/lang/Object;)V

    .line 211
    :cond_1
    return-void

    .line 208
    :cond_2
    :goto_0
    return-void
.end method

.method static synthetic access$0()Ljava/util/WeakHashMap;
    .locals 1

    .line 40
    sget-object v0, Lcom/dubaocheng/toolkit/MessageRowActions;->PULSES:Ljava/util/WeakHashMap;

    return-object v0
.end method

.method static synthetic access$1(Lcom/dubaocheng/toolkit/ChatUi;)Ljava/lang/String;
    .locals 0

    .line 68
    invoke-static {p0}, Lcom/dubaocheng/toolkit/MessageRowActions;->owner(Lcom/dubaocheng/toolkit/ChatUi;)Ljava/lang/String;

    move-result-object p0

    return-object p0
.end method

.method static synthetic access$2()Landroid/os/Handler;
    .locals 1

    .line 41
    sget-object v0, Lcom/dubaocheng/toolkit/MessageRowActions;->UI:Landroid/os/Handler;

    return-object v0
.end method

.method static synthetic access$3(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/ScrollView;Ljava/lang/String;Ljava/lang/String;JLjava/lang/Object;)Z
    .locals 0

    .line 337
    invoke-static/range {p0 .. p6}, Lcom/dubaocheng/toolkit/MessageRowActions;->sameJump(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/ScrollView;Ljava/lang/String;Ljava/lang/String;JLjava/lang/Object;)Z

    move-result p0

    return p0
.end method

.method static synthetic access$4(Landroid/widget/ScrollView;Ljava/lang/String;)Landroid/view/View;
    .locals 0

    .line 307
    invoke-static {p0, p1}, Lcom/dubaocheng/toolkit/MessageRowActions;->rendered(Landroid/widget/ScrollView;Ljava/lang/String;)Landroid/view/View;

    move-result-object p0

    return-object p0
.end method

.method static synthetic access$5(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/ScrollView;Landroid/view/View;)V
    .locals 0

    .line 317
    invoke-static {p0, p1, p2}, Lcom/dubaocheng/toolkit/MessageRowActions;->flash(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/ScrollView;Landroid/view/View;)V

    return-void
.end method

.method static aiOutgoing(Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;Lorg/json/JSONObject;)V
    .locals 4

    .line 213
    invoke-static {p0, p1}, Lcom/dubaocheng/toolkit/MessageRowActions;->prepareOutgoing(Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;)V

    .line 214
    const-string v0, "reply_preview"

    invoke-static {p1, v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object p1

    .line 215
    invoke-virtual {p1}, Ljava/lang/String;->isEmpty()Z

    move-result v0

    if-nez v0, :cond_2

    .line 216
    nop

    .line 217
    const-string v0, "question"

    invoke-virtual {p2, v0}, Lorg/json/JSONObject;->has(Ljava/lang/String;)Z

    move-result v1

    const-string v2, "\n"

    const-string v3, "\u3010\u5f15\u7528\u6d88\u606f\u3011"

    if-eqz v1, :cond_0

    new-instance v1, Ljava/lang/StringBuilder;

    invoke-direct {v1, v3}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    invoke-virtual {v1, p1}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object p1

    invoke-virtual {p1, v2}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object p1

    invoke-static {p2, v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v1

    invoke-virtual {p1, v1}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object p1

    invoke-virtual {p1}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object p1

    invoke-static {p2, v0, p1}, Lcom/dubaocheng/toolkit/MessageRowActions;->put(Lorg/json/JSONObject;Ljava/lang/String;Ljava/lang/Object;)V

    goto :goto_1

    .line 219
    :cond_0
    const-string v0, "messages"

    invoke-virtual {p2, v0}, Lorg/json/JSONObject;->optJSONArray(Ljava/lang/String;)Lorg/json/JSONArray;

    move-result-object p2

    .line 220
    if-nez p2, :cond_1

    const/4 p2, 0x0

    goto :goto_0

    :cond_1
    invoke-virtual {p2}, Lorg/json/JSONArray;->length()I

    move-result v0

    add-int/lit8 v0, v0, -0x1

    invoke-virtual {p2, v0}, Lorg/json/JSONArray;->optJSONObject(I)Lorg/json/JSONObject;

    move-result-object p2

    .line 221
    :goto_0
    if-eqz p2, :cond_2

    new-instance v0, Ljava/lang/StringBuilder;

    invoke-direct {v0, v3}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    invoke-virtual {v0, p1}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object p1

    invoke-virtual {p1, v2}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object p1

    const-string v0, "content"

    invoke-static {p2, v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v1

    invoke-virtual {p1, v1}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object p1

    invoke-virtual {p1}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object p1

    invoke-static {p2, v0, p1}, Lcom/dubaocheng/toolkit/MessageRowActions;->put(Lorg/json/JSONObject;Ljava/lang/String;Ljava/lang/Object;)V

    .line 224
    :cond_2
    :goto_1
    invoke-static {p0}, Lcom/dubaocheng/toolkit/MessageRowActions;->clear(Lcom/dubaocheng/toolkit/ChatUi;)V

    .line 225
    return-void
.end method

.method static aiPeer(Ljava/lang/String;)Ljava/lang/String;
    .locals 1

    .line 58
    const-string v0, "ai:help"

    invoke-virtual {v0, p0}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result p0

    if-eqz p0, :cond_0

    const-string p0, "help"

    goto :goto_0

    :cond_0
    const-string p0, "avatar"

    :goto_0
    return-object p0
.end method

.method private static channel(Lcom/dubaocheng/toolkit/ChatUi;)Ljava/lang/String;
    .locals 1

    .line 69
    iget-object v0, p0, Lcom/dubaocheng/toolkit/ChatUi;->activePeer:Ljava/lang/String;

    invoke-static {v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->isAI(Ljava/lang/String;)Z

    move-result v0

    if-eqz v0, :cond_0

    iget-object p0, p0, Lcom/dubaocheng/toolkit/ChatUi;->activePeer:Ljava/lang/String;

    goto :goto_0

    :cond_0
    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/ChatUi;->actionsThread()Ljava/lang/String;

    move-result-object p0

    :goto_0
    return-object p0
.end method

.method private static choice(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/LinearLayout;Landroid/widget/PopupWindow;Ljava/lang/String;Ljava/lang/String;Ljava/lang/Runnable;)V
    .locals 3

    .line 423
    new-instance v0, Ljava/lang/StringBuilder;

    invoke-static {p3}, Ljava/lang/String;->valueOf(Ljava/lang/Object;)Ljava/lang/String;

    move-result-object p3

    invoke-direct {v0, p3}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    const-string p3, "\n"

    invoke-virtual {v0, p3}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object p3

    invoke-virtual {p3, p4}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object p3

    invoke-virtual {p3}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object p3

    const/16 v0, 0xd

    const v1, -0x111112

    invoke-static {p0, p3, v0, v1}, Lcom/dubaocheng/toolkit/MessageRowActions;->text(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;II)Landroid/widget/TextView;

    move-result-object p3

    .line 424
    const/16 v0, 0x11

    invoke-virtual {p3, v0}, Landroid/widget/TextView;->setGravity(I)V

    invoke-virtual {p3, p4}, Landroid/widget/TextView;->setContentDescription(Ljava/lang/CharSequence;)V

    .line 425
    const/16 p4, 0x8

    invoke-virtual {p0, p4}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v0

    invoke-virtual {p0, p4}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v1

    invoke-virtual {p0, p4}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v2

    invoke-virtual {p0, p4}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result p4

    invoke-virtual {p3, v0, v1, v2, p4}, Landroid/widget/TextView;->setPadding(IIII)V

    .line 426
    new-instance p4, Landroid/widget/LinearLayout$LayoutParams;

    const/16 v0, 0x42

    invoke-virtual {p0, v0}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v0

    const/16 v1, 0x3d

    invoke-virtual {p0, v1}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result p0

    invoke-direct {p4, v0, p0}, Landroid/widget/LinearLayout$LayoutParams;-><init>(II)V

    invoke-virtual {p1, p3, p4}, Landroid/widget/LinearLayout;->addView(Landroid/view/View;Landroid/view/ViewGroup$LayoutParams;)V

    .line 427
    new-instance p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda5;

    invoke-direct {p0, p2, p5}, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda5;-><init>(Landroid/widget/PopupWindow;Ljava/lang/Runnable;)V

    invoke-virtual {p3, p0}, Landroid/widget/TextView;->setOnClickListener(Landroid/view/View$OnClickListener;)V

    .line 428
    return-void
.end method

.method static clear(Lcom/dubaocheng/toolkit/ChatUi;)V
    .locals 1

    .line 191
    sget-object v0, Lcom/dubaocheng/toolkit/MessageRowActions;->DRAFT:Ljava/util/WeakHashMap;

    invoke-virtual {v0, p0}, Ljava/util/WeakHashMap;->remove(Ljava/lang/Object;)Ljava/lang/Object;

    move-result-object p0

    check-cast p0, Lcom/dubaocheng/toolkit/MessageRowActions$Quote;

    .line 192
    if-eqz p0, :cond_0

    iget-object v0, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Quote;->bar:Landroid/widget/LinearLayout;

    invoke-virtual {v0}, Landroid/widget/LinearLayout;->getParent()Landroid/view/ViewParent;

    move-result-object v0

    instance-of v0, v0, Landroid/view/ViewGroup;

    if-eqz v0, :cond_0

    iget-object v0, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Quote;->bar:Landroid/widget/LinearLayout;

    invoke-virtual {v0}, Landroid/widget/LinearLayout;->getParent()Landroid/view/ViewParent;

    move-result-object v0

    check-cast v0, Landroid/view/ViewGroup;

    iget-object p0, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Quote;->bar:Landroid/widget/LinearLayout;

    invoke-virtual {v0, p0}, Landroid/view/ViewGroup;->removeView(Landroid/view/View;)V

    .line 193
    :cond_0
    return-void
.end method

.method static copyReply(Lorg/json/JSONObject;Lorg/json/JSONObject;)V
    .locals 2

    .line 205
    const-string v0, "reply_to_id"

    invoke-static {p0, v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v1

    invoke-static {v1}, Lcom/dubaocheng/toolkit/ChatHistory;->id(Ljava/lang/String;)Z

    move-result v1

    if-eqz v1, :cond_0

    invoke-static {p0, v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object p0

    invoke-static {p1, v0, p0}, Lcom/dubaocheng/toolkit/MessageRowActions;->put(Lorg/json/JSONObject;Ljava/lang/String;Ljava/lang/Object;)V

    .line 206
    :cond_0
    return-void
.end method

.method static decorate(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/LinearLayout;Lorg/json/JSONObject;)V
    .locals 16

    .line 232
    move-object/from16 v0, p0

    move-object/from16 v1, p1

    move-object/from16 v2, p2

    if-eqz v2, :cond_10

    if-nez v1, :cond_0

    goto/16 :goto_6

    .line 233
    :cond_0
    const-string v3, "mine"

    invoke-virtual {v2, v3}, Lorg/json/JSONObject;->optBoolean(Ljava/lang/String;)Z

    move-result v3

    .line 234
    const-string v4, "id"

    invoke-static {v2, v4}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v5

    .line 235
    invoke-static {v5}, Lcom/dubaocheng/toolkit/ChatHistory;->id(Ljava/lang/String;)Z

    move-result v6

    if-eqz v6, :cond_1

    const v6, 0x7e01058d

    invoke-virtual {v1, v6, v5}, Landroid/widget/LinearLayout;->setTag(ILjava/lang/Object;)V

    .line 236
    :cond_1
    invoke-static/range {p2 .. p2}, Lcom/dubaocheng/toolkit/MessageRowActions;->recall(Lorg/json/JSONObject;)Z

    move-result v5

    const/16 v6, 0xc

    const/4 v7, 0x0

    const/4 v8, -0x2

    if-eqz v5, :cond_3

    .line 237
    invoke-virtual/range {p1 .. p1}, Landroid/widget/LinearLayout;->removeAllViews()V

    .line 238
    const/16 v2, 0x11

    invoke-virtual {v1, v2}, Landroid/widget/LinearLayout;->setGravity(I)V

    .line 239
    if-eqz v3, :cond_2

    const-string v2, "\u4f60\u64a4\u56de\u4e86\u4e00\u6761\u6d88\u606f"

    goto :goto_0

    :cond_2
    new-instance v2, Ljava/lang/StringBuilder;

    invoke-virtual/range {p0 .. p0}, Lcom/dubaocheng/toolkit/ChatUi;->actionsName()Ljava/lang/String;

    move-result-object v3

    invoke-static {v3}, Ljava/lang/String;->valueOf(Ljava/lang/Object;)Ljava/lang/String;

    move-result-object v3

    invoke-direct {v2, v3}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    const-string v3, " \u64a4\u56de\u4e86\u4e00\u6761\u6d88\u606f"

    invoke-virtual {v2, v3}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v2

    invoke-virtual {v2}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v2

    :goto_0
    invoke-virtual/range {p0 .. p0}, Lcom/dubaocheng/toolkit/ChatUi;->muted()I

    move-result v3

    invoke-static {v0, v2, v6, v3}, Lcom/dubaocheng/toolkit/MessageRowActions;->text(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;II)Landroid/widget/TextView;

    move-result-object v2

    .line 240
    const/4 v3, 0x5

    invoke-virtual {v0, v3}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v4

    invoke-virtual {v0, v3}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v0

    invoke-virtual {v2, v7, v4, v7, v0}, Landroid/widget/TextView;->setPadding(IIII)V

    .line 241
    new-instance v0, Landroid/widget/LinearLayout$LayoutParams;

    invoke-direct {v0, v8, v8}, Landroid/widget/LinearLayout$LayoutParams;-><init>(II)V

    invoke-virtual {v1, v2, v0}, Landroid/widget/LinearLayout;->addView(Landroid/view/View;Landroid/view/ViewGroup$LayoutParams;)V

    .line 242
    return-void

    .line 244
    :cond_3
    nop

    .line 245
    move v5, v7

    :goto_1
    invoke-virtual/range {p1 .. p1}, Landroid/widget/LinearLayout;->getChildCount()I

    move-result v9

    if-lt v5, v9, :cond_4

    const/4 v9, 0x0

    goto :goto_2

    .line 246
    :cond_4
    invoke-virtual {v1, v5}, Landroid/widget/LinearLayout;->getChildAt(I)Landroid/view/View;

    move-result-object v9

    .line 247
    instance-of v11, v9, Landroid/widget/FrameLayout;

    if-nez v11, :cond_f

    .line 249
    :goto_2
    if-nez v9, :cond_5

    return-void

    .line 250
    :cond_5
    const-string v5, "body"

    invoke-static {v2, v5}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v5

    invoke-static {v5}, Lcom/dubaocheng/toolkit/MessageRowActions;->textMessage(Ljava/lang/String;)Z

    move-result v5

    .line 251
    if-eqz v5, :cond_6

    instance-of v11, v9, Landroid/widget/TextView;

    if-eqz v11, :cond_6

    move-object v11, v9

    check-cast v11, Landroid/widget/TextView;

    invoke-virtual {v11, v7}, Landroid/widget/TextView;->setTextIsSelectable(Z)V

    .line 252
    :cond_6
    if-nez v5, :cond_7

    invoke-static {v2, v4}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v4

    invoke-static {v4}, Lcom/dubaocheng/toolkit/ChatHistory;->id(Ljava/lang/String;)Z

    move-result v4

    if-eqz v4, :cond_8

    .line 253
    :cond_7
    new-instance v4, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda13;

    invoke-direct {v4, v0, v2}, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda13;-><init>(Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;)V

    .line 254
    invoke-virtual {v9, v4}, Landroid/view/View;->setOnLongClickListener(Landroid/view/View$OnLongClickListener;)V

    .line 255
    invoke-virtual {v1, v4}, Landroid/widget/LinearLayout;->setOnLongClickListener(Landroid/view/View$OnLongClickListener;)V

    .line 257
    :cond_8
    const-string v4, "edited_at"

    invoke-static {v2, v4}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v4

    invoke-virtual {v4}, Ljava/lang/String;->isEmpty()Z

    move-result v4

    .line 258
    const/4 v11, 0x1

    xor-int/2addr v4, v11

    const-string v12, "reply_to_id"

    invoke-static {v2, v12}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v12

    .line 259
    if-nez v4, :cond_9

    invoke-virtual {v12}, Ljava/lang/String;->isEmpty()Z

    move-result v13

    if-eqz v13, :cond_9

    return-void

    .line 260
    :cond_9
    invoke-virtual {v1, v9}, Landroid/widget/LinearLayout;->indexOfChild(Landroid/view/View;)I

    move-result v13

    .line 261
    invoke-virtual {v9}, Landroid/view/View;->getLayoutParams()Landroid/view/ViewGroup$LayoutParams;

    move-result-object v14

    .line 262
    invoke-virtual {v1, v13}, Landroid/widget/LinearLayout;->removeViewAt(I)V

    .line 263
    new-instance v15, Landroid/widget/LinearLayout;

    iget-object v7, v0, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-direct {v15, v7}, Landroid/widget/LinearLayout;-><init>(Landroid/content/Context;)V

    .line 264
    invoke-virtual {v15, v11}, Landroid/widget/LinearLayout;->setOrientation(I)V

    .line 265
    if-eqz v3, :cond_a

    const v3, 0x800005

    goto :goto_3

    :cond_a
    const v3, 0x800003

    :goto_3
    invoke-virtual {v15, v3}, Landroid/widget/LinearLayout;->setGravity(I)V

    .line 266
    invoke-virtual {v1, v15, v13, v14}, Landroid/widget/LinearLayout;->addView(Landroid/view/View;ILandroid/view/ViewGroup$LayoutParams;)V

    .line 267
    invoke-virtual {v12}, Ljava/lang/String;->isEmpty()Z

    move-result v1

    const/4 v3, 0x2

    const/4 v13, 0x4

    if-nez v1, :cond_d

    .line 268
    invoke-static {v0, v12}, Lcom/dubaocheng/toolkit/MessageRowActions;->inHistory(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;)Lorg/json/JSONObject;

    move-result-object v1

    .line 269
    if-nez v1, :cond_b

    const-string v1, "reply_preview"

    invoke-static {v2, v1}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v1

    goto :goto_4

    :cond_b
    invoke-static {v1}, Lcom/dubaocheng/toolkit/MessageRowActions;->summary(Lorg/json/JSONObject;)Ljava/lang/String;

    move-result-object v1

    .line 270
    :goto_4
    invoke-virtual {v1}, Ljava/lang/String;->isEmpty()Z

    move-result v14

    if-eqz v14, :cond_c

    const-string v1, "\u539f\u6d88\u606f\u6682\u4e0d\u53ef\u89c1"

    .line 271
    :cond_c
    new-instance v14, Ljava/lang/StringBuilder;

    const-string v10, "\u275d "

    invoke-direct {v14, v10}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    invoke-static {v1}, Lcom/dubaocheng/toolkit/MessageRowActions;->shortText(Ljava/lang/String;)Ljava/lang/String;

    move-result-object v10

    invoke-virtual {v14, v10}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v10

    invoke-virtual {v10}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v10

    invoke-virtual/range {p0 .. p0}, Lcom/dubaocheng/toolkit/ChatUi;->muted()I

    move-result v14

    invoke-static {v0, v10, v6, v14}, Lcom/dubaocheng/toolkit/MessageRowActions;->text(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;II)Landroid/widget/TextView;

    move-result-object v6

    .line 272
    invoke-virtual {v6, v3}, Landroid/widget/TextView;->setMaxLines(I)V

    sget-object v10, Landroid/text/TextUtils$TruncateAt;->END:Landroid/text/TextUtils$TruncateAt;

    invoke-virtual {v6, v10}, Landroid/widget/TextView;->setEllipsize(Landroid/text/TextUtils$TruncateAt;)V

    .line 273
    const/16 v10, 0x7d

    invoke-virtual {v0, v10}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v10

    iget-object v14, v0, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-virtual {v14}, Lcom/dubaocheng/toolkit/MainActivity;->getResources()Landroid/content/res/Resources;

    move-result-object v14

    invoke-virtual {v14}, Landroid/content/res/Resources;->getDisplayMetrics()Landroid/util/DisplayMetrics;

    move-result-object v14

    iget v14, v14, Landroid/util/DisplayMetrics;->widthPixels:I

    const/16 v3, 0x74

    invoke-virtual {v0, v3}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v3

    sub-int/2addr v14, v3

    invoke-static {v10, v14}, Ljava/lang/Math;->max(II)I

    move-result v3

    invoke-virtual {v6, v3}, Landroid/widget/TextView;->setMaxWidth(I)V

    .line 274
    const/16 v3, 0x8

    invoke-virtual {v0, v3}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v10

    invoke-virtual {v0, v13}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v14

    invoke-virtual {v0, v3}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v3

    invoke-virtual {v0, v13}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v7

    invoke-virtual {v6, v10, v14, v3, v7}, Landroid/widget/TextView;->setPadding(IIII)V

    .line 275
    invoke-virtual/range {p0 .. p0}, Lcom/dubaocheng/toolkit/ChatUi;->card()I

    move-result v3

    const/4 v7, 0x7

    invoke-static {v0, v3, v7}, Lcom/dubaocheng/toolkit/MessageRowActions;->shape(Lcom/dubaocheng/toolkit/ChatUi;II)Landroid/graphics/drawable/GradientDrawable;

    move-result-object v3

    invoke-virtual {v6, v3}, Landroid/widget/TextView;->setBackground(Landroid/graphics/drawable/Drawable;)V

    .line 276
    new-instance v3, Ljava/lang/StringBuilder;

    const-string v7, "\u5b9a\u4f4d\u539f\u6d88\u606f\uff1a"

    invoke-direct {v3, v7}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    invoke-static {v1}, Lcom/dubaocheng/toolkit/MessageRowActions;->shortText(Ljava/lang/String;)Ljava/lang/String;

    move-result-object v1

    invoke-virtual {v3, v1}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v1

    invoke-virtual {v1}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v1

    invoke-virtual {v6, v1}, Landroid/widget/TextView;->setContentDescription(Ljava/lang/CharSequence;)V

    .line 277
    new-instance v1, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda14;

    invoke-direct {v1, v0, v12}, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda14;-><init>(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;)V

    invoke-virtual {v6, v1}, Landroid/widget/TextView;->setOnClickListener(Landroid/view/View$OnClickListener;)V

    .line 278
    new-instance v1, Landroid/widget/LinearLayout$LayoutParams;

    invoke-direct {v1, v8, v8}, Landroid/widget/LinearLayout$LayoutParams;-><init>(II)V

    invoke-virtual {v15, v6, v1}, Landroid/widget/LinearLayout;->addView(Landroid/view/View;Landroid/view/ViewGroup$LayoutParams;)V

    .line 280
    :cond_d
    if-eqz v4, :cond_e

    if-eqz v5, :cond_e

    instance-of v1, v9, Landroid/widget/TextView;

    if-eqz v1, :cond_e

    .line 281
    new-instance v1, Landroid/widget/LinearLayout;

    iget-object v3, v0, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-direct {v1, v3}, Landroid/widget/LinearLayout;-><init>(Landroid/content/Context;)V

    .line 282
    invoke-virtual {v1, v11}, Landroid/widget/LinearLayout;->setOrientation(I)V

    .line 283
    const v3, 0x800005

    invoke-virtual {v1, v3}, Landroid/widget/LinearLayout;->setGravity(I)V

    .line 284
    invoke-virtual {v9}, Landroid/view/View;->getBackground()Landroid/graphics/drawable/Drawable;

    move-result-object v3

    .line 285
    invoke-virtual {v9}, Landroid/view/View;->getPaddingLeft()I

    move-result v4

    invoke-virtual {v9}, Landroid/view/View;->getPaddingRight()I

    move-result v5

    .line 286
    invoke-virtual {v9}, Landroid/view/View;->getPaddingTop()I

    move-result v6

    invoke-virtual {v9}, Landroid/view/View;->getPaddingBottom()I

    move-result v7

    .line 288
    const/4 v10, 0x0

    invoke-virtual {v9, v10}, Landroid/view/View;->setBackground(Landroid/graphics/drawable/Drawable;)V

    .line 289
    invoke-virtual {v0, v11}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v10

    invoke-virtual {v9, v4, v6, v5, v10}, Landroid/view/View;->setPadding(IIII)V

    .line 290
    invoke-virtual {v1, v3}, Landroid/widget/LinearLayout;->setBackground(Landroid/graphics/drawable/Drawable;)V

    .line 291
    new-instance v3, Landroid/widget/LinearLayout$LayoutParams;

    invoke-direct {v3, v8, v8}, Landroid/widget/LinearLayout$LayoutParams;-><init>(II)V

    invoke-virtual {v1, v9, v3}, Landroid/widget/LinearLayout;->addView(Landroid/view/View;Landroid/view/ViewGroup$LayoutParams;)V

    .line 292
    const/16 v3, 0xa

    invoke-virtual/range {p0 .. p0}, Lcom/dubaocheng/toolkit/ChatUi;->muted()I

    move-result v6

    const-string v9, "\u5df2\u7f16\u8f91"

    invoke-static {v0, v9, v3, v6}, Lcom/dubaocheng/toolkit/MessageRowActions;->text(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;II)Landroid/widget/TextView;

    move-result-object v3

    .line 293
    const/4 v9, 0x0

    invoke-virtual {v3, v9}, Landroid/widget/TextView;->setIncludeFontPadding(Z)V

    .line 294
    invoke-virtual {v0, v13}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v6

    const/4 v10, 0x2

    div-int/2addr v7, v10

    invoke-static {v6, v7}, Ljava/lang/Math;->max(II)I

    move-result v6

    invoke-virtual {v3, v4, v9, v5, v6}, Landroid/widget/TextView;->setPadding(IIII)V

    .line 295
    new-instance v4, Landroid/widget/LinearLayout$LayoutParams;

    invoke-direct {v4, v8, v8}, Landroid/widget/LinearLayout$LayoutParams;-><init>(II)V

    invoke-virtual {v1, v3, v4}, Landroid/widget/LinearLayout;->addView(Landroid/view/View;Landroid/view/ViewGroup$LayoutParams;)V

    .line 296
    new-instance v3, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda15;

    invoke-direct {v3, v0, v2}, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda15;-><init>(Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;)V

    invoke-virtual {v1, v3}, Landroid/widget/LinearLayout;->setOnLongClickListener(Landroid/view/View$OnLongClickListener;)V

    .line 297
    new-instance v0, Landroid/widget/LinearLayout$LayoutParams;

    invoke-direct {v0, v8, v8}, Landroid/widget/LinearLayout$LayoutParams;-><init>(II)V

    invoke-virtual {v15, v1, v0}, Landroid/widget/LinearLayout;->addView(Landroid/view/View;Landroid/view/ViewGroup$LayoutParams;)V

    .line 298
    goto :goto_5

    :cond_e
    new-instance v0, Landroid/widget/LinearLayout$LayoutParams;

    invoke-direct {v0, v8, v8}, Landroid/widget/LinearLayout$LayoutParams;-><init>(II)V

    invoke-virtual {v15, v9, v0}, Landroid/widget/LinearLayout;->addView(Landroid/view/View;Landroid/view/ViewGroup$LayoutParams;)V

    .line 299
    :goto_5
    return-void

    .line 245
    :cond_f
    move v9, v7

    add-int/lit8 v5, v5, 0x1

    goto/16 :goto_1

    .line 232
    :cond_10
    :goto_6
    return-void
.end method

.method private static edit(Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;)V
    .locals 4

    .line 469
    new-instance v0, Landroid/widget/EditText;

    iget-object v1, p0, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-direct {v0, v1}, Landroid/widget/EditText;-><init>(Landroid/content/Context;)V

    const-string v1, "body"

    invoke-static {p1, v1}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v1

    invoke-virtual {v0, v1}, Landroid/widget/EditText;->setText(Ljava/lang/CharSequence;)V

    invoke-virtual {v0}, Landroid/widget/EditText;->length()I

    move-result v1

    invoke-virtual {v0, v1}, Landroid/widget/EditText;->setSelection(I)V

    .line 470
    const/4 v1, 0x2

    invoke-virtual {v0, v1}, Landroid/widget/EditText;->setMinLines(I)V

    const/4 v1, 0x6

    invoke-virtual {v0, v1}, Landroid/widget/EditText;->setMaxLines(I)V

    .line 471
    new-instance v1, Landroid/app/AlertDialog$Builder;

    iget-object v2, p0, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-direct {v1, v2}, Landroid/app/AlertDialog$Builder;-><init>(Landroid/content/Context;)V

    const-string v2, "\u7f16\u8f91\u6d88\u606f"

    invoke-virtual {v1, v2}, Landroid/app/AlertDialog$Builder;->setTitle(Ljava/lang/CharSequence;)Landroid/app/AlertDialog$Builder;

    move-result-object v1

    invoke-virtual {v1, v0}, Landroid/app/AlertDialog$Builder;->setView(Landroid/view/View;)Landroid/app/AlertDialog$Builder;

    move-result-object v1

    .line 472
    const-string v2, "\u53d6\u6d88"

    const/4 v3, 0x0

    invoke-virtual {v1, v2, v3}, Landroid/app/AlertDialog$Builder;->setNegativeButton(Ljava/lang/CharSequence;Landroid/content/DialogInterface$OnClickListener;)Landroid/app/AlertDialog$Builder;

    move-result-object v1

    const-string v2, "\u4fdd\u5b58"

    invoke-virtual {v1, v2, v3}, Landroid/app/AlertDialog$Builder;->setPositiveButton(Ljava/lang/CharSequence;Landroid/content/DialogInterface$OnClickListener;)Landroid/app/AlertDialog$Builder;

    move-result-object v1

    invoke-virtual {v1}, Landroid/app/AlertDialog$Builder;->create()Landroid/app/AlertDialog;

    move-result-object v1

    .line 471
    nop

    .line 473
    new-instance v2, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda8;

    invoke-direct {v2, v1, v0, p0, p1}, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda8;-><init>(Landroid/app/AlertDialog;Landroid/widget/EditText;Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;)V

    invoke-virtual {v1, v2}, Landroid/app/AlertDialog;->setOnShowListener(Landroid/content/DialogInterface$OnShowListener;)V

    .line 482
    invoke-virtual {v1}, Landroid/app/AlertDialog;->show()V

    .line 483
    return-void
.end method

.method static eligibleEdit(Lorg/json/JSONObject;)Z
    .locals 1

    .line 66
    const-string v0, "mine"

    invoke-virtual {p0, v0}, Lorg/json/JSONObject;->optBoolean(Ljava/lang/String;)Z

    move-result v0

    if-eqz v0, :cond_0

    invoke-static {p0}, Lcom/dubaocheng/toolkit/MessageRowActions;->recall(Lorg/json/JSONObject;)Z

    move-result v0

    if-nez v0, :cond_0

    const-string v0, "body"

    invoke-static {p0, v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v0

    invoke-static {v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->textMessage(Ljava/lang/String;)Z

    move-result v0

    if-eqz v0, :cond_0

    const-string v0, "id"

    invoke-static {p0, v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object p0

    invoke-static {p0}, Lcom/dubaocheng/toolkit/ChatHistory;->id(Ljava/lang/String;)Z

    move-result p0

    if-eqz p0, :cond_0

    const/4 p0, 0x1

    return p0

    :cond_0
    const/4 p0, 0x0

    return p0
.end method

.method private static flash(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/ScrollView;Landroid/view/View;)V
    .locals 4

    .line 318
    new-instance v0, Landroid/graphics/Rect;

    invoke-virtual {p2}, Landroid/view/View;->getWidth()I

    move-result v1

    invoke-virtual {p2}, Landroid/view/View;->getHeight()I

    move-result v2

    const/4 v3, 0x0

    invoke-direct {v0, v3, v3, v1, v2}, Landroid/graphics/Rect;-><init>(IIII)V

    .line 319
    invoke-virtual {p1, p2, v0}, Landroid/widget/ScrollView;->offsetDescendantRectToMyCoords(Landroid/view/View;Landroid/graphics/Rect;)V

    .line 320
    iget v0, v0, Landroid/graphics/Rect;->top:I

    invoke-virtual {p1}, Landroid/widget/ScrollView;->getHeight()I

    move-result v1

    invoke-virtual {p2}, Landroid/view/View;->getHeight()I

    move-result v2

    sub-int/2addr v1, v2

    div-int/lit8 v1, v1, 0x2

    sub-int/2addr v0, v1

    invoke-static {v3, v0}, Ljava/lang/Math;->max(II)I

    move-result v0

    invoke-virtual {p1, v3, v0}, Landroid/widget/ScrollView;->smoothScrollTo(II)V

    .line 321
    sget-object p1, Lcom/dubaocheng/toolkit/MessageRowActions;->MARKS:Ljava/util/WeakHashMap;

    invoke-virtual {p1, p2}, Ljava/util/WeakHashMap;->containsKey(Ljava/lang/Object;)Z

    move-result p1

    if-eqz p1, :cond_0

    sget-object p1, Lcom/dubaocheng/toolkit/MessageRowActions;->MARKS:Ljava/util/WeakHashMap;

    invoke-virtual {p1, p2}, Ljava/util/WeakHashMap;->get(Ljava/lang/Object;)Ljava/lang/Object;

    move-result-object p1

    check-cast p1, Landroid/graphics/drawable/Drawable;

    goto :goto_0

    :cond_0
    invoke-virtual {p2}, Landroid/view/View;->getForeground()Landroid/graphics/drawable/Drawable;

    move-result-object p1

    .line 322
    :goto_0
    const v0, -0x4c0035cb

    const/16 v1, 0xa

    invoke-static {p0, v0, v1}, Lcom/dubaocheng/toolkit/MessageRowActions;->shape(Lcom/dubaocheng/toolkit/ChatUi;II)Landroid/graphics/drawable/GradientDrawable;

    move-result-object p0

    .line 323
    sget-object v0, Lcom/dubaocheng/toolkit/MessageRowActions;->MARKS:Ljava/util/WeakHashMap;

    invoke-virtual {v0, p2, p1}, Ljava/util/WeakHashMap;->put(Ljava/lang/Object;Ljava/lang/Object;)Ljava/lang/Object;

    .line 324
    invoke-virtual {p2, p0}, Landroid/view/View;->setForeground(Landroid/graphics/drawable/Drawable;)V

    .line 325
    const/16 v0, 0xbe

    filled-new-array {v0, v3}, [I

    move-result-object v0

    invoke-static {v0}, Landroid/animation/ValueAnimator;->ofInt([I)Landroid/animation/ValueAnimator;

    move-result-object v0

    .line 326
    const-wide/16 v1, 0x28a

    invoke-virtual {v0, v1, v2}, Landroid/animation/ValueAnimator;->setStartDelay(J)V

    .line 327
    const-wide/16 v1, 0x3e8

    invoke-virtual {v0, v1, v2}, Landroid/animation/ValueAnimator;->setDuration(J)Landroid/animation/ValueAnimator;

    .line 328
    new-instance v1, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda10;

    invoke-direct {v1, p2, p0, p1}, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda10;-><init>(Landroid/view/View;Landroid/graphics/drawable/GradientDrawable;Landroid/graphics/drawable/Drawable;)V

    invoke-virtual {v0, v1}, Landroid/animation/ValueAnimator;->addUpdateListener(Landroid/animation/ValueAnimator$AnimatorUpdateListener;)V

    .line 334
    invoke-virtual {v0}, Landroid/animation/ValueAnimator;->start()V

    .line 335
    return-void
.end method

.method static fromCursor(Lorg/json/JSONObject;Landroid/database/Cursor;)V
    .locals 5

    .line 89
    const-string v0, "action_meta"

    invoke-interface {p1, v0}, Landroid/database/Cursor;->getColumnIndex(Ljava/lang/String;)I

    move-result v0

    .line 90
    if-ltz v0, :cond_3

    invoke-interface {p1, v0}, Landroid/database/Cursor;->isNull(I)Z

    move-result v1

    if-eqz v1, :cond_0

    goto :goto_1

    .line 91
    :cond_0
    invoke-interface {p1, v0}, Landroid/database/Cursor;->getString(I)Ljava/lang/String;

    move-result-object p1

    invoke-static {p1}, Lcom/dubaocheng/toolkit/MessageRowActions;->parse(Ljava/lang/String;)Lorg/json/JSONObject;

    move-result-object p1

    .line 92
    sget-object v0, Lcom/dubaocheng/toolkit/MessageRowActions;->KEYS:[Ljava/lang/String;

    array-length v1, v0

    const/4 v2, 0x0

    :goto_0
    if-lt v2, v1, :cond_1

    .line 93
    return-void

    .line 92
    :cond_1
    aget-object v3, v0, v2

    invoke-static {p1, v3}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v4

    invoke-virtual {v4}, Ljava/lang/String;->isEmpty()Z

    move-result v4

    if-nez v4, :cond_2

    invoke-static {p1, v3}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v4

    invoke-static {p0, v3, v4}, Lcom/dubaocheng/toolkit/MessageRowActions;->put(Lorg/json/JSONObject;Ljava/lang/String;Ljava/lang/Object;)V

    :cond_2
    add-int/lit8 v2, v2, 0x1

    goto :goto_0

    .line 90
    :cond_3
    :goto_1
    return-void
.end method

.method static front(Lcom/dubaocheng/toolkit/ChatUi;)V
    .locals 4

    .line 506
    const-string v0, "chat"

    iget-object v1, p0, Lcom/dubaocheng/toolkit/ChatUi;->detailMode:Ljava/lang/String;

    invoke-virtual {v0, v1}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v0

    if-eqz v0, :cond_3

    iget-object v0, p0, Lcom/dubaocheng/toolkit/ChatUi;->activePeer:Ljava/lang/String;

    invoke-static {v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->isAI(Ljava/lang/String;)Z

    move-result v0

    if-nez v0, :cond_0

    goto :goto_1

    .line 507
    :cond_0
    sget-object v0, Lcom/dubaocheng/toolkit/MessageRowActions;->PULSES:Ljava/util/WeakHashMap;

    invoke-virtual {v0, p0}, Ljava/util/WeakHashMap;->get(Ljava/lang/Object;)Ljava/lang/Object;

    move-result-object v0

    check-cast v0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;

    iget-object v1, p0, Lcom/dubaocheng/toolkit/ChatUi;->activePeer:Ljava/lang/String;

    invoke-static {p0}, Lcom/dubaocheng/toolkit/MessageRowActions;->owner(Lcom/dubaocheng/toolkit/ChatUi;)Ljava/lang/String;

    move-result-object v2

    .line 508
    invoke-virtual {v2}, Ljava/lang/String;->isEmpty()Z

    move-result v3

    if-nez v3, :cond_2

    if-eqz v0, :cond_1

    iget-object v3, v0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->peer:Ljava/lang/String;

    invoke-virtual {v3, v1}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v3

    if-eqz v3, :cond_1

    iget-object v3, v0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->owner:Ljava/lang/String;

    invoke-virtual {v3, v2}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v3

    if-eqz v3, :cond_1

    invoke-virtual {v0}, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;->active()Z

    move-result v0

    if-eqz v0, :cond_1

    goto :goto_0

    .line 509
    :cond_1
    new-instance v0, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;

    invoke-direct {v0, p0, v1, v2}, Lcom/dubaocheng/toolkit/MessageRowActions$Pulse;-><init>(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;Ljava/lang/String;)V

    sget-object v1, Lcom/dubaocheng/toolkit/MessageRowActions;->PULSES:Ljava/util/WeakHashMap;

    invoke-virtual {v1, p0, v0}, Ljava/util/WeakHashMap;->put(Ljava/lang/Object;Ljava/lang/Object;)Ljava/lang/Object;

    sget-object p0, Lcom/dubaocheng/toolkit/MessageRowActions;->UI:Landroid/os/Handler;

    const-wide/16 v1, 0x190

    invoke-virtual {p0, v0, v1, v2}, Landroid/os/Handler;->postDelayed(Ljava/lang/Runnable;J)Z

    .line 510
    return-void

    .line 508
    :cond_2
    :goto_0
    return-void

    .line 506
    :cond_3
    :goto_1
    return-void
.end method

.method private static historyIndex(Lorg/json/JSONArray;Ljava/lang/String;)I
    .locals 3

    .line 302
    if-eqz p0, :cond_2

    const/4 v0, 0x0

    :goto_0
    invoke-virtual {p0}, Lorg/json/JSONArray;->length()I

    move-result v1

    if-lt v0, v1, :cond_0

    goto :goto_1

    .line 303
    :cond_0
    invoke-virtual {p0, v0}, Lorg/json/JSONArray;->optJSONObject(I)Lorg/json/JSONObject;

    move-result-object v1

    const-string v2, "id"

    invoke-static {v1, v2}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v1

    invoke-virtual {p1, v1}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v1

    if-eqz v1, :cond_1

    return v0

    .line 302
    :cond_1
    add-int/lit8 v0, v0, 0x1

    goto :goto_0

    .line 304
    :cond_2
    :goto_1
    const/4 p0, -0x1

    return p0
.end method

.method private static inHistory(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;)Lorg/json/JSONObject;
    .locals 4

    .line 178
    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/ChatUi;->actionsHistory()Lorg/json/JSONArray;

    move-result-object p0

    .line 179
    const/4 v0, 0x0

    if-nez p0, :cond_0

    return-object v0

    .line 180
    :cond_0
    const/4 v1, 0x0

    :goto_0
    invoke-virtual {p0}, Lorg/json/JSONArray;->length()I

    move-result v2

    if-lt v1, v2, :cond_1

    .line 183
    return-object v0

    .line 181
    :cond_1
    invoke-virtual {p0, v1}, Lorg/json/JSONArray;->optJSONObject(I)Lorg/json/JSONObject;

    move-result-object v2

    const-string v3, "id"

    invoke-static {v2, v3}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v3

    invoke-virtual {p1, v3}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v3

    if-eqz v3, :cond_2

    return-object v2

    .line 180
    :cond_2
    add-int/lit8 v1, v1, 0x1

    goto :goto_0
.end method

.method static isAI(Ljava/lang/String;)Z
    .locals 1

    .line 57
    const-string v0, "ai:avatar"

    invoke-virtual {v0, p0}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v0

    if-nez v0, :cond_0

    const-string v0, "ai:help"

    invoke-virtual {v0, p0}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result p0

    if-nez p0, :cond_0

    const/4 p0, 0x0

    return p0

    :cond_0
    const/4 p0, 0x1

    return p0
.end method

.method private static jump(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;)V
    .locals 16

    .line 365
    move-object/from16 v7, p0

    move-object/from16 v9, p1

    invoke-virtual/range {p0 .. p0}, Lcom/dubaocheng/toolkit/ChatUi;->actionsLog()Landroid/widget/ScrollView;

    move-result-object v8

    .line 366
    invoke-static/range {p0 .. p0}, Lcom/dubaocheng/toolkit/MessageRowActions;->owner(Lcom/dubaocheng/toolkit/ChatUi;)Ljava/lang/String;

    move-result-object v10

    invoke-static/range {p0 .. p0}, Lcom/dubaocheng/toolkit/MessageRowActions;->channel(Lcom/dubaocheng/toolkit/ChatUi;)Ljava/lang/String;

    move-result-object v11

    .line 367
    iget-object v0, v7, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    iget-object v0, v0, Lcom/dubaocheng/toolkit/MainActivity;->api:Lcom/dubaocheng/toolkit/Api;

    invoke-virtual {v0}, Lcom/dubaocheng/toolkit/Api;->chatGeneration()J

    move-result-wide v12

    .line 368
    if-eqz v8, :cond_5

    if-eqz v11, :cond_5

    invoke-virtual {v11}, Ljava/lang/String;->isEmpty()Z

    move-result v0

    if-nez v0, :cond_5

    invoke-virtual {v10}, Ljava/lang/String;->isEmpty()Z

    move-result v0

    if-nez v0, :cond_5

    invoke-static/range {p1 .. p1}, Lcom/dubaocheng/toolkit/ChatHistory;->id(Ljava/lang/String;)Z

    move-result v0

    if-nez v0, :cond_0

    goto/16 :goto_1

    .line 369
    :cond_0
    new-instance v14, Ljava/lang/Object;

    invoke-direct {v14}, Ljava/lang/Object;-><init>()V

    .line 370
    sget-object v0, Lcom/dubaocheng/toolkit/MessageRowActions;->LATEST_JUMP:Ljava/util/WeakHashMap;

    invoke-virtual {v0, v7, v14}, Ljava/util/WeakHashMap;->put(Ljava/lang/Object;Ljava/lang/Object;)Ljava/lang/Object;

    .line 371
    move-object/from16 v0, p0

    move-object v1, v8

    move-object v2, v11

    move-object v3, v10

    move-wide v4, v12

    move-object v6, v14

    invoke-static/range {v0 .. v6}, Lcom/dubaocheng/toolkit/MessageRowActions;->sameJump(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/ScrollView;Ljava/lang/String;Ljava/lang/String;JLjava/lang/Object;)Z

    move-result v0

    if-nez v0, :cond_1

    return-void

    .line 372
    :cond_1
    invoke-static {v8, v9}, Lcom/dubaocheng/toolkit/MessageRowActions;->rendered(Landroid/widget/ScrollView;Ljava/lang/String;)Landroid/view/View;

    move-result-object v0

    if-eqz v0, :cond_2

    move-object/from16 v0, p0

    move-object v1, v8

    move-object/from16 v2, p1

    move-object v3, v11

    move-object v4, v10

    move-wide v5, v12

    move-object v7, v14

    invoke-static/range {v0 .. v7}, Lcom/dubaocheng/toolkit/MessageRowActions;->showTarget(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/ScrollView;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;JLjava/lang/Object;)V

    return-void

    .line 373
    :cond_2
    invoke-virtual/range {p0 .. p0}, Lcom/dubaocheng/toolkit/ChatUi;->actionsHistory()Lorg/json/JSONArray;

    move-result-object v0

    .line 374
    invoke-static {v0, v9}, Lcom/dubaocheng/toolkit/MessageRowActions;->historyIndex(Lorg/json/JSONArray;Ljava/lang/String;)I

    move-result v1

    .line 375
    const/4 v2, 0x0

    if-ltz v1, :cond_3

    .line 376
    add-int/lit8 v1, v1, -0x3

    invoke-static {v2, v1}, Ljava/lang/Math;->max(II)I

    move-result v1

    invoke-virtual {v7, v0, v1}, Lcom/dubaocheng/toolkit/ChatUi;->actionsJumpHistory(Lorg/json/JSONArray;I)V

    .line 377
    move-object/from16 v0, p0

    move-object v1, v8

    move-object/from16 v2, p1

    move-object v3, v11

    move-object v4, v10

    move-wide v5, v12

    move-object v7, v14

    invoke-static/range {v0 .. v7}, Lcom/dubaocheng/toolkit/MessageRowActions;->showTarget(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/ScrollView;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;JLjava/lang/Object;)V

    .line 378
    return-void

    .line 380
    :cond_3
    if-nez v0, :cond_4

    const/4 v0, 0x0

    goto :goto_0

    :cond_4
    invoke-virtual {v0, v2}, Lorg/json/JSONArray;->optJSONObject(I)Lorg/json/JSONObject;

    move-result-object v0

    :goto_0
    move-object v4, v0

    .line 381
    sget-object v15, Lcom/dubaocheng/toolkit/MessageRowActions;->QUOTE_LOOKUP:Ljava/util/concurrent/Executor;

    new-instance v6, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda9;

    move-object v0, v6

    move-object/from16 v1, p0

    move-object v2, v10

    move-object v3, v11

    move-object v5, v8

    move-object v10, v6

    move-wide v6, v12

    move-object v8, v14

    move-object/from16 v9, p1

    invoke-direct/range {v0 .. v9}, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda9;-><init>(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;Ljava/lang/String;Lorg/json/JSONObject;Landroid/widget/ScrollView;JLjava/lang/Object;Ljava/lang/String;)V

    invoke-interface {v15, v10}, Ljava/util/concurrent/Executor;->execute(Ljava/lang/Runnable;)V

    .line 413
    return-void

    .line 368
    :cond_5
    :goto_1
    return-void
.end method

.method static synthetic lambda$0(Landroid/widget/ScrollView;Lcom/dubaocheng/toolkit/ChatUi;I)V
    .locals 0

    .line 174
    invoke-virtual {p1}, Lcom/dubaocheng/toolkit/ChatUi;->actionsLog()Landroid/widget/ScrollView;

    move-result-object p1

    if-ne p0, p1, :cond_0

    invoke-virtual {p0}, Landroid/widget/ScrollView;->isAttachedToWindow()Z

    move-result p1

    if-eqz p1, :cond_0

    const/4 p1, 0x0

    invoke-virtual {p0, p1, p2}, Landroid/widget/ScrollView;->scrollTo(II)V

    :cond_0
    return-void
.end method

.method static synthetic lambda$1(Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;Landroid/view/View;)Z
    .locals 0

    .line 253
    invoke-static {p0, p2, p1}, Lcom/dubaocheng/toolkit/MessageRowActions;->menu(Lcom/dubaocheng/toolkit/ChatUi;Landroid/view/View;Lorg/json/JSONObject;)V

    const/4 p0, 0x1

    return p0
.end method

.method static synthetic lambda$10(Landroid/widget/PopupWindow;Ljava/lang/Runnable;Landroid/view/View;)V
    .locals 0

    .line 427
    invoke-virtual {p0}, Landroid/widget/PopupWindow;->dismiss()V

    invoke-interface {p1}, Ljava/lang/Runnable;->run()V

    return-void
.end method

.method static synthetic lambda$11(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;)V
    .locals 2

    .line 437
    iget-object v0, p0, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    const-string v1, "clipboard"

    invoke-virtual {v0, v1}, Lcom/dubaocheng/toolkit/MainActivity;->getSystemService(Ljava/lang/String;)Ljava/lang/Object;

    move-result-object v0

    check-cast v0, Landroid/content/ClipboardManager;

    .line 438
    if-eqz v0, :cond_0

    const-string v1, "\u804a\u5929\u6d88\u606f"

    invoke-static {v1, p1}, Landroid/content/ClipData;->newPlainText(Ljava/lang/CharSequence;Ljava/lang/CharSequence;)Landroid/content/ClipData;

    move-result-object p1

    invoke-virtual {v0, p1}, Landroid/content/ClipboardManager;->setPrimaryClip(Landroid/content/ClipData;)V

    const-string p1, "\u5df2\u590d\u5236"

    invoke-static {p0, p1}, Lcom/dubaocheng/toolkit/MessageRowActions;->toast(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;)V

    .line 439
    :cond_0
    return-void
.end method

.method static synthetic lambda$12(Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;)V
    .locals 0

    .line 440
    invoke-static {p0, p1}, Lcom/dubaocheng/toolkit/MessageRowActions;->reply(Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;)V

    return-void
.end method

.method static synthetic lambda$13(Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;)V
    .locals 0

    .line 442
    invoke-static {p0, p1}, Lcom/dubaocheng/toolkit/MessageRowActions;->edit(Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;)V

    return-void
.end method

.method static synthetic lambda$14(Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;)V
    .locals 3

    .line 443
    new-instance v0, Landroid/app/AlertDialog$Builder;

    iget-object v1, p0, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-direct {v0, v1}, Landroid/app/AlertDialog$Builder;-><init>(Landroid/content/Context;)V

    const-string v1, "\u64a4\u56de\u8fd9\u6761\u6d88\u606f\uff1f"

    invoke-virtual {v0, v1}, Landroid/app/AlertDialog$Builder;->setTitle(Ljava/lang/CharSequence;)Landroid/app/AlertDialog$Builder;

    move-result-object v0

    .line 444
    const-string v1, "\u53d6\u6d88"

    const/4 v2, 0x0

    invoke-virtual {v0, v1, v2}, Landroid/app/AlertDialog$Builder;->setNegativeButton(Ljava/lang/CharSequence;Landroid/content/DialogInterface$OnClickListener;)Landroid/app/AlertDialog$Builder;

    move-result-object v0

    new-instance v1, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda1;

    invoke-direct {v1, p0, p1}, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda1;-><init>(Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;)V

    const-string p0, "\u64a4\u56de"

    invoke-virtual {v0, p0, v1}, Landroid/app/AlertDialog$Builder;->setPositiveButton(Ljava/lang/CharSequence;Landroid/content/DialogInterface$OnClickListener;)Landroid/app/AlertDialog$Builder;

    move-result-object p0

    invoke-virtual {p0}, Landroid/app/AlertDialog$Builder;->show()Landroid/app/AlertDialog;

    return-void
.end method

.method static synthetic lambda$15(Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;Landroid/content/DialogInterface;I)V
    .locals 0

    .line 444
    const-string p2, "recall"

    const/4 p3, 0x0

    invoke-static {p0, p1, p2, p3}, Lcom/dubaocheng/toolkit/MessageRowActions;->mutate(Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;Ljava/lang/String;Ljava/lang/String;)V

    return-void
.end method

.method static synthetic lambda$16(Lcom/dubaocheng/toolkit/ChatUi;Landroid/view/View;)V
    .locals 0

    .line 458
    invoke-static {p0}, Lcom/dubaocheng/toolkit/MessageRowActions;->clear(Lcom/dubaocheng/toolkit/ChatUi;)V

    return-void
.end method

.method static synthetic lambda$17(Landroid/app/AlertDialog;Landroid/widget/EditText;Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;Landroid/content/DialogInterface;)V
    .locals 1

    .line 473
    const/4 p4, -0x1

    invoke-virtual {p0, p4}, Landroid/app/AlertDialog;->getButton(I)Landroid/widget/Button;

    move-result-object p4

    new-instance v0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda2;

    invoke-direct {v0, p1, p2, p3, p0}, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda2;-><init>(Landroid/widget/EditText;Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;Landroid/app/AlertDialog;)V

    invoke-virtual {p4, v0}, Landroid/widget/Button;->setOnClickListener(Landroid/view/View$OnClickListener;)V

    .line 481
    return-void
.end method

.method static synthetic lambda$18(Landroid/widget/EditText;Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;Landroid/app/AlertDialog;Landroid/view/View;)V
    .locals 3

    .line 474
    invoke-virtual {p0}, Landroid/widget/EditText;->getText()Landroid/text/Editable;

    move-result-object p4

    invoke-virtual {p4}, Ljava/lang/Object;->toString()Ljava/lang/String;

    move-result-object p4

    invoke-virtual {p4}, Ljava/lang/String;->trim()Ljava/lang/String;

    move-result-object p4

    .line 475
    iget-object v0, p1, Lcom/dubaocheng/toolkit/ChatUi;->activePeer:Ljava/lang/String;

    invoke-static {v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->isAI(Ljava/lang/String;)Z

    move-result v0

    if-eqz v0, :cond_0

    const/16 v0, 0x2ee0

    goto :goto_0

    :cond_0
    const/16 v0, 0x3e8

    .line 476
    :goto_0
    invoke-static {p4}, Lcom/dubaocheng/toolkit/MessageRowActions;->textMessage(Ljava/lang/String;)Z

    move-result v1

    if-eqz v1, :cond_3

    invoke-virtual {p4}, Ljava/lang/String;->length()I

    move-result v1

    const/4 v2, 0x0

    invoke-virtual {p4, v2, v1}, Ljava/lang/String;->codePointCount(II)I

    move-result v1

    if-gt v1, v0, :cond_3

    invoke-virtual {p4, v2}, Ljava/lang/String;->indexOf(I)I

    move-result v1

    if-ltz v1, :cond_1

    goto :goto_1

    .line 479
    :cond_1
    const-string p0, "body"

    invoke-static {p2, p0}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object p0

    invoke-virtual {p4, p0}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result p0

    if-nez p0, :cond_2

    const-string p0, "edit"

    invoke-static {p1, p2, p0, p4}, Lcom/dubaocheng/toolkit/MessageRowActions;->mutate(Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;Ljava/lang/String;Ljava/lang/String;)V

    .line 480
    :cond_2
    invoke-virtual {p3}, Landroid/app/AlertDialog;->dismiss()V

    .line 481
    return-void

    .line 477
    :cond_3
    :goto_1
    new-instance p1, Ljava/lang/StringBuilder;

    const-string p2, "\u8bf7\u8f93\u5165\u6709\u6548\u6587\u5b57\uff08\u6700\u591a "

    invoke-direct {p1, p2}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    invoke-virtual {p1, v0}, Ljava/lang/StringBuilder;->append(I)Ljava/lang/StringBuilder;

    move-result-object p1

    const-string p2, " \u5b57\uff09"

    invoke-virtual {p1, p2}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object p1

    invoke-virtual {p1}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object p1

    invoke-virtual {p0, p1}, Landroid/widget/EditText;->setError(Ljava/lang/CharSequence;)V

    return-void
.end method

.method static synthetic lambda$19(JLcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Lorg/json/JSONObject;Lorg/json/JSONObject;Ljava/lang/String;)V
    .locals 6

    .line 493
    iget-object v0, p2, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    iget-object v0, v0, Lcom/dubaocheng/toolkit/MainActivity;->api:Lcom/dubaocheng/toolkit/Api;

    invoke-virtual {v0}, Lcom/dubaocheng/toolkit/Api;->chatGeneration()J

    move-result-wide v0

    cmp-long p0, p0, v0

    if-nez p0, :cond_9

    invoke-static {p2}, Lcom/dubaocheng/toolkit/MessageRowActions;->owner(Lcom/dubaocheng/toolkit/ChatUi;)Ljava/lang/String;

    move-result-object p0

    invoke-virtual {p3, p0}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result p0

    if-nez p0, :cond_0

    goto/16 :goto_3

    .line 494
    :cond_0
    if-nez p7, :cond_1

    const/4 p0, 0x0

    goto :goto_0

    :cond_1
    const-string p0, "message"

    invoke-virtual {p7, p0}, Lorg/json/JSONObject;->optJSONObject(Ljava/lang/String;)Lorg/json/JSONObject;

    move-result-object p0

    .line 495
    :goto_0
    if-eqz p0, :cond_6

    const-string p1, "id"

    invoke-static {p0, p1}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object p1

    invoke-virtual {p4, p1}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result p1

    if-nez p1, :cond_2

    goto :goto_2

    .line 498
    :cond_2
    const-string p1, "created_at"

    const-string p4, "mine"

    filled-new-array {p1, p4}, [Ljava/lang/String;

    move-result-object p1

    const/4 p4, 0x0

    move p7, p4

    :goto_1
    const/4 p8, 0x2

    if-lt p7, p8, :cond_4

    .line 499
    iget-object v0, p2, Lcom/dubaocheng/toolkit/ChatUi;->disk:Lcom/dubaocheng/toolkit/ChatHistory;

    new-instance p1, Lorg/json/JSONArray;

    invoke-direct {p1}, Lorg/json/JSONArray;-><init>()V

    invoke-virtual {p1, p0}, Lorg/json/JSONArray;->put(Ljava/lang/Object;)Lorg/json/JSONArray;

    move-result-object v3

    const/4 v4, 0x1

    const/4 v5, 0x0

    move-object v1, p3

    move-object v2, p5

    invoke-virtual/range {v0 .. v5}, Lcom/dubaocheng/toolkit/ChatHistory;->ingest(Ljava/lang/String;Ljava/lang/String;Lorg/json/JSONArray;ZZ)V

    .line 500
    invoke-static {p2}, Lcom/dubaocheng/toolkit/MessageRowActions;->channel(Lcom/dubaocheng/toolkit/ChatUi;)Ljava/lang/String;

    move-result-object p1

    invoke-virtual {p5, p1}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result p1

    if-eqz p1, :cond_3

    const-string p1, "chat"

    iget-object p3, p2, Lcom/dubaocheng/toolkit/ChatUi;->detailMode:Ljava/lang/String;

    invoke-virtual {p1, p3}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result p1

    if-eqz p1, :cond_3

    .line 501
    new-instance p1, Lorg/json/JSONArray;

    invoke-direct {p1}, Lorg/json/JSONArray;-><init>()V

    invoke-virtual {p1, p0}, Lorg/json/JSONArray;->put(Ljava/lang/Object;)Lorg/json/JSONArray;

    move-result-object p0

    const-string p1, "changes"

    filled-new-array {p1, p0}, [Ljava/lang/Object;

    move-result-object p0

    invoke-static {p0}, Lcom/dubaocheng/toolkit/MessageRowActions;->payload([Ljava/lang/Object;)Lorg/json/JSONObject;

    move-result-object p0

    invoke-static {p2, p0}, Lcom/dubaocheng/toolkit/MessageRowActions;->reconcile(Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;)V

    invoke-virtual {p2, p4}, Lcom/dubaocheng/toolkit/ChatUi;->reloadHistory(Z)V

    .line 503
    :cond_3
    return-void

    .line 498
    :cond_4
    aget-object p8, p1, p7

    invoke-virtual {p0, p8}, Lorg/json/JSONObject;->has(Ljava/lang/String;)Z

    move-result v0

    if-nez v0, :cond_5

    invoke-virtual {p6, p8}, Lorg/json/JSONObject;->opt(Ljava/lang/String;)Ljava/lang/Object;

    move-result-object v0

    invoke-static {p0, p8, v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->put(Lorg/json/JSONObject;Ljava/lang/String;Ljava/lang/Object;)V

    :cond_5
    add-int/lit8 p7, p7, 0x1

    goto :goto_1

    .line 496
    :cond_6
    :goto_2
    invoke-static {p2}, Lcom/dubaocheng/toolkit/MessageRowActions;->channel(Lcom/dubaocheng/toolkit/ChatUi;)Ljava/lang/String;

    move-result-object p0

    invoke-virtual {p5, p0}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result p0

    if-eqz p0, :cond_8

    if-nez p8, :cond_7

    const-string p8, "\u64cd\u4f5c\u6ca1\u6709\u5b8c\u6210\uff0c\u8bf7\u91cd\u8bd5\u3002"

    :cond_7
    invoke-static {p2, p8}, Lcom/dubaocheng/toolkit/MessageRowActions;->toast(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;)V

    :cond_8
    return-void

    .line 493
    :cond_9
    :goto_3
    return-void
.end method

.method static synthetic lambda$2(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;Landroid/view/View;)V
    .locals 0

    .line 277
    invoke-static {p0, p1}, Lcom/dubaocheng/toolkit/MessageRowActions;->jump(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;)V

    return-void
.end method

.method static synthetic lambda$3(Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;Landroid/view/View;)Z
    .locals 0

    .line 296
    invoke-static {p0, p2, p1}, Lcom/dubaocheng/toolkit/MessageRowActions;->menu(Lcom/dubaocheng/toolkit/ChatUi;Landroid/view/View;Lorg/json/JSONObject;)V

    const/4 p0, 0x1

    return p0
.end method

.method static synthetic lambda$4(Landroid/view/View;Landroid/graphics/drawable/GradientDrawable;Landroid/graphics/drawable/Drawable;Landroid/animation/ValueAnimator;)V
    .locals 1

    .line 329
    invoke-virtual {p0}, Landroid/view/View;->getForeground()Landroid/graphics/drawable/Drawable;

    move-result-object v0

    if-eq v0, p1, :cond_0

    return-void

    .line 330
    :cond_0
    invoke-virtual {p3}, Landroid/animation/ValueAnimator;->getAnimatedValue()Ljava/lang/Object;

    move-result-object p3

    check-cast p3, Ljava/lang/Integer;

    invoke-virtual {p3}, Ljava/lang/Integer;->intValue()I

    move-result p3

    .line 331
    invoke-virtual {p1, p3}, Landroid/graphics/drawable/GradientDrawable;->setAlpha(I)V

    .line 332
    if-nez p3, :cond_1

    invoke-virtual {p0, p2}, Landroid/view/View;->setForeground(Landroid/graphics/drawable/Drawable;)V

    sget-object p1, Lcom/dubaocheng/toolkit/MessageRowActions;->MARKS:Ljava/util/WeakHashMap;

    invoke-virtual {p1, p0}, Ljava/util/WeakHashMap;->remove(Ljava/lang/Object;)Ljava/lang/Object;

    .line 333
    :cond_1
    return-void
.end method

.method static synthetic lambda$5(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/ScrollView;Ljava/lang/String;Ljava/lang/String;JLjava/lang/Object;Ljava/lang/String;)V
    .locals 11

    .line 346
    move-object v1, p0

    move-object v2, p1

    invoke-static/range {p0 .. p6}, Lcom/dubaocheng/toolkit/MessageRowActions;->sameJump(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/ScrollView;Ljava/lang/String;Ljava/lang/String;JLjava/lang/Object;)Z

    move-result v0

    if-nez v0, :cond_0

    return-void

    .line 347
    :cond_0
    move-object/from16 v8, p7

    invoke-static {p1, v8}, Lcom/dubaocheng/toolkit/MessageRowActions;->rendered(Landroid/widget/ScrollView;Ljava/lang/String;)Landroid/view/View;

    move-result-object v9

    .line 348
    if-nez v9, :cond_1

    const-string v0, "\u539f\u6d88\u606f\u6682\u4e0d\u53ef\u89c1"

    invoke-static {p0, v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->toast(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;)V

    return-void

    .line 349
    :cond_1
    invoke-virtual {v9}, Landroid/view/View;->getHeight()I

    move-result v0

    if-lez v0, :cond_2

    invoke-virtual {v9}, Landroid/view/View;->isLayoutRequested()Z

    move-result v0

    if-nez v0, :cond_2

    invoke-static {p0, p1, v9}, Lcom/dubaocheng/toolkit/MessageRowActions;->flash(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/ScrollView;Landroid/view/View;)V

    goto :goto_0

    .line 351
    :cond_2
    new-instance v10, Lcom/dubaocheng/toolkit/MessageRowActions$1;

    move-object v0, v10

    move-object v1, p0

    move-object v2, p1

    move-object v3, p2

    move-object v4, p3

    move-wide v5, p4

    move-object/from16 v7, p6

    move-object/from16 v8, p7

    invoke-direct/range {v0 .. v8}, Lcom/dubaocheng/toolkit/MessageRowActions$1;-><init>(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/ScrollView;Ljava/lang/String;Ljava/lang/String;JLjava/lang/Object;Ljava/lang/String;)V

    .line 359
    invoke-virtual {v9, v10}, Landroid/view/View;->addOnLayoutChangeListener(Landroid/view/View$OnLayoutChangeListener;)V

    .line 361
    :goto_0
    return-void
.end method

.method static synthetic lambda$6(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;Ljava/lang/String;Lorg/json/JSONObject;Landroid/widget/ScrollView;JLjava/lang/Object;Ljava/lang/String;)V
    .locals 12

    .line 382
    nop

    .line 383
    move-object v2, p0

    :try_start_0
    iget-object v0, v2, Lcom/dubaocheng/toolkit/ChatUi;->disk:Lcom/dubaocheng/toolkit/ChatHistory;
    :try_end_0
    .catch Ljava/lang/RuntimeException; {:try_start_0 .. :try_end_0} :catch_1

    const/16 v1, 0xf0

    move-object v5, p1

    move-object v4, p2

    move-object v3, p3

    :try_start_1
    invoke-virtual {v0, p1, p2, p3, v1}, Lcom/dubaocheng/toolkit/ChatHistory;->page(Ljava/lang/String;Ljava/lang/String;Lorg/json/JSONObject;I)Lorg/json/JSONArray;

    move-result-object v0
    :try_end_1
    .catch Ljava/lang/RuntimeException; {:try_start_1 .. :try_end_1} :catch_0

    goto :goto_1

    :catch_0
    move-exception v0

    goto :goto_0

    :catch_1
    move-exception v0

    move-object v5, p1

    move-object v4, p2

    :goto_0
    const/4 v0, 0x0

    :goto_1
    move-object v10, v0

    .line 384
    nop

    .line 385
    sget-object v0, Lcom/dubaocheng/toolkit/MessageRowActions;->UI:Landroid/os/Handler;

    new-instance v11, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda3;

    move-object v1, v11

    move-object v2, p0

    move-object/from16 v3, p4

    move-object v4, p2

    move-object v5, p1

    move-wide/from16 v6, p5

    move-object/from16 v8, p7

    move-object/from16 v9, p8

    invoke-direct/range {v1 .. v10}, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda3;-><init>(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/ScrollView;Ljava/lang/String;Ljava/lang/String;JLjava/lang/Object;Ljava/lang/String;Lorg/json/JSONArray;)V

    invoke-virtual {v0, v11}, Landroid/os/Handler;->post(Ljava/lang/Runnable;)Z

    .line 412
    return-void
.end method

.method static synthetic lambda$7(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/ScrollView;Ljava/lang/String;Ljava/lang/String;JLjava/lang/Object;Ljava/lang/String;Lorg/json/JSONArray;)V
    .locals 10

    .line 386
    move-object v0, p0

    move-object/from16 v2, p7

    move-object/from16 v1, p8

    invoke-static/range {p0 .. p6}, Lcom/dubaocheng/toolkit/MessageRowActions;->sameJump(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/ScrollView;Ljava/lang/String;Ljava/lang/String;JLjava/lang/Object;)Z

    move-result v3

    if-nez v3, :cond_0

    return-void

    .line 387
    :cond_0
    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/ChatUi;->actionsHistory()Lorg/json/JSONArray;

    move-result-object v3

    .line 388
    invoke-static {v3, v2}, Lcom/dubaocheng/toolkit/MessageRowActions;->historyIndex(Lorg/json/JSONArray;Ljava/lang/String;)I

    move-result v4

    .line 389
    const/4 v5, 0x0

    if-ltz v4, :cond_1

    .line 390
    add-int/lit8 v4, v4, -0x3

    invoke-static {v5, v4}, Ljava/lang/Math;->max(II)I

    move-result v1

    invoke-virtual {p0, v3, v1}, Lcom/dubaocheng/toolkit/ChatUi;->actionsJumpHistory(Lorg/json/JSONArray;I)V

    .line 391
    goto/16 :goto_3

    .line 392
    :cond_1
    invoke-static {v1, v2}, Lcom/dubaocheng/toolkit/MessageRowActions;->historyIndex(Lorg/json/JSONArray;Ljava/lang/String;)I

    move-result v4

    .line 393
    if-gez v4, :cond_2

    const-string v1, "\u539f\u6d88\u606f\u6682\u4e0d\u53ef\u89c1\uff0c\u53ef\u5c1d\u8bd5\u52a0\u8f7d\u66f4\u65e9\u7684\u6d88\u606f"

    invoke-static {p0, v1}, Lcom/dubaocheng/toolkit/MessageRowActions;->toast(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;)V

    return-void

    .line 394
    :cond_2
    new-instance v6, Ljava/util/LinkedHashMap;

    invoke-direct {v6}, Ljava/util/LinkedHashMap;-><init>()V

    .line 395
    add-int/lit8 v4, v4, -0x6

    invoke-static {v5, v4}, Ljava/lang/Math;->max(II)I

    move-result v4

    :goto_0
    invoke-virtual/range {p8 .. p8}, Lorg/json/JSONArray;->length()I

    move-result v7

    const-string v8, "id"

    if-lt v4, v7, :cond_6

    .line 399
    if-eqz v3, :cond_5

    move v1, v5

    :goto_1
    invoke-virtual {v3}, Lorg/json/JSONArray;->length()I

    move-result v4

    if-lt v1, v4, :cond_3

    goto :goto_2

    .line 400
    :cond_3
    invoke-virtual {v3, v1}, Lorg/json/JSONArray;->optJSONObject(I)Lorg/json/JSONObject;

    move-result-object v4

    .line 401
    invoke-static {v4, v8}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v7

    .line 402
    invoke-virtual {v7}, Ljava/lang/String;->isEmpty()Z

    move-result v9

    if-eqz v9, :cond_4

    new-instance v7, Ljava/lang/StringBuilder;

    const-string v9, "pending:"

    invoke-direct {v7, v9}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    invoke-virtual {v7, v1}, Ljava/lang/StringBuilder;->append(I)Ljava/lang/StringBuilder;

    move-result-object v7

    invoke-virtual {v7}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v7

    :cond_4
    invoke-virtual {v6, v7, v4}, Ljava/util/LinkedHashMap;->put(Ljava/lang/Object;Ljava/lang/Object;)Ljava/lang/Object;

    .line 399
    add-int/lit8 v1, v1, 0x1

    goto :goto_1

    .line 404
    :cond_5
    :goto_2
    new-instance v1, Ljava/util/ArrayList;

    invoke-virtual {v6}, Ljava/util/LinkedHashMap;->values()Ljava/util/Collection;

    move-result-object v3

    invoke-direct {v1, v3}, Ljava/util/ArrayList;-><init>(Ljava/util/Collection;)V

    .line 405
    new-instance v3, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda11;

    invoke-direct {v3}, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda11;-><init>()V

    invoke-static {v3}, Ljava/util/Comparator;->comparingLong(Ljava/util/function/ToLongFunction;)Ljava/util/Comparator;

    move-result-object v3

    .line 406
    new-instance v4, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda12;

    invoke-direct {v4}, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda12;-><init>()V

    invoke-interface {v3, v4}, Ljava/util/Comparator;->thenComparing(Ljava/util/function/Function;)Ljava/util/Comparator;

    move-result-object v3

    .line 405
    invoke-virtual {v1, v3}, Ljava/util/ArrayList;->sort(Ljava/util/Comparator;)V

    .line 407
    new-instance v3, Lorg/json/JSONArray;

    invoke-direct {v3, v1}, Lorg/json/JSONArray;-><init>(Ljava/util/Collection;)V

    .line 408
    invoke-static {v3, v2}, Lcom/dubaocheng/toolkit/MessageRowActions;->historyIndex(Lorg/json/JSONArray;Ljava/lang/String;)I

    move-result v1

    add-int/lit8 v1, v1, -0x3

    invoke-static {v5, v1}, Ljava/lang/Math;->max(II)I

    move-result v1

    invoke-virtual {p0, v3, v1}, Lcom/dubaocheng/toolkit/ChatUi;->actionsJumpHistory(Lorg/json/JSONArray;I)V

    .line 410
    :goto_3
    move-object v0, p0

    move-object v1, p1

    move-object/from16 v2, p7

    move-object v3, p2

    move-object v4, p3

    move-wide v5, p4

    move-object/from16 v7, p6

    invoke-static/range {v0 .. v7}, Lcom/dubaocheng/toolkit/MessageRowActions;->showTarget(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/ScrollView;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;JLjava/lang/Object;)V

    .line 411
    return-void

    .line 396
    :cond_6
    invoke-virtual {v1, v4}, Lorg/json/JSONArray;->optJSONObject(I)Lorg/json/JSONObject;

    move-result-object v7

    .line 397
    invoke-static {v7, v8}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v8

    invoke-virtual {v6, v8, v7}, Ljava/util/LinkedHashMap;->put(Ljava/lang/Object;Ljava/lang/Object;)Ljava/lang/Object;

    .line 395
    add-int/lit8 v4, v4, 0x1

    goto :goto_0
.end method

.method static synthetic lambda$8(Lorg/json/JSONObject;)J
    .locals 2

    .line 405
    const-string v0, "created_at"

    invoke-static {p0, v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object p0

    invoke-static {p0}, Lcom/dubaocheng/toolkit/ChatHistory;->millis(Ljava/lang/String;)J

    move-result-wide v0

    return-wide v0
.end method

.method static synthetic lambda$9(Lorg/json/JSONObject;)Ljava/lang/String;
    .locals 1

    .line 406
    const-string v0, "id"

    invoke-static {p0, v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object p0

    return-object p0
.end method

.method private static menu(Lcom/dubaocheng/toolkit/ChatUi;Landroid/view/View;Lorg/json/JSONObject;)V
    .locals 12

    .line 430
    const-string v0, "body"

    invoke-static {p2, v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v0

    const-string v1, "id"

    invoke-static {p2, v1}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v1

    invoke-static {v1}, Lcom/dubaocheng/toolkit/ChatHistory;->id(Ljava/lang/String;)Z

    move-result v1

    .line 431
    new-instance v8, Landroid/widget/LinearLayout;

    iget-object v2, p0, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-direct {v8, v2}, Landroid/widget/LinearLayout;-><init>(Landroid/content/Context;)V

    .line 432
    const/16 v2, 0x11

    invoke-virtual {v8, v2}, Landroid/widget/LinearLayout;->setGravity(I)V

    const/4 v2, 0x4

    invoke-virtual {p0, v2}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v3

    invoke-virtual {p0, v2}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v2

    const/4 v9, 0x0

    invoke-virtual {v8, v3, v9, v2, v9}, Landroid/widget/LinearLayout;->setPadding(IIII)V

    .line 433
    new-instance v10, Landroid/widget/PopupWindow;

    const/4 v2, -0x2

    const/4 v11, 0x1

    invoke-direct {v10, v8, v2, v2, v11}, Landroid/widget/PopupWindow;-><init>(Landroid/view/View;IIZ)V

    .line 434
    invoke-virtual {v10, v11}, Landroid/widget/PopupWindow;->setOutsideTouchable(Z)V

    const v2, -0xc0c0bf

    const/16 v3, 0xb

    invoke-static {p0, v2, v3}, Lcom/dubaocheng/toolkit/MessageRowActions;->shape(Lcom/dubaocheng/toolkit/ChatUi;II)Landroid/graphics/drawable/GradientDrawable;

    move-result-object v2

    invoke-virtual {v10, v2}, Landroid/widget/PopupWindow;->setBackgroundDrawable(Landroid/graphics/drawable/Drawable;)V

    .line 435
    const/4 v2, 0x7

    invoke-virtual {p0, v2}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v2

    int-to-float v2, v2

    invoke-virtual {v10, v2}, Landroid/widget/PopupWindow;->setElevation(F)V

    .line 436
    invoke-static {v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->textMessage(Ljava/lang/String;)Z

    move-result v2

    if-eqz v2, :cond_0

    new-instance v7, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda16;

    invoke-direct {v7, p0, v0}, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda16;-><init>(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;)V

    const-string v5, "\u25a3"

    const-string v6, "\u590d\u5236"

    move-object v2, p0

    move-object v3, v8

    move-object v4, v10

    invoke-static/range {v2 .. v7}, Lcom/dubaocheng/toolkit/MessageRowActions;->choice(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/LinearLayout;Landroid/widget/PopupWindow;Ljava/lang/String;Ljava/lang/String;Ljava/lang/Runnable;)V

    .line 440
    :cond_0
    if-eqz v1, :cond_1

    new-instance v7, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda17;

    invoke-direct {v7, p0, p2}, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda17;-><init>(Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;)V

    const-string v5, "\u275d"

    const-string v6, "\u56de\u590d"

    move-object v2, p0

    move-object v3, v8

    move-object v4, v10

    invoke-static/range {v2 .. v7}, Lcom/dubaocheng/toolkit/MessageRowActions;->choice(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/LinearLayout;Landroid/widget/PopupWindow;Ljava/lang/String;Ljava/lang/String;Ljava/lang/Runnable;)V

    .line 441
    :cond_1
    invoke-static {p2}, Lcom/dubaocheng/toolkit/MessageRowActions;->eligibleEdit(Lorg/json/JSONObject;)Z

    move-result v0

    if-eqz v0, :cond_2

    .line 442
    new-instance v7, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda18;

    invoke-direct {v7, p0, p2}, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda18;-><init>(Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;)V

    const-string v5, "\u270e"

    const-string v6, "\u7f16\u8f91"

    move-object v2, p0

    move-object v3, v8

    move-object v4, v10

    invoke-static/range {v2 .. v7}, Lcom/dubaocheng/toolkit/MessageRowActions;->choice(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/LinearLayout;Landroid/widget/PopupWindow;Ljava/lang/String;Ljava/lang/String;Ljava/lang/Runnable;)V

    .line 443
    new-instance v7, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda19;

    invoke-direct {v7, p0, p2}, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda19;-><init>(Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;)V

    const-string v5, "\u21b6"

    const-string v6, "\u64a4\u56de"

    invoke-static/range {v2 .. v7}, Lcom/dubaocheng/toolkit/MessageRowActions;->choice(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/LinearLayout;Landroid/widget/PopupWindow;Ljava/lang/String;Ljava/lang/String;Ljava/lang/Runnable;)V

    .line 446
    :cond_2
    invoke-virtual {p1}, Landroid/view/View;->isAttachedToWindow()Z

    move-result p2

    if-eqz p2, :cond_3

    invoke-virtual {p1}, Landroid/view/View;->getHeight()I

    move-result p2

    neg-int p2, p2

    const/16 v0, 0x40

    invoke-virtual {p0, v0}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result p0

    sub-int/2addr p2, p0

    invoke-virtual {v10, p1, v9, p2, v11}, Landroid/widget/PopupWindow;->showAsDropDown(Landroid/view/View;III)V

    .line 447
    :cond_3
    return-void
.end method

.method static merge(Landroid/database/sqlite/SQLiteDatabase;Ljava/lang/String;Ljava/lang/String;Lorg/json/JSONObject;)V
    .locals 19

    .line 97
    move-object/from16 v0, p3

    const-string v1, "action_meta"

    const-string v2, "id"

    invoke-static {v0, v2}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v2

    .line 98
    invoke-static {v2}, Lcom/dubaocheng/toolkit/ChatHistory;->id(Ljava/lang/String;)Z

    move-result v3

    if-eqz v3, :cond_16

    invoke-virtual/range {p1 .. p1}, Ljava/lang/String;->isEmpty()Z

    move-result v3

    if-nez v3, :cond_16

    invoke-virtual/range {p2 .. p2}, Ljava/lang/String;->isEmpty()Z

    move-result v3

    if-eqz v3, :cond_0

    goto/16 :goto_6

    .line 99
    :cond_0
    invoke-static/range {p3 .. p3}, Lcom/dubaocheng/toolkit/MessageRowActions;->recall(Lorg/json/JSONObject;)Z

    move-result v3

    const-string v4, "reply_to_id"

    const/4 v5, 0x1

    const/4 v6, 0x0

    const-string v7, "edited_at"

    if-nez v3, :cond_1

    invoke-static {v0, v7}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v3

    invoke-virtual {v3}, Ljava/lang/String;->isEmpty()Z

    move-result v3

    if-eqz v3, :cond_1

    invoke-static {v0, v4}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v3

    invoke-virtual {v3}, Ljava/lang/String;->isEmpty()Z

    move-result v3

    if-eqz v3, :cond_1

    move v3, v6

    goto :goto_0

    :cond_1
    move v3, v5

    .line 100
    :goto_0
    if-nez v3, :cond_2

    return-void

    .line 101
    :cond_2
    sget-object v3, Ljava/util/Locale;->ROOT:Ljava/util/Locale;

    invoke-virtual {v2, v3}, Ljava/lang/String;->toLowerCase(Ljava/util/Locale;)Ljava/lang/String;

    move-result-object v2

    move-object/from16 v3, p1

    move-object/from16 v8, p2

    filled-new-array {v3, v8, v2}, [Ljava/lang/String;

    move-result-object v2

    .line 103
    new-instance v3, Lorg/json/JSONObject;

    invoke-direct {v3}, Lorg/json/JSONObject;-><init>()V

    .line 104
    nop

    .line 105
    const/16 v16, 0x0

    :try_start_0
    const-string v9, "conversation_message"

    filled-new-array {v1}, [Ljava/lang/String;

    move-result-object v10

    const-string v11, "owner=? AND channel=? AND id=?"

    const/4 v14, 0x0

    const/4 v15, 0x0

    const/4 v13, 0x0

    move-object/from16 v8, p0

    move-object v12, v2

    invoke-virtual/range {v8 .. v15}, Landroid/database/sqlite/SQLiteDatabase;->query(Ljava/lang/String;[Ljava/lang/String;Ljava/lang/String;[Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;)Landroid/database/Cursor;

    move-result-object v8
    :try_end_0
    .catchall {:try_start_0 .. :try_end_0} :catchall_1

    .line 106
    :try_start_1
    invoke-interface {v8}, Landroid/database/Cursor;->moveToFirst()Z

    move-result v9

    if-eqz v9, :cond_3

    invoke-interface {v8, v6}, Landroid/database/Cursor;->isNull(I)Z

    move-result v9

    if-nez v9, :cond_4

    invoke-interface {v8, v6}, Landroid/database/Cursor;->getString(I)Ljava/lang/String;

    move-result-object v3

    invoke-static {v3}, Lcom/dubaocheng/toolkit/MessageRowActions;->parse(Ljava/lang/String;)Lorg/json/JSONObject;

    move-result-object v3
    :try_end_1
    .catchall {:try_start_1 .. :try_end_1} :catchall_0

    goto :goto_1

    :cond_3
    move v5, v6

    .line 107
    :cond_4
    :goto_1
    if-eqz v8, :cond_5

    :try_start_2
    invoke-interface {v8}, Landroid/database/Cursor;->close()V
    :try_end_2
    .catchall {:try_start_2 .. :try_end_2} :catchall_1

    .line 108
    :cond_5
    if-nez v5, :cond_6

    return-void

    .line 109
    :cond_6
    invoke-virtual {v3}, Lorg/json/JSONObject;->toString()Ljava/lang/String;

    move-result-object v5

    .line 110
    invoke-static {v3}, Lcom/dubaocheng/toolkit/MessageRowActions;->recall(Lorg/json/JSONObject;)Z

    move-result v9

    invoke-static/range {p3 .. p3}, Lcom/dubaocheng/toolkit/MessageRowActions;->recall(Lorg/json/JSONObject;)Z

    move-result v10

    .line 111
    invoke-static {v3, v7}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v8

    invoke-static {v8}, Lcom/dubaocheng/toolkit/ChatHistory;->millis(Ljava/lang/String;)J

    move-result-wide v11

    invoke-static {v0, v7}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v8

    invoke-static {v8}, Lcom/dubaocheng/toolkit/ChatHistory;->millis(Ljava/lang/String;)J

    move-result-wide v13

    .line 112
    new-instance v15, Landroid/content/ContentValues;

    invoke-direct {v15}, Landroid/content/ContentValues;-><init>()V

    .line 113
    sget-object v8, Lcom/dubaocheng/toolkit/MessageRowActions;->KEYS:[Ljava/lang/String;

    array-length v6, v8

    move-object/from16 v18, v4

    const/4 v4, 0x0

    :goto_2
    if-lt v4, v6, :cond_b

    .line 120
    const-string v4, "body"

    if-eqz v10, :cond_7

    if-nez v9, :cond_7

    const-string v0, "\u6d88\u606f\u5df2\u64a4\u56de"

    invoke-virtual {v15, v4, v0}, Landroid/content/ContentValues;->put(Ljava/lang/String;Ljava/lang/String;)V

    goto :goto_3

    .line 121
    :cond_7
    if-nez v9, :cond_8

    const-wide/16 v6, 0x0

    cmp-long v6, v13, v6

    if-lez v6, :cond_8

    cmp-long v6, v13, v11

    if-lez v6, :cond_8

    invoke-static {v0, v4}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v6

    invoke-virtual {v6}, Ljava/lang/String;->isEmpty()Z

    move-result v6

    if-nez v6, :cond_8

    .line 122
    invoke-static {v0, v4}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v0

    invoke-virtual {v15, v4, v0}, Landroid/content/ContentValues;->put(Ljava/lang/String;Ljava/lang/String;)V

    .line 124
    :cond_8
    :goto_3
    invoke-virtual {v3}, Lorg/json/JSONObject;->toString()Ljava/lang/String;

    move-result-object v0

    .line 125
    invoke-virtual {v5, v0}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v3

    if-nez v3, :cond_9

    invoke-virtual {v15, v1, v0}, Landroid/content/ContentValues;->put(Ljava/lang/String;Ljava/lang/String;)V

    .line 126
    :cond_9
    invoke-virtual {v15}, Landroid/content/ContentValues;->size()I

    move-result v0

    if-lez v0, :cond_a

    const-string v0, "conversation_message"

    const-string v1, "owner=? AND channel=? AND id=?"

    move-object/from16 v3, p0

    invoke-virtual {v3, v0, v15, v1, v2}, Landroid/database/sqlite/SQLiteDatabase;->update(Ljava/lang/String;Landroid/content/ContentValues;Ljava/lang/String;[Ljava/lang/String;)I

    .line 127
    :cond_a
    return-void

    .line 113
    :cond_b
    move-object/from16 v17, v1

    aget-object v1, v8, v4

    .line 114
    invoke-virtual {v0, v1}, Lorg/json/JSONObject;->has(Ljava/lang/String;)Z

    move-result v16

    if-nez v16, :cond_c

    move-object/from16 p1, v2

    move-object/from16 p2, v5

    goto/16 :goto_4

    .line 115
    :cond_c
    move-object/from16 p1, v2

    const-string v2, "recalled_at"

    invoke-virtual {v2, v1}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v2

    if-nez v2, :cond_d

    invoke-virtual {v7, v1}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v2

    if-eqz v2, :cond_e

    :cond_d
    invoke-static {v0, v1}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v2

    invoke-virtual {v2}, Ljava/lang/String;->isEmpty()Z

    move-result v2

    if-eqz v2, :cond_e

    move-object/from16 p2, v5

    goto :goto_4

    .line 116
    :cond_e
    invoke-virtual {v7, v1}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v2

    if-eqz v2, :cond_f

    cmp-long v2, v11, v13

    if-lez v2, :cond_f

    move-object/from16 p2, v5

    goto :goto_4

    .line 117
    :cond_f
    move-object/from16 v2, v18

    invoke-virtual {v2, v1}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v16

    if-eqz v16, :cond_10

    invoke-static {v3, v1}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v16

    invoke-virtual/range {v16 .. v16}, Ljava/lang/String;->isEmpty()Z

    move-result v16

    if-nez v16, :cond_10

    move-object/from16 v18, v2

    invoke-static {v3, v1}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v2

    move-object/from16 p2, v5

    invoke-static {v0, v1}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v5

    invoke-virtual {v2, v5}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v2

    if-nez v2, :cond_11

    goto :goto_4

    :cond_10
    move-object/from16 v18, v2

    move-object/from16 p2, v5

    .line 118
    :cond_11
    invoke-static {v0, v1}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v2

    invoke-virtual {v2}, Ljava/lang/String;->isEmpty()Z

    move-result v2

    if-eqz v2, :cond_12

    invoke-virtual {v3, v1}, Lorg/json/JSONObject;->remove(Ljava/lang/String;)Ljava/lang/Object;

    goto :goto_4

    :cond_12
    invoke-static {v0, v1}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v2

    invoke-static {v3, v1, v2}, Lcom/dubaocheng/toolkit/MessageRowActions;->put(Lorg/json/JSONObject;Ljava/lang/String;Ljava/lang/Object;)V

    .line 113
    :goto_4
    add-int/lit8 v4, v4, 0x1

    move-object/from16 v2, p1

    move-object/from16 v5, p2

    move-object/from16 v1, v17

    goto/16 :goto_2

    .line 107
    :catchall_0
    move-exception v0

    move-object/from16 v16, v0

    if-eqz v8, :cond_13

    :try_start_3
    invoke-interface {v8}, Landroid/database/Cursor;->close()V

    :cond_13
    throw v16
    :try_end_3
    .catchall {:try_start_3 .. :try_end_3} :catchall_1

    :catchall_1
    move-exception v0

    move-object v1, v0

    move-object/from16 v0, v16

    if-eqz v0, :cond_14

    if-eq v0, v1, :cond_15

    invoke-virtual {v0, v1}, Ljava/lang/Throwable;->addSuppressed(Ljava/lang/Throwable;)V

    goto :goto_5

    :cond_14
    move-object v0, v1

    :cond_15
    :goto_5
    throw v0

    .line 98
    :cond_16
    :goto_6
    return-void
.end method

.method private static mutate(Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;Ljava/lang/String;Ljava/lang/String;)V
    .locals 10

    .line 485
    invoke-static {p1}, Lcom/dubaocheng/toolkit/MessageRowActions;->eligibleEdit(Lorg/json/JSONObject;)Z

    move-result v0

    if-nez v0, :cond_0

    return-void

    .line 486
    :cond_0
    invoke-static {p0}, Lcom/dubaocheng/toolkit/MessageRowActions;->owner(Lcom/dubaocheng/toolkit/ChatUi;)Ljava/lang/String;

    move-result-object v5

    invoke-static {p0}, Lcom/dubaocheng/toolkit/MessageRowActions;->channel(Lcom/dubaocheng/toolkit/ChatUi;)Ljava/lang/String;

    move-result-object v7

    const-string v0, "id"

    invoke-static {p1, v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v6

    iget-object v1, p0, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    iget-object v1, v1, Lcom/dubaocheng/toolkit/MainActivity;->api:Lcom/dubaocheng/toolkit/Api;

    invoke-virtual {v1}, Lcom/dubaocheng/toolkit/Api;->chatGeneration()J

    move-result-wide v2

    .line 487
    invoke-static {v7}, Lcom/dubaocheng/toolkit/MessageRowActions;->isAI(Ljava/lang/String;)Z

    move-result v1

    .line 488
    invoke-virtual {v5}, Ljava/lang/String;->isEmpty()Z

    move-result v4

    if-nez v4, :cond_6

    invoke-virtual {v7}, Ljava/lang/String;->isEmpty()Z

    move-result v4

    if-nez v4, :cond_6

    if-nez v1, :cond_1

    invoke-static {v7}, Lcom/dubaocheng/toolkit/ChatHistory;->id(Ljava/lang/String;)Z

    move-result v4

    if-nez v4, :cond_1

    goto :goto_2

    .line 489
    :cond_1
    const-string v4, "action"

    const-string v8, "message_id"

    filled-new-array {v4, p2, v8, v6}, [Ljava/lang/Object;

    move-result-object p2

    invoke-static {p2}, Lcom/dubaocheng/toolkit/MessageRowActions;->payload([Ljava/lang/Object;)Lorg/json/JSONObject;

    move-result-object p2

    .line 490
    if-eqz v1, :cond_2

    const-string v0, "peer"

    :cond_2
    if-eqz v1, :cond_3

    invoke-static {v7}, Lcom/dubaocheng/toolkit/MessageRowActions;->aiPeer(Ljava/lang/String;)Ljava/lang/String;

    move-result-object v4

    goto :goto_0

    :cond_3
    move-object v4, v7

    :goto_0
    invoke-static {p2, v0, v4}, Lcom/dubaocheng/toolkit/MessageRowActions;->put(Lorg/json/JSONObject;Ljava/lang/String;Ljava/lang/Object;)V

    .line 491
    if-eqz p3, :cond_4

    const-string v0, "body"

    invoke-static {p2, v0, p3}, Lcom/dubaocheng/toolkit/MessageRowActions;->put(Lorg/json/JSONObject;Ljava/lang/String;Ljava/lang/Object;)V

    .line 492
    :cond_4
    iget-object p3, p0, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    iget-object p3, p3, Lcom/dubaocheng/toolkit/MainActivity;->api:Lcom/dubaocheng/toolkit/Api;

    if-eqz v1, :cond_5

    const-string v0, "/api/direct-messages?ai_sessions=1"

    goto :goto_1

    :cond_5
    const-string v0, "/api/direct-messages"

    :goto_1
    new-instance v9, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda0;

    move-object v1, v9

    move-object v4, p0

    move-object v8, p1

    invoke-direct/range {v1 .. v8}, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda0;-><init>(JLcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Lorg/json/JSONObject;)V

    invoke-virtual {p3, v0, p2, v9}, Lcom/dubaocheng/toolkit/Api;->post(Ljava/lang/String;Lorg/json/JSONObject;Lcom/dubaocheng/toolkit/Api$Reply;)V

    .line 504
    return-void

    .line 488
    :cond_6
    :goto_2
    return-void
.end method

.method private static owner(Lcom/dubaocheng/toolkit/ChatUi;)Ljava/lang/String;
    .locals 0

    .line 68
    iget-object p0, p0, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    iget-object p0, p0, Lcom/dubaocheng/toolkit/MainActivity;->api:Lcom/dubaocheng/toolkit/Api;

    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/Api;->username()Ljava/lang/String;

    move-result-object p0

    return-object p0
.end method

.method private static parse(Ljava/lang/String;)Lorg/json/JSONObject;
    .locals 1

    .line 87
    :try_start_0
    new-instance v0, Lorg/json/JSONObject;

    invoke-direct {v0, p0}, Lorg/json/JSONObject;-><init>(Ljava/lang/String;)V
    :try_end_0
    .catch Ljava/lang/Exception; {:try_start_0 .. :try_end_0} :catch_0

    return-object v0

    :catch_0
    move-exception p0

    new-instance p0, Lorg/json/JSONObject;

    invoke-direct {p0}, Lorg/json/JSONObject;-><init>()V

    return-object p0
.end method

.method private static varargs payload([Ljava/lang/Object;)Lorg/json/JSONObject;
    .locals 4

    .line 76
    new-instance v0, Lorg/json/JSONObject;

    invoke-direct {v0}, Lorg/json/JSONObject;-><init>()V

    const/4 v1, 0x0

    :goto_0
    add-int/lit8 v2, v1, 0x1

    array-length v3, p0

    if-lt v2, v3, :cond_0

    return-object v0

    :cond_0
    aget-object v3, p0, v1

    check-cast v3, Ljava/lang/String;

    aget-object v2, p0, v2

    invoke-static {v0, v3, v2}, Lcom/dubaocheng/toolkit/MessageRowActions;->put(Lorg/json/JSONObject;Ljava/lang/String;Ljava/lang/Object;)V

    add-int/lit8 v1, v1, 0x2

    goto :goto_0
.end method

.method static prepareFallback(Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;)V
    .locals 1

    .line 201
    new-instance v0, Lorg/json/JSONObject;

    invoke-direct {v0}, Lorg/json/JSONObject;-><init>()V

    invoke-static {p0, v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->prepareOutgoing(Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;)V

    invoke-static {v0, p1}, Lcom/dubaocheng/toolkit/MessageRowActions;->copyReply(Lorg/json/JSONObject;Lorg/json/JSONObject;)V

    .line 202
    invoke-static {p0}, Lcom/dubaocheng/toolkit/MessageRowActions;->clear(Lcom/dubaocheng/toolkit/ChatUi;)V

    .line 203
    return-void
.end method

.method static prepareOutgoing(Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;)V
    .locals 3

    .line 195
    sget-object v0, Lcom/dubaocheng/toolkit/MessageRowActions;->DRAFT:Ljava/util/WeakHashMap;

    invoke-virtual {v0, p0}, Ljava/util/WeakHashMap;->get(Ljava/lang/Object;)Ljava/lang/Object;

    move-result-object v0

    check-cast v0, Lcom/dubaocheng/toolkit/MessageRowActions$Quote;

    .line 196
    if-eqz v0, :cond_1

    invoke-static {p0}, Lcom/dubaocheng/toolkit/MessageRowActions;->owner(Lcom/dubaocheng/toolkit/ChatUi;)Ljava/lang/String;

    move-result-object v1

    iget-object v2, v0, Lcom/dubaocheng/toolkit/MessageRowActions$Quote;->owner:Ljava/lang/String;

    invoke-virtual {v1, v2}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v1

    if-eqz v1, :cond_1

    invoke-static {p0}, Lcom/dubaocheng/toolkit/MessageRowActions;->channel(Lcom/dubaocheng/toolkit/ChatUi;)Ljava/lang/String;

    move-result-object v1

    iget-object v2, v0, Lcom/dubaocheng/toolkit/MessageRowActions$Quote;->channel:Ljava/lang/String;

    invoke-virtual {v1, v2}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v1

    if-eqz v1, :cond_1

    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/ChatUi;->actionsInput()Landroid/widget/EditText;

    move-result-object p0

    iget-object v1, v0, Lcom/dubaocheng/toolkit/MessageRowActions$Quote;->field:Landroid/widget/EditText;

    if-eq p0, v1, :cond_0

    goto :goto_0

    .line 197
    :cond_0
    const-string p0, "reply_to_id"

    iget-object v1, v0, Lcom/dubaocheng/toolkit/MessageRowActions$Quote;->id:Ljava/lang/String;

    invoke-static {p1, p0, v1}, Lcom/dubaocheng/toolkit/MessageRowActions;->put(Lorg/json/JSONObject;Ljava/lang/String;Ljava/lang/Object;)V

    .line 198
    const-string p0, "reply_preview"

    iget-object v0, v0, Lcom/dubaocheng/toolkit/MessageRowActions$Quote;->text:Ljava/lang/String;

    invoke-static {p1, p0, v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->put(Lorg/json/JSONObject;Ljava/lang/String;Ljava/lang/Object;)V

    .line 199
    return-void

    .line 196
    :cond_1
    :goto_0
    return-void
.end method

.method private static put(Lorg/json/JSONObject;Ljava/lang/String;Ljava/lang/Object;)V
    .locals 0

    .line 74
    :try_start_0
    invoke-virtual {p0, p1, p2}, Lorg/json/JSONObject;->put(Ljava/lang/String;Ljava/lang/Object;)Lorg/json/JSONObject;
    :try_end_0
    .catch Ljava/lang/Exception; {:try_start_0 .. :try_end_0} :catch_0

    goto :goto_0

    :catch_0
    move-exception p0

    :goto_0
    return-void
.end method

.method static recall(Lorg/json/JSONObject;)Z
    .locals 1

    .line 59
    const-string v0, "recalled_at"

    invoke-static {p0, v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object p0

    invoke-virtual {p0}, Ljava/lang/String;->isEmpty()Z

    move-result p0

    xor-int/lit8 p0, p0, 0x1

    return p0
.end method

.method static reconcile(Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;)V
    .locals 19

    .line 143
    move-object/from16 v0, p1

    if-nez v0, :cond_0

    return-void

    .line 144
    :cond_0
    invoke-virtual/range {p0 .. p0}, Lcom/dubaocheng/toolkit/ChatUi;->actionsHistory()Lorg/json/JSONArray;

    move-result-object v1

    .line 145
    if-eqz v1, :cond_f

    invoke-virtual {v1}, Lorg/json/JSONArray;->length()I

    move-result v2

    if-nez v2, :cond_1

    goto/16 :goto_8

    .line 146
    :cond_1
    new-instance v2, Ljava/util/HashMap;

    invoke-direct {v2}, Ljava/util/HashMap;-><init>()V

    .line 147
    const/4 v4, 0x0

    :goto_0
    invoke-virtual {v1}, Lorg/json/JSONArray;->length()I

    move-result v5

    const-string v6, "id"

    if-lt v4, v5, :cond_d

    .line 151
    nop

    .line 152
    const-string v1, "items"

    const-string v4, "changes"

    const-string v5, "messages"

    filled-new-array {v5, v1, v4}, [Ljava/lang/String;

    move-result-object v5

    const/4 v1, 0x0

    const/4 v7, 0x0

    :goto_1
    const/4 v4, 0x3

    if-lt v7, v4, :cond_4

    .line 171
    if-eqz v1, :cond_3

    .line 172
    invoke-virtual/range {p0 .. p0}, Lcom/dubaocheng/toolkit/ChatUi;->actionsLog()Landroid/widget/ScrollView;

    move-result-object v0

    if-nez v0, :cond_2

    const/4 v3, 0x0

    goto :goto_2

    :cond_2
    invoke-virtual {v0}, Landroid/widget/ScrollView;->getScrollY()I

    move-result v3

    .line 173
    :goto_2
    invoke-virtual/range {p0 .. p0}, Lcom/dubaocheng/toolkit/ChatUi;->actionsRefreshVisible()V

    .line 174
    if-eqz v0, :cond_3

    new-instance v1, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda7;

    move-object/from16 v8, p0

    invoke-direct {v1, v0, v8, v3}, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda7;-><init>(Landroid/widget/ScrollView;Lcom/dubaocheng/toolkit/ChatUi;I)V

    invoke-virtual {v0, v1}, Landroid/widget/ScrollView;->post(Ljava/lang/Runnable;)Z

    .line 176
    :cond_3
    return-void

    .line 152
    :cond_4
    move-object/from16 v8, p0

    aget-object v4, v5, v7

    .line 153
    invoke-virtual {v0, v4}, Lorg/json/JSONObject;->optJSONArray(Ljava/lang/String;)Lorg/json/JSONArray;

    move-result-object v9

    .line 154
    if-nez v9, :cond_5

    goto :goto_4

    .line 155
    :cond_5
    const/4 v4, 0x0

    :goto_3
    invoke-virtual {v9}, Lorg/json/JSONArray;->length()I

    move-result v10

    const/16 v11, 0x3c

    invoke-static {v10, v11}, Ljava/lang/Math;->min(II)I

    move-result v10

    if-lt v4, v10, :cond_6

    .line 152
    :goto_4
    add-int/lit8 v7, v7, 0x1

    goto :goto_1

    .line 156
    :cond_6
    invoke-virtual {v9, v4}, Lorg/json/JSONArray;->optJSONObject(I)Lorg/json/JSONObject;

    move-result-object v10

    .line 157
    invoke-static {v10, v6}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v11

    invoke-virtual {v2, v11}, Ljava/util/HashMap;->get(Ljava/lang/Object;)Ljava/lang/Object;

    move-result-object v11

    check-cast v11, Lorg/json/JSONObject;

    .line 158
    if-eqz v11, :cond_c

    if-nez v10, :cond_7

    goto/16 :goto_7

    .line 159
    :cond_7
    invoke-static {v11}, Lcom/dubaocheng/toolkit/MessageRowActions;->recall(Lorg/json/JSONObject;)Z

    move-result v12

    invoke-static {v10}, Lcom/dubaocheng/toolkit/MessageRowActions;->recall(Lorg/json/JSONObject;)Z

    move-result v13

    .line 160
    const-string v14, "edited_at"

    invoke-static {v11, v14}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v15

    invoke-static {v15}, Lcom/dubaocheng/toolkit/ChatHistory;->millis(Ljava/lang/String;)J

    move-result-wide v15

    invoke-static {v10, v14}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v17

    invoke-static/range {v17 .. v17}, Lcom/dubaocheng/toolkit/ChatHistory;->millis(Ljava/lang/String;)J

    move-result-wide v17

    .line 161
    invoke-virtual {v11}, Lorg/json/JSONObject;->toString()Ljava/lang/String;

    move-result-object v3

    .line 162
    const-string v0, "body"

    if-eqz v13, :cond_8

    const-string v14, "\u6d88\u606f\u5df2\u64a4\u56de"

    invoke-static {v11, v0, v14}, Lcom/dubaocheng/toolkit/MessageRowActions;->put(Lorg/json/JSONObject;Ljava/lang/String;Ljava/lang/Object;)V

    const-string v0, "recalled_at"

    invoke-static {v10, v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v14

    invoke-static {v11, v0, v14}, Lcom/dubaocheng/toolkit/MessageRowActions;->put(Lorg/json/JSONObject;Ljava/lang/String;Ljava/lang/Object;)V

    goto :goto_5

    .line 163
    :cond_8
    if-nez v12, :cond_9

    cmp-long v15, v17, v15

    if-lez v15, :cond_9

    invoke-static {v10, v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v15

    invoke-static {v11, v0, v15}, Lcom/dubaocheng/toolkit/MessageRowActions;->put(Lorg/json/JSONObject;Ljava/lang/String;Ljava/lang/Object;)V

    invoke-static {v10, v14}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v0

    invoke-static {v11, v14, v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->put(Lorg/json/JSONObject;Ljava/lang/String;Ljava/lang/Object;)V

    .line 164
    :cond_9
    :goto_5
    if-nez v12, :cond_b

    if-nez v13, :cond_b

    const-string v0, "reply_to_id"

    invoke-static {v10, v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v12

    invoke-virtual {v12}, Ljava/lang/String;->isEmpty()Z

    move-result v12

    if-nez v12, :cond_b

    .line 165
    invoke-static {v10, v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v12

    invoke-static {v11, v0, v12}, Lcom/dubaocheng/toolkit/MessageRowActions;->put(Lorg/json/JSONObject;Ljava/lang/String;Ljava/lang/Object;)V

    .line 166
    const-string v0, "reply_preview"

    invoke-virtual {v10, v0}, Lorg/json/JSONObject;->has(Ljava/lang/String;)Z

    move-result v12

    if-eqz v12, :cond_b

    invoke-virtual {v10, v0}, Lorg/json/JSONObject;->isNull(Ljava/lang/String;)Z

    move-result v12

    if-eqz v12, :cond_a

    invoke-virtual {v11, v0}, Lorg/json/JSONObject;->remove(Ljava/lang/String;)Ljava/lang/Object;

    goto :goto_6

    :cond_a
    invoke-static {v10, v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v10

    invoke-static {v11, v0, v10}, Lcom/dubaocheng/toolkit/MessageRowActions;->put(Lorg/json/JSONObject;Ljava/lang/String;Ljava/lang/Object;)V

    .line 168
    :cond_b
    :goto_6
    invoke-virtual {v11}, Lorg/json/JSONObject;->toString()Ljava/lang/String;

    move-result-object v0

    invoke-virtual {v3, v0}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v0

    xor-int/lit8 v0, v0, 0x1

    or-int/2addr v1, v0

    .line 155
    :cond_c
    :goto_7
    add-int/lit8 v4, v4, 0x1

    move-object/from16 v0, p1

    goto/16 :goto_3

    .line 148
    :cond_d
    move-object/from16 v8, p0

    invoke-virtual {v1, v4}, Lorg/json/JSONArray;->optJSONObject(I)Lorg/json/JSONObject;

    move-result-object v0

    invoke-static {v0, v6}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v3

    .line 149
    invoke-virtual {v3}, Ljava/lang/String;->isEmpty()Z

    move-result v5

    if-nez v5, :cond_e

    invoke-virtual {v2, v3, v0}, Ljava/util/HashMap;->put(Ljava/lang/Object;Ljava/lang/Object;)Ljava/lang/Object;

    .line 147
    :cond_e
    add-int/lit8 v4, v4, 0x1

    move-object/from16 v0, p1

    goto/16 :goto_0

    .line 145
    :cond_f
    :goto_8
    return-void
.end method

.method private static rendered(Landroid/widget/ScrollView;Ljava/lang/String;)Landroid/view/View;
    .locals 4

    .line 308
    invoke-virtual {p0}, Landroid/widget/ScrollView;->getChildCount()I

    move-result v0

    const/4 v1, 0x1

    const/4 v2, 0x0

    if-ne v0, v1, :cond_3

    const/4 v0, 0x0

    invoke-virtual {p0, v0}, Landroid/widget/ScrollView;->getChildAt(I)Landroid/view/View;

    move-result-object v1

    instance-of v1, v1, Landroid/widget/LinearLayout;

    if-nez v1, :cond_0

    goto :goto_1

    .line 309
    :cond_0
    invoke-virtual {p0, v0}, Landroid/widget/ScrollView;->getChildAt(I)Landroid/view/View;

    move-result-object p0

    check-cast p0, Landroid/widget/LinearLayout;

    .line 310
    nop

    :goto_0
    invoke-virtual {p0}, Landroid/widget/LinearLayout;->getChildCount()I

    move-result v1

    if-lt v0, v1, :cond_1

    .line 314
    return-object v2

    .line 311
    :cond_1
    invoke-virtual {p0, v0}, Landroid/widget/LinearLayout;->getChildAt(I)Landroid/view/View;

    move-result-object v1

    .line 312
    const v3, 0x7e01058d

    invoke-virtual {v1, v3}, Landroid/view/View;->getTag(I)Ljava/lang/Object;

    move-result-object v3

    invoke-virtual {p1, v3}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v3

    if-eqz v3, :cond_2

    return-object v1

    .line 310
    :cond_2
    add-int/lit8 v0, v0, 0x1

    goto :goto_0

    .line 308
    :cond_3
    :goto_1
    return-object v2
.end method

.method private static reply(Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;)V
    .locals 11

    .line 449
    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/ChatUi;->actionsInput()Landroid/widget/EditText;

    move-result-object v7

    .line 450
    if-eqz v7, :cond_3

    invoke-virtual {v7}, Landroid/widget/EditText;->getParent()Landroid/view/ViewParent;

    move-result-object v0

    instance-of v0, v0, Landroid/view/View;

    if-nez v0, :cond_0

    goto/16 :goto_0

    .line 451
    :cond_0
    invoke-static {p0}, Lcom/dubaocheng/toolkit/MessageRowActions;->clear(Lcom/dubaocheng/toolkit/ChatUi;)V

    .line 452
    new-instance v6, Landroid/widget/LinearLayout;

    iget-object v0, p0, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-direct {v6, v0}, Landroid/widget/LinearLayout;-><init>(Landroid/content/Context;)V

    const/16 v0, 0x10

    invoke-virtual {v6, v0}, Landroid/widget/LinearLayout;->setGravity(I)V

    .line 453
    invoke-static {p1}, Lcom/dubaocheng/toolkit/MessageRowActions;->summary(Lorg/json/JSONObject;)Ljava/lang/String;

    move-result-object v4

    .line 454
    new-instance v0, Ljava/lang/StringBuilder;

    const-string v1, "\u275d "

    invoke-direct {v0, v1}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    invoke-virtual {v0, v4}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v0

    invoke-virtual {v0}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v0

    const/16 v1, 0xc

    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/ChatUi;->muted()I

    move-result v2

    invoke-static {p0, v0, v1, v2}, Lcom/dubaocheng/toolkit/MessageRowActions;->text(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;II)Landroid/widget/TextView;

    move-result-object v0

    const/4 v8, 0x1

    invoke-virtual {v0, v8}, Landroid/widget/TextView;->setMaxLines(I)V

    .line 455
    sget-object v1, Landroid/text/TextUtils$TruncateAt;->END:Landroid/text/TextUtils$TruncateAt;

    invoke-virtual {v0, v1}, Landroid/widget/TextView;->setEllipsize(Landroid/text/TextUtils$TruncateAt;)V

    const/16 v1, 0xa

    invoke-virtual {p0, v1}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v1

    const/16 v2, 0x8

    invoke-virtual {p0, v2}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v2

    const/4 v3, 0x0

    invoke-virtual {v0, v1, v3, v2, v3}, Landroid/widget/TextView;->setPadding(IIII)V

    .line 456
    new-instance v1, Landroid/widget/LinearLayout$LayoutParams;

    const/16 v2, 0x21

    invoke-virtual {p0, v2}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v2

    const/high16 v5, 0x3f800000    # 1.0f

    invoke-direct {v1, v3, v2, v5}, Landroid/widget/LinearLayout$LayoutParams;-><init>(IIF)V

    invoke-virtual {v6, v0, v1}, Landroid/widget/LinearLayout;->addView(Landroid/view/View;Landroid/view/ViewGroup$LayoutParams;)V

    .line 457
    const/16 v0, 0x12

    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/ChatUi;->ink()I

    move-result v1

    const-string v2, "\u00d7"

    invoke-static {p0, v2, v0, v1}, Lcom/dubaocheng/toolkit/MessageRowActions;->text(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;II)Landroid/widget/TextView;

    move-result-object v0

    const/16 v1, 0x11

    invoke-virtual {v0, v1}, Landroid/widget/TextView;->setGravity(I)V

    const-string v1, "\u53d6\u6d88\u56de\u590d"

    invoke-virtual {v0, v1}, Landroid/widget/TextView;->setContentDescription(Ljava/lang/CharSequence;)V

    .line 458
    new-instance v1, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda6;

    invoke-direct {v1, p0}, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda6;-><init>(Lcom/dubaocheng/toolkit/ChatUi;)V

    invoke-virtual {v0, v1}, Landroid/widget/TextView;->setOnClickListener(Landroid/view/View$OnClickListener;)V

    new-instance v1, Landroid/widget/LinearLayout$LayoutParams;

    const/16 v2, 0x2a

    invoke-virtual {p0, v2}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v2

    const/16 v3, 0x23

    invoke-virtual {p0, v3}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v3

    invoke-direct {v1, v2, v3}, Landroid/widget/LinearLayout$LayoutParams;-><init>(II)V

    invoke-virtual {v6, v0, v1}, Landroid/widget/LinearLayout;->addView(Landroid/view/View;Landroid/view/ViewGroup$LayoutParams;)V

    .line 459
    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/ChatUi;->card()I

    move-result v0

    const/4 v1, 0x7

    invoke-static {p0, v0, v1}, Lcom/dubaocheng/toolkit/MessageRowActions;->shape(Lcom/dubaocheng/toolkit/ChatUi;II)Landroid/graphics/drawable/GradientDrawable;

    move-result-object v0

    invoke-virtual {v6, v0}, Landroid/widget/LinearLayout;->setBackground(Landroid/graphics/drawable/Drawable;)V

    .line 460
    invoke-virtual {v7}, Landroid/widget/EditText;->getParent()Landroid/view/ViewParent;

    move-result-object v0

    check-cast v0, Landroid/view/View;

    .line 461
    invoke-virtual {v0}, Landroid/view/View;->getParent()Landroid/view/ViewParent;

    move-result-object v1

    instance-of v1, v1, Landroid/widget/LinearLayout;

    if-nez v1, :cond_1

    return-void

    .line 462
    :cond_1
    invoke-virtual {v0}, Landroid/view/View;->getParent()Landroid/view/ViewParent;

    move-result-object v1

    check-cast v1, Landroid/widget/LinearLayout;

    .line 463
    invoke-virtual {v1, v0}, Landroid/widget/LinearLayout;->indexOfChild(Landroid/view/View;)I

    move-result v0

    new-instance v2, Landroid/widget/LinearLayout$LayoutParams;

    const/4 v3, -0x1

    const/4 v5, -0x2

    invoke-direct {v2, v3, v5}, Landroid/widget/LinearLayout$LayoutParams;-><init>(II)V

    invoke-virtual {v1, v6, v0, v2}, Landroid/widget/LinearLayout;->addView(Landroid/view/View;ILandroid/view/ViewGroup$LayoutParams;)V

    .line 464
    sget-object v9, Lcom/dubaocheng/toolkit/MessageRowActions;->DRAFT:Ljava/util/WeakHashMap;

    new-instance v10, Lcom/dubaocheng/toolkit/MessageRowActions$Quote;

    invoke-static {p0}, Lcom/dubaocheng/toolkit/MessageRowActions;->owner(Lcom/dubaocheng/toolkit/ChatUi;)Ljava/lang/String;

    move-result-object v1

    invoke-static {p0}, Lcom/dubaocheng/toolkit/MessageRowActions;->channel(Lcom/dubaocheng/toolkit/ChatUi;)Ljava/lang/String;

    move-result-object v2

    const-string v0, "id"

    invoke-static {p1, v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v3

    move-object v0, v10

    move-object v5, v7

    invoke-direct/range {v0 .. v6}, Lcom/dubaocheng/toolkit/MessageRowActions$Quote;-><init>(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Landroid/widget/EditText;Landroid/widget/LinearLayout;)V

    invoke-virtual {v9, p0, v10}, Ljava/util/WeakHashMap;->put(Ljava/lang/Object;Ljava/lang/Object;)Ljava/lang/Object;

    .line 465
    invoke-virtual {v7}, Landroid/widget/EditText;->requestFocus()Z

    iget-object p0, p0, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    const-string p1, "input_method"

    invoke-virtual {p0, p1}, Lcom/dubaocheng/toolkit/MainActivity;->getSystemService(Ljava/lang/String;)Ljava/lang/Object;

    move-result-object p0

    check-cast p0, Landroid/view/inputmethod/InputMethodManager;

    .line 466
    if-eqz p0, :cond_2

    invoke-virtual {p0, v7, v8}, Landroid/view/inputmethod/InputMethodManager;->showSoftInput(Landroid/view/View;I)Z

    .line 467
    :cond_2
    return-void

    .line 450
    :cond_3
    :goto_0
    return-void
.end method

.method private static sameJump(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/ScrollView;Ljava/lang/String;Ljava/lang/String;JLjava/lang/Object;)Z
    .locals 1

    .line 338
    invoke-virtual {p1}, Landroid/widget/ScrollView;->isAttachedToWindow()Z

    move-result v0

    if-eqz v0, :cond_0

    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/ChatUi;->actionsLog()Landroid/widget/ScrollView;

    move-result-object v0

    if-ne p1, v0, :cond_0

    const-string p1, "chat"

    iget-object v0, p0, Lcom/dubaocheng/toolkit/ChatUi;->detailMode:Ljava/lang/String;

    invoke-virtual {p1, v0}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result p1

    if-eqz p1, :cond_0

    .line 339
    invoke-static {p0}, Lcom/dubaocheng/toolkit/MessageRowActions;->channel(Lcom/dubaocheng/toolkit/ChatUi;)Ljava/lang/String;

    move-result-object p1

    invoke-virtual {p2, p1}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result p1

    if-eqz p1, :cond_0

    invoke-static {p0}, Lcom/dubaocheng/toolkit/MessageRowActions;->owner(Lcom/dubaocheng/toolkit/ChatUi;)Ljava/lang/String;

    move-result-object p1

    invoke-virtual {p3, p1}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result p1

    if-eqz p1, :cond_0

    iget-object p1, p0, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    iget-object p1, p1, Lcom/dubaocheng/toolkit/MainActivity;->api:Lcom/dubaocheng/toolkit/Api;

    invoke-virtual {p1}, Lcom/dubaocheng/toolkit/Api;->chatGeneration()J

    move-result-wide p1

    cmp-long p1, p4, p1

    if-nez p1, :cond_0

    .line 340
    sget-object p1, Lcom/dubaocheng/toolkit/MessageRowActions;->LATEST_JUMP:Ljava/util/WeakHashMap;

    invoke-virtual {p1, p0}, Ljava/util/WeakHashMap;->get(Ljava/lang/Object;)Ljava/lang/Object;

    move-result-object p0

    if-ne p0, p6, :cond_0

    .line 338
    const/4 p0, 0x1

    return p0

    :cond_0
    const/4 p0, 0x0

    return p0
.end method

.method static declared-synchronized schema(Landroid/database/sqlite/SQLiteDatabase;)V
    .locals 6

    const-class v0, Lcom/dubaocheng/toolkit/MessageRowActions;

    monitor-enter v0

    .line 80
    const/4 v1, 0x0

    :try_start_0
    const-string v2, "PRAGMA table_info(conversation_message)"

    invoke-virtual {p0, v2, v1}, Landroid/database/sqlite/SQLiteDatabase;->rawQuery(Ljava/lang/String;[Ljava/lang/String;)Landroid/database/Cursor;

    move-result-object v2
    :try_end_0
    .catchall {:try_start_0 .. :try_end_0} :catchall_1

    .line 81
    :try_start_1
    const-string v3, "name"

    invoke-interface {v2, v3}, Landroid/database/Cursor;->getColumnIndex(Ljava/lang/String;)I

    move-result v3

    .line 82
    :cond_0
    invoke-interface {v2}, Landroid/database/Cursor;->moveToNext()Z

    move-result v4
    :try_end_1
    .catchall {:try_start_1 .. :try_end_1} :catchall_0

    if-nez v4, :cond_2

    .line 83
    if-eqz v2, :cond_1

    :try_start_2
    invoke-interface {v2}, Landroid/database/Cursor;->close()V
    :try_end_2
    .catchall {:try_start_2 .. :try_end_2} :catchall_1

    .line 84
    :cond_1
    :try_start_3
    const-string v1, "ALTER TABLE conversation_message ADD COLUMN action_meta TEXT"

    invoke-virtual {p0, v1}, Landroid/database/sqlite/SQLiteDatabase;->execSQL(Ljava/lang/String;)V
    :try_end_3
    .catchall {:try_start_3 .. :try_end_3} :catchall_2

    .line 85
    monitor-exit v0

    return-void

    .line 82
    :cond_2
    :try_start_4
    const-string v4, "action_meta"

    invoke-interface {v2, v3}, Landroid/database/Cursor;->getString(I)Ljava/lang/String;

    move-result-object v5

    invoke-virtual {v4, v5}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v4
    :try_end_4
    .catchall {:try_start_4 .. :try_end_4} :catchall_0

    if-eqz v4, :cond_0

    .line 83
    if-eqz v2, :cond_3

    :try_start_5
    invoke-interface {v2}, Landroid/database/Cursor;->close()V
    :try_end_5
    .catchall {:try_start_5 .. :try_end_5} :catchall_1

    .line 82
    :cond_3
    monitor-exit v0

    return-void

    .line 83
    :catchall_0
    move-exception p0

    move-object v1, p0

    if-eqz v2, :cond_4

    :try_start_6
    invoke-interface {v2}, Landroid/database/Cursor;->close()V

    :cond_4
    throw v1
    :try_end_6
    .catchall {:try_start_6 .. :try_end_6} :catchall_1

    :catchall_1
    move-exception p0

    if-eqz v1, :cond_6

    if-eq v1, p0, :cond_5

    :try_start_7
    invoke-virtual {v1, p0}, Ljava/lang/Throwable;->addSuppressed(Ljava/lang/Throwable;)V

    :cond_5
    move-object p0, v1

    :cond_6
    throw p0
    :try_end_7
    .catchall {:try_start_7 .. :try_end_7} :catchall_2

    .line 79
    :catchall_2
    move-exception p0

    monitor-exit v0

    throw p0
.end method

.method private static shape(Lcom/dubaocheng/toolkit/ChatUi;II)Landroid/graphics/drawable/GradientDrawable;
    .locals 1

    .line 419
    new-instance v0, Landroid/graphics/drawable/GradientDrawable;

    invoke-direct {v0}, Landroid/graphics/drawable/GradientDrawable;-><init>()V

    invoke-virtual {v0, p1}, Landroid/graphics/drawable/GradientDrawable;->setColor(I)V

    invoke-virtual {p0, p2}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result p0

    int-to-float p0, p0

    invoke-virtual {v0, p0}, Landroid/graphics/drawable/GradientDrawable;->setCornerRadius(F)V

    return-object v0
.end method

.method private static shortText(Ljava/lang/String;)Ljava/lang/String;
    .locals 3

    .line 71
    const-string v0, "[\\r\\n\\t]+"

    const-string v1, " "

    invoke-virtual {p0, v0, v1}, Ljava/lang/String;->replaceAll(Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;

    move-result-object p0

    invoke-virtual {p0}, Ljava/lang/String;->trim()Ljava/lang/String;

    move-result-object p0

    .line 72
    invoke-virtual {p0}, Ljava/lang/String;->length()I

    move-result v0

    const/4 v1, 0x0

    invoke-virtual {p0, v1, v0}, Ljava/lang/String;->codePointCount(II)I

    move-result v0

    const/16 v2, 0x64

    if-le v0, v2, :cond_0

    new-instance v0, Ljava/lang/StringBuilder;

    invoke-virtual {p0, v1, v2}, Ljava/lang/String;->offsetByCodePoints(II)I

    move-result v2

    invoke-virtual {p0, v1, v2}, Ljava/lang/String;->substring(II)Ljava/lang/String;

    move-result-object p0

    invoke-static {p0}, Ljava/lang/String;->valueOf(Ljava/lang/Object;)Ljava/lang/String;

    move-result-object p0

    invoke-direct {v0, p0}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    const-string p0, "\u2026"

    invoke-virtual {v0, p0}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object p0

    invoke-virtual {p0}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object p0

    :cond_0
    return-object p0
.end method

.method private static showTarget(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/ScrollView;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;JLjava/lang/Object;)V
    .locals 10

    .line 345
    new-instance v9, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda4;

    move-object v0, v9

    move-object v1, p0

    move-object v2, p1

    move-object v3, p3

    move-object v4, p4

    move-wide v5, p5

    move-object/from16 v7, p7

    move-object v8, p2

    invoke-direct/range {v0 .. v8}, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda4;-><init>(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/ScrollView;Ljava/lang/String;Ljava/lang/String;JLjava/lang/Object;Ljava/lang/String;)V

    move-object v0, p1

    invoke-virtual {p1, v9}, Landroid/widget/ScrollView;->post(Ljava/lang/Runnable;)Z

    .line 362
    return-void
.end method

.method static storageBody(Lorg/json/JSONObject;)Ljava/lang/String;
    .locals 1

    .line 86
    invoke-static {p0}, Lcom/dubaocheng/toolkit/MessageRowActions;->recall(Lorg/json/JSONObject;)Z

    move-result v0

    if-eqz v0, :cond_0

    const-string p0, "\u6d88\u606f\u5df2\u64a4\u56de"

    goto :goto_0

    :cond_0
    const-string v0, "body"

    invoke-static {p0, v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object p0

    :goto_0
    return-object p0
.end method

.method static stored(Lcom/dubaocheng/toolkit/ChatHistory;Ljava/lang/String;Ljava/lang/String;Lorg/json/JSONObject;)V
    .locals 3

    .line 129
    if-nez p3, :cond_0

    return-void

    .line 130
    :cond_0
    const-string v0, "changes"

    invoke-virtual {p3, v0}, Lorg/json/JSONObject;->optJSONArray(Ljava/lang/String;)Lorg/json/JSONArray;

    move-result-object p3

    .line 131
    if-eqz p3, :cond_4

    invoke-virtual {p3}, Lorg/json/JSONArray;->length()I

    move-result v0

    if-nez v0, :cond_1

    goto :goto_1

    .line 132
    :cond_1
    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/ChatHistory;->getWritableDatabase()Landroid/database/sqlite/SQLiteDatabase;

    move-result-object p0

    .line 133
    invoke-virtual {p0}, Landroid/database/sqlite/SQLiteDatabase;->beginTransaction()V

    .line 135
    const/4 v0, 0x0

    :goto_0
    :try_start_0
    invoke-virtual {p3}, Lorg/json/JSONArray;->length()I

    move-result v1

    const/16 v2, 0x3c

    invoke-static {v1, v2}, Ljava/lang/Math;->min(II)I

    move-result v1

    if-lt v0, v1, :cond_2

    .line 139
    invoke-virtual {p0}, Landroid/database/sqlite/SQLiteDatabase;->setTransactionSuccessful()V
    :try_end_0
    .catchall {:try_start_0 .. :try_end_0} :catchall_0

    .line 140
    invoke-virtual {p0}, Landroid/database/sqlite/SQLiteDatabase;->endTransaction()V

    .line 141
    return-void

    .line 136
    :cond_2
    :try_start_1
    invoke-virtual {p3, v0}, Lorg/json/JSONArray;->optJSONObject(I)Lorg/json/JSONObject;

    move-result-object v1

    .line 137
    if-eqz v1, :cond_3

    invoke-static {p0, p1, p2, v1}, Lcom/dubaocheng/toolkit/MessageRowActions;->merge(Landroid/database/sqlite/SQLiteDatabase;Ljava/lang/String;Ljava/lang/String;Lorg/json/JSONObject;)V
    :try_end_1
    .catchall {:try_start_1 .. :try_end_1} :catchall_0

    .line 135
    :cond_3
    add-int/lit8 v0, v0, 0x1

    goto :goto_0

    .line 140
    :catchall_0
    move-exception p1

    invoke-virtual {p0}, Landroid/database/sqlite/SQLiteDatabase;->endTransaction()V

    throw p1

    .line 131
    :cond_4
    :goto_1
    return-void
.end method

.method static submittedAiHistory(Lcom/dubaocheng/toolkit/ChatHistory;Ljava/lang/String;Ljava/lang/String;Lorg/json/JSONObject;)V
    .locals 1

    .line 227
    const-string v0, "reply_to_id"

    invoke-static {p3, v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v0

    .line 228
    invoke-static {v0}, Lcom/dubaocheng/toolkit/ChatHistory;->id(Ljava/lang/String;)Z

    move-result v0

    if-eqz v0, :cond_0

    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/ChatHistory;->getWritableDatabase()Landroid/database/sqlite/SQLiteDatabase;

    move-result-object p0

    invoke-static {p0, p1, p2, p3}, Lcom/dubaocheng/toolkit/MessageRowActions;->merge(Landroid/database/sqlite/SQLiteDatabase;Ljava/lang/String;Ljava/lang/String;Lorg/json/JSONObject;)V

    .line 229
    :cond_0
    return-void
.end method

.method private static summary(Lorg/json/JSONObject;)Ljava/lang/String;
    .locals 1

    .line 186
    invoke-static {p0}, Lcom/dubaocheng/toolkit/MessageRowActions;->recall(Lorg/json/JSONObject;)Z

    move-result v0

    if-eqz v0, :cond_0

    const-string p0, "\u6d88\u606f\u5df2\u64a4\u56de"

    return-object p0

    .line 187
    :cond_0
    const-string v0, "body"

    invoke-static {p0, v0}, Lcom/dubaocheng/toolkit/MessageRowActions;->val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object p0

    .line 188
    invoke-static {p0}, Lcom/dubaocheng/toolkit/MessageRowActions;->textMessage(Ljava/lang/String;)Z

    move-result v0

    if-eqz v0, :cond_1

    invoke-static {p0}, Lcom/dubaocheng/toolkit/MessageRowActions;->shortText(Ljava/lang/String;)Ljava/lang/String;

    move-result-object p0

    goto :goto_0

    :cond_1
    const-string p0, "[\u6d88\u606f]"

    :goto_0
    return-object p0
.end method

.method private static text(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;II)Landroid/widget/TextView;
    .locals 1

    .line 416
    new-instance v0, Landroid/widget/TextView;

    iget-object p0, p0, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-direct {v0, p0}, Landroid/widget/TextView;-><init>(Landroid/content/Context;)V

    invoke-virtual {v0, p1}, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V

    int-to-float p0, p2

    invoke-virtual {v0, p0}, Landroid/widget/TextView;->setTextSize(F)V

    invoke-virtual {v0, p3}, Landroid/widget/TextView;->setTextColor(I)V

    return-object v0
.end method

.method private static textMessage(Ljava/lang/String;)Z
    .locals 1

    .line 61
    invoke-virtual {p0}, Ljava/lang/String;->trim()Ljava/lang/String;

    move-result-object p0

    .line 62
    invoke-virtual {p0}, Ljava/lang/String;->isEmpty()Z

    move-result v0

    if-nez v0, :cond_0

    const-string v0, "[["

    invoke-virtual {p0, v0}, Ljava/lang/String;->startsWith(Ljava/lang/String;)Z

    move-result v0

    if-nez v0, :cond_0

    const-string v0, "\u6d88\u606f\u5df2\u64a4\u56de"

    invoke-virtual {v0, p0}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v0

    if-nez v0, :cond_0

    .line 63
    const-string v0, "[\u7167\u7247]"

    invoke-virtual {v0, p0}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v0

    if-nez v0, :cond_0

    const-string v0, "[\u56fe\u7247]"

    invoke-virtual {v0, p0}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v0

    if-nez v0, :cond_0

    const-string v0, "[\u8f6c\u8d26]"

    invoke-virtual {v0, p0}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v0

    if-nez v0, :cond_0

    const-string v0, "[\u8bed\u97f3]"

    invoke-virtual {v0, p0}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result p0

    if-nez p0, :cond_0

    .line 62
    const/4 p0, 0x1

    return p0

    :cond_0
    const/4 p0, 0x0

    return p0
.end method

.method private static toast(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;)V
    .locals 1

    .line 421
    iget-object p0, p0, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    const/4 v0, 0x0

    invoke-static {p0, p1, v0}, Landroid/widget/Toast;->makeText(Landroid/content/Context;Ljava/lang/CharSequence;I)Landroid/widget/Toast;

    move-result-object p0

    invoke-virtual {p0}, Landroid/widget/Toast;->show()V

    return-void
.end method

.method static val(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;
    .locals 2

    .line 55
    const-string v0, ""

    if-eqz p0, :cond_0

    invoke-virtual {p0, p1}, Lorg/json/JSONObject;->isNull(Ljava/lang/String;)Z

    move-result v1

    if-nez v1, :cond_0

    invoke-virtual {p0, p1, v0}, Lorg/json/JSONObject;->optString(Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v0

    :cond_0
    return-object v0
.end method

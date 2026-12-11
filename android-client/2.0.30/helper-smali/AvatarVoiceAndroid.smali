.class final Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;
.super Ljava/lang/Object;
.source "AvatarVoiceAndroid.java"


# static fields
.field private static final IO:Ljava/util/concurrent/ExecutorService;

.field private static final KIND:Ljava/lang/String; = "_tongchatSpeechKind"

.field private static final MAIN:Landroid/os/Handler;

.field private static final PEER:Ljava/lang/String; = "ai:avatar"

.field private static final PREFIX:Ljava/lang/String; = "[[tongchat-ai-voice:v1]]"

.field private static final RANDOM:Ljava/util/Random;

.field private static player:Landroid/media/MediaPlayer;

.field private static playing:Ljava/lang/String;


# direct methods
.method static constructor <clinit>()V
    .locals 2

    .line 32
    new-instance v0, Landroid/os/Handler;

    invoke-static {}, Landroid/os/Looper;->getMainLooper()Landroid/os/Looper;

    move-result-object v1

    invoke-direct {v0, v1}, Landroid/os/Handler;-><init>(Landroid/os/Looper;)V

    sput-object v0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->MAIN:Landroid/os/Handler;

    .line 33
    invoke-static {}, Ljava/util/concurrent/Executors;->newSingleThreadExecutor()Ljava/util/concurrent/ExecutorService;

    move-result-object v0

    sput-object v0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->IO:Ljava/util/concurrent/ExecutorService;

    .line 34
    new-instance v0, Ljava/util/Random;

    invoke-direct {v0}, Ljava/util/Random;-><init>()V

    sput-object v0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->RANDOM:Ljava/util/Random;

    .line 36
    return-void
.end method

.method constructor <init>()V
    .locals 0

    .line 28
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    return-void
.end method

.method static synthetic access$0(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;JLjava/lang/String;Z)V
    .locals 0

    .line 72
    invoke-static/range {p0 .. p5}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->append(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;JLjava/lang/String;Z)V

    return-void
.end method

.method static synthetic access$1(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;JLjava/lang/String;I)V
    .locals 0

    .line 80
    invoke-static/range {p0 .. p5}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->fetch(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;JLjava/lang/String;I)V

    return-void
.end method

.method static synthetic access$2(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;J)Z
    .locals 0

    .line 68
    invoke-static {p0, p1, p2, p3}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->same(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;J)Z

    move-result p0

    return p0
.end method

.method static synthetic access$3(Landroid/content/Context;Ljava/lang/String;)Ljava/io/File;
    .locals 0

    .line 117
    invoke-static {p0, p1}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->directory(Landroid/content/Context;Ljava/lang/String;)Ljava/io/File;

    move-result-object p0

    return-object p0
.end method

.method static synthetic access$4()Landroid/os/Handler;
    .locals 1

    .line 32
    sget-object v0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->MAIN:Landroid/os/Handler;

    return-object v0
.end method

.method static synthetic access$5(Landroid/content/Context;Ljava/io/File;)V
    .locals 0

    .line 204
    invoke-static {p0, p1}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->play(Landroid/content/Context;Ljava/io/File;)V

    return-void
.end method

.method static synthetic access$6()Landroid/media/MediaPlayer;
    .locals 1

    .line 35
    sget-object v0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->player:Landroid/media/MediaPlayer;

    return-object v0
.end method

.method private static append(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;JLjava/lang/String;Z)V
    .locals 6

    .line 73
    invoke-static {p0, p1, p2, p3}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->same(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;J)Z

    move-result p2

    if-nez p2, :cond_0

    return-void

    .line 74
    :cond_0
    const/4 p2, 0x0

    invoke-static {}, Ljava/lang/System;->currentTimeMillis()J

    move-result-wide v0

    invoke-static {p4, p2, v0, v1}, Lcom/dubaocheng/toolkit/ChatUi;->localMessage(Ljava/lang/String;ZJ)Lorg/json/JSONObject;

    move-result-object p2

    .line 75
    iget-object v0, p0, Lcom/dubaocheng/toolkit/ChatUi;->disk:Lcom/dubaocheng/toolkit/ChatHistory;

    new-instance p3, Lorg/json/JSONArray;

    invoke-direct {p3}, Lorg/json/JSONArray;-><init>()V

    invoke-virtual {p3, p2}, Lorg/json/JSONArray;->put(Ljava/lang/Object;)Lorg/json/JSONArray;

    move-result-object v3

    const/4 v4, 0x0

    const-string v2, "ai:avatar"

    move-object v1, p1

    move v5, p5

    invoke-virtual/range {v0 .. v5}, Lcom/dubaocheng/toolkit/ChatHistory;->ingest(Ljava/lang/String;Ljava/lang/String;Lorg/json/JSONArray;ZZ)V

    .line 76
    if-eqz p5, :cond_1

    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/ChatUi;->onSignedIn()V

    .line 77
    :cond_1
    const-string p1, "ai:avatar"

    iget-object p2, p0, Lcom/dubaocheng/toolkit/ChatUi;->activePeer:Ljava/lang/String;

    invoke-virtual {p1, p2}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result p1

    if-eqz p1, :cond_2

    const-string p1, "chat"

    iget-object p2, p0, Lcom/dubaocheng/toolkit/ChatUi;->detailMode:Ljava/lang/String;

    invoke-virtual {p1, p2}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result p1

    if-eqz p1, :cond_2

    iget-boolean p1, p0, Lcom/dubaocheng/toolkit/ChatUi;->sending:Z

    if-nez p1, :cond_2

    const/4 p1, 0x1

    invoke-virtual {p0, p1}, Lcom/dubaocheng/toolkit/ChatUi;->reloadHistory(Z)V

    .line 78
    :cond_2
    return-void
.end method

.method static bubble(Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;)Landroid/view/View;
    .locals 13

    .line 126
    const-string v0, "ai:avatar"

    iget-object v1, p0, Lcom/dubaocheng/toolkit/ChatUi;->activePeer:Ljava/lang/String;

    invoke-virtual {v0, v1}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v0

    const/4 v1, 0x0

    if-eqz v0, :cond_5

    const-string v0, "mine"

    invoke-virtual {p1, v0}, Lorg/json/JSONObject;->optBoolean(Ljava/lang/String;)Z

    move-result v0

    if-eqz v0, :cond_0

    goto/16 :goto_3

    .line 127
    :cond_0
    const-string v0, "body"

    invoke-virtual {p1, v0}, Lorg/json/JSONObject;->optString(Ljava/lang/String;)Ljava/lang/String;

    move-result-object p1

    .line 128
    invoke-static {p1}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->localAudio(Ljava/lang/String;)Z

    move-result v0

    if-nez v0, :cond_1

    return-object v1

    .line 130
    :cond_1
    :try_start_0
    new-instance v0, Lorg/json/JSONObject;

    const-string v2, "[[tongchat-ai-voice:v1]]"

    invoke-virtual {v2}, Ljava/lang/String;->length()I

    move-result v2

    invoke-virtual {p1, v2}, Ljava/lang/String;->substring(I)Ljava/lang/String;

    move-result-object p1

    invoke-direct {v0, p1}, Lorg/json/JSONObject;-><init>(Ljava/lang/String;)V
    :try_end_0
    .catch Ljava/lang/Exception; {:try_start_0 .. :try_end_0} :catch_0

    goto :goto_0

    :catch_0
    move-exception p1

    new-instance v0, Lorg/json/JSONObject;

    invoke-direct {v0}, Lorg/json/JSONObject;-><init>()V

    .line 131
    :goto_0
    const-string p1, "transcript"

    invoke-virtual {v0, p1}, Lorg/json/JSONObject;->optString(Ljava/lang/String;)Ljava/lang/String;

    move-result-object p1

    invoke-virtual {p1}, Ljava/lang/String;->trim()Ljava/lang/String;

    move-result-object p1

    .line 132
    const-string v2, "file"

    invoke-virtual {v0, v2}, Lorg/json/JSONObject;->optString(Ljava/lang/String;)Ljava/lang/String;

    move-result-object v2

    .line 133
    iget-object v3, p0, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    iget-object v4, p0, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    iget-object v4, v4, Lcom/dubaocheng/toolkit/MainActivity;->api:Lcom/dubaocheng/toolkit/Api;

    invoke-virtual {v4}, Lcom/dubaocheng/toolkit/Api;->username()Ljava/lang/String;

    move-result-object v4

    invoke-static {v3, v4}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->directory(Landroid/content/Context;Ljava/lang/String;)Ljava/io/File;

    move-result-object v3

    .line 134
    if-eqz v3, :cond_2

    const-string v4, "[a-f0-9-]{36}"

    invoke-virtual {v2, v4}, Ljava/lang/String;->matches(Ljava/lang/String;)Z

    move-result v4

    if-eqz v4, :cond_2

    new-instance v4, Ljava/io/File;

    new-instance v5, Ljava/lang/StringBuilder;

    invoke-static {v2}, Ljava/lang/String;->valueOf(Ljava/lang/Object;)Ljava/lang/String;

    move-result-object v2

    invoke-direct {v5, v2}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    const-string v2, ".mp3"

    invoke-virtual {v5, v2}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v2

    invoke-virtual {v2}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v2

    invoke-direct {v4, v3, v2}, Ljava/io/File;-><init>(Ljava/io/File;Ljava/lang/String;)V

    goto :goto_1

    :cond_2
    move-object v4, v1

    .line 135
    :goto_1
    const-string v2, "ms"

    invoke-virtual {v0, v2}, Lorg/json/JSONObject;->optInt(Ljava/lang/String;)I

    move-result v0

    add-int/lit16 v0, v0, 0x3e7

    div-int/lit16 v0, v0, 0x3e8

    const/4 v2, 0x1

    invoke-static {v2, v0}, Ljava/lang/Math;->max(II)I

    move-result v0

    .line 137
    iget-object v3, p0, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    .line 138
    new-instance v5, Landroid/widget/LinearLayout;

    invoke-direct {v5, v3}, Landroid/widget/LinearLayout;-><init>(Landroid/content/Context;)V

    .line 139
    invoke-virtual {v5, v2}, Landroid/widget/LinearLayout;->setOrientation(I)V

    .line 140
    const-string v6, "Bowen \u5206\u8eab \u00b7 AI\u5408\u6210"

    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/ChatUi;->muted()I

    move-result v7

    const/16 v8, 0xb

    invoke-static {v3, v6, v8, v7}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->text(Landroid/content/Context;Ljava/lang/String;II)Landroid/widget/TextView;

    move-result-object v6

    .line 141
    invoke-virtual {v5, v6}, Landroid/widget/LinearLayout;->addView(Landroid/view/View;)V

    .line 142
    new-instance v6, Landroid/widget/LinearLayout;

    invoke-direct {v6, v3}, Landroid/widget/LinearLayout;-><init>(Landroid/content/Context;)V

    .line 143
    const/16 v7, 0x10

    invoke-virtual {v6, v7}, Landroid/widget/LinearLayout;->setGravity(I)V

    .line 144
    invoke-virtual {v5, v6}, Landroid/widget/LinearLayout;->addView(Landroid/view/View;)V

    .line 145
    new-instance v9, Ljava/lang/StringBuilder;

    const-string v10, "\u25d6))  "

    invoke-direct {v9, v10}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    invoke-virtual {v9, v0}, Ljava/lang/StringBuilder;->append(I)Ljava/lang/StringBuilder;

    move-result-object v9

    const-string v10, "\u2033"

    invoke-virtual {v9, v10}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v9

    invoke-virtual {v9}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v9

    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/ChatUi;->ink()I

    move-result v10

    invoke-static {v3, v9, v7, v10}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->text(Landroid/content/Context;Ljava/lang/String;II)Landroid/widget/TextView;

    move-result-object v9

    .line 146
    invoke-virtual {v9, v1, v2}, Landroid/widget/TextView;->setTypeface(Landroid/graphics/Typeface;I)V

    .line 147
    new-instance v1, Ljava/lang/StringBuilder;

    const-string v10, "\u64ad\u653e\u6216\u505c\u6b62 AI \u5408\u6210\u8bed\u97f3\uff0c"

    invoke-direct {v1, v10}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    invoke-virtual {v1, v0}, Ljava/lang/StringBuilder;->append(I)Ljava/lang/StringBuilder;

    move-result-object v0

    const-string v1, " \u79d2"

    invoke-virtual {v0, v1}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v0

    invoke-virtual {v0}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v0

    invoke-virtual {v9, v0}, Landroid/widget/TextView;->setContentDescription(Ljava/lang/CharSequence;)V

    .line 148
    const/16 v0, 0xd

    invoke-virtual {p0, v0}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v1

    const/4 v10, 0x6

    invoke-virtual {p0, v10}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v11

    invoke-virtual {p0, v0}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v12

    invoke-virtual {p0, v10}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v10

    invoke-virtual {v9, v1, v11, v12, v10}, Landroid/widget/TextView;->setPadding(IIII)V

    .line 149
    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/ChatUi;->card()I

    move-result v1

    invoke-virtual {p0, v0}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v0

    invoke-static {v1, v0}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->shape(II)Landroid/graphics/drawable/GradientDrawable;

    move-result-object v0

    invoke-virtual {v9, v0}, Landroid/widget/TextView;->setBackground(Landroid/graphics/drawable/Drawable;)V

    .line 150
    invoke-virtual {v6, v9}, Landroid/widget/LinearLayout;->addView(Landroid/view/View;)V

    .line 151
    new-instance v0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$4;

    invoke-direct {v0, p0, v4}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$4;-><init>(Lcom/dubaocheng/toolkit/ChatUi;Ljava/io/File;)V

    invoke-virtual {v9, v0}, Landroid/widget/TextView;->setOnClickListener(Landroid/view/View$OnClickListener;)V

    .line 155
    const/16 v0, 0xe

    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/ChatUi;->ink()I

    move-result v1

    invoke-static {v3, p1, v0, v1}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->text(Landroid/content/Context;Ljava/lang/String;II)Landroid/widget/TextView;

    move-result-object v0

    .line 156
    const/16 v1, 0xeb

    invoke-virtual {p0, v1}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v1

    invoke-virtual {v0, v1}, Landroid/widget/TextView;->setMaxWidth(I)V

    .line 157
    invoke-virtual {v0, v2}, Landroid/widget/TextView;->setTextIsSelectable(Z)V

    .line 158
    const/16 v1, 0x8

    invoke-virtual {v0, v1}, Landroid/widget/TextView;->setVisibility(I)V

    .line 159
    invoke-virtual {p1}, Ljava/lang/String;->isEmpty()Z

    move-result p1

    const/4 v1, 0x7

    if-nez p1, :cond_3

    .line 160
    const/16 p1, 0xa

    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/ChatUi;->ink()I

    move-result v2

    const-string v4, "\u8f6c\u6587\u5b57"

    invoke-static {v3, v4, p1, v2}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->text(Landroid/content/Context;Ljava/lang/String;II)Landroid/widget/TextView;

    move-result-object p1

    .line 161
    const/16 v2, 0x11

    invoke-virtual {p1, v2}, Landroid/widget/TextView;->setGravity(I)V

    .line 162
    const-string v2, "\u8f6c\u6587\u5b57\uff0c\u663e\u793a\u6216\u9690\u85cf"

    invoke-virtual {p1, v2}, Landroid/widget/TextView;->setContentDescription(Ljava/lang/CharSequence;)V

    .line 163
    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/ChatUi;->muted()I

    move-result v2

    const v3, 0xffffff

    and-int/2addr v2, v3

    const/high16 v3, 0x23000000

    or-int/2addr v2, v3

    invoke-virtual {p0, v7}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v3

    invoke-static {v2, v3}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->shape(II)Landroid/graphics/drawable/GradientDrawable;

    move-result-object v2

    invoke-virtual {p1, v2}, Landroid/widget/TextView;->setBackground(Landroid/graphics/drawable/Drawable;)V

    .line 164
    new-instance v2, Landroid/widget/LinearLayout$LayoutParams;

    const/16 v3, 0x29

    invoke-virtual {p0, v3}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v3

    const/16 v4, 0x1e

    invoke-virtual {p0, v4}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v4

    invoke-direct {v2, v3, v4}, Landroid/widget/LinearLayout$LayoutParams;-><init>(II)V

    .line 165
    invoke-virtual {p0, v1}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v3

    iput v3, v2, Landroid/widget/LinearLayout$LayoutParams;->leftMargin:I

    .line 166
    invoke-virtual {v6, p1, v2}, Landroid/widget/LinearLayout;->addView(Landroid/view/View;Landroid/view/ViewGroup$LayoutParams;)V

    .line 167
    new-instance v2, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$5;

    invoke-direct {v2, v0}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$5;-><init>(Landroid/widget/TextView;)V

    invoke-virtual {p1, v2}, Landroid/widget/TextView;->setOnClickListener(Landroid/view/View$OnClickListener;)V

    .line 171
    :cond_3
    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/ChatUi;->ink()I

    move-result p1

    .line 172
    invoke-static {p1}, Landroid/graphics/Color;->red(I)I

    move-result p1

    const/16 v2, 0x91

    if-le p1, v2, :cond_4

    const p1, -0xcfcfc9

    goto :goto_2

    :cond_4
    const p1, -0x111111

    .line 173
    :goto_2
    invoke-virtual {p0, v8}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v2

    invoke-static {p1, v2}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->shape(II)Landroid/graphics/drawable/GradientDrawable;

    move-result-object p1

    invoke-virtual {v0, p1}, Landroid/widget/TextView;->setBackground(Landroid/graphics/drawable/Drawable;)V

    .line 174
    invoke-virtual {p0, v8}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result p1

    invoke-virtual {p0, v1}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v2

    invoke-virtual {p0, v8}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v3

    invoke-virtual {p0, v1}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result v1

    invoke-virtual {v0, p1, v2, v3, v1}, Landroid/widget/TextView;->setPadding(IIII)V

    .line 175
    new-instance p1, Landroid/widget/LinearLayout$LayoutParams;

    .line 176
    nop

    .line 175
    const/4 v1, -0x2

    invoke-direct {p1, v1, v1}, Landroid/widget/LinearLayout$LayoutParams;-><init>(II)V

    .line 177
    const/4 v1, 0x5

    invoke-virtual {p0, v1}, Lcom/dubaocheng/toolkit/ChatUi;->dp(I)I

    move-result p0

    iput p0, p1, Landroid/widget/LinearLayout$LayoutParams;->topMargin:I

    .line 178
    invoke-virtual {v5, v0, p1}, Landroid/widget/LinearLayout;->addView(Landroid/view/View;Landroid/view/ViewGroup$LayoutParams;)V

    .line 179
    return-object v5

    .line 126
    :cond_5
    :goto_3
    return-object v1
.end method

.method private static directory(Landroid/content/Context;Ljava/lang/String;)Ljava/io/File;
    .locals 3

    .line 119
    :try_start_0
    const-string v0, "SHA-256"

    invoke-static {v0}, Ljava/security/MessageDigest;->getInstance(Ljava/lang/String;)Ljava/security/MessageDigest;

    move-result-object v0

    sget-object v1, Ljava/nio/charset/StandardCharsets;->UTF_8:Ljava/nio/charset/Charset;

    invoke-virtual {p1, v1}, Ljava/lang/String;->getBytes(Ljava/nio/charset/Charset;)[B

    move-result-object p1

    invoke-virtual {v0, p1}, Ljava/security/MessageDigest;->digest([B)[B

    move-result-object p1

    .line 120
    const/16 v0, 0xb

    invoke-static {p1, v0}, Landroid/util/Base64;->encodeToString([BI)Ljava/lang/String;

    move-result-object p1

    .line 121
    new-instance v0, Ljava/io/File;

    new-instance v1, Ljava/io/File;

    invoke-virtual {p0}, Landroid/content/Context;->getCacheDir()Ljava/io/File;

    move-result-object p0

    const-string v2, "avatar-ai-voice"

    invoke-direct {v1, p0, v2}, Ljava/io/File;-><init>(Ljava/io/File;Ljava/lang/String;)V

    invoke-direct {v0, v1, p1}, Ljava/io/File;-><init>(Ljava/io/File;Ljava/lang/String;)V
    :try_end_0
    .catch Ljava/lang/Exception; {:try_start_0 .. :try_end_0} :catch_0

    return-object v0

    .line 122
    :catch_0
    move-exception p0

    const/4 p0, 0x0

    return-object p0
.end method

.method private static fetch(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;JLjava/lang/String;I)V
    .locals 9

    .line 81
    invoke-static {p0, p1, p2, p3}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->same(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;J)Z

    move-result v0

    if-nez v0, :cond_0

    return-void

    .line 82
    :cond_0
    sget-object v0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->IO:Ljava/util/concurrent/ExecutorService;

    new-instance v8, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3;

    move-object v1, v8

    move-object v2, p0

    move-object v3, p1

    move-wide v4, p2

    move-object v6, p4

    move v7, p5

    invoke-direct/range {v1 .. v7}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3;-><init>(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;JLjava/lang/String;I)V

    invoke-interface {v0, v8}, Ljava/util/concurrent/ExecutorService;->execute(Ljava/lang/Runnable;)V

    .line 111
    return-void
.end method

.method static localAudio(Ljava/lang/String;)Z
    .locals 1

    .line 115
    if-eqz p0, :cond_0

    const-string v0, "[[tongchat-ai-voice:v1]]"

    invoke-virtual {p0, v0}, Ljava/lang/String;->startsWith(Ljava/lang/String;)Z

    move-result p0

    if-eqz p0, :cond_0

    const/4 p0, 0x1

    return p0

    :cond_0
    const/4 p0, 0x0

    return p0
.end method

.method static pace(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;Ljava/lang/String;Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;
    .locals 16

    .line 47
    const-string v0, "ai:avatar"

    move-object/from16 v1, p2

    invoke-virtual {v0, v1}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v0

    if-eqz v0, :cond_4

    invoke-virtual/range {p1 .. p1}, Ljava/lang/String;->isEmpty()Z

    move-result v0

    if-eqz v0, :cond_0

    goto/16 :goto_2

    .line 48
    :cond_0
    move-object/from16 v0, p0

    iget-object v1, v0, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    iget-object v1, v1, Lcom/dubaocheng/toolkit/MainActivity;->api:Lcom/dubaocheng/toolkit/Api;

    invoke-virtual {v1}, Lcom/dubaocheng/toolkit/Api;->chatGeneration()J

    move-result-wide v7

    .line 49
    invoke-static/range {p4 .. p4}, Lcom/dubaocheng/toolkit/VoicePolicy;->split(Ljava/lang/String;)[Ljava/lang/String;

    move-result-object v9

    .line 50
    nop

    .line 51
    const/4 v1, 0x1

    const/4 v10, 0x0

    move v11, v1

    move v12, v10

    :goto_0
    array-length v1, v9

    if-lt v11, v1, :cond_3

    .line 58
    const-string v1, "_tongchatSpeechKind"

    move-object/from16 v13, p3

    invoke-virtual {v13, v1}, Lorg/json/JSONObject;->optString(Ljava/lang/String;)Ljava/lang/String;

    move-result-object v11

    .line 59
    invoke-virtual {v11}, Ljava/lang/String;->isEmpty()Z

    move-result v1

    if-nez v1, :cond_2

    .line 60
    sget-object v1, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->RANDOM:Ljava/util/Random;

    const v2, 0xf4240

    invoke-virtual {v1, v2}, Ljava/util/Random;->nextInt(I)I

    move-result v13

    .line 61
    sget-object v14, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->MAIN:Landroid/os/Handler;

    new-instance v15, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$2;

    move-object v1, v15

    move-object/from16 v2, p0

    move-object/from16 v3, p1

    move-wide v4, v7

    move-object v6, v11

    move v7, v13

    invoke-direct/range {v1 .. v7}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$2;-><init>(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;JLjava/lang/String;I)V

    .line 63
    add-int/lit16 v12, v12, 0x3e8

    const-string v0, "requested"

    invoke-virtual {v11, v0}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v0

    if-eqz v0, :cond_1

    const/16 v0, 0x2710

    goto :goto_1

    :cond_1
    const/16 v0, 0x1b58

    :goto_1
    sget-object v1, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->RANDOM:Ljava/util/Random;

    const/16 v2, 0x1771

    invoke-virtual {v1, v2}, Ljava/util/Random;->nextInt(I)I

    move-result v1

    add-int/2addr v0, v1

    invoke-static {v12, v0}, Ljava/lang/Math;->max(II)I

    move-result v0

    int-to-long v0, v0

    .line 61
    invoke-virtual {v14, v15, v0, v1}, Landroid/os/Handler;->postDelayed(Ljava/lang/Runnable;J)Z

    .line 65
    :cond_2
    aget-object v0, v9, v10

    return-object v0

    .line 52
    :cond_3
    move-object/from16 v13, p3

    aget-object v6, v9, v11

    .line 53
    sget-object v1, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->RANDOM:Ljava/util/Random;

    const/16 v2, 0xbb9

    invoke-virtual {v1, v2}, Ljava/util/Random;->nextInt(I)I

    move-result v1

    add-int/lit16 v1, v1, 0x7d0

    add-int/2addr v12, v1

    .line 54
    sget-object v14, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->MAIN:Landroid/os/Handler;

    new-instance v15, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$1;

    move-object v1, v15

    move-object/from16 v2, p0

    move-object/from16 v3, p1

    move-wide v4, v7

    invoke-direct/range {v1 .. v6}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$1;-><init>(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;JLjava/lang/String;)V

    .line 56
    int-to-long v1, v12

    .line 54
    invoke-virtual {v14, v15, v1, v2}, Landroid/os/Handler;->postDelayed(Ljava/lang/Runnable;J)Z

    .line 51
    add-int/lit8 v11, v11, 0x1

    goto :goto_0

    .line 47
    :cond_4
    :goto_2
    return-object p4
.end method

.method private static play(Landroid/content/Context;Ljava/io/File;)V
    .locals 4

    .line 205
    const/4 v0, 0x0

    if-eqz p1, :cond_2

    invoke-virtual {p1}, Ljava/io/File;->isFile()Z

    move-result v1

    if-nez v1, :cond_0

    goto :goto_1

    .line 206
    :cond_0
    invoke-virtual {p1}, Ljava/io/File;->getAbsolutePath()Ljava/lang/String;

    move-result-object p1

    .line 207
    sget-object v1, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->playing:Ljava/lang/String;

    invoke-virtual {p1, v1}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v1

    if-eqz v1, :cond_1

    invoke-static {}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->stop()V

    return-void

    .line 208
    :cond_1
    invoke-static {}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->stop()V

    .line 210
    :try_start_0
    new-instance v1, Landroid/media/MediaPlayer;

    invoke-direct {v1}, Landroid/media/MediaPlayer;-><init>()V

    .line 211
    sput-object v1, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->player:Landroid/media/MediaPlayer;

    sput-object p1, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->playing:Ljava/lang/String;

    .line 212
    new-instance v2, Landroid/media/AudioAttributes$Builder;

    invoke-direct {v2}, Landroid/media/AudioAttributes$Builder;-><init>()V

    const/4 v3, 0x1

    invoke-virtual {v2, v3}, Landroid/media/AudioAttributes$Builder;->setUsage(I)Landroid/media/AudioAttributes$Builder;

    move-result-object v2

    invoke-virtual {v2, v3}, Landroid/media/AudioAttributes$Builder;->setContentType(I)Landroid/media/AudioAttributes$Builder;

    move-result-object v2

    invoke-virtual {v2}, Landroid/media/AudioAttributes$Builder;->build()Landroid/media/AudioAttributes;

    move-result-object v2

    invoke-virtual {v1, v2}, Landroid/media/MediaPlayer;->setAudioAttributes(Landroid/media/AudioAttributes;)V

    .line 213
    invoke-virtual {v1, p1}, Landroid/media/MediaPlayer;->setDataSource(Ljava/lang/String;)V

    .line 214
    new-instance p1, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$6;

    invoke-direct {p1}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$6;-><init>()V

    invoke-virtual {v1, p1}, Landroid/media/MediaPlayer;->setOnPreparedListener(Landroid/media/MediaPlayer$OnPreparedListener;)V

    .line 215
    new-instance p1, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$7;

    invoke-direct {p1}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$7;-><init>()V

    invoke-virtual {v1, p1}, Landroid/media/MediaPlayer;->setOnCompletionListener(Landroid/media/MediaPlayer$OnCompletionListener;)V

    .line 216
    new-instance p1, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$8;

    invoke-direct {p1, p0}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$8;-><init>(Landroid/content/Context;)V

    invoke-virtual {v1, p1}, Landroid/media/MediaPlayer;->setOnErrorListener(Landroid/media/MediaPlayer$OnErrorListener;)V

    .line 217
    invoke-virtual {v1}, Landroid/media/MediaPlayer;->prepareAsync()V
    :try_end_0
    .catch Ljava/lang/Exception; {:try_start_0 .. :try_end_0} :catch_0

    .line 218
    goto :goto_0

    :catch_0
    move-exception p1

    invoke-static {}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->stop()V

    const-string p1, "\u8bed\u97f3\u6682\u65f6\u65e0\u6cd5\u64ad\u653e\u3002"

    invoke-static {p0, p1, v0}, Landroid/widget/Toast;->makeText(Landroid/content/Context;Ljava/lang/CharSequence;I)Landroid/widget/Toast;

    move-result-object p0

    invoke-virtual {p0}, Landroid/widget/Toast;->show()V

    .line 219
    :goto_0
    return-void

    .line 205
    :cond_2
    :goto_1
    const-string p1, "\u8fd9\u6761\u8bed\u97f3\u7f13\u5b58\u5df2\u6e05\u7406\uff0c\u53ef\u4ee5\u67e5\u770b\u6587\u5b57\u3002"

    invoke-static {p0, p1, v0}, Landroid/widget/Toast;->makeText(Landroid/content/Context;Ljava/lang/CharSequence;I)Landroid/widget/Toast;

    move-result-object p0

    invoke-virtual {p0}, Landroid/widget/Toast;->show()V

    return-void
.end method

.method static preview(Ljava/lang/String;)Ljava/lang/String;
    .locals 1

    .line 113
    invoke-static {p0}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->localAudio(Ljava/lang/String;)Z

    move-result v0

    if-eqz v0, :cond_0

    const-string p0, "[\u8bed\u97f3]"

    :cond_0
    return-object p0
.end method

.method private static same(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;J)Z
    .locals 2

    .line 69
    iget-object v0, p0, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    iget-object v0, v0, Lcom/dubaocheng/toolkit/MainActivity;->api:Lcom/dubaocheng/toolkit/Api;

    invoke-virtual {v0}, Lcom/dubaocheng/toolkit/Api;->chatGeneration()J

    move-result-wide v0

    cmp-long p2, p2, v0

    if-nez p2, :cond_0

    iget-object p0, p0, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    iget-object p0, p0, Lcom/dubaocheng/toolkit/MainActivity;->api:Lcom/dubaocheng/toolkit/Api;

    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/Api;->username()Ljava/lang/String;

    move-result-object p0

    invoke-virtual {p1, p0}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result p0

    if-eqz p0, :cond_0

    const/4 p0, 0x1

    return p0

    :cond_0
    const/4 p0, 0x0

    return p0
.end method

.method private static shape(II)Landroid/graphics/drawable/GradientDrawable;
    .locals 1

    .line 191
    new-instance v0, Landroid/graphics/drawable/GradientDrawable;

    invoke-direct {v0}, Landroid/graphics/drawable/GradientDrawable;-><init>()V

    .line 192
    invoke-virtual {v0, p0}, Landroid/graphics/drawable/GradientDrawable;->setColor(I)V

    .line 193
    int-to-float p0, p1

    invoke-virtual {v0, p0}, Landroid/graphics/drawable/GradientDrawable;->setCornerRadius(F)V

    .line 194
    return-object v0
.end method

.method static stop()V
    .locals 2

    .line 198
    sget-object v0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->player:Landroid/media/MediaPlayer;

    .line 199
    const/4 v1, 0x0

    sput-object v1, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->player:Landroid/media/MediaPlayer;

    .line 200
    sput-object v1, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->playing:Ljava/lang/String;

    .line 201
    if-eqz v0, :cond_0

    :try_start_0
    invoke-virtual {v0}, Landroid/media/MediaPlayer;->release()V
    :try_end_0
    .catch Ljava/lang/RuntimeException; {:try_start_0 .. :try_end_0} :catch_0

    goto :goto_0

    :catch_0
    move-exception v0

    .line 202
    :cond_0
    :goto_0
    return-void
.end method

.method static submitted(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Lorg/json/JSONObject;)V
    .locals 1

    .line 39
    const-string v0, "ai:avatar"

    invoke-virtual {v0, p1}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result p1

    if-eqz p1, :cond_1

    invoke-virtual {p2}, Ljava/lang/String;->isEmpty()Z

    move-result p1

    if-eqz p1, :cond_0

    goto :goto_1

    .line 40
    :cond_0
    new-instance p1, Ljava/lang/StringBuilder;

    const-string v0, "avatar_voice_send_count@"

    invoke-direct {p1, v0}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    invoke-virtual {p1, p2}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object p1

    invoke-virtual {p1}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object p1

    .line 41
    iget-object p2, p0, Lcom/dubaocheng/toolkit/ChatUi;->local:Landroid/content/SharedPreferences;

    const/4 v0, 0x0

    invoke-interface {p2, p1, v0}, Landroid/content/SharedPreferences;->getInt(Ljava/lang/String;I)I

    move-result p2

    invoke-static {p2}, Lcom/dubaocheng/toolkit/VoicePolicy;->nextCount(I)I

    move-result p2

    .line 42
    iget-object p0, p0, Lcom/dubaocheng/toolkit/ChatUi;->local:Landroid/content/SharedPreferences;

    invoke-interface {p0}, Landroid/content/SharedPreferences;->edit()Landroid/content/SharedPreferences$Editor;

    move-result-object p0

    invoke-interface {p0, p1, p2}, Landroid/content/SharedPreferences$Editor;->putInt(Ljava/lang/String;I)Landroid/content/SharedPreferences$Editor;

    move-result-object p0

    invoke-interface {p0}, Landroid/content/SharedPreferences$Editor;->apply()V

    .line 43
    :try_start_0
    const-string p0, "_tongchatSpeechKind"

    invoke-static {p2, p3}, Lcom/dubaocheng/toolkit/VoicePolicy;->kind(ILjava/lang/String;)Ljava/lang/String;

    move-result-object p1

    invoke-virtual {p4, p0, p1}, Lorg/json/JSONObject;->put(Ljava/lang/String;Ljava/lang/Object;)Lorg/json/JSONObject;
    :try_end_0
    .catch Ljava/lang/Exception; {:try_start_0 .. :try_end_0} :catch_0

    goto :goto_0

    :catch_0
    move-exception p0

    .line 44
    :goto_0
    return-void

    .line 39
    :cond_1
    :goto_1
    return-void
.end method

.method private static text(Landroid/content/Context;Ljava/lang/String;II)Landroid/widget/TextView;
    .locals 1

    .line 183
    new-instance v0, Landroid/widget/TextView;

    invoke-direct {v0, p0}, Landroid/widget/TextView;-><init>(Landroid/content/Context;)V

    .line 184
    invoke-virtual {v0, p1}, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V

    .line 185
    int-to-float p0, p2

    invoke-virtual {v0, p0}, Landroid/widget/TextView;->setTextSize(F)V

    .line 186
    invoke-virtual {v0, p3}, Landroid/widget/TextView;->setTextColor(I)V

    .line 187
    return-object v0
.end method

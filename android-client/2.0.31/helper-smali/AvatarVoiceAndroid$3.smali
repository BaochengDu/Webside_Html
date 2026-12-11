.class Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3;
.super Ljava/lang/Object;
.source "AvatarVoiceAndroid.java"

# interfaces
.implements Ljava/lang/Runnable;


# annotations
.annotation system Ldalvik/annotation/EnclosingMethod;
    value = Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->fetch(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;JLjava/lang/String;I)V
.end annotation

.annotation system Ldalvik/annotation/InnerClass;
    accessFlags = 0x0
    name = null
.end annotation


# instance fields
.field private final synthetic val$kind:Ljava/lang/String;

.field private final synthetic val$owner:Ljava/lang/String;

.field private final synthetic val$pick:I

.field private final synthetic val$session:J

.field private final synthetic val$ui:Lcom/dubaocheng/toolkit/ChatUi;


# direct methods
.method constructor <init>(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;JLjava/lang/String;I)V
    .locals 0

    .line 82
    iput-object p1, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3;->val$ui:Lcom/dubaocheng/toolkit/ChatUi;

    iput-object p2, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3;->val$owner:Ljava/lang/String;

    iput-wide p3, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3;->val$session:J

    iput-object p5, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3;->val$kind:Ljava/lang/String;

    iput p6, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3;->val$pick:I

    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    return-void
.end method


# virtual methods
.method public run()V
    .locals 11

    .line 84
    const-string v0, "transcript"

    .line 86
    const/4 v1, 0x0

    :try_start_0
    iget-object v2, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3;->val$ui:Lcom/dubaocheng/toolkit/ChatUi;

    iget-object v3, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3;->val$owner:Ljava/lang/String;

    iget-wide v4, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3;->val$session:J

    invoke-static {v2, v3, v4, v5}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->access$2(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;J)Z

    move-result v2

    if-nez v2, :cond_0

    return-void

    .line 87
    :cond_0
    iget-object v2, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3;->val$ui:Lcom/dubaocheng/toolkit/ChatUi;

    iget-object v2, v2, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    iget-object v2, v2, Lcom/dubaocheng/toolkit/MainActivity;->api:Lcom/dubaocheng/toolkit/Api;

    new-instance v3, Ljava/lang/StringBuilder;

    const-string v4, "/api/avatar-voice?kind="

    invoke-direct {v3, v4}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    iget-object v4, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3;->val$kind:Ljava/lang/String;

    invoke-virtual {v3, v4}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v3

    const-string v4, "&pick="

    invoke-virtual {v3, v4}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v3

    iget v4, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3;->val$pick:I

    invoke-virtual {v3, v4}, Ljava/lang/StringBuilder;->append(I)Ljava/lang/StringBuilder;

    move-result-object v3

    invoke-virtual {v3}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v3

    invoke-virtual {v2, v3}, Lcom/dubaocheng/toolkit/Api;->get(Ljava/lang/String;)Lorg/json/JSONObject;

    move-result-object v2

    .line 88
    iget-object v3, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3;->val$ui:Lcom/dubaocheng/toolkit/ChatUi;

    iget-object v4, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3;->val$owner:Ljava/lang/String;

    iget-wide v5, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3;->val$session:J

    invoke-static {v3, v4, v5, v6}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->access$2(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;J)Z

    move-result v3

    if-eqz v3, :cond_9

    if-eqz v2, :cond_9

    const-string v3, "audio/mpeg"

    const-string v4, "mime"

    invoke-virtual {v2, v4}, Lorg/json/JSONObject;->optString(Ljava/lang/String;)Ljava/lang/String;

    move-result-object v4

    invoke-virtual {v3, v4}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v3

    if-nez v3, :cond_1

    goto/16 :goto_3

    .line 89
    :cond_1
    const-string v3, "duration_ms"

    invoke-virtual {v2, v3}, Lorg/json/JSONObject;->optInt(Ljava/lang/String;)I

    move-result v3

    .line 90
    const-string v4, "audio_b64"

    invoke-virtual {v2, v4}, Lorg/json/JSONObject;->optString(Ljava/lang/String;)Ljava/lang/String;

    move-result-object v4

    invoke-virtual {v2, v0}, Lorg/json/JSONObject;->optString(Ljava/lang/String;)Ljava/lang/String;

    move-result-object v2

    invoke-virtual {v2}, Ljava/lang/String;->trim()Ljava/lang/String;

    move-result-object v2

    .line 91
    if-lez v3, :cond_8

    const v5, 0xea60

    if-gt v3, v5, :cond_8

    invoke-virtual {v2}, Ljava/lang/String;->isEmpty()Z

    move-result v5

    if-nez v5, :cond_8

    invoke-virtual {v2}, Ljava/lang/String;->length()I

    move-result v5

    const/16 v6, 0x4b0

    if-gt v5, v6, :cond_8

    invoke-virtual {v4}, Ljava/lang/String;->isEmpty()Z

    move-result v5

    if-nez v5, :cond_8

    invoke-virtual {v4}, Ljava/lang/String;->length()I

    move-result v5

    const/high16 v6, 0x100000

    if-le v5, v6, :cond_2

    goto/16 :goto_2

    .line 92
    :cond_2
    const/4 v5, 0x0

    invoke-static {v4, v5}, Landroid/util/Base64;->decode(Ljava/lang/String;I)[B

    move-result-object v4

    .line 93
    array-length v5, v4

    const/16 v6, 0x20

    if-ge v5, v6, :cond_3

    return-void

    .line 94
    :cond_3
    iget-object v5, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3;->val$ui:Lcom/dubaocheng/toolkit/ChatUi;

    iget-object v5, v5, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    iget-object v6, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3;->val$owner:Ljava/lang/String;

    invoke-static {v5, v6}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->access$3(Landroid/content/Context;Ljava/lang/String;)Ljava/io/File;

    move-result-object v5

    .line 95
    if-eqz v5, :cond_7

    invoke-virtual {v5}, Ljava/io/File;->isDirectory()Z

    move-result v6

    if-nez v6, :cond_4

    invoke-virtual {v5}, Ljava/io/File;->mkdirs()Z

    move-result v6

    if-nez v6, :cond_4

    goto/16 :goto_1

    .line 96
    :cond_4
    invoke-static {}, Ljava/util/UUID;->randomUUID()Ljava/util/UUID;

    move-result-object v6

    invoke-virtual {v6}, Ljava/util/UUID;->toString()Ljava/lang/String;

    move-result-object v6

    .line 97
    new-instance v9, Ljava/io/File;

    new-instance v7, Ljava/lang/StringBuilder;

    invoke-static {v6}, Ljava/lang/String;->valueOf(Ljava/lang/Object;)Ljava/lang/String;

    move-result-object v8

    invoke-direct {v7, v8}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    const-string v8, ".mp3"

    invoke-virtual {v7, v8}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v7

    invoke-virtual {v7}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v7

    invoke-direct {v9, v5, v7}, Ljava/io/File;-><init>(Ljava/io/File;Ljava/lang/String;)V
    :try_end_0
    .catch Ljava/lang/Exception; {:try_start_0 .. :try_end_0} :catch_1

    .line 98
    :try_start_1
    new-instance v5, Ljava/io/FileOutputStream;

    invoke-direct {v5, v9}, Ljava/io/FileOutputStream;-><init>(Ljava/io/File;)V
    :try_end_1
    .catchall {:try_start_1 .. :try_end_1} :catchall_1

    :try_start_2
    invoke-virtual {v5, v4}, Ljava/io/FileOutputStream;->write([B)V
    :try_end_2
    .catchall {:try_start_2 .. :try_end_2} :catchall_0

    :try_start_3
    invoke-virtual {v5}, Ljava/io/FileOutputStream;->close()V
    :try_end_3
    .catchall {:try_start_3 .. :try_end_3} :catchall_1

    .line 99
    nop

    .line 100
    :try_start_4
    new-instance v1, Ljava/lang/StringBuilder;

    const-string v4, "[[tongchat-ai-voice:v1]]"

    invoke-direct {v1, v4}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    new-instance v4, Lorg/json/JSONObject;

    invoke-direct {v4}, Lorg/json/JSONObject;-><init>()V

    const-string v5, "file"

    invoke-virtual {v4, v5, v6}, Lorg/json/JSONObject;->put(Ljava/lang/String;Ljava/lang/Object;)Lorg/json/JSONObject;

    move-result-object v4

    const-string v5, "ms"

    invoke-virtual {v4, v5, v3}, Lorg/json/JSONObject;->put(Ljava/lang/String;I)Lorg/json/JSONObject;

    move-result-object v3

    invoke-virtual {v3, v0, v2}, Lorg/json/JSONObject;->put(Ljava/lang/String;Ljava/lang/Object;)Lorg/json/JSONObject;

    move-result-object v0

    invoke-virtual {v1, v0}, Ljava/lang/StringBuilder;->append(Ljava/lang/Object;)Ljava/lang/StringBuilder;

    move-result-object v0

    invoke-virtual {v0}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v8

    .line 101
    invoke-static {}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->access$4()Landroid/os/Handler;

    move-result-object v0

    new-instance v10, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3$1;

    iget-object v3, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3;->val$ui:Lcom/dubaocheng/toolkit/ChatUi;

    iget-object v4, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3;->val$owner:Ljava/lang/String;

    iget-wide v5, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3;->val$session:J

    move-object v1, v10

    move-object v2, p0

    move-object v7, v9

    invoke-direct/range {v1 .. v8}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3$1;-><init>(Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3;Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;JLjava/io/File;Ljava/lang/String;)V

    invoke-virtual {v0, v10}, Landroid/os/Handler;->post(Ljava/lang/Runnable;)Z
    :try_end_4
    .catch Ljava/lang/Exception; {:try_start_4 .. :try_end_4} :catch_0

    goto :goto_5

    .line 98
    :catchall_0
    move-exception v0

    move-object v1, v0

    :try_start_5
    invoke-virtual {v5}, Ljava/io/FileOutputStream;->close()V

    throw v1
    :try_end_5
    .catchall {:try_start_5 .. :try_end_5} :catchall_1

    :catchall_1
    move-exception v0

    if-eqz v1, :cond_5

    if-eq v1, v0, :cond_6

    :try_start_6
    invoke-virtual {v1, v0}, Ljava/lang/Throwable;->addSuppressed(Ljava/lang/Throwable;)V

    goto :goto_0

    :cond_5
    move-object v1, v0

    :cond_6
    :goto_0
    throw v1
    :try_end_6
    .catch Ljava/lang/Exception; {:try_start_6 .. :try_end_6} :catch_0

    .line 108
    :catch_0
    move-exception v0

    move-object v1, v9

    goto :goto_4

    .line 95
    :cond_7
    :goto_1
    return-void

    .line 91
    :cond_8
    :goto_2
    return-void

    .line 88
    :cond_9
    :goto_3
    return-void

    .line 108
    :catch_1
    move-exception v0

    :goto_4
    if-eqz v1, :cond_a

    invoke-virtual {v1}, Ljava/io/File;->delete()Z

    goto :goto_6

    :cond_a
    :goto_5
    nop

    .line 109
    :goto_6
    return-void
.end method

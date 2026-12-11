.class Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3$1;
.super Ljava/lang/Object;
.source "AvatarVoiceAndroid.java"

# interfaces
.implements Ljava/lang/Runnable;


# annotations
.annotation system Ldalvik/annotation/EnclosingMethod;
    value = Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3;->run()V
.end annotation

.annotation system Ldalvik/annotation/InnerClass;
    accessFlags = 0x0
    name = null
.end annotation


# instance fields
.field final synthetic this$1:Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3;

.field private final synthetic val$body:Ljava/lang/String;

.field private final synthetic val$owner:Ljava/lang/String;

.field private final synthetic val$saved:Ljava/io/File;

.field private final synthetic val$session:J

.field private final synthetic val$ui:Lcom/dubaocheng/toolkit/ChatUi;


# direct methods
.method constructor <init>(Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3;Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;JLjava/io/File;Ljava/lang/String;)V
    .locals 0

    .line 101
    iput-object p1, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3$1;->this$1:Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3;

    iput-object p2, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3$1;->val$ui:Lcom/dubaocheng/toolkit/ChatUi;

    iput-object p3, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3$1;->val$owner:Ljava/lang/String;

    iput-wide p4, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3$1;->val$session:J

    iput-object p6, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3$1;->val$saved:Ljava/io/File;

    iput-object p7, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3$1;->val$body:Ljava/lang/String;

    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    return-void
.end method


# virtual methods
.method public run()V
    .locals 7

    .line 103
    iget-object v0, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3$1;->val$ui:Lcom/dubaocheng/toolkit/ChatUi;

    iget-object v1, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3$1;->val$owner:Ljava/lang/String;

    iget-wide v2, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3$1;->val$session:J

    invoke-static {v0, v1, v2, v3}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->access$2(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;J)Z

    move-result v0

    if-nez v0, :cond_0

    iget-object v0, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3$1;->val$saved:Ljava/io/File;

    invoke-virtual {v0}, Ljava/io/File;->delete()Z

    return-void

    .line 104
    :cond_0
    :try_start_0
    iget-object v1, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3$1;->val$ui:Lcom/dubaocheng/toolkit/ChatUi;

    iget-object v2, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3$1;->val$owner:Ljava/lang/String;

    iget-wide v3, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3$1;->val$session:J

    iget-object v5, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3$1;->val$body:Ljava/lang/String;

    const/4 v6, 0x0

    invoke-static/range {v1 .. v6}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->access$0(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;JLjava/lang/String;Z)V
    :try_end_0
    .catch Ljava/lang/RuntimeException; {:try_start_0 .. :try_end_0} :catch_0

    goto :goto_0

    .line 105
    :catch_0
    move-exception v0

    iget-object v0, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$3$1;->val$saved:Ljava/io/File;

    invoke-virtual {v0}, Ljava/io/File;->delete()Z

    .line 106
    :goto_0
    return-void
.end method

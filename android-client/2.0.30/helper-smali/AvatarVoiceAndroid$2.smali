.class Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$2;
.super Ljava/lang/Object;
.source "AvatarVoiceAndroid.java"

# interfaces
.implements Ljava/lang/Runnable;


# annotations
.annotation system Ldalvik/annotation/EnclosingMethod;
    value = Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->pace(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;Ljava/lang/String;Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;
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

    .line 61
    iput-object p1, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$2;->val$ui:Lcom/dubaocheng/toolkit/ChatUi;

    iput-object p2, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$2;->val$owner:Ljava/lang/String;

    iput-wide p3, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$2;->val$session:J

    iput-object p5, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$2;->val$kind:Ljava/lang/String;

    iput p6, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$2;->val$pick:I

    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    return-void
.end method


# virtual methods
.method public run()V
    .locals 6

    .line 62
    iget-object v0, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$2;->val$ui:Lcom/dubaocheng/toolkit/ChatUi;

    iget-object v1, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$2;->val$owner:Ljava/lang/String;

    iget-wide v2, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$2;->val$session:J

    iget-object v4, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$2;->val$kind:Ljava/lang/String;

    iget v5, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$2;->val$pick:I

    invoke-static/range {v0 .. v5}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->access$1(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;JLjava/lang/String;I)V

    return-void
.end method

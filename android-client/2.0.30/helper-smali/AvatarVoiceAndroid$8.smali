.class Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$8;
.super Ljava/lang/Object;
.source "AvatarVoiceAndroid.java"

# interfaces
.implements Landroid/media/MediaPlayer$OnErrorListener;


# annotations
.annotation system Ldalvik/annotation/EnclosingMethod;
    value = Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->play(Landroid/content/Context;Ljava/io/File;)V
.end annotation

.annotation system Ldalvik/annotation/InnerClass;
    accessFlags = 0x0
    name = null
.end annotation


# instance fields
.field private final synthetic val$c:Landroid/content/Context;


# direct methods
.method constructor <init>(Landroid/content/Context;)V
    .locals 0

    .line 216
    iput-object p1, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$8;->val$c:Landroid/content/Context;

    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    return-void
.end method


# virtual methods
.method public onError(Landroid/media/MediaPlayer;II)Z
    .locals 0

    .line 216
    invoke-static {}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->access$6()Landroid/media/MediaPlayer;

    move-result-object p2

    if-ne p2, p1, :cond_0

    invoke-static {}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->stop()V

    iget-object p1, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$8;->val$c:Landroid/content/Context;

    const-string p2, "\u8bed\u97f3\u6682\u65f6\u65e0\u6cd5\u64ad\u653e\u3002"

    const/4 p3, 0x0

    invoke-static {p1, p2, p3}, Landroid/widget/Toast;->makeText(Landroid/content/Context;Ljava/lang/CharSequence;I)Landroid/widget/Toast;

    move-result-object p1

    invoke-virtual {p1}, Landroid/widget/Toast;->show()V

    :cond_0
    const/4 p1, 0x1

    return p1
.end method

.class Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$6;
.super Ljava/lang/Object;
.source "AvatarVoiceAndroid.java"

# interfaces
.implements Landroid/media/MediaPlayer$OnPreparedListener;


# annotations
.annotation system Ldalvik/annotation/EnclosingMethod;
    value = Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->play(Landroid/content/Context;Ljava/io/File;)V
.end annotation

.annotation system Ldalvik/annotation/InnerClass;
    accessFlags = 0x0
    name = null
.end annotation


# direct methods
.method constructor <init>()V
    .locals 0

    .line 214
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    return-void
.end method


# virtual methods
.method public onPrepared(Landroid/media/MediaPlayer;)V
    .locals 1

    .line 214
    invoke-static {}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->access$6()Landroid/media/MediaPlayer;

    move-result-object v0

    if-ne v0, p1, :cond_0

    invoke-virtual {p1}, Landroid/media/MediaPlayer;->start()V

    :cond_0
    return-void
.end method

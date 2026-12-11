.class Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$4;
.super Ljava/lang/Object;
.source "AvatarVoiceAndroid.java"

# interfaces
.implements Landroid/view/View$OnClickListener;


# annotations
.annotation system Ldalvik/annotation/EnclosingMethod;
    value = Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->bubble(Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;)Landroid/view/View;
.end annotation

.annotation system Ldalvik/annotation/InnerClass;
    accessFlags = 0x0
    name = null
.end annotation


# instance fields
.field private final synthetic val$file:Ljava/io/File;

.field private final synthetic val$ui:Lcom/dubaocheng/toolkit/ChatUi;


# direct methods
.method constructor <init>(Lcom/dubaocheng/toolkit/ChatUi;Ljava/io/File;)V
    .locals 0

    .line 151
    iput-object p1, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$4;->val$ui:Lcom/dubaocheng/toolkit/ChatUi;

    iput-object p2, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$4;->val$file:Ljava/io/File;

    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    return-void
.end method


# virtual methods
.method public onClick(Landroid/view/View;)V
    .locals 1

    .line 152
    iget-object p1, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$4;->val$ui:Lcom/dubaocheng/toolkit/ChatUi;

    iget-object p1, p1, Lcom/dubaocheng/toolkit/ChatUi;->a:Lcom/dubaocheng/toolkit/MainActivity;

    iget-object v0, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$4;->val$file:Ljava/io/File;

    invoke-static {p1, v0}, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid;->access$5(Landroid/content/Context;Ljava/io/File;)V

    return-void
.end method

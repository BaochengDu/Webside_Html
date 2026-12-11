.class Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$5;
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
.field private final synthetic val$words:Landroid/widget/TextView;


# direct methods
.method constructor <init>(Landroid/widget/TextView;)V
    .locals 0

    .line 167
    iput-object p1, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$5;->val$words:Landroid/widget/TextView;

    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    return-void
.end method


# virtual methods
.method public onClick(Landroid/view/View;)V
    .locals 1

    .line 168
    iget-object p1, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$5;->val$words:Landroid/widget/TextView;

    iget-object v0, p0, Lcom/dubaocheng/toolkit/AvatarVoiceAndroid$5;->val$words:Landroid/widget/TextView;

    invoke-virtual {v0}, Landroid/widget/TextView;->getVisibility()I

    move-result v0

    if-nez v0, :cond_0

    const/16 v0, 0x8

    goto :goto_0

    :cond_0
    const/4 v0, 0x0

    :goto_0
    invoke-virtual {p1, v0}, Landroid/widget/TextView;->setVisibility(I)V

    return-void
.end method

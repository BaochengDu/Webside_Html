.class public final synthetic Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda8;
.super Ljava/lang/Object;
.source "D8$$SyntheticClass"

# interfaces
.implements Landroid/content/DialogInterface$OnShowListener;


# instance fields
.field public final synthetic f$0:Landroid/app/AlertDialog;

.field public final synthetic f$1:Landroid/widget/EditText;

.field public final synthetic f$2:Lcom/dubaocheng/toolkit/ChatUi;

.field public final synthetic f$3:Lorg/json/JSONObject;


# direct methods
.method public synthetic constructor <init>(Landroid/app/AlertDialog;Landroid/widget/EditText;Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;)V
    .locals 0

    .line 0
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    iput-object p1, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda8;->f$0:Landroid/app/AlertDialog;

    iput-object p2, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda8;->f$1:Landroid/widget/EditText;

    iput-object p3, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda8;->f$2:Lcom/dubaocheng/toolkit/ChatUi;

    iput-object p4, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda8;->f$3:Lorg/json/JSONObject;

    return-void
.end method


# virtual methods
.method public final onShow(Landroid/content/DialogInterface;)V
    .locals 4

    .line 0
    iget-object v0, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda8;->f$0:Landroid/app/AlertDialog;

    iget-object v1, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda8;->f$1:Landroid/widget/EditText;

    iget-object v2, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda8;->f$2:Lcom/dubaocheng/toolkit/ChatUi;

    iget-object v3, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda8;->f$3:Lorg/json/JSONObject;

    invoke-static {v0, v1, v2, v3, p1}, Lcom/dubaocheng/toolkit/MessageRowActions;->lambda$17(Landroid/app/AlertDialog;Landroid/widget/EditText;Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;Landroid/content/DialogInterface;)V

    return-void
.end method

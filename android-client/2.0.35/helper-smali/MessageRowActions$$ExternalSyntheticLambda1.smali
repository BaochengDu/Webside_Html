.class public final synthetic Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda1;
.super Ljava/lang/Object;
.source "D8$$SyntheticClass"

# interfaces
.implements Landroid/view/View$OnClickListener;


# instance fields
.field public final synthetic f$0:Landroid/widget/EditText;

.field public final synthetic f$1:Lcom/dubaocheng/toolkit/ChatUi;

.field public final synthetic f$2:Lorg/json/JSONObject;

.field public final synthetic f$3:Landroid/app/AlertDialog;


# direct methods
.method public synthetic constructor <init>(Landroid/widget/EditText;Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;Landroid/app/AlertDialog;)V
    .locals 0

    .line 0
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    iput-object p1, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda1;->f$0:Landroid/widget/EditText;

    iput-object p2, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda1;->f$1:Lcom/dubaocheng/toolkit/ChatUi;

    iput-object p3, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda1;->f$2:Lorg/json/JSONObject;

    iput-object p4, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda1;->f$3:Landroid/app/AlertDialog;

    return-void
.end method


# virtual methods
.method public final onClick(Landroid/view/View;)V
    .locals 4

    .line 0
    iget-object v0, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda1;->f$0:Landroid/widget/EditText;

    iget-object v1, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda1;->f$1:Lcom/dubaocheng/toolkit/ChatUi;

    iget-object v2, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda1;->f$2:Lorg/json/JSONObject;

    iget-object v3, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda1;->f$3:Landroid/app/AlertDialog;

    invoke-static {v0, v1, v2, v3, p1}, Lcom/dubaocheng/toolkit/MessageRowActions;->lambda$10(Landroid/widget/EditText;Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;Landroid/app/AlertDialog;Landroid/view/View;)V

    return-void
.end method

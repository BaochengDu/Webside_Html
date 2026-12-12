.class public final synthetic Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda7;
.super Ljava/lang/Object;
.source "D8$$SyntheticClass"

# interfaces
.implements Ljava/lang/Runnable;


# instance fields
.field public final synthetic f$0:Landroid/widget/ScrollView;

.field public final synthetic f$1:Lcom/dubaocheng/toolkit/ChatUi;

.field public final synthetic f$2:I


# direct methods
.method public synthetic constructor <init>(Landroid/widget/ScrollView;Lcom/dubaocheng/toolkit/ChatUi;I)V
    .locals 0

    .line 0
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    iput-object p1, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda7;->f$0:Landroid/widget/ScrollView;

    iput-object p2, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda7;->f$1:Lcom/dubaocheng/toolkit/ChatUi;

    iput p3, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda7;->f$2:I

    return-void
.end method


# virtual methods
.method public final run()V
    .locals 3

    .line 0
    iget-object v0, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda7;->f$0:Landroid/widget/ScrollView;

    iget-object v1, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda7;->f$1:Lcom/dubaocheng/toolkit/ChatUi;

    iget v2, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda7;->f$2:I

    invoke-static {v0, v1, v2}, Lcom/dubaocheng/toolkit/MessageRowActions;->lambda$0(Landroid/widget/ScrollView;Lcom/dubaocheng/toolkit/ChatUi;I)V

    return-void
.end method

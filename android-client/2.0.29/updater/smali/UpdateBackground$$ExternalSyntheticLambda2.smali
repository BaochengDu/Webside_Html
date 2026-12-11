.class public final synthetic Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda2;
.super Ljava/lang/Object;
.source "D8$$SyntheticClass"

# interfaces
.implements Landroid/content/DialogInterface$OnClickListener;


# instance fields
.field public final synthetic f$0:Lcom/dubaocheng/toolkit/MainActivity;

.field public final synthetic f$1:Lcom/dubaocheng/toolkit/UpdateBackground$Record;

.field public final synthetic f$2:Lcom/dubaocheng/toolkit/AppUpdates;


# direct methods
.method public synthetic constructor <init>(Lcom/dubaocheng/toolkit/MainActivity;Lcom/dubaocheng/toolkit/UpdateBackground$Record;Lcom/dubaocheng/toolkit/AppUpdates;)V
    .locals 0

    .line 0
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    iput-object p1, p0, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda2;->f$0:Lcom/dubaocheng/toolkit/MainActivity;

    iput-object p2, p0, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda2;->f$1:Lcom/dubaocheng/toolkit/UpdateBackground$Record;

    iput-object p3, p0, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda2;->f$2:Lcom/dubaocheng/toolkit/AppUpdates;

    return-void
.end method


# virtual methods
.method public final onClick(Landroid/content/DialogInterface;I)V
    .locals 3

    .line 0
    iget-object v0, p0, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda2;->f$0:Lcom/dubaocheng/toolkit/MainActivity;

    iget-object v1, p0, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda2;->f$1:Lcom/dubaocheng/toolkit/UpdateBackground$Record;

    iget-object v2, p0, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda2;->f$2:Lcom/dubaocheng/toolkit/AppUpdates;

    invoke-static {v0, v1, v2, p1, p2}, Lcom/dubaocheng/toolkit/UpdateBackground;->lambda$6(Lcom/dubaocheng/toolkit/MainActivity;Lcom/dubaocheng/toolkit/UpdateBackground$Record;Lcom/dubaocheng/toolkit/AppUpdates;Landroid/content/DialogInterface;I)V

    return-void
.end method

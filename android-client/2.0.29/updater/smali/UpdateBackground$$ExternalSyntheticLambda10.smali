.class public final synthetic Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda10;
.super Ljava/lang/Object;
.source "D8$$SyntheticClass"

# interfaces
.implements Ljava/lang/Runnable;


# instance fields
.field public final synthetic f$0:I

.field public final synthetic f$1:Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;


# direct methods
.method public synthetic constructor <init>(ILcom/dubaocheng/toolkit/UpdateBackground$Snapshot;)V
    .locals 0

    .line 0
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    iput p1, p0, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda10;->f$0:I

    iput-object p2, p0, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda10;->f$1:Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;

    return-void
.end method


# virtual methods
.method public final run()V
    .locals 2

    .line 0
    iget v0, p0, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda10;->f$0:I

    iget-object v1, p0, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda10;->f$1:Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;

    invoke-static {v0, v1}, Lcom/dubaocheng/toolkit/UpdateBackground;->lambda$4(ILcom/dubaocheng/toolkit/UpdateBackground$Snapshot;)V

    return-void
.end method

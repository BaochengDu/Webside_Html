.class final Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;
.super Ljava/lang/Object;
.source "UpdateBackground.java"


# annotations
.annotation system Ldalvik/annotation/EnclosingClass;
    value = Lcom/dubaocheng/toolkit/UpdateBackground;
.end annotation

.annotation system Ldalvik/annotation/InnerClass;
    accessFlags = 0x1a
    name = "Snapshot"
.end annotation


# static fields
.field static final UNAVAILABLE:I = -0x2


# instance fields
.field final bytes:J

.field final reason:I

.field final record:Lcom/dubaocheng/toolkit/UpdateBackground$Record;

.field final status:I


# direct methods
.method constructor <init>(Lcom/dubaocheng/toolkit/UpdateBackground$Record;IIJ)V
    .locals 0

    .line 281
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    iput-object p1, p0, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;->record:Lcom/dubaocheng/toolkit/UpdateBackground$Record;

    iput p2, p0, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;->status:I

    iput p3, p0, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;->reason:I

    iget-object p1, p1, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->asset:Lcom/dubaocheng/toolkit/UpdateAsset;

    iget-wide p1, p1, Lcom/dubaocheng/toolkit/UpdateAsset;->size:J

    invoke-static {p4, p5, p1, p2}, Lcom/dubaocheng/toolkit/UpdateProgress;->bytes(JJ)J

    move-result-wide p1

    iput-wide p1, p0, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;->bytes:J

    return-void
.end method

.method constructor <init>(Lcom/dubaocheng/toolkit/UpdateBackground$Record;IJ)V
    .locals 6

    .line 280
    const/4 v3, 0x0

    move-object v0, p0

    move-object v1, p1

    move v2, p2

    move-wide v4, p3

    invoke-direct/range {v0 .. v5}, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;-><init>(Lcom/dubaocheng/toolkit/UpdateBackground$Record;IIJ)V

    return-void
.end method

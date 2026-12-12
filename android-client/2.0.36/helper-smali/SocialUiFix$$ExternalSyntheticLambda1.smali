.class public final synthetic Lcom/dubaocheng/toolkit/SocialUiFix$$ExternalSyntheticLambda1;
.super Ljava/lang/Object;
.source "D8$$SyntheticClass"

# interfaces
.implements Ljava/lang/Runnable;


# instance fields
.field public final synthetic f$0:J

.field public final synthetic f$1:Lcom/dubaocheng/toolkit/Api;

.field public final synthetic f$2:Ljava/util/Map;

.field public final synthetic f$3:Ljava/lang/String;

.field public final synthetic f$4:Landroid/graphics/Bitmap;


# direct methods
.method public synthetic constructor <init>(JLcom/dubaocheng/toolkit/Api;Ljava/util/Map;Ljava/lang/String;Landroid/graphics/Bitmap;)V
    .locals 0

    .line 0
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    iput-wide p1, p0, Lcom/dubaocheng/toolkit/SocialUiFix$$ExternalSyntheticLambda1;->f$0:J

    iput-object p3, p0, Lcom/dubaocheng/toolkit/SocialUiFix$$ExternalSyntheticLambda1;->f$1:Lcom/dubaocheng/toolkit/Api;

    iput-object p4, p0, Lcom/dubaocheng/toolkit/SocialUiFix$$ExternalSyntheticLambda1;->f$2:Ljava/util/Map;

    iput-object p5, p0, Lcom/dubaocheng/toolkit/SocialUiFix$$ExternalSyntheticLambda1;->f$3:Ljava/lang/String;

    iput-object p6, p0, Lcom/dubaocheng/toolkit/SocialUiFix$$ExternalSyntheticLambda1;->f$4:Landroid/graphics/Bitmap;

    return-void
.end method


# virtual methods
.method public final run()V
    .locals 6

    .line 0
    iget-wide v0, p0, Lcom/dubaocheng/toolkit/SocialUiFix$$ExternalSyntheticLambda1;->f$0:J

    iget-object v2, p0, Lcom/dubaocheng/toolkit/SocialUiFix$$ExternalSyntheticLambda1;->f$1:Lcom/dubaocheng/toolkit/Api;

    iget-object v3, p0, Lcom/dubaocheng/toolkit/SocialUiFix$$ExternalSyntheticLambda1;->f$2:Ljava/util/Map;

    iget-object v4, p0, Lcom/dubaocheng/toolkit/SocialUiFix$$ExternalSyntheticLambda1;->f$3:Ljava/lang/String;

    iget-object v5, p0, Lcom/dubaocheng/toolkit/SocialUiFix$$ExternalSyntheticLambda1;->f$4:Landroid/graphics/Bitmap;

    invoke-static/range {v0 .. v5}, Lcom/dubaocheng/toolkit/SocialUiFix;->lambda$2(JLcom/dubaocheng/toolkit/Api;Ljava/util/Map;Ljava/lang/String;Landroid/graphics/Bitmap;)V

    return-void
.end method

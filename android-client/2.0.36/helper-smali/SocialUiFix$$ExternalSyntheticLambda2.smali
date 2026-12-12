.class public final synthetic Lcom/dubaocheng/toolkit/SocialUiFix$$ExternalSyntheticLambda2;
.super Ljava/lang/Object;
.source "D8$$SyntheticClass"

# interfaces
.implements Ljava/lang/Runnable;


# instance fields
.field public final synthetic f$0:J

.field public final synthetic f$1:Lcom/dubaocheng/toolkit/Api;

.field public final synthetic f$2:Ljava/lang/String;

.field public final synthetic f$3:Ljava/util/Map;

.field public final synthetic f$4:Ljava/lang/String;

.field public final synthetic f$5:Ljava/lang/String;


# direct methods
.method public synthetic constructor <init>(JLcom/dubaocheng/toolkit/Api;Ljava/lang/String;Ljava/util/Map;Ljava/lang/String;Ljava/lang/String;)V
    .locals 0

    .line 0
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    iput-wide p1, p0, Lcom/dubaocheng/toolkit/SocialUiFix$$ExternalSyntheticLambda2;->f$0:J

    iput-object p3, p0, Lcom/dubaocheng/toolkit/SocialUiFix$$ExternalSyntheticLambda2;->f$1:Lcom/dubaocheng/toolkit/Api;

    iput-object p4, p0, Lcom/dubaocheng/toolkit/SocialUiFix$$ExternalSyntheticLambda2;->f$2:Ljava/lang/String;

    iput-object p5, p0, Lcom/dubaocheng/toolkit/SocialUiFix$$ExternalSyntheticLambda2;->f$3:Ljava/util/Map;

    iput-object p6, p0, Lcom/dubaocheng/toolkit/SocialUiFix$$ExternalSyntheticLambda2;->f$4:Ljava/lang/String;

    iput-object p7, p0, Lcom/dubaocheng/toolkit/SocialUiFix$$ExternalSyntheticLambda2;->f$5:Ljava/lang/String;

    return-void
.end method


# virtual methods
.method public final run()V
    .locals 7

    .line 0
    iget-wide v0, p0, Lcom/dubaocheng/toolkit/SocialUiFix$$ExternalSyntheticLambda2;->f$0:J

    iget-object v2, p0, Lcom/dubaocheng/toolkit/SocialUiFix$$ExternalSyntheticLambda2;->f$1:Lcom/dubaocheng/toolkit/Api;

    iget-object v3, p0, Lcom/dubaocheng/toolkit/SocialUiFix$$ExternalSyntheticLambda2;->f$2:Ljava/lang/String;

    iget-object v4, p0, Lcom/dubaocheng/toolkit/SocialUiFix$$ExternalSyntheticLambda2;->f$3:Ljava/util/Map;

    iget-object v5, p0, Lcom/dubaocheng/toolkit/SocialUiFix$$ExternalSyntheticLambda2;->f$4:Ljava/lang/String;

    iget-object v6, p0, Lcom/dubaocheng/toolkit/SocialUiFix$$ExternalSyntheticLambda2;->f$5:Ljava/lang/String;

    invoke-static/range {v0 .. v6}, Lcom/dubaocheng/toolkit/SocialUiFix;->lambda$1(JLcom/dubaocheng/toolkit/Api;Ljava/lang/String;Ljava/util/Map;Ljava/lang/String;Ljava/lang/String;)V

    return-void
.end method

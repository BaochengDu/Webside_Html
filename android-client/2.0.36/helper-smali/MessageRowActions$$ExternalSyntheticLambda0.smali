.class public final synthetic Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda0;
.super Ljava/lang/Object;
.source "D8$$SyntheticClass"

# interfaces
.implements Lcom/dubaocheng/toolkit/Api$Reply;


# instance fields
.field public final synthetic f$0:J

.field public final synthetic f$1:Lcom/dubaocheng/toolkit/ChatUi;

.field public final synthetic f$2:Ljava/lang/String;

.field public final synthetic f$3:Ljava/lang/String;

.field public final synthetic f$4:Ljava/lang/String;

.field public final synthetic f$5:Lorg/json/JSONObject;


# direct methods
.method public synthetic constructor <init>(JLcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Lorg/json/JSONObject;)V
    .locals 0

    .line 0
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    iput-wide p1, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda0;->f$0:J

    iput-object p3, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda0;->f$1:Lcom/dubaocheng/toolkit/ChatUi;

    iput-object p4, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda0;->f$2:Ljava/lang/String;

    iput-object p5, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda0;->f$3:Ljava/lang/String;

    iput-object p6, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda0;->f$4:Ljava/lang/String;

    iput-object p7, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda0;->f$5:Lorg/json/JSONObject;

    return-void
.end method


# virtual methods
.method public final done(Lorg/json/JSONObject;Ljava/lang/String;)V
    .locals 9

    .line 0
    iget-wide v0, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda0;->f$0:J

    iget-object v2, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda0;->f$1:Lcom/dubaocheng/toolkit/ChatUi;

    iget-object v3, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda0;->f$2:Ljava/lang/String;

    iget-object v4, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda0;->f$3:Ljava/lang/String;

    iget-object v5, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda0;->f$4:Ljava/lang/String;

    iget-object v6, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda0;->f$5:Lorg/json/JSONObject;

    move-object v7, p1

    move-object v8, p2

    invoke-static/range {v0 .. v8}, Lcom/dubaocheng/toolkit/MessageRowActions;->lambda$19(JLcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Lorg/json/JSONObject;Lorg/json/JSONObject;Ljava/lang/String;)V

    return-void
.end method

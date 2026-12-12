.class public final synthetic Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda17;
.super Ljava/lang/Object;
.source "D8$$SyntheticClass"

# interfaces
.implements Ljava/lang/Runnable;


# instance fields
.field public final synthetic f$0:Lcom/dubaocheng/toolkit/ChatUi;

.field public final synthetic f$1:Lorg/json/JSONObject;


# direct methods
.method public synthetic constructor <init>(Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;)V
    .locals 0

    .line 0
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    iput-object p1, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda17;->f$0:Lcom/dubaocheng/toolkit/ChatUi;

    iput-object p2, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda17;->f$1:Lorg/json/JSONObject;

    return-void
.end method


# virtual methods
.method public final run()V
    .locals 2

    .line 0
    iget-object v0, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda17;->f$0:Lcom/dubaocheng/toolkit/ChatUi;

    iget-object v1, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda17;->f$1:Lorg/json/JSONObject;

    invoke-static {v0, v1}, Lcom/dubaocheng/toolkit/MessageRowActions;->lambda$12(Lcom/dubaocheng/toolkit/ChatUi;Lorg/json/JSONObject;)V

    return-void
.end method

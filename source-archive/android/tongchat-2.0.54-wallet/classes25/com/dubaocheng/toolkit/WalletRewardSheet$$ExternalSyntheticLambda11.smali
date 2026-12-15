.class public final synthetic Lcom/dubaocheng/toolkit/WalletRewardSheet$$ExternalSyntheticLambda11;
.super Ljava/lang/Object;
.implements Ljava/lang/Runnable;
.source "D8$$SyntheticClass"

.field public final synthetic f$0:Lcom/dubaocheng/toolkit/WalletRewardSheet;

.field public final synthetic f$1:Lorg/json/JSONObject;

.method public synthetic constructor <init>(Lcom/dubaocheng/toolkit/WalletRewardSheet;Lorg/json/JSONObject;)V
  .registers 3
  .line 0
    invoke-direct { p0 }, Ljava/lang/Object;-><init>()V
    iput-object p1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet$$ExternalSyntheticLambda11;->f$0:Lcom/dubaocheng/toolkit/WalletRewardSheet;
    iput-object p2, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet$$ExternalSyntheticLambda11;->f$1:Lorg/json/JSONObject;
    return-void
.end method

.method public final run()V
  .registers 3
  .line 0
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet$$ExternalSyntheticLambda11;->f$0:Lcom/dubaocheng/toolkit/WalletRewardSheet;
    iget-object v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet$$ExternalSyntheticLambda11;->f$1:Lorg/json/JSONObject;
    invoke-virtual { v0, v1 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->lambda$5$com\u002ddubaocheng\u002dtoolkit\u002dWalletRewardSheet(Lorg/json/JSONObject;)V
    return-void
.end method

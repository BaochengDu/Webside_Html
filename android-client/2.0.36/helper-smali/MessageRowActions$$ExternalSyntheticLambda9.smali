.class public final synthetic Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda9;
.super Ljava/lang/Object;
.source "D8$$SyntheticClass"

# interfaces
.implements Ljava/lang/Runnable;


# instance fields
.field public final synthetic f$0:Lcom/dubaocheng/toolkit/ChatUi;

.field public final synthetic f$1:Ljava/lang/String;

.field public final synthetic f$2:Ljava/lang/String;

.field public final synthetic f$3:Lorg/json/JSONObject;

.field public final synthetic f$4:Landroid/widget/ScrollView;

.field public final synthetic f$5:J

.field public final synthetic f$6:Ljava/lang/Object;

.field public final synthetic f$7:Ljava/lang/String;


# direct methods
.method public synthetic constructor <init>(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;Ljava/lang/String;Lorg/json/JSONObject;Landroid/widget/ScrollView;JLjava/lang/Object;Ljava/lang/String;)V
    .locals 0

    .line 0
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    iput-object p1, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda9;->f$0:Lcom/dubaocheng/toolkit/ChatUi;

    iput-object p2, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda9;->f$1:Ljava/lang/String;

    iput-object p3, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda9;->f$2:Ljava/lang/String;

    iput-object p4, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda9;->f$3:Lorg/json/JSONObject;

    iput-object p5, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda9;->f$4:Landroid/widget/ScrollView;

    iput-wide p6, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda9;->f$5:J

    iput-object p8, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda9;->f$6:Ljava/lang/Object;

    iput-object p9, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda9;->f$7:Ljava/lang/String;

    return-void
.end method


# virtual methods
.method public final run()V
    .locals 9

    .line 0
    iget-object v0, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda9;->f$0:Lcom/dubaocheng/toolkit/ChatUi;

    iget-object v1, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda9;->f$1:Ljava/lang/String;

    iget-object v2, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda9;->f$2:Ljava/lang/String;

    iget-object v3, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda9;->f$3:Lorg/json/JSONObject;

    iget-object v4, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda9;->f$4:Landroid/widget/ScrollView;

    iget-wide v5, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda9;->f$5:J

    iget-object v7, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda9;->f$6:Ljava/lang/Object;

    iget-object v8, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda9;->f$7:Ljava/lang/String;

    invoke-static/range {v0 .. v8}, Lcom/dubaocheng/toolkit/MessageRowActions;->lambda$6(Lcom/dubaocheng/toolkit/ChatUi;Ljava/lang/String;Ljava/lang/String;Lorg/json/JSONObject;Landroid/widget/ScrollView;JLjava/lang/Object;Ljava/lang/String;)V

    return-void
.end method

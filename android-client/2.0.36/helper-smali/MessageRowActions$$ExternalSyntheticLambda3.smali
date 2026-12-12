.class public final synthetic Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda3;
.super Ljava/lang/Object;
.source "D8$$SyntheticClass"

# interfaces
.implements Ljava/lang/Runnable;


# instance fields
.field public final synthetic f$0:Lcom/dubaocheng/toolkit/ChatUi;

.field public final synthetic f$1:Landroid/widget/ScrollView;

.field public final synthetic f$2:Ljava/lang/String;

.field public final synthetic f$3:Ljava/lang/String;

.field public final synthetic f$4:J

.field public final synthetic f$5:Ljava/lang/Object;

.field public final synthetic f$6:Ljava/lang/String;

.field public final synthetic f$7:Lorg/json/JSONArray;


# direct methods
.method public synthetic constructor <init>(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/ScrollView;Ljava/lang/String;Ljava/lang/String;JLjava/lang/Object;Ljava/lang/String;Lorg/json/JSONArray;)V
    .locals 0

    .line 0
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    iput-object p1, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda3;->f$0:Lcom/dubaocheng/toolkit/ChatUi;

    iput-object p2, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda3;->f$1:Landroid/widget/ScrollView;

    iput-object p3, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda3;->f$2:Ljava/lang/String;

    iput-object p4, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda3;->f$3:Ljava/lang/String;

    iput-wide p5, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda3;->f$4:J

    iput-object p7, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda3;->f$5:Ljava/lang/Object;

    iput-object p8, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda3;->f$6:Ljava/lang/String;

    iput-object p9, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda3;->f$7:Lorg/json/JSONArray;

    return-void
.end method


# virtual methods
.method public final run()V
    .locals 9

    .line 0
    iget-object v0, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda3;->f$0:Lcom/dubaocheng/toolkit/ChatUi;

    iget-object v1, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda3;->f$1:Landroid/widget/ScrollView;

    iget-object v2, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda3;->f$2:Ljava/lang/String;

    iget-object v3, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda3;->f$3:Ljava/lang/String;

    iget-wide v4, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda3;->f$4:J

    iget-object v6, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda3;->f$5:Ljava/lang/Object;

    iget-object v7, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda3;->f$6:Ljava/lang/String;

    iget-object v8, p0, Lcom/dubaocheng/toolkit/MessageRowActions$$ExternalSyntheticLambda3;->f$7:Lorg/json/JSONArray;

    invoke-static/range {v0 .. v8}, Lcom/dubaocheng/toolkit/MessageRowActions;->lambda$7(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/ScrollView;Ljava/lang/String;Ljava/lang/String;JLjava/lang/Object;Ljava/lang/String;Lorg/json/JSONArray;)V

    return-void
.end method

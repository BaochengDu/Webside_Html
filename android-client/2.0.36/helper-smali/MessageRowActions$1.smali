.class Lcom/dubaocheng/toolkit/MessageRowActions$1;
.super Ljava/lang/Object;
.source "MessageRowActions.java"

# interfaces
.implements Landroid/view/View$OnLayoutChangeListener;


# annotations
.annotation system Ldalvik/annotation/EnclosingMethod;
    value = Lcom/dubaocheng/toolkit/MessageRowActions;->showTarget(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/ScrollView;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;JLjava/lang/Object;)V
.end annotation

.annotation system Ldalvik/annotation/InnerClass;
    accessFlags = 0x0
    name = null
.end annotation


# instance fields
.field private final synthetic val$gen:J

.field private final synthetic val$id:Ljava/lang/String;

.field private final synthetic val$log:Landroid/widget/ScrollView;

.field private final synthetic val$scope:Ljava/lang/String;

.field private final synthetic val$ticket:Ljava/lang/Object;

.field private final synthetic val$ui:Lcom/dubaocheng/toolkit/ChatUi;

.field private final synthetic val$who:Ljava/lang/String;


# direct methods
.method constructor <init>(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/ScrollView;Ljava/lang/String;Ljava/lang/String;JLjava/lang/Object;Ljava/lang/String;)V
    .locals 0

    .line 351
    iput-object p1, p0, Lcom/dubaocheng/toolkit/MessageRowActions$1;->val$ui:Lcom/dubaocheng/toolkit/ChatUi;

    iput-object p2, p0, Lcom/dubaocheng/toolkit/MessageRowActions$1;->val$log:Landroid/widget/ScrollView;

    iput-object p3, p0, Lcom/dubaocheng/toolkit/MessageRowActions$1;->val$scope:Ljava/lang/String;

    iput-object p4, p0, Lcom/dubaocheng/toolkit/MessageRowActions$1;->val$who:Ljava/lang/String;

    iput-wide p5, p0, Lcom/dubaocheng/toolkit/MessageRowActions$1;->val$gen:J

    iput-object p7, p0, Lcom/dubaocheng/toolkit/MessageRowActions$1;->val$ticket:Ljava/lang/Object;

    iput-object p8, p0, Lcom/dubaocheng/toolkit/MessageRowActions$1;->val$id:Ljava/lang/String;

    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    return-void
.end method

.method static synthetic lambda$0(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/ScrollView;Ljava/lang/String;Ljava/lang/String;JLjava/lang/Object;Landroid/view/View;Ljava/lang/String;)V
    .locals 0

    .line 355
    invoke-static/range {p0 .. p6}, Lcom/dubaocheng/toolkit/MessageRowActions;->access$3(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/ScrollView;Ljava/lang/String;Ljava/lang/String;JLjava/lang/Object;)Z

    move-result p2

    if-eqz p2, :cond_0

    invoke-static {p1, p8}, Lcom/dubaocheng/toolkit/MessageRowActions;->access$4(Landroid/widget/ScrollView;Ljava/lang/String;)Landroid/view/View;

    move-result-object p2

    if-ne p7, p2, :cond_0

    invoke-static {p0, p1, p7}, Lcom/dubaocheng/toolkit/MessageRowActions;->access$5(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/ScrollView;Landroid/view/View;)V

    .line 356
    :cond_0
    return-void
.end method


# virtual methods
.method public onLayoutChange(Landroid/view/View;IIIIIIII)V
    .locals 13

    .line 353
    move-object v0, p0

    move-object v11, p1

    invoke-virtual {p1, p0}, Landroid/view/View;->removeOnLayoutChangeListener(Landroid/view/View$OnLayoutChangeListener;)V

    .line 354
    iget-object v2, v0, Lcom/dubaocheng/toolkit/MessageRowActions$1;->val$ui:Lcom/dubaocheng/toolkit/ChatUi;

    iget-object v3, v0, Lcom/dubaocheng/toolkit/MessageRowActions$1;->val$log:Landroid/widget/ScrollView;

    iget-object v4, v0, Lcom/dubaocheng/toolkit/MessageRowActions$1;->val$scope:Ljava/lang/String;

    iget-object v5, v0, Lcom/dubaocheng/toolkit/MessageRowActions$1;->val$who:Ljava/lang/String;

    iget-wide v6, v0, Lcom/dubaocheng/toolkit/MessageRowActions$1;->val$gen:J

    iget-object v8, v0, Lcom/dubaocheng/toolkit/MessageRowActions$1;->val$ticket:Ljava/lang/Object;

    iget-object v10, v0, Lcom/dubaocheng/toolkit/MessageRowActions$1;->val$id:Ljava/lang/String;

    new-instance v12, Lcom/dubaocheng/toolkit/MessageRowActions$1$$ExternalSyntheticLambda0;

    move-object v1, v12

    move-object v9, p1

    invoke-direct/range {v1 .. v10}, Lcom/dubaocheng/toolkit/MessageRowActions$1$$ExternalSyntheticLambda0;-><init>(Lcom/dubaocheng/toolkit/ChatUi;Landroid/widget/ScrollView;Ljava/lang/String;Ljava/lang/String;JLjava/lang/Object;Landroid/view/View;Ljava/lang/String;)V

    invoke-virtual {p1, v12}, Landroid/view/View;->post(Ljava/lang/Runnable;)Z

    .line 357
    return-void
.end method

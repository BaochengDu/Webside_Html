.class final Lcom/dubaocheng/toolkit/MessageRowActions$Quote;
.super Ljava/lang/Object;
.source "MessageRowActions.java"


# annotations
.annotation system Ldalvik/annotation/EnclosingClass;
    value = Lcom/dubaocheng/toolkit/MessageRowActions;
.end annotation

.annotation system Ldalvik/annotation/InnerClass;
    accessFlags = 0x1a
    name = "Quote"
.end annotation


# instance fields
.field final bar:Landroid/widget/LinearLayout;

.field final channel:Ljava/lang/String;

.field final field:Landroid/widget/EditText;

.field final id:Ljava/lang/String;

.field final owner:Ljava/lang/String;

.field final text:Ljava/lang/String;


# direct methods
.method constructor <init>(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Landroid/widget/EditText;Landroid/widget/LinearLayout;)V
    .locals 0

    .line 49
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    .line 50
    iput-object p1, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Quote;->owner:Ljava/lang/String;

    iput-object p2, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Quote;->channel:Ljava/lang/String;

    iput-object p3, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Quote;->id:Ljava/lang/String;

    iput-object p4, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Quote;->text:Ljava/lang/String;

    iput-object p5, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Quote;->field:Landroid/widget/EditText;

    iput-object p6, p0, Lcom/dubaocheng/toolkit/MessageRowActions$Quote;->bar:Landroid/widget/LinearLayout;

    .line 51
    return-void
.end method

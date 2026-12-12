.class final Lcom/dubaocheng/toolkit/WindowPolish$ListRows;
.super Ljava/lang/Object;
.source "WindowPolish.java"

# interfaces
.implements Landroid/view/ViewTreeObserver$OnGlobalLayoutListener;
.implements Landroid/view/View$OnAttachStateChangeListener;


# annotations
.annotation system Ldalvik/annotation/EnclosingClass;
    value = Lcom/dubaocheng/toolkit/WindowPolish;
.end annotation

.annotation system Ldalvik/annotation/InnerClass;
    accessFlags = 0x1a
    name = "ListRows"
.end annotation


# instance fields
.field private final palette:Lcom/dubaocheng/toolkit/WindowPolish$Palette;

.field private final view:Landroid/widget/ListView;


# direct methods
.method constructor <init>(Landroid/widget/ListView;Lcom/dubaocheng/toolkit/WindowPolish$Palette;)V
    .locals 0

    .line 120
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    iput-object p1, p0, Lcom/dubaocheng/toolkit/WindowPolish$ListRows;->view:Landroid/widget/ListView;

    iput-object p2, p0, Lcom/dubaocheng/toolkit/WindowPolish$ListRows;->palette:Lcom/dubaocheng/toolkit/WindowPolish$Palette;

    return-void
.end method


# virtual methods
.method public onGlobalLayout()V
    .locals 2

    .line 121
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WindowPolish$ListRows;->view:Landroid/widget/ListView;

    iget-object v1, p0, Lcom/dubaocheng/toolkit/WindowPolish$ListRows;->palette:Lcom/dubaocheng/toolkit/WindowPolish$Palette;

    invoke-static {v0, v1}, Lcom/dubaocheng/toolkit/WindowPolish;->access$0(Landroid/widget/ListView;Lcom/dubaocheng/toolkit/WindowPolish$Palette;)V

    return-void
.end method

.method public onViewAttachedToWindow(Landroid/view/View;)V
    .locals 0

    .line 122
    return-void
.end method

.method public onViewDetachedFromWindow(Landroid/view/View;)V
    .locals 2

    .line 124
    iget-object p1, p0, Lcom/dubaocheng/toolkit/WindowPolish$ListRows;->view:Landroid/widget/ListView;

    invoke-virtual {p1}, Landroid/widget/ListView;->getViewTreeObserver()Landroid/view/ViewTreeObserver;

    move-result-object p1

    .line 125
    invoke-virtual {p1}, Landroid/view/ViewTreeObserver;->isAlive()Z

    move-result v0

    if-eqz v0, :cond_0

    invoke-virtual {p1, p0}, Landroid/view/ViewTreeObserver;->removeOnGlobalLayoutListener(Landroid/view/ViewTreeObserver$OnGlobalLayoutListener;)V

    .line 126
    :cond_0
    iget-object p1, p0, Lcom/dubaocheng/toolkit/WindowPolish$ListRows;->view:Landroid/widget/ListView;

    invoke-virtual {p1, p0}, Landroid/widget/ListView;->removeOnAttachStateChangeListener(Landroid/view/View$OnAttachStateChangeListener;)V

    .line 127
    iget-object p1, p0, Lcom/dubaocheng/toolkit/WindowPolish$ListRows;->view:Landroid/widget/ListView;

    const v0, 0x7e010610

    const/4 v1, 0x0

    invoke-virtual {p1, v0, v1}, Landroid/widget/ListView;->setTag(ILjava/lang/Object;)V

    .line 128
    return-void
.end method

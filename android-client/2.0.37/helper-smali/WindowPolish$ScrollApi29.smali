.class final Lcom/dubaocheng/toolkit/WindowPolish$ScrollApi29;
.super Ljava/lang/Object;
.source "WindowPolish.java"


# annotations
.annotation system Ldalvik/annotation/EnclosingClass;
    value = Lcom/dubaocheng/toolkit/WindowPolish;
.end annotation

.annotation system Ldalvik/annotation/InnerClass;
    accessFlags = 0x1a
    name = "ScrollApi29"
.end annotation


# direct methods
.method private constructor <init>()V
    .locals 0

    .line 194
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    return-void
.end method

.method static thumb(Landroid/view/View;Landroid/content/Context;I)V
    .locals 3

    .line 196
    const/high16 v0, 0x40400000    # 3.0f

    const/4 v1, 0x0

    invoke-static {p1, p2, v0, v1}, Lcom/dubaocheng/toolkit/WindowPolish;->access$1(Landroid/content/Context;IFI)Landroid/graphics/drawable/GradientDrawable;

    move-result-object p2

    .line 197
    instance-of v0, p0, Landroid/widget/HorizontalScrollView;

    const/high16 v1, 0x41c00000    # 24.0f

    const/high16 v2, 0x40800000    # 4.0f

    if-eqz v0, :cond_0

    .line 198
    invoke-static {p1, v1}, Lcom/dubaocheng/toolkit/WindowPolish;->access$2(Landroid/content/Context;F)I

    move-result v0

    invoke-static {p1, v2}, Lcom/dubaocheng/toolkit/WindowPolish;->access$2(Landroid/content/Context;F)I

    move-result p1

    invoke-virtual {p2, v0, p1}, Landroid/graphics/drawable/GradientDrawable;->setSize(II)V

    .line 199
    invoke-virtual {p0, p2}, Landroid/view/View;->setHorizontalScrollbarThumbDrawable(Landroid/graphics/drawable/Drawable;)V

    .line 200
    goto :goto_0

    .line 201
    :cond_0
    invoke-static {p1, v2}, Lcom/dubaocheng/toolkit/WindowPolish;->access$2(Landroid/content/Context;F)I

    move-result v0

    invoke-static {p1, v1}, Lcom/dubaocheng/toolkit/WindowPolish;->access$2(Landroid/content/Context;F)I

    move-result p1

    invoke-virtual {p2, v0, p1}, Landroid/graphics/drawable/GradientDrawable;->setSize(II)V

    .line 202
    invoke-virtual {p0, p2}, Landroid/view/View;->setVerticalScrollbarThumbDrawable(Landroid/graphics/drawable/Drawable;)V

    .line 204
    :goto_0
    return-void
.end method

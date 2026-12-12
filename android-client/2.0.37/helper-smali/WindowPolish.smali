.class final Lcom/dubaocheng/toolkit/WindowPolish;
.super Ljava/lang/Object;
.source "WindowPolish.java"


# annotations
.annotation system Ldalvik/annotation/MemberClasses;
    value = {
        Lcom/dubaocheng/toolkit/WindowPolish$ListRows;,
        Lcom/dubaocheng/toolkit/WindowPolish$Palette;,
        Lcom/dubaocheng/toolkit/WindowPolish$ScrollApi29;
    }
.end annotation


# static fields
.field private static final ACTIVATED:[I

.field private static final ANY:[I

.field private static final CHECKED:[I

.field private static final DISABLED:[I

.field private static final LIST_POLISHED:I = 0x7e010610

.field private static final ROW_POLISHED:I = 0x7e010611


# direct methods
.method static constructor <clinit>()V
    .locals 1

    .line 31
    const v0, 0x10100a0

    filled-new-array {v0}, [I

    move-result-object v0

    sput-object v0, Lcom/dubaocheng/toolkit/WindowPolish;->CHECKED:[I

    .line 32
    const v0, 0x10102fe

    filled-new-array {v0}, [I

    move-result-object v0

    sput-object v0, Lcom/dubaocheng/toolkit/WindowPolish;->ACTIVATED:[I

    .line 33
    const v0, -0x101009e

    filled-new-array {v0}, [I

    move-result-object v0

    sput-object v0, Lcom/dubaocheng/toolkit/WindowPolish;->DISABLED:[I

    .line 34
    const/4 v0, 0x0

    new-array v0, v0, [I

    sput-object v0, Lcom/dubaocheng/toolkit/WindowPolish;->ANY:[I

    return-void
.end method

.method constructor <init>()V
    .locals 0

    .line 28
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    return-void
.end method

.method static synthetic access$0(Landroid/widget/ListView;Lcom/dubaocheng/toolkit/WindowPolish$Palette;)V
    .locals 0

    .line 131
    invoke-static {p0, p1}, Lcom/dubaocheng/toolkit/WindowPolish;->styleRows(Landroid/widget/ListView;Lcom/dubaocheng/toolkit/WindowPolish$Palette;)V

    return-void
.end method

.method static synthetic access$1(Landroid/content/Context;IFI)Landroid/graphics/drawable/GradientDrawable;
    .locals 0

    .line 55
    invoke-static {p0, p1, p2, p3}, Lcom/dubaocheng/toolkit/WindowPolish;->shape(Landroid/content/Context;IFI)Landroid/graphics/drawable/GradientDrawable;

    move-result-object p0

    return-object p0
.end method

.method static synthetic access$2(Landroid/content/Context;F)I
    .locals 0

    .line 51
    invoke-static {p0, p1}, Lcom/dubaocheng/toolkit/WindowPolish;->px(Landroid/content/Context;F)I

    move-result p0

    return p0
.end method

.method private static button(Landroid/widget/Button;Lcom/dubaocheng/toolkit/WindowPolish$Palette;Z)V
    .locals 13

    .line 166
    if-eqz p0, :cond_3

    invoke-virtual {p0}, Landroid/widget/Button;->getVisibility()I

    move-result v0

    if-eqz v0, :cond_0

    goto/16 :goto_1

    .line 167
    :cond_0
    const/4 v0, 0x0

    invoke-virtual {p0, v0}, Landroid/widget/Button;->setAllCaps(Z)V

    .line 168
    new-instance v1, Landroid/content/res/ColorStateList;

    sget-object v2, Lcom/dubaocheng/toolkit/WindowPolish;->DISABLED:[I

    sget-object v3, Lcom/dubaocheng/toolkit/WindowPolish;->ANY:[I

    filled-new-array {v2, v3}, [[I

    move-result-object v2

    .line 169
    iget v3, p1, Lcom/dubaocheng/toolkit/WindowPolish$Palette;->muted:I

    if-eqz p2, :cond_1

    iget v4, p1, Lcom/dubaocheng/toolkit/WindowPolish$Palette;->pillInk:I

    goto :goto_0

    :cond_1
    iget v4, p1, Lcom/dubaocheng/toolkit/WindowPolish$Palette;->accent:I

    :goto_0
    filled-new-array {v3, v4}, [I

    move-result-object v3

    invoke-direct {v1, v2, v3}, Landroid/content/res/ColorStateList;-><init>([[I[I)V

    .line 168
    invoke-virtual {p0, v1}, Landroid/widget/Button;->setTextColor(Landroid/content/res/ColorStateList;)V

    .line 170
    if-nez p2, :cond_2

    return-void

    .line 171
    :cond_2
    invoke-virtual {p0}, Landroid/widget/Button;->getContext()Landroid/content/Context;

    move-result-object p2

    .line 172
    new-instance v1, Landroid/graphics/drawable/StateListDrawable;

    invoke-direct {v1}, Landroid/graphics/drawable/StateListDrawable;-><init>()V

    .line 173
    sget-object v2, Lcom/dubaocheng/toolkit/WindowPolish;->DISABLED:[I

    iget v3, p1, Lcom/dubaocheng/toolkit/WindowPolish$Palette;->wash:I

    iget v4, p1, Lcom/dubaocheng/toolkit/WindowPolish$Palette;->border:I

    const/high16 v5, 0x41400000    # 12.0f

    invoke-static {p2, v3, v5, v4}, Lcom/dubaocheng/toolkit/WindowPolish;->shape(Landroid/content/Context;IFI)Landroid/graphics/drawable/GradientDrawable;

    move-result-object v3

    invoke-virtual {v1, v2, v3}, Landroid/graphics/drawable/StateListDrawable;->addState([ILandroid/graphics/drawable/Drawable;)V

    .line 174
    sget-object v2, Lcom/dubaocheng/toolkit/WindowPolish;->ANY:[I

    iget p1, p1, Lcom/dubaocheng/toolkit/WindowPolish$Palette;->pill:I

    invoke-static {p2, p1, v5, v0}, Lcom/dubaocheng/toolkit/WindowPolish;->shape(Landroid/content/Context;IFI)Landroid/graphics/drawable/GradientDrawable;

    move-result-object p1

    invoke-virtual {v1, v2, p1}, Landroid/graphics/drawable/StateListDrawable;->addState([ILandroid/graphics/drawable/Drawable;)V

    .line 175
    invoke-virtual {p0}, Landroid/widget/Button;->getPaddingLeft()I

    move-result p1

    invoke-virtual {p0}, Landroid/widget/Button;->getPaddingTop()I

    move-result v2

    invoke-virtual {p0}, Landroid/widget/Button;->getPaddingRight()I

    move-result v3

    invoke-virtual {p0}, Landroid/widget/Button;->getPaddingBottom()I

    move-result v4

    .line 176
    const/high16 v6, 0x40800000    # 4.0f

    invoke-static {p2, v6}, Lcom/dubaocheng/toolkit/WindowPolish;->px(Landroid/content/Context;F)I

    move-result v12

    .line 177
    new-instance v8, Landroid/graphics/drawable/RippleDrawable;

    const v6, 0x26633ca3

    invoke-static {v6}, Landroid/content/res/ColorStateList;->valueOf(I)Landroid/content/res/ColorStateList;

    move-result-object v6

    const/4 v7, -0x1

    invoke-static {p2, v7, v5, v0}, Lcom/dubaocheng/toolkit/WindowPolish;->shape(Landroid/content/Context;IFI)Landroid/graphics/drawable/GradientDrawable;

    move-result-object p2

    invoke-direct {v8, v6, v1, p2}, Landroid/graphics/drawable/RippleDrawable;-><init>(Landroid/content/res/ColorStateList;Landroid/graphics/drawable/Drawable;Landroid/graphics/drawable/Drawable;)V

    .line 178
    new-instance p2, Landroid/graphics/drawable/InsetDrawable;

    move-object v7, p2

    move v9, v12

    move v10, v12

    move v11, v12

    invoke-direct/range {v7 .. v12}, Landroid/graphics/drawable/InsetDrawable;-><init>(Landroid/graphics/drawable/Drawable;IIII)V

    invoke-virtual {p0, p2}, Landroid/widget/Button;->setBackground(Landroid/graphics/drawable/Drawable;)V

    .line 179
    invoke-virtual {p0, p1, v2, v3, v4}, Landroid/widget/Button;->setPadding(IIII)V

    .line 180
    return-void

    .line 166
    :cond_3
    :goto_1
    return-void
.end method

.method private static px(Landroid/content/Context;F)I
    .locals 0

    .line 52
    invoke-virtual {p0}, Landroid/content/Context;->getResources()Landroid/content/res/Resources;

    move-result-object p0

    invoke-virtual {p0}, Landroid/content/res/Resources;->getDisplayMetrics()Landroid/util/DisplayMetrics;

    move-result-object p0

    iget p0, p0, Landroid/util/DisplayMetrics;->density:F

    mul-float/2addr p0, p1

    invoke-static {p0}, Ljava/lang/Math;->round(F)I

    move-result p0

    const/4 p1, 0x1

    invoke-static {p1, p0}, Ljava/lang/Math;->max(II)I

    move-result p0

    return p0
.end method

.method static scroll(Landroid/view/View;)V
    .locals 4

    .line 184
    :try_start_0
    invoke-virtual {p0}, Landroid/view/View;->getContext()Landroid/content/Context;

    move-result-object v0

    .line 185
    new-instance v1, Lcom/dubaocheng/toolkit/WindowPolish$Palette;

    invoke-static {v0}, Lcom/dubaocheng/toolkit/Appearance;->dark(Landroid/content/Context;)Z

    move-result v2

    invoke-direct {v1, v2}, Lcom/dubaocheng/toolkit/WindowPolish$Palette;-><init>(Z)V

    .line 186
    const/4 v2, 0x1

    invoke-virtual {p0, v2}, Landroid/view/View;->setScrollbarFadingEnabled(Z)V

    .line 187
    const/16 v2, 0x1ae

    invoke-virtual {p0, v2}, Landroid/view/View;->setScrollBarDefaultDelayBeforeFade(I)V

    .line 188
    const/16 v2, 0xf0

    invoke-virtual {p0, v2}, Landroid/view/View;->setScrollBarFadeDuration(I)V

    .line 189
    const/high16 v2, 0x40800000    # 4.0f

    invoke-static {v0, v2}, Lcom/dubaocheng/toolkit/WindowPolish;->px(Landroid/content/Context;F)I

    move-result v2

    invoke-virtual {p0, v2}, Landroid/view/View;->setScrollBarSize(I)V

    .line 190
    sget v2, Landroid/os/Build$VERSION;->SDK_INT:I

    const/16 v3, 0x1d

    if-lt v2, v3, :cond_0

    iget v1, v1, Lcom/dubaocheng/toolkit/WindowPolish$Palette;->thumb:I

    invoke-static {p0, v0, v1}, Lcom/dubaocheng/toolkit/WindowPolish$ScrollApi29;->thumb(Landroid/view/View;Landroid/content/Context;I)V
    :try_end_0
    .catch Ljava/lang/RuntimeException; {:try_start_0 .. :try_end_0} :catch_1
    .catch Ljava/lang/LinkageError; {:try_start_0 .. :try_end_0} :catch_0

    goto :goto_0

    .line 191
    :catch_0
    move-exception p0

    goto :goto_0

    :catch_1
    move-exception p0

    :goto_0
    nop

    .line 192
    :cond_0
    return-void
.end method

.method private static shape(Landroid/content/Context;IFI)Landroid/graphics/drawable/GradientDrawable;
    .locals 1

    .line 56
    new-instance v0, Landroid/graphics/drawable/GradientDrawable;

    invoke-direct {v0}, Landroid/graphics/drawable/GradientDrawable;-><init>()V

    .line 57
    invoke-virtual {v0, p1}, Landroid/graphics/drawable/GradientDrawable;->setColor(I)V

    invoke-static {p0, p2}, Lcom/dubaocheng/toolkit/WindowPolish;->px(Landroid/content/Context;F)I

    move-result p1

    int-to-float p1, p1

    invoke-virtual {v0, p1}, Landroid/graphics/drawable/GradientDrawable;->setCornerRadius(F)V

    .line 58
    if-eqz p3, :cond_0

    const/high16 p1, 0x3f800000    # 1.0f

    invoke-static {p0, p1}, Lcom/dubaocheng/toolkit/WindowPolish;->px(Landroid/content/Context;F)I

    move-result p0

    invoke-virtual {v0, p0, p3}, Landroid/graphics/drawable/GradientDrawable;->setStroke(II)V

    .line 59
    :cond_0
    return-object v0
.end method

.method static show(Landroid/app/AlertDialog$Builder;)Landroid/app/AlertDialog;
    .locals 0

    .line 64
    invoke-virtual {p0}, Landroid/app/AlertDialog$Builder;->create()Landroid/app/AlertDialog;

    move-result-object p0

    .line 65
    invoke-virtual {p0}, Landroid/app/AlertDialog;->show()V

    .line 66
    invoke-static {p0}, Lcom/dubaocheng/toolkit/WindowPolish;->style(Landroid/app/AlertDialog;)V

    .line 67
    return-object p0
.end method

.method static show(Landroid/app/AlertDialog;)V
    .locals 0

    .line 71
    invoke-virtual {p0}, Landroid/app/AlertDialog;->show()V

    .line 72
    invoke-static {p0}, Lcom/dubaocheng/toolkit/WindowPolish;->style(Landroid/app/AlertDialog;)V

    .line 73
    return-void
.end method

.method static showMenu(Landroid/widget/PopupWindow;Landroid/view/View;III)V
    .locals 5

    .line 218
    :try_start_0
    invoke-virtual {p1}, Landroid/view/View;->getContext()Landroid/content/Context;

    move-result-object v0

    .line 219
    new-instance v1, Lcom/dubaocheng/toolkit/WindowPolish$Palette;

    invoke-static {v0}, Lcom/dubaocheng/toolkit/Appearance;->dark(Landroid/content/Context;)Z

    move-result v2

    invoke-direct {v1, v2}, Lcom/dubaocheng/toolkit/WindowPolish$Palette;-><init>(Z)V

    .line 220
    iget v2, v1, Lcom/dubaocheng/toolkit/WindowPolish$Palette;->panel:I

    iget v3, v1, Lcom/dubaocheng/toolkit/WindowPolish$Palette;->border:I

    const/high16 v4, 0x41800000    # 16.0f

    invoke-static {v0, v2, v4, v3}, Lcom/dubaocheng/toolkit/WindowPolish;->shape(Landroid/content/Context;IFI)Landroid/graphics/drawable/GradientDrawable;

    move-result-object v2

    invoke-virtual {p0, v2}, Landroid/widget/PopupWindow;->setBackgroundDrawable(Landroid/graphics/drawable/Drawable;)V

    .line 221
    const/high16 v2, 0x41200000    # 10.0f

    invoke-static {v0, v2}, Lcom/dubaocheng/toolkit/WindowPolish;->px(Landroid/content/Context;F)I

    move-result v0

    int-to-float v0, v0

    invoke-virtual {p0, v0}, Landroid/widget/PopupWindow;->setElevation(F)V

    .line 222
    invoke-virtual {p0}, Landroid/widget/PopupWindow;->getContentView()Landroid/view/View;

    move-result-object v0

    if-eqz v0, :cond_0

    invoke-virtual {p0}, Landroid/widget/PopupWindow;->getContentView()Landroid/view/View;

    move-result-object v0

    invoke-static {v0, v1}, Lcom/dubaocheng/toolkit/WindowPolish;->styleRow(Landroid/view/View;Lcom/dubaocheng/toolkit/WindowPolish$Palette;)V
    :try_end_0
    .catch Ljava/lang/RuntimeException; {:try_start_0 .. :try_end_0} :catch_1
    .catch Ljava/lang/LinkageError; {:try_start_0 .. :try_end_0} :catch_0

    goto :goto_0

    .line 223
    :catch_0
    move-exception v0

    goto :goto_0

    :catch_1
    move-exception v0

    :goto_0
    nop

    .line 224
    :cond_0
    invoke-virtual {p0, p1, p2, p3, p4}, Landroid/widget/PopupWindow;->showAsDropDown(Landroid/view/View;III)V

    .line 225
    return-void
.end method

.method static style(Landroid/app/AlertDialog;)V
    .locals 10

    .line 77
    :try_start_0
    invoke-virtual {p0}, Landroid/app/AlertDialog;->getWindow()Landroid/view/Window;

    move-result-object v0

    .line 78
    if-nez v0, :cond_0

    return-void

    .line 79
    :cond_0
    invoke-virtual {p0}, Landroid/app/AlertDialog;->getContext()Landroid/content/Context;

    move-result-object v1

    .line 80
    new-instance v2, Lcom/dubaocheng/toolkit/WindowPolish$Palette;

    invoke-static {v1}, Lcom/dubaocheng/toolkit/Appearance;->dark(Landroid/content/Context;)Z

    move-result v3

    invoke-direct {v2, v3}, Lcom/dubaocheng/toolkit/WindowPolish$Palette;-><init>(Z)V

    .line 81
    const/high16 v3, 0x41400000    # 12.0f

    invoke-static {v1, v3}, Lcom/dubaocheng/toolkit/WindowPolish;->px(Landroid/content/Context;F)I

    move-result v9

    .line 82
    new-instance v3, Landroid/graphics/drawable/InsetDrawable;

    iget v4, v2, Lcom/dubaocheng/toolkit/WindowPolish$Palette;->panel:I

    iget v5, v2, Lcom/dubaocheng/toolkit/WindowPolish$Palette;->border:I

    const/high16 v6, 0x41b00000    # 22.0f

    invoke-static {v1, v4, v6, v5}, Lcom/dubaocheng/toolkit/WindowPolish;->shape(Landroid/content/Context;IFI)Landroid/graphics/drawable/GradientDrawable;

    move-result-object v5

    move-object v4, v3

    move v6, v9

    move v7, v9

    move v8, v9

    invoke-direct/range {v4 .. v9}, Landroid/graphics/drawable/InsetDrawable;-><init>(Landroid/graphics/drawable/Drawable;IIII)V

    invoke-virtual {v0, v3}, Landroid/view/Window;->setBackgroundDrawable(Landroid/graphics/drawable/Drawable;)V

    .line 83
    invoke-virtual {v0}, Landroid/view/Window;->getAttributes()Landroid/view/WindowManager$LayoutParams;

    move-result-object v3

    .line 84
    iget v3, v3, Landroid/view/WindowManager$LayoutParams;->flags:I

    and-int/lit8 v3, v3, 0x2

    if-eqz v3, :cond_1

    .line 85
    const v3, 0x3ec28f5c    # 0.38f

    invoke-virtual {v0, v3}, Landroid/view/Window;->setDimAmount(F)V

    .line 87
    :cond_1
    invoke-virtual {v1}, Landroid/content/Context;->getResources()Landroid/content/res/Resources;

    move-result-object v1

    const-string v3, "alertTitle"

    const-string v4, "id"

    const-string v5, "android"

    invoke-virtual {v1, v3, v4, v5}, Landroid/content/res/Resources;->getIdentifier(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;)I

    move-result v1

    invoke-virtual {v0, v1}, Landroid/view/Window;->findViewById(I)Landroid/view/View;

    move-result-object v1

    .line 88
    instance-of v3, v1, Landroid/widget/TextView;

    const/4 v4, 0x1

    if-eqz v3, :cond_2

    .line 89
    check-cast v1, Landroid/widget/TextView;

    .line 90
    iget v3, v2, Lcom/dubaocheng/toolkit/WindowPolish$Palette;->ink:I

    invoke-virtual {v1, v3}, Landroid/widget/TextView;->setTextColor(I)V

    .line 91
    invoke-virtual {v1}, Landroid/widget/TextView;->getTypeface()Landroid/graphics/Typeface;

    move-result-object v3

    invoke-virtual {v1, v3, v4}, Landroid/widget/TextView;->setTypeface(Landroid/graphics/Typeface;I)V

    .line 93
    :cond_2
    const v1, 0x102000b

    invoke-virtual {v0, v1}, Landroid/view/Window;->findViewById(I)Landroid/view/View;

    move-result-object v1

    .line 94
    instance-of v3, v1, Landroid/widget/TextView;

    if-eqz v3, :cond_3

    check-cast v1, Landroid/widget/TextView;

    iget v3, v2, Lcom/dubaocheng/toolkit/WindowPolish$Palette;->ink:I

    invoke-virtual {v1, v3}, Landroid/widget/TextView;->setTextColor(I)V

    .line 95
    :cond_3
    const/4 v1, -0x1

    invoke-virtual {p0, v1}, Landroid/app/AlertDialog;->getButton(I)Landroid/widget/Button;

    move-result-object v1

    invoke-static {v1, v2, v4}, Lcom/dubaocheng/toolkit/WindowPolish;->button(Landroid/widget/Button;Lcom/dubaocheng/toolkit/WindowPolish$Palette;Z)V

    .line 96
    const/4 v1, -0x2

    invoke-virtual {p0, v1}, Landroid/app/AlertDialog;->getButton(I)Landroid/widget/Button;

    move-result-object v1

    const/4 v3, 0x0

    invoke-static {v1, v2, v3}, Lcom/dubaocheng/toolkit/WindowPolish;->button(Landroid/widget/Button;Lcom/dubaocheng/toolkit/WindowPolish$Palette;Z)V

    .line 97
    const/4 v1, -0x3

    invoke-virtual {p0, v1}, Landroid/app/AlertDialog;->getButton(I)Landroid/widget/Button;

    move-result-object v1

    invoke-static {v1, v2, v3}, Lcom/dubaocheng/toolkit/WindowPolish;->button(Landroid/widget/Button;Lcom/dubaocheng/toolkit/WindowPolish$Palette;Z)V

    .line 99
    invoke-virtual {v0}, Landroid/view/Window;->getDecorView()Landroid/view/View;

    move-result-object v0

    .line 100
    invoke-static {v0}, Lcom/dubaocheng/toolkit/WindowPolish;->tintScrollChildren(Landroid/view/View;)V

    .line 101
    invoke-virtual {p0}, Landroid/app/AlertDialog;->getListView()Landroid/widget/ListView;

    move-result-object p0

    .line 102
    if-eqz p0, :cond_4

    const v0, 0x7e010610

    invoke-virtual {p0, v0}, Landroid/widget/ListView;->getTag(I)Ljava/lang/Object;

    move-result-object v1

    if-nez v1, :cond_4

    .line 103
    sget-object v1, Ljava/lang/Boolean;->TRUE:Ljava/lang/Boolean;

    invoke-virtual {p0, v0, v1}, Landroid/widget/ListView;->setTag(ILjava/lang/Object;)V

    .line 104
    const/4 v0, 0x0

    invoke-virtual {p0, v0}, Landroid/widget/ListView;->setDivider(Landroid/graphics/drawable/Drawable;)V

    .line 105
    invoke-static {p0, v2}, Lcom/dubaocheng/toolkit/WindowPolish;->styleRows(Landroid/widget/ListView;Lcom/dubaocheng/toolkit/WindowPolish$Palette;)V

    .line 106
    new-instance v0, Lcom/dubaocheng/toolkit/WindowPolish$ListRows;

    invoke-direct {v0, p0, v2}, Lcom/dubaocheng/toolkit/WindowPolish$ListRows;-><init>(Landroid/widget/ListView;Lcom/dubaocheng/toolkit/WindowPolish$Palette;)V

    .line 107
    invoke-virtual {p0, v0}, Landroid/widget/ListView;->addOnAttachStateChangeListener(Landroid/view/View$OnAttachStateChangeListener;)V

    .line 108
    invoke-virtual {p0}, Landroid/widget/ListView;->getViewTreeObserver()Landroid/view/ViewTreeObserver;

    move-result-object p0

    invoke-virtual {p0, v0}, Landroid/view/ViewTreeObserver;->addOnGlobalLayoutListener(Landroid/view/ViewTreeObserver$OnGlobalLayoutListener;)V
    :try_end_0
    .catch Ljava/lang/RuntimeException; {:try_start_0 .. :try_end_0} :catch_1
    .catch Ljava/lang/LinkageError; {:try_start_0 .. :try_end_0} :catch_0

    .line 110
    goto :goto_1

    :catch_0
    move-exception p0

    goto :goto_0

    :catch_1
    move-exception p0

    .line 112
    :goto_0
    const-string v0, "TongChatWindow"

    const-string v1, "Optional dialog styling skipped"

    invoke-static {v0, v1, p0}, Landroid/util/Log;->w(Ljava/lang/String;Ljava/lang/String;Ljava/lang/Throwable;)I

    .line 114
    :cond_4
    :goto_1
    return-void
.end method

.method private static styleRow(Landroid/view/View;Lcom/dubaocheng/toolkit/WindowPolish$Palette;)V
    .locals 11

    .line 138
    instance-of v0, p0, Landroid/widget/TextView;

    const/4 v1, 0x0

    if-eqz v0, :cond_0

    const v0, 0x7e010611

    invoke-virtual {p0, v0}, Landroid/view/View;->getTag(I)Ljava/lang/Object;

    move-result-object v2

    if-nez v2, :cond_0

    .line 139
    sget-object v2, Ljava/lang/Boolean;->TRUE:Ljava/lang/Boolean;

    invoke-virtual {p0, v0, v2}, Landroid/view/View;->setTag(ILjava/lang/Object;)V

    .line 140
    move-object v0, p0

    check-cast v0, Landroid/widget/TextView;

    .line 141
    iget v2, p1, Lcom/dubaocheng/toolkit/WindowPolish$Palette;->ink:I

    invoke-virtual {v0, v2}, Landroid/widget/TextView;->setTextColor(I)V

    .line 142
    instance-of v0, p0, Landroid/widget/CheckedTextView;

    if-eqz v0, :cond_3

    .line 143
    invoke-virtual {p0}, Landroid/view/View;->getContext()Landroid/content/Context;

    move-result-object v0

    .line 144
    check-cast p0, Landroid/widget/CheckedTextView;

    .line 145
    nop

    .line 146
    new-instance v2, Landroid/content/res/ColorStateList;

    sget-object v3, Lcom/dubaocheng/toolkit/WindowPolish;->CHECKED:[I

    sget-object v4, Lcom/dubaocheng/toolkit/WindowPolish;->ACTIVATED:[I

    sget-object v5, Lcom/dubaocheng/toolkit/WindowPolish;->ANY:[I

    filled-new-array {v3, v4, v5}, [[I

    move-result-object v3

    .line 147
    iget v4, p1, Lcom/dubaocheng/toolkit/WindowPolish$Palette;->accent:I

    iget v5, p1, Lcom/dubaocheng/toolkit/WindowPolish$Palette;->accent:I

    iget v6, p1, Lcom/dubaocheng/toolkit/WindowPolish$Palette;->muted:I

    filled-new-array {v4, v5, v6}, [I

    move-result-object v4

    invoke-direct {v2, v3, v4}, Landroid/content/res/ColorStateList;-><init>([[I[I)V

    .line 146
    invoke-virtual {p0, v2}, Landroid/widget/CheckedTextView;->setCheckMarkTintList(Landroid/content/res/ColorStateList;)V

    .line 148
    new-instance v6, Landroid/graphics/drawable/StateListDrawable;

    invoke-direct {v6}, Landroid/graphics/drawable/StateListDrawable;-><init>()V

    .line 149
    sget-object v2, Lcom/dubaocheng/toolkit/WindowPolish;->CHECKED:[I

    iget v3, p1, Lcom/dubaocheng/toolkit/WindowPolish$Palette;->wash:I

    const/high16 v4, 0x41400000    # 12.0f

    invoke-static {v0, v3, v4, v1}, Lcom/dubaocheng/toolkit/WindowPolish;->shape(Landroid/content/Context;IFI)Landroid/graphics/drawable/GradientDrawable;

    move-result-object v3

    invoke-virtual {v6, v2, v3}, Landroid/graphics/drawable/StateListDrawable;->addState([ILandroid/graphics/drawable/Drawable;)V

    .line 150
    sget-object v2, Lcom/dubaocheng/toolkit/WindowPolish;->ACTIVATED:[I

    iget p1, p1, Lcom/dubaocheng/toolkit/WindowPolish$Palette;->wash:I

    invoke-static {v0, p1, v4, v1}, Lcom/dubaocheng/toolkit/WindowPolish;->shape(Landroid/content/Context;IFI)Landroid/graphics/drawable/GradientDrawable;

    move-result-object p1

    invoke-virtual {v6, v2, p1}, Landroid/graphics/drawable/StateListDrawable;->addState([ILandroid/graphics/drawable/Drawable;)V

    .line 151
    sget-object p1, Lcom/dubaocheng/toolkit/WindowPolish;->ANY:[I

    invoke-static {v0, v1, v4, v1}, Lcom/dubaocheng/toolkit/WindowPolish;->shape(Landroid/content/Context;IFI)Landroid/graphics/drawable/GradientDrawable;

    move-result-object v1

    invoke-virtual {v6, p1, v1}, Landroid/graphics/drawable/StateListDrawable;->addState([ILandroid/graphics/drawable/Drawable;)V

    .line 152
    invoke-static {v0, v4}, Lcom/dubaocheng/toolkit/WindowPolish;->px(Landroid/content/Context;F)I

    move-result v9

    const/high16 p1, 0x40400000    # 3.0f

    invoke-static {v0, p1}, Lcom/dubaocheng/toolkit/WindowPolish;->px(Landroid/content/Context;F)I

    move-result v10

    .line 154
    invoke-virtual {p0}, Landroid/widget/CheckedTextView;->getPaddingStart()I

    move-result p1

    invoke-virtual {p0}, Landroid/widget/CheckedTextView;->getPaddingTop()I

    move-result v0

    .line 155
    invoke-virtual {p0}, Landroid/widget/CheckedTextView;->getPaddingEnd()I

    move-result v1

    invoke-virtual {p0}, Landroid/widget/CheckedTextView;->getPaddingBottom()I

    move-result v2

    .line 156
    new-instance v3, Landroid/graphics/drawable/InsetDrawable;

    move-object v5, v3

    move v7, v9

    move v8, v10

    invoke-direct/range {v5 .. v10}, Landroid/graphics/drawable/InsetDrawable;-><init>(Landroid/graphics/drawable/Drawable;IIII)V

    invoke-virtual {p0, v3}, Landroid/widget/CheckedTextView;->setBackground(Landroid/graphics/drawable/Drawable;)V

    .line 157
    invoke-virtual {p0, p1, v0, v1, v2}, Landroid/widget/CheckedTextView;->setPaddingRelative(IIII)V

    goto :goto_1

    .line 159
    :cond_0
    instance-of v0, p0, Landroid/view/ViewGroup;

    if-eqz v0, :cond_2

    .line 160
    check-cast p0, Landroid/view/ViewGroup;

    .line 161
    nop

    :goto_0
    invoke-virtual {p0}, Landroid/view/ViewGroup;->getChildCount()I

    move-result v0

    if-lt v1, v0, :cond_1

    goto :goto_2

    :cond_1
    invoke-virtual {p0, v1}, Landroid/view/ViewGroup;->getChildAt(I)Landroid/view/View;

    move-result-object v0

    invoke-static {v0, p1}, Lcom/dubaocheng/toolkit/WindowPolish;->styleRow(Landroid/view/View;Lcom/dubaocheng/toolkit/WindowPolish$Palette;)V

    add-int/lit8 v1, v1, 0x1

    goto :goto_0

    .line 159
    :cond_2
    :goto_1
    nop

    .line 163
    :cond_3
    :goto_2
    return-void
.end method

.method private static styleRows(Landroid/widget/ListView;Lcom/dubaocheng/toolkit/WindowPolish$Palette;)V
    .locals 2

    .line 133
    const/4 v0, 0x0

    :goto_0
    :try_start_0
    invoke-virtual {p0}, Landroid/widget/ListView;->getChildCount()I

    move-result v1

    if-lt v0, v1, :cond_0

    .line 134
    goto :goto_1

    .line 133
    :cond_0
    invoke-virtual {p0, v0}, Landroid/widget/ListView;->getChildAt(I)Landroid/view/View;

    move-result-object v1

    invoke-static {v1, p1}, Lcom/dubaocheng/toolkit/WindowPolish;->styleRow(Landroid/view/View;Lcom/dubaocheng/toolkit/WindowPolish$Palette;)V
    :try_end_0
    .catch Ljava/lang/RuntimeException; {:try_start_0 .. :try_end_0} :catch_1
    .catch Ljava/lang/LinkageError; {:try_start_0 .. :try_end_0} :catch_0

    add-int/lit8 v0, v0, 0x1

    goto :goto_0

    .line 134
    :catch_0
    move-exception p0

    goto :goto_1

    :catch_1
    move-exception p0

    .line 135
    :goto_1
    return-void
.end method

.method private static tintScrollChildren(Landroid/view/View;)V
    .locals 2

    .line 208
    instance-of v0, p0, Landroid/widget/ScrollView;

    if-nez v0, :cond_0

    instance-of v0, p0, Landroid/widget/HorizontalScrollView;

    if-nez v0, :cond_0

    instance-of v0, p0, Landroid/widget/ListView;

    if-eqz v0, :cond_1

    .line 209
    :cond_0
    invoke-static {p0}, Lcom/dubaocheng/toolkit/WindowPolish;->scroll(Landroid/view/View;)V

    .line 210
    :cond_1
    instance-of v0, p0, Landroid/view/ViewGroup;

    if-eqz v0, :cond_3

    .line 211
    check-cast p0, Landroid/view/ViewGroup;

    .line 212
    const/4 v0, 0x0

    :goto_0
    invoke-virtual {p0}, Landroid/view/ViewGroup;->getChildCount()I

    move-result v1

    if-lt v0, v1, :cond_2

    goto :goto_1

    :cond_2
    invoke-virtual {p0, v0}, Landroid/view/ViewGroup;->getChildAt(I)Landroid/view/View;

    move-result-object v1

    invoke-static {v1}, Lcom/dubaocheng/toolkit/WindowPolish;->tintScrollChildren(Landroid/view/View;)V

    add-int/lit8 v0, v0, 0x1

    goto :goto_0

    .line 214
    :cond_3
    :goto_1
    return-void
.end method

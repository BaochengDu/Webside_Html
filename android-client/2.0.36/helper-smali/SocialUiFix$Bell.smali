.class final Lcom/dubaocheng/toolkit/SocialUiFix$Bell;
.super Landroid/graphics/drawable/Drawable;
.source "SocialUiFix.java"


# annotations
.annotation system Ldalvik/annotation/EnclosingClass;
    value = Lcom/dubaocheng/toolkit/SocialUiFix;
.end annotation

.annotation system Ldalvik/annotation/InnerClass;
    accessFlags = 0x1a
    name = "Bell"
.end annotation


# instance fields
.field private final color:I

.field private final ink:Landroid/graphics/Paint;

.field private final unread:Z


# direct methods
.method constructor <init>(IZ)V
    .locals 2

    .line 107
    invoke-direct {p0}, Landroid/graphics/drawable/Drawable;-><init>()V

    .line 104
    new-instance v0, Landroid/graphics/Paint;

    const/4 v1, 0x1

    invoke-direct {v0, v1}, Landroid/graphics/Paint;-><init>(I)V

    iput-object v0, p0, Lcom/dubaocheng/toolkit/SocialUiFix$Bell;->ink:Landroid/graphics/Paint;

    .line 107
    iput p1, p0, Lcom/dubaocheng/toolkit/SocialUiFix$Bell;->color:I

    iput-boolean p2, p0, Lcom/dubaocheng/toolkit/SocialUiFix$Bell;->unread:Z

    return-void
.end method


# virtual methods
.method public draw(Landroid/graphics/Canvas;)V
    .locals 11

    .line 109
    invoke-virtual {p1}, Landroid/graphics/Canvas;->save()I

    move-result v9

    .line 110
    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/SocialUiFix$Bell;->getBounds()Landroid/graphics/Rect;

    move-result-object v0

    .line 111
    iget v1, v0, Landroid/graphics/Rect;->left:I

    int-to-float v1, v1

    iget v2, v0, Landroid/graphics/Rect;->top:I

    int-to-float v2, v2

    invoke-virtual {p1, v1, v2}, Landroid/graphics/Canvas;->translate(FF)V

    .line 112
    invoke-virtual {v0}, Landroid/graphics/Rect;->width()I

    move-result v1

    int-to-float v1, v1

    const/high16 v2, 0x41c00000    # 24.0f

    div-float/2addr v1, v2

    invoke-virtual {v0}, Landroid/graphics/Rect;->height()I

    move-result v0

    int-to-float v0, v0

    div-float/2addr v0, v2

    invoke-virtual {p1, v1, v0}, Landroid/graphics/Canvas;->scale(FF)V

    .line 113
    iget-object v0, p0, Lcom/dubaocheng/toolkit/SocialUiFix$Bell;->ink:Landroid/graphics/Paint;

    iget v1, p0, Lcom/dubaocheng/toolkit/SocialUiFix$Bell;->color:I

    invoke-virtual {v0, v1}, Landroid/graphics/Paint;->setColor(I)V

    .line 114
    iget-object v0, p0, Lcom/dubaocheng/toolkit/SocialUiFix$Bell;->ink:Landroid/graphics/Paint;

    sget-object v1, Landroid/graphics/Paint$Style;->STROKE:Landroid/graphics/Paint$Style;

    invoke-virtual {v0, v1}, Landroid/graphics/Paint;->setStyle(Landroid/graphics/Paint$Style;)V

    .line 115
    iget-object v0, p0, Lcom/dubaocheng/toolkit/SocialUiFix$Bell;->ink:Landroid/graphics/Paint;

    const v1, 0x3fc66666    # 1.55f

    invoke-virtual {v0, v1}, Landroid/graphics/Paint;->setStrokeWidth(F)V

    .line 116
    iget-object v0, p0, Lcom/dubaocheng/toolkit/SocialUiFix$Bell;->ink:Landroid/graphics/Paint;

    sget-object v1, Landroid/graphics/Paint$Cap;->ROUND:Landroid/graphics/Paint$Cap;

    invoke-virtual {v0, v1}, Landroid/graphics/Paint;->setStrokeCap(Landroid/graphics/Paint$Cap;)V

    .line 117
    iget-object v0, p0, Lcom/dubaocheng/toolkit/SocialUiFix$Bell;->ink:Landroid/graphics/Paint;

    sget-object v1, Landroid/graphics/Paint$Join;->ROUND:Landroid/graphics/Paint$Join;

    invoke-virtual {v0, v1}, Landroid/graphics/Paint;->setStrokeJoin(Landroid/graphics/Paint$Join;)V

    .line 118
    new-instance v0, Landroid/graphics/Path;

    invoke-direct {v0}, Landroid/graphics/Path;-><init>()V

    .line 119
    const/high16 v1, 0x41400000    # 12.0f

    const/high16 v10, 0x40800000    # 4.0f

    invoke-virtual {v0, v1, v10}, Landroid/graphics/Path;->moveTo(FF)V

    const/high16 v7, 0x40e00000    # 7.0f

    const/high16 v8, 0x41200000    # 10.0f

    const v3, 0x4109999a    # 8.6f

    const/high16 v4, 0x40800000    # 4.0f

    const/high16 v5, 0x40e00000    # 7.0f

    const/high16 v6, 0x40d00000    # 6.5f

    move-object v2, v0

    invoke-virtual/range {v2 .. v8}, Landroid/graphics/Path;->cubicTo(FFFFFF)V

    .line 120
    const/high16 v7, 0x40a00000    # 5.0f

    const v8, 0x4181999a    # 16.2f

    const/high16 v3, 0x40e00000    # 7.0f

    const/high16 v4, 0x41500000    # 13.0f

    const v5, 0x40cccccd    # 6.4f

    const/high16 v6, 0x41680000    # 14.5f

    invoke-virtual/range {v2 .. v8}, Landroid/graphics/Path;->cubicTo(FFFFFF)V

    .line 121
    const/high16 v1, 0x41980000    # 19.0f

    const v2, 0x4181999a    # 16.2f

    invoke-virtual {v0, v1, v2}, Landroid/graphics/Path;->lineTo(FF)V

    .line 122
    const/high16 v7, 0x41880000    # 17.0f

    const/high16 v8, 0x41200000    # 10.0f

    const v3, 0x418ccccd    # 17.6f

    const/high16 v4, 0x41680000    # 14.5f

    const/high16 v5, 0x41880000    # 17.0f

    const/high16 v6, 0x41500000    # 13.0f

    move-object v2, v0

    invoke-virtual/range {v2 .. v8}, Landroid/graphics/Path;->cubicTo(FFFFFF)V

    .line 123
    const/high16 v7, 0x41400000    # 12.0f

    const/high16 v8, 0x40800000    # 4.0f

    const/high16 v3, 0x41880000    # 17.0f

    const/high16 v4, 0x40d00000    # 6.5f

    const v5, 0x41766666    # 15.4f

    const/high16 v6, 0x40800000    # 4.0f

    invoke-virtual/range {v2 .. v8}, Landroid/graphics/Path;->cubicTo(FFFFFF)V

    .line 124
    invoke-virtual {v0}, Landroid/graphics/Path;->close()V

    .line 125
    iget-object v1, p0, Lcom/dubaocheng/toolkit/SocialUiFix$Bell;->ink:Landroid/graphics/Paint;

    invoke-virtual {p1, v0, v1}, Landroid/graphics/Canvas;->drawPath(Landroid/graphics/Path;Landroid/graphics/Paint;)V

    .line 126
    const/high16 v4, 0x40800000    # 4.0f

    iget-object v5, p0, Lcom/dubaocheng/toolkit/SocialUiFix$Bell;->ink:Landroid/graphics/Paint;

    const/high16 v1, 0x41400000    # 12.0f

    const/high16 v2, 0x40200000    # 2.5f

    const/high16 v3, 0x41400000    # 12.0f

    move-object v0, p1

    invoke-virtual/range {v0 .. v5}, Landroid/graphics/Canvas;->drawLine(FFFFLandroid/graphics/Paint;)V

    .line 127
    const/4 v7, 0x0

    iget-object v8, p0, Lcom/dubaocheng/toolkit/SocialUiFix$Bell;->ink:Landroid/graphics/Paint;

    const/high16 v1, 0x41200000    # 10.0f

    const/high16 v2, 0x41800000    # 16.0f

    const/high16 v3, 0x41600000    # 14.0f

    const/high16 v4, 0x41a00000    # 20.0f

    const/high16 v5, 0x41200000    # 10.0f

    const/high16 v6, 0x43200000    # 160.0f

    invoke-virtual/range {v0 .. v8}, Landroid/graphics/Canvas;->drawArc(FFFFFFZLandroid/graphics/Paint;)V

    .line 128
    iget-boolean v0, p0, Lcom/dubaocheng/toolkit/SocialUiFix$Bell;->unread:Z

    if-eqz v0, :cond_0

    .line 129
    iget-object v0, p0, Lcom/dubaocheng/toolkit/SocialUiFix$Bell;->ink:Landroid/graphics/Paint;

    sget-object v1, Landroid/graphics/Paint$Style;->FILL:Landroid/graphics/Paint$Style;

    invoke-virtual {v0, v1}, Landroid/graphics/Paint;->setStyle(Landroid/graphics/Paint$Style;)V

    iget-object v0, p0, Lcom/dubaocheng/toolkit/SocialUiFix$Bell;->ink:Landroid/graphics/Paint;

    const v1, -0x27cfb0

    invoke-virtual {v0, v1}, Landroid/graphics/Paint;->setColor(I)V

    .line 130
    const/high16 v0, 0x40400000    # 3.0f

    iget-object v1, p0, Lcom/dubaocheng/toolkit/SocialUiFix$Bell;->ink:Landroid/graphics/Paint;

    const/high16 v2, 0x41a00000    # 20.0f

    invoke-virtual {p1, v2, v10, v0, v1}, Landroid/graphics/Canvas;->drawCircle(FFFLandroid/graphics/Paint;)V

    .line 132
    :cond_0
    invoke-virtual {p1, v9}, Landroid/graphics/Canvas;->restoreToCount(I)V

    .line 133
    return-void
.end method

.method public getOpacity()I
    .locals 1

    .line 136
    const/4 v0, -0x3

    return v0
.end method

.method public setAlpha(I)V
    .locals 1

    .line 134
    iget-object v0, p0, Lcom/dubaocheng/toolkit/SocialUiFix$Bell;->ink:Landroid/graphics/Paint;

    invoke-virtual {v0, p1}, Landroid/graphics/Paint;->setAlpha(I)V

    return-void
.end method

.method public setColorFilter(Landroid/graphics/ColorFilter;)V
    .locals 1

    .line 135
    iget-object v0, p0, Lcom/dubaocheng/toolkit/SocialUiFix$Bell;->ink:Landroid/graphics/Paint;

    invoke-virtual {v0, p1}, Landroid/graphics/Paint;->setColorFilter(Landroid/graphics/ColorFilter;)Landroid/graphics/ColorFilter;

    return-void
.end method

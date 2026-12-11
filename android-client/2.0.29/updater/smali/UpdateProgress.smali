.class final Lcom/dubaocheng/toolkit/UpdateProgress;
.super Ljava/lang/Object;
.source "UpdateProgress.java"


# direct methods
.method private constructor <init>()V
    .locals 0

    .line 4
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    return-void
.end method

.method static bytes(JJ)J
    .locals 2

    .line 6
    const-wide/16 v0, 0x0

    invoke-static {p0, p1, p2, p3}, Ljava/lang/Math;->min(JJ)J

    move-result-wide p0

    invoke-static {v0, v1, p0, p1}, Ljava/lang/Math;->max(JJ)J

    move-result-wide p0

    return-wide p0
.end method

.method static pauseMessage(I)Ljava/lang/String;
    .locals 0

    .line 13
    packed-switch p0, :pswitch_data_0

    .line 17
    const-string p0, "\u4e0b\u8f7d\u6682\u65f6\u6682\u505c\uff0c\u7b49\u5f85\u7cfb\u7edf\u6062\u590d"

    return-object p0

    .line 16
    :pswitch_0
    const-string p0, "\u7b49\u5f85 Wi-Fi"

    return-object p0

    .line 15
    :pswitch_1
    const-string p0, "\u7b49\u5f85\u7f51\u7edc\u8fde\u63a5"

    return-object p0

    .line 14
    :pswitch_2
    const-string p0, "\u7f51\u7edc\u4e0d\u7a33\u5b9a\uff0c\u7cfb\u7edf\u5c06\u91cd\u8bd5"

    return-object p0

    nop

    :pswitch_data_0
    .packed-switch 0x1
        :pswitch_2
        :pswitch_1
        :pswitch_0
    .end packed-switch
.end method

.method static percent(JJ)I
    .locals 2

    .line 9
    const-wide/16 v0, 0x0

    cmp-long v0, p2, v0

    if-gtz v0, :cond_0

    const/4 p0, 0x0

    return p0

    .line 10
    :cond_0
    invoke-static {p0, p1, p2, p3}, Lcom/dubaocheng/toolkit/UpdateProgress;->bytes(JJ)J

    move-result-wide p0

    long-to-double p0, p0

    const-wide/high16 v0, 0x4059000000000000L    # 100.0

    mul-double/2addr p0, v0

    long-to-double p2, p2

    div-double/2addr p0, p2

    invoke-static {p0, p1}, Ljava/lang/Math;->floor(D)D

    move-result-wide p0

    invoke-static {v0, v1, p0, p1}, Ljava/lang/Math;->min(DD)D

    move-result-wide p0

    double-to-int p0, p0

    return p0
.end method

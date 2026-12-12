.class final Lcom/dubaocheng/toolkit/WindowPolish$Palette;
.super Ljava/lang/Object;
.source "WindowPolish.java"


# annotations
.annotation system Ldalvik/annotation/EnclosingClass;
    value = Lcom/dubaocheng/toolkit/WindowPolish;
.end annotation

.annotation system Ldalvik/annotation/InnerClass;
    accessFlags = 0x1a
    name = "Palette"
.end annotation


# instance fields
.field final accent:I

.field final border:I

.field final ink:I

.field final muted:I

.field final panel:I

.field final pill:I

.field final pillInk:I

.field final thumb:I

.field final wash:I


# direct methods
.method constructor <init>(Z)V
    .locals 1

    .line 38
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    .line 39
    if-eqz p1, :cond_0

    const v0, -0xd8dec9

    goto :goto_0

    :cond_0
    const v0, -0x30501

    :goto_0
    iput v0, p0, Lcom/dubaocheng/toolkit/WindowPolish$Palette;->panel:I

    .line 40
    if-eqz p1, :cond_1

    const v0, -0x81001

    goto :goto_1

    :cond_1
    const v0, -0xdce4ca

    :goto_1
    iput v0, p0, Lcom/dubaocheng/toolkit/WindowPolish$Palette;->ink:I

    .line 41
    if-eqz p1, :cond_2

    const v0, -0x3a472c

    goto :goto_2

    :cond_2
    const v0, -0x9ca98f

    :goto_2
    iput v0, p0, Lcom/dubaocheng/toolkit/WindowPolish$Palette;->muted:I

    .line 42
    if-eqz p1, :cond_3

    const v0, -0xafbe9a

    goto :goto_3

    :cond_3
    const v0, -0x202e11

    :goto_3
    iput v0, p0, Lcom/dubaocheng/toolkit/WindowPolish$Palette;->border:I

    .line 43
    if-eqz p1, :cond_4

    const v0, -0x274101

    goto :goto_4

    :cond_4
    const v0, -0x9cc35d

    :goto_4
    iput v0, p0, Lcom/dubaocheng/toolkit/WindowPolish$Palette;->accent:I

    .line 44
    if-eqz p1, :cond_5

    const v0, -0xbfcfab

    goto :goto_5

    :cond_5
    const v0, -0xf1704

    :goto_5
    iput v0, p0, Lcom/dubaocheng/toolkit/WindowPolish$Palette;->wash:I

    .line 45
    if-eqz p1, :cond_6

    const/16 v0, -0x1a74

    goto :goto_6

    :cond_6
    const/16 v0, -0x196f

    :goto_6
    iput v0, p0, Lcom/dubaocheng/toolkit/WindowPolish$Palette;->pill:I

    .line 46
    const v0, -0xcad8ba

    iput v0, p0, Lcom/dubaocheng/toolkit/WindowPolish$Palette;->pillInk:I

    .line 47
    if-eqz p1, :cond_7

    const p1, -0x71406116

    goto :goto_7

    :cond_7
    const p1, -0x7d85a45b    # -1.83934E-37f

    :goto_7
    iput p1, p0, Lcom/dubaocheng/toolkit/WindowPolish$Palette;->thumb:I

    .line 48
    return-void
.end method

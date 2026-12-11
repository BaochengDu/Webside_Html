.class final Lcom/dubaocheng/toolkit/VoicePolicy;
.super Ljava/lang/Object;
.source "VoicePolicy.java"


# static fields
.field private static final ASK:Ljava/util/regex/Pattern;

.field private static final NO:Ljava/util/regex/Pattern;


# direct methods
.method static constructor <clinit>()V
    .locals 1

    .line 7
    const-string v0, "(?is)(\u60f3\u542c|\u60f3\u807d|\u542c\u542c|\u807d\u807d|\u542c\u4e00\u4e0b|\u807d\u4e00\u4e0b|\u53d1(?:\u7ed9\u6211)?|\u767c(?:\u7d66\u6211)?|\u56de|\u6765|\u4f86|\u7528|\u53ef\u4ee5|\u80fd\u4e0d\u80fd|\u80fd\u5426|\u53ef\u4e0d\u53ef\u4ee5|\u8bf4|\u8aaa|\u8bfb|\u8b80).{0,7}(\u8bed\u97f3|\u8a9e\u97f3|\u58f0\u97f3|\u8072\u97f3|\u51fa\u58f0|\u51fa\u8072)|(?:voice|audio).{0,12}(?:reply|please|note)|(?:send|reply|speak).{0,14}(?:voice|audio)|^(?:\u8bed\u97f3|\u8a9e\u97f3|voice)[!\uff01?\uff1f ]*$"

    invoke-static {v0}, Ljava/util/regex/Pattern;->compile(Ljava/lang/String;)Ljava/util/regex/Pattern;

    move-result-object v0

    sput-object v0, Lcom/dubaocheng/toolkit/VoicePolicy;->ASK:Ljava/util/regex/Pattern;

    .line 8
    const-string v0, "(?is)(\u522b|\u5225|\u4e0d\u8981|\u4e0d\u7528|\u4e0d\u60f3|\u65e0\u9700|\u7121\u9700|\u4e0d\u5fc5).{0,8}(\u8bed\u97f3|\u8a9e\u97f3|\u58f0\u97f3|\u8072\u97f3)|(?:no|not|don\'t).{0,10}(?:voice|audio)"

    invoke-static {v0}, Ljava/util/regex/Pattern;->compile(Ljava/lang/String;)Ljava/util/regex/Pattern;

    move-result-object v0

    sput-object v0, Lcom/dubaocheng/toolkit/VoicePolicy;->NO:Ljava/util/regex/Pattern;

    return-void
.end method

.method private constructor <init>()V
    .locals 0

    .line 9
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    return-void
.end method

.method static kind(ILjava/lang/String;)Ljava/lang/String;
    .locals 1

    .line 11
    sget-object v0, Lcom/dubaocheng/toolkit/VoicePolicy;->NO:Ljava/util/regex/Pattern;

    invoke-virtual {v0, p1}, Ljava/util/regex/Pattern;->matcher(Ljava/lang/CharSequence;)Ljava/util/regex/Matcher;

    move-result-object v0

    invoke-virtual {v0}, Ljava/util/regex/Matcher;->find()Z

    move-result v0

    if-nez v0, :cond_0

    sget-object v0, Lcom/dubaocheng/toolkit/VoicePolicy;->ASK:Ljava/util/regex/Pattern;

    invoke-virtual {p1}, Ljava/lang/String;->trim()Ljava/lang/String;

    move-result-object p1

    invoke-virtual {v0, p1}, Ljava/util/regex/Pattern;->matcher(Ljava/lang/CharSequence;)Ljava/util/regex/Matcher;

    move-result-object p1

    invoke-virtual {p1}, Ljava/util/regex/Matcher;->find()Z

    move-result p1

    if-eqz p1, :cond_0

    const-string p0, "requested"

    return-object p0

    .line 12
    :cond_0
    const/16 p1, 0x1e

    if-ne p0, p1, :cond_1

    const-string p0, "egg"

    goto :goto_0

    :cond_1
    const-string p0, ""

    :goto_0
    return-object p0
.end method

.method static nextCount(I)I
    .locals 2

    .line 14
    const/4 v0, 0x1

    if-ltz p0, :cond_0

    const/16 v1, 0x1e

    if-ge p0, v1, :cond_0

    add-int/2addr v0, p0

    :cond_0
    return v0
.end method

.method static split(Ljava/lang/String;)[Ljava/lang/String;
    .locals 10

    .line 16
    invoke-virtual {p0}, Ljava/lang/String;->isEmpty()Z

    move-result v0

    if-nez v0, :cond_f

    const/16 v0, 0x60

    invoke-virtual {p0, v0}, Ljava/lang/String;->indexOf(I)I

    move-result v0

    const/4 v1, -0x1

    if-eq v0, v1, :cond_0

    goto/16 :goto_6

    .line 17
    :cond_0
    new-instance v0, Ljava/util/ArrayList;

    invoke-direct {v0}, Ljava/util/ArrayList;-><init>()V

    .line 18
    nop

    .line 19
    nop

    .line 20
    const/4 v1, 0x0

    move v2, v1

    move v3, v2

    move v4, v3

    :goto_0
    invoke-virtual {p0}, Ljava/lang/String;->length()I

    move-result v5

    if-ge v2, v5, :cond_e

    invoke-virtual {v0}, Ljava/util/ArrayList;->size()I

    move-result v5

    const/4 v6, 0x2

    if-lt v5, v6, :cond_1

    goto/16 :goto_5

    .line 21
    :cond_1
    invoke-virtual {p0, v2}, Ljava/lang/String;->charAt(I)C

    move-result v5

    .line 22
    const/16 v6, 0x28

    if-eq v5, v6, :cond_2

    const v6, 0xff08

    if-eq v5, v6, :cond_2

    const/16 v6, 0x5b

    if-eq v5, v6, :cond_2

    const/16 v6, 0x3010

    if-eq v5, v6, :cond_2

    const/16 v6, 0x201c

    if-eq v5, v6, :cond_2

    const/16 v6, 0x300c

    if-ne v5, v6, :cond_3

    :cond_2
    add-int/lit8 v4, v4, 0x1

    .line 23
    :cond_3
    const/16 v6, 0x29

    if-eq v5, v6, :cond_4

    const v6, 0xff09

    if-eq v5, v6, :cond_4

    const/16 v6, 0x5d

    if-eq v5, v6, :cond_4

    const/16 v6, 0x3011

    if-eq v5, v6, :cond_4

    const/16 v6, 0x201d

    if-eq v5, v6, :cond_4

    const/16 v6, 0x300d

    if-ne v5, v6, :cond_5

    :cond_4
    if-lez v4, :cond_5

    add-int/lit8 v4, v4, -0x1

    .line 24
    :cond_5
    const/4 v6, 0x1

    if-eqz v4, :cond_6

    goto :goto_4

    .line 25
    :cond_6
    const-string v7, "\u3002\uff01\uff1f!?"

    invoke-virtual {v7, v5}, Ljava/lang/String;->indexOf(I)I

    move-result v8

    if-gez v8, :cond_8

    const/16 v8, 0x2e

    if-ne v5, v8, :cond_7

    add-int/lit8 v5, v2, 0x1

    invoke-virtual {p0}, Ljava/lang/String;->length()I

    move-result v8

    if-ge v5, v8, :cond_7

    invoke-virtual {p0, v5}, Ljava/lang/String;->charAt(I)C

    move-result v5

    invoke-static {v5}, Ljava/lang/Character;->isWhitespace(C)Z

    move-result v5

    if-nez v5, :cond_8

    :cond_7
    move v5, v1

    goto :goto_1

    :cond_8
    move v5, v6

    .line 26
    :goto_1
    if-nez v5, :cond_9

    goto :goto_4

    .line 27
    :cond_9
    :goto_2
    add-int/lit8 v5, v2, 0x1

    invoke-virtual {p0}, Ljava/lang/String;->length()I

    move-result v8

    if-ge v5, v8, :cond_b

    invoke-virtual {p0, v5}, Ljava/lang/String;->charAt(I)C

    move-result v8

    invoke-virtual {v7, v8}, Ljava/lang/String;->indexOf(I)I

    move-result v8

    if-gez v8, :cond_a

    goto :goto_3

    :cond_a
    move v2, v5

    goto :goto_2

    .line 28
    :cond_b
    :goto_3
    invoke-virtual {p0, v3, v5}, Ljava/lang/String;->substring(II)Ljava/lang/String;

    move-result-object v7

    invoke-virtual {v7}, Ljava/lang/String;->trim()Ljava/lang/String;

    move-result-object v7

    .line 29
    invoke-virtual {p0, v5}, Ljava/lang/String;->substring(I)Ljava/lang/String;

    move-result-object v8

    invoke-virtual {v8}, Ljava/lang/String;->trim()Ljava/lang/String;

    move-result-object v8

    .line 30
    invoke-virtual {v7}, Ljava/lang/String;->isEmpty()Z

    move-result v9

    if-nez v9, :cond_d

    invoke-virtual {v8}, Ljava/lang/String;->isEmpty()Z

    move-result v8

    if-eqz v8, :cond_c

    goto :goto_4

    .line 31
    :cond_c
    invoke-virtual {v0, v7}, Ljava/util/ArrayList;->add(Ljava/lang/Object;)Z

    .line 32
    move v3, v5

    .line 20
    :cond_d
    :goto_4
    add-int/2addr v2, v6

    goto/16 :goto_0

    .line 34
    :cond_e
    :goto_5
    invoke-virtual {p0, v3}, Ljava/lang/String;->substring(I)Ljava/lang/String;

    move-result-object p0

    invoke-virtual {p0}, Ljava/lang/String;->trim()Ljava/lang/String;

    move-result-object p0

    invoke-virtual {v0, p0}, Ljava/util/ArrayList;->add(Ljava/lang/Object;)Z

    .line 35
    invoke-virtual {v0}, Ljava/util/ArrayList;->size()I

    move-result p0

    new-array p0, p0, [Ljava/lang/String;

    invoke-virtual {v0, p0}, Ljava/util/ArrayList;->toArray([Ljava/lang/Object;)[Ljava/lang/Object;

    move-result-object p0

    check-cast p0, [Ljava/lang/String;

    return-object p0

    .line 16
    :cond_f
    :goto_6
    filled-new-array {p0}, [Ljava/lang/String;

    move-result-object p0

    return-object p0
.end method

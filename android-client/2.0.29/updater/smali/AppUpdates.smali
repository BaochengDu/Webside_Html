.class final Lcom/dubaocheng/toolkit/AppUpdates;
.super Ljava/lang/Object;
.source "AppUpdates.java"


# static fields
.field private static final PACKAGE:Ljava/lang/String; = "com.dubaocheng.toolkit"


# instance fields
.field private final activity:Lcom/dubaocheng/toolkit/MainActivity;

.field private bar:Landroid/widget/ProgressBar;

.field private busy:Z

.field private volatile cancel:Z

.field private checking:Z

.field private dialog:Landroid/app/AlertDialog;

.field private foreground:Z

.field private lastCheck:J

.field private lastOffered:J

.field private lastPercent:I

.field private manual:Z

.field private offered:Lcom/dubaocheng/toolkit/UpdateAsset;

.field private openedInstaller:Z

.field private permissionRequested:Z

.field private ready:Ljava/io/File;


# direct methods
.method public static synthetic $r8$lambda$ExtemCFcyUvXD3VZ_HEdbpY3uJ8(Lcom/dubaocheng/toolkit/AppUpdates;)V
    .locals 0

    invoke-direct {p0}, Lcom/dubaocheng/toolkit/AppUpdates;->install()V

    return-void
.end method

.method constructor <init>(Lcom/dubaocheng/toolkit/MainActivity;)V
    .locals 1

    .line 32
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    const/4 v0, 0x1

    .line 22
    iput-boolean v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->foreground:Z

    .line 32
    iput-object p1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->activity:Lcom/dubaocheng/toolkit/MainActivity;

    return-void
.end method

.method private checkPackage(Ljava/io/File;Lcom/dubaocheng/toolkit/UpdateAsset;)V
    .locals 6
    .annotation system Ldalvik/annotation/Throws;
        value = {
            Ljava/lang/Exception;
        }
    .end annotation

    .line 185
    invoke-direct {p0}, Lcom/dubaocheng/toolkit/AppUpdates;->installed()Landroid/content/pm/PackageInfo;

    move-result-object v0

    .line 186
    iget-object v1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->activity:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-virtual {v1}, Lcom/dubaocheng/toolkit/MainActivity;->getPackageManager()Landroid/content/pm/PackageManager;

    move-result-object v1

    invoke-virtual {p1}, Ljava/io/File;->getAbsolutePath()Ljava/lang/String;

    move-result-object p1

    invoke-static {}, Lcom/dubaocheng/toolkit/AppUpdates;->signatureFlags()I

    move-result v2

    invoke-virtual {v1, p1, v2}, Landroid/content/pm/PackageManager;->getPackageArchiveInfo(Ljava/lang/String;I)Landroid/content/pm/PackageInfo;

    move-result-object p1

    .line 187
    invoke-static {v0}, Lcom/dubaocheng/toolkit/AppUpdates;->signers(Landroid/content/pm/PackageInfo;)[Landroid/content/pm/Signature;

    move-result-object v1

    if-eqz p1, :cond_0

    .line 188
    const-string v2, "com.dubaocheng.toolkit"

    iget-object v3, p1, Landroid/content/pm/PackageInfo;->packageName:Ljava/lang/String;

    invoke-virtual {v2, v3}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v2

    if-eqz v2, :cond_0

    iget-wide v2, p2, Lcom/dubaocheng/toolkit/UpdateAsset;->code:J

    invoke-static {p1}, Lcom/dubaocheng/toolkit/AppUpdates;->code(Landroid/content/pm/PackageInfo;)J

    move-result-wide v4

    cmp-long v2, v2, v4

    if-nez v2, :cond_0

    .line 189
    invoke-static {v0}, Lcom/dubaocheng/toolkit/AppUpdates;->code(Landroid/content/pm/PackageInfo;)J

    move-result-wide v2

    invoke-virtual {p2, v2, v3}, Lcom/dubaocheng/toolkit/UpdateAsset;->newer(J)Z

    move-result v0

    if-eqz v0, :cond_0

    iget-object p2, p2, Lcom/dubaocheng/toolkit/UpdateAsset;->version:Ljava/lang/String;

    iget-object v0, p1, Landroid/content/pm/PackageInfo;->versionName:Ljava/lang/String;

    invoke-virtual {p2, v0}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result p2

    if-eqz p2, :cond_0

    if-eqz v1, :cond_0

    .line 190
    array-length p2, v1

    const/4 v0, 0x1

    if-ne p2, v0, :cond_0

    invoke-static {p1}, Lcom/dubaocheng/toolkit/AppUpdates;->signers(Landroid/content/pm/PackageInfo;)[Landroid/content/pm/Signature;

    move-result-object p1

    invoke-static {v1, p1}, Ljava/util/Arrays;->equals([Ljava/lang/Object;[Ljava/lang/Object;)Z

    move-result p1

    if-eqz p1, :cond_0

    return-void

    :cond_0
    new-instance p1, Ljava/io/IOException;

    const-string p2, "unexpected package"

    invoke-direct {p1, p2}, Ljava/io/IOException;-><init>(Ljava/lang/String;)V

    throw p1
.end method

.method private static code(Landroid/content/pm/PackageInfo;)J
    .locals 2

    .line 178
    sget v0, Landroid/os/Build$VERSION;->SDK_INT:I

    const/16 v1, 0x1c

    if-lt v0, v1, :cond_0

    invoke-virtual {p0}, Landroid/content/pm/PackageInfo;->getLongVersionCode()J

    move-result-wide v0

    goto :goto_0

    :cond_0
    iget p0, p0, Landroid/content/pm/PackageInfo;->versionCode:I

    int-to-long v0, p0

    :goto_0
    return-wide v0
.end method

.method private dismiss()V
    .locals 2

    .line 105
    iget-object v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->dialog:Landroid/app/AlertDialog;

    const/4 v1, 0x0

    iput-object v1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->dialog:Landroid/app/AlertDialog;

    iput-object v1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->bar:Landroid/widget/ProgressBar;

    if-eqz v0, :cond_0

    invoke-virtual {v0}, Landroid/app/AlertDialog;->dismiss()V

    :cond_0
    return-void
.end method

.method private download(Lcom/dubaocheng/toolkit/UpdateAsset;)V
    .locals 2

    .line 130
    invoke-direct {p0}, Lcom/dubaocheng/toolkit/AppUpdates;->live()Z

    move-result v0

    if-eqz v0, :cond_2

    iget-boolean v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->busy:Z

    if-eqz v0, :cond_0

    goto :goto_0

    :cond_0
    iget-object v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->activity:Lcom/dubaocheng/toolkit/MainActivity;

    const/4 v1, 0x0

    invoke-static {v0, p1, v1}, Lcom/dubaocheng/toolkit/UpdateBackground;->start(Lcom/dubaocheng/toolkit/MainActivity;Lcom/dubaocheng/toolkit/UpdateAsset;Z)Z

    move-result v0

    if-eqz v0, :cond_1

    return-void

    :cond_1
    const/4 v0, 0x0

    .line 131
    iput-boolean v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->cancel:Z

    const/4 v1, 0x1

    iput-boolean v1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->busy:Z

    iput v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->lastPercent:I

    iput-object p1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->offered:Lcom/dubaocheng/toolkit/UpdateAsset;

    invoke-direct {p0}, Lcom/dubaocheng/toolkit/AppUpdates;->showProgress()V

    .line 132
    new-instance v0, Ljava/lang/Thread;

    new-instance v1, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda12;

    invoke-direct {v1, p0, p1}, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda12;-><init>(Lcom/dubaocheng/toolkit/AppUpdates;Lcom/dubaocheng/toolkit/UpdateAsset;)V

    .line 165
    const-string p1, "tongchat-update-download"

    .line 132
    invoke-direct {v0, v1, p1}, Ljava/lang/Thread;-><init>(Ljava/lang/Runnable;Ljava/lang/String;)V

    .line 165
    invoke-virtual {v0}, Ljava/lang/Thread;->start()V

    :cond_2
    :goto_0
    return-void
.end method

.method private static exactLong(Lorg/json/JSONObject;Ljava/lang/String;)J
    .locals 0
    .annotation system Ldalvik/annotation/Throws;
        value = {
            Ljava/lang/Exception;
        }
    .end annotation

    .line 99
    invoke-virtual {p0, p1}, Lorg/json/JSONObject;->get(Ljava/lang/String;)Ljava/lang/Object;

    move-result-object p0

    .line 100
    instance-of p1, p0, Ljava/lang/Long;

    if-nez p1, :cond_1

    instance-of p1, p0, Ljava/lang/Integer;

    if-eqz p1, :cond_0

    goto :goto_0

    :cond_0
    new-instance p0, Ljava/io/IOException;

    const-string p1, "manifest type"

    invoke-direct {p0, p1}, Ljava/io/IOException;-><init>(Ljava/lang/String;)V

    throw p0

    .line 101
    :cond_1
    :goto_0
    check-cast p0, Ljava/lang/Number;

    invoke-virtual {p0}, Ljava/lang/Number;->longValue()J

    move-result-wide p0

    return-wide p0
.end method

.method private static exactString(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;
    .locals 0
    .annotation system Ldalvik/annotation/Throws;
        value = {
            Ljava/lang/Exception;
        }
    .end annotation

    .line 94
    invoke-virtual {p0, p1}, Lorg/json/JSONObject;->get(Ljava/lang/String;)Ljava/lang/Object;

    move-result-object p0

    .line 95
    instance-of p1, p0, Ljava/lang/String;

    if-eqz p1, :cond_0

    .line 96
    check-cast p0, Ljava/lang/String;

    return-object p0

    .line 95
    :cond_0
    new-instance p0, Ljava/io/IOException;

    const-string p1, "manifest type"

    invoke-direct {p0, p1}, Ljava/io/IOException;-><init>(Ljava/lang/String;)V

    throw p0
.end method

.method private install()V
    .locals 4

    .line 194
    invoke-direct {p0}, Lcom/dubaocheng/toolkit/AppUpdates;->live()Z

    move-result v0

    if-eqz v0, :cond_2

    iget-boolean v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->foreground:Z

    if-eqz v0, :cond_2

    iget-boolean v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->busy:Z

    if-nez v0, :cond_2

    iget-object v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->ready:Ljava/io/File;

    if-eqz v0, :cond_2

    invoke-virtual {v0}, Ljava/io/File;->isFile()Z

    move-result v0

    if-nez v0, :cond_0

    goto :goto_0

    .line 195
    :cond_0
    sget v0, Landroid/os/Build$VERSION;->SDK_INT:I

    const/16 v1, 0x1a

    if-lt v0, v1, :cond_1

    iget-object v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->activity:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-virtual {v0}, Lcom/dubaocheng/toolkit/MainActivity;->getPackageManager()Landroid/content/pm/PackageManager;

    move-result-object v0

    invoke-virtual {v0}, Landroid/content/pm/PackageManager;->canRequestPackageInstalls()Z

    move-result v0

    if-nez v0, :cond_1

    .line 196
    new-instance v0, Landroid/app/AlertDialog$Builder;

    iget-object v1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->activity:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-direct {v0, v1}, Landroid/app/AlertDialog$Builder;-><init>(Landroid/content/Context;)V

    const-string v1, "\u5141\u8bb8\u5b89\u88c5\u66f4\u65b0"

    invoke-virtual {v0, v1}, Landroid/app/AlertDialog$Builder;->setTitle(Ljava/lang/CharSequence;)Landroid/app/AlertDialog$Builder;

    move-result-object v0

    .line 197
    const-string v1, "\u5b89\u5353\u9700\u8981\u4f60\u5141\u8bb8\u6f7cChat\u5b89\u88c5\u6b64\u6765\u6e90\u7684\u5e94\u7528\u3002\u5141\u8bb8\u540e\u8fd4\u56de\u6f7cChat\u7ee7\u7eed\u5b89\u88c5\u3002"

    invoke-virtual {v0, v1}, Landroid/app/AlertDialog$Builder;->setMessage(Ljava/lang/CharSequence;)Landroid/app/AlertDialog$Builder;

    move-result-object v0

    .line 198
    const-string v1, "\u53d6\u6d88"

    const/4 v2, 0x0

    invoke-virtual {v0, v1, v2}, Landroid/app/AlertDialog$Builder;->setNegativeButton(Ljava/lang/CharSequence;Landroid/content/DialogInterface$OnClickListener;)Landroid/app/AlertDialog$Builder;

    move-result-object v0

    new-instance v1, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda18;

    invoke-direct {v1, p0}, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda18;-><init>(Lcom/dubaocheng/toolkit/AppUpdates;)V

    const-string v2, "\u6253\u5f00\u7cfb\u7edf\u8bbe\u7f6e"

    invoke-virtual {v0, v2, v1}, Landroid/app/AlertDialog$Builder;->setPositiveButton(Ljava/lang/CharSequence;Landroid/content/DialogInterface$OnClickListener;)Landroid/app/AlertDialog$Builder;

    move-result-object v0

    .line 196
    invoke-direct {p0, v0}, Lcom/dubaocheng/toolkit/AppUpdates;->open(Landroid/app/AlertDialog$Builder;)V

    return-void

    :cond_1
    const/4 v0, 0x1

    .line 206
    iput-boolean v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->busy:Z

    .line 207
    iget-object v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->ready:Ljava/io/File;

    .line 208
    iget-object v1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->offered:Lcom/dubaocheng/toolkit/UpdateAsset;

    .line 209
    new-instance v2, Landroid/app/AlertDialog$Builder;

    iget-object v3, p0, Lcom/dubaocheng/toolkit/AppUpdates;->activity:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-direct {v2, v3}, Landroid/app/AlertDialog$Builder;-><init>(Landroid/content/Context;)V

    const-string v3, "\u6b63\u5728\u6253\u5f00\u7cfb\u7edf\u5b89\u88c5\u5668"

    invoke-virtual {v2, v3}, Landroid/app/AlertDialog$Builder;->setTitle(Ljava/lang/CharSequence;)Landroid/app/AlertDialog$Builder;

    move-result-object v2

    .line 210
    const-string v3, "\u518d\u6b21\u6838\u5bf9\u5df2\u4e0b\u8f7d\u7684\u5b89\u88c5\u5305\uff0c\u8bf7\u7a0d\u5019\u3002"

    invoke-virtual {v2, v3}, Landroid/app/AlertDialog$Builder;->setMessage(Ljava/lang/CharSequence;)Landroid/app/AlertDialog$Builder;

    move-result-object v2

    const/4 v3, 0x0

    invoke-virtual {v2, v3}, Landroid/app/AlertDialog$Builder;->setCancelable(Z)Landroid/app/AlertDialog$Builder;

    move-result-object v2

    .line 209
    invoke-direct {p0, v2}, Lcom/dubaocheng/toolkit/AppUpdates;->open(Landroid/app/AlertDialog$Builder;)V

    .line 211
    new-instance v2, Ljava/lang/Thread;

    new-instance v3, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda19;

    invoke-direct {v3, p0, v1, v0}, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda19;-><init>(Lcom/dubaocheng/toolkit/AppUpdates;Lcom/dubaocheng/toolkit/UpdateAsset;Ljava/io/File;)V

    .line 242
    const-string v0, "tongchat-install-handoff"

    .line 211
    invoke-direct {v2, v3, v0}, Ljava/lang/Thread;-><init>(Ljava/lang/Runnable;Ljava/lang/String;)V

    .line 242
    invoke-virtual {v2}, Ljava/lang/Thread;->start()V

    :cond_2
    :goto_0
    return-void
.end method

.method private installHelp(Ljava/lang/String;)V
    .locals 3

    .line 245
    iget-object v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->offered:Lcom/dubaocheng/toolkit/UpdateAsset;

    .line 246
    new-instance v1, Landroid/app/AlertDialog$Builder;

    iget-object v2, p0, Lcom/dubaocheng/toolkit/AppUpdates;->activity:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-direct {v1, v2}, Landroid/app/AlertDialog$Builder;-><init>(Landroid/content/Context;)V

    .line 247
    const-string v2, "\u672a\u80fd\u6253\u5f00\u7cfb\u7edf\u5b89\u88c5"

    invoke-virtual {v1, v2}, Landroid/app/AlertDialog$Builder;->setTitle(Ljava/lang/CharSequence;)Landroid/app/AlertDialog$Builder;

    move-result-object v1

    invoke-virtual {v1, p1}, Landroid/app/AlertDialog$Builder;->setMessage(Ljava/lang/CharSequence;)Landroid/app/AlertDialog$Builder;

    move-result-object p1

    const-string v1, "\u5173\u95ed"

    const/4 v2, 0x0

    invoke-virtual {p1, v1, v2}, Landroid/app/AlertDialog$Builder;->setNegativeButton(Ljava/lang/CharSequence;Landroid/content/DialogInterface$OnClickListener;)Landroid/app/AlertDialog$Builder;

    move-result-object p1

    .line 248
    iget-object v1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->ready:Ljava/io/File;

    if-eqz v1, :cond_0

    new-instance v1, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda15;

    invoke-direct {v1, p0}, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda15;-><init>(Lcom/dubaocheng/toolkit/AppUpdates;)V

    const-string v2, "\u91cd\u8bd5"

    invoke-virtual {p1, v2, v1}, Landroid/app/AlertDialog$Builder;->setPositiveButton(Ljava/lang/CharSequence;Landroid/content/DialogInterface$OnClickListener;)Landroid/app/AlertDialog$Builder;

    :cond_0
    if-eqz v0, :cond_1

    .line 249
    new-instance v1, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda16;

    invoke-direct {v1, p0, v0}, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda16;-><init>(Lcom/dubaocheng/toolkit/AppUpdates;Lcom/dubaocheng/toolkit/UpdateAsset;)V

    const-string v0, "\u5b98\u7f51\u4e0b\u8f7d\u5b89\u88c5"

    invoke-virtual {p1, v0, v1}, Landroid/app/AlertDialog$Builder;->setNeutralButton(Ljava/lang/CharSequence;Landroid/content/DialogInterface$OnClickListener;)Landroid/app/AlertDialog$Builder;

    .line 253
    :cond_1
    invoke-direct {p0, p1}, Lcom/dubaocheng/toolkit/AppUpdates;->open(Landroid/app/AlertDialog$Builder;)V

    return-void
.end method

.method private installed()Landroid/content/pm/PackageInfo;
    .locals 3
    .annotation system Ldalvik/annotation/Throws;
        value = {
            Landroid/content/pm/PackageManager$NameNotFoundException;
        }
    .end annotation

    .line 172
    iget-object v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->activity:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-virtual {v0}, Lcom/dubaocheng/toolkit/MainActivity;->getPackageManager()Landroid/content/pm/PackageManager;

    move-result-object v0

    const-string v1, "com.dubaocheng.toolkit"

    invoke-static {}, Lcom/dubaocheng/toolkit/AppUpdates;->signatureFlags()I

    move-result v2

    invoke-virtual {v0, v1, v2}, Landroid/content/pm/PackageManager;->getPackageInfo(Ljava/lang/String;I)Landroid/content/pm/PackageInfo;

    move-result-object v0

    return-object v0
.end method

.method private live()Z
    .locals 1

    .line 103
    iget-object v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->activity:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-virtual {v0}, Lcom/dubaocheng/toolkit/MainActivity;->isDestroyed()Z

    move-result v0

    if-nez v0, :cond_0

    iget-object v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->activity:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-virtual {v0}, Lcom/dubaocheng/toolkit/MainActivity;->isFinishing()Z

    move-result v0

    if-nez v0, :cond_0

    const/4 v0, 0x1

    return v0

    :cond_0
    const/4 v0, 0x0

    return v0
.end method

.method private offerDownload(Lcom/dubaocheng/toolkit/UpdateAsset;)V
    .locals 3

    .line 115
    iget-wide v0, p1, Lcom/dubaocheng/toolkit/UpdateAsset;->code:J

    iput-wide v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->lastOffered:J

    .line 116
    new-instance v0, Landroid/app/AlertDialog$Builder;

    iget-object v1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->activity:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-direct {v0, v1}, Landroid/app/AlertDialog$Builder;-><init>(Landroid/content/Context;)V

    .line 117
    new-instance v1, Ljava/lang/StringBuilder;

    const-string v2, "\u53d1\u73b0\u65b0\u7248\u672c "

    invoke-direct {v1, v2}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    iget-object v2, p1, Lcom/dubaocheng/toolkit/UpdateAsset;->version:Ljava/lang/String;

    invoke-virtual {v1, v2}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    invoke-virtual {v1}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v1

    invoke-virtual {v0, v1}, Landroid/app/AlertDialog$Builder;->setTitle(Ljava/lang/CharSequence;)Landroid/app/AlertDialog$Builder;

    move-result-object v0

    .line 118
    const-string v1, "\u5373\u5c06\u5f00\u59cb\u66f4\u65b0\u3002\u66f4\u65b0\u5982\u9047\u5230\u95ee\u9898\uff0c\u8bf7\u54a8\u8be2 AI \u5ba2\u670d\u3002"

    invoke-virtual {v0, v1}, Landroid/app/AlertDialog$Builder;->setMessage(Ljava/lang/CharSequence;)Landroid/app/AlertDialog$Builder;

    move-result-object v0

    .line 119
    const-string v1, "\u7a0d\u540e"

    const/4 v2, 0x0

    invoke-virtual {v0, v1, v2}, Landroid/app/AlertDialog$Builder;->setNegativeButton(Ljava/lang/CharSequence;Landroid/content/DialogInterface$OnClickListener;)Landroid/app/AlertDialog$Builder;

    move-result-object v0

    .line 120
    new-instance v1, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda11;

    invoke-direct {v1, p0, p1}, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda11;-><init>(Lcom/dubaocheng/toolkit/AppUpdates;Lcom/dubaocheng/toolkit/UpdateAsset;)V

    const-string p1, "\u7acb\u5373\u4e0b\u8f7d"

    invoke-virtual {v0, p1, v1}, Landroid/app/AlertDialog$Builder;->setPositiveButton(Ljava/lang/CharSequence;Landroid/content/DialogInterface$OnClickListener;)Landroid/app/AlertDialog$Builder;

    move-result-object p1

    .line 116
    invoke-direct {p0, p1}, Lcom/dubaocheng/toolkit/AppUpdates;->open(Landroid/app/AlertDialog$Builder;)V

    return-void
.end method

.method private offerInstall()V
    .locals 3

    .line 168
    new-instance v0, Landroid/app/AlertDialog$Builder;

    iget-object v1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->activity:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-direct {v0, v1}, Landroid/app/AlertDialog$Builder;-><init>(Landroid/content/Context;)V

    const-string v1, "\u66f4\u65b0\u5df2\u4e0b\u8f7d"

    invoke-virtual {v0, v1}, Landroid/app/AlertDialog$Builder;->setTitle(Ljava/lang/CharSequence;)Landroid/app/AlertDialog$Builder;

    move-result-object v0

    const-string v1, "安装包已核验。请在系统窗口确认安装。更新如遇到问题请咨询 AI 客服。"

    invoke-virtual {v0, v1}, Landroid/app/AlertDialog$Builder;->setMessage(Ljava/lang/CharSequence;)Landroid/app/AlertDialog$Builder;

    move-result-object v0

    .line 169
    const-string v1, "\u7a0d\u540e"

    const/4 v2, 0x0

    invoke-virtual {v0, v1, v2}, Landroid/app/AlertDialog$Builder;->setNegativeButton(Ljava/lang/CharSequence;Landroid/content/DialogInterface$OnClickListener;)Landroid/app/AlertDialog$Builder;

    move-result-object v0

    new-instance v1, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda5;

    invoke-direct {v1, p0}, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda5;-><init>(Lcom/dubaocheng/toolkit/AppUpdates;)V

    const-string v2, "\u5b89\u88c5\u66f4\u65b0"

    invoke-virtual {v0, v2, v1}, Landroid/app/AlertDialog$Builder;->setPositiveButton(Ljava/lang/CharSequence;Landroid/content/DialogInterface$OnClickListener;)Landroid/app/AlertDialog$Builder;

    move-result-object v0

    .line 168
    invoke-direct {p0, v0}, Lcom/dubaocheng/toolkit/AppUpdates;->open(Landroid/app/AlertDialog$Builder;)V

    return-void
.end method

.method private open(Landroid/app/AlertDialog$Builder;)V
    .locals 1

    .line 108
    invoke-direct {p0}, Lcom/dubaocheng/toolkit/AppUpdates;->live()Z

    move-result v0

    if-eqz v0, :cond_1

    iget-boolean v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->foreground:Z

    if-eqz v0, :cond_1

    iget-object v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->dialog:Landroid/app/AlertDialog;

    if-eqz v0, :cond_0

    goto :goto_0

    .line 109
    :cond_0
    invoke-virtual {p1}, Landroid/app/AlertDialog$Builder;->create()Landroid/app/AlertDialog;

    move-result-object p1

    .line 110
    iput-object p1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->dialog:Landroid/app/AlertDialog;

    .line 111
    new-instance v0, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda14;

    invoke-direct {v0, p0, p1}, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda14;-><init>(Lcom/dubaocheng/toolkit/AppUpdates;Landroid/app/AlertDialog;)V

    invoke-virtual {p1, v0}, Landroid/app/AlertDialog;->setOnDismissListener(Landroid/content/DialogInterface$OnDismissListener;)V

    .line 112
    invoke-virtual {p1}, Landroid/app/AlertDialog;->show()V

    :cond_1
    :goto_0
    return-void
.end method

.method private static release(Ljava/lang/String;J)Lcom/dubaocheng/toolkit/UpdateAsset;
    .locals 13
    .annotation system Ldalvik/annotation/Throws;
        value = {
            Ljava/lang/Exception;
        }
    .end annotation

    .line 73
    const-string v0, "officialUrl"

    new-instance v1, Ljava/lang/StringBuilder;

    invoke-static {p0}, Ljava/lang/String;->valueOf(Ljava/lang/Object;)Ljava/lang/String;

    move-result-object p0

    invoke-direct {v1, p0}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    const-string p0, "/android-release/toolkit.json"

    invoke-virtual {v1, p0}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    invoke-virtual {v1}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object p0

    const-string v1, "application/json"

    invoke-static {p0, v1}, Lcom/dubaocheng/toolkit/UpdateAsset;->connection(Ljava/lang/String;Ljava/lang/String;)Ljavax/net/ssl/HttpsURLConnection;

    move-result-object p0

    .line 75
    :try_start_0
    invoke-virtual {p0}, Ljavax/net/ssl/HttpsURLConnection;->getResponseCode()I

    move-result v1

    const/16 v2, 0xc8

    if-ne v1, v2, :cond_b

    invoke-virtual {p0}, Ljavax/net/ssl/HttpsURLConnection;->getContentLengthLong()J

    move-result-wide v1
    :try_end_0
    .catchall {:try_start_0 .. :try_end_0} :catchall_3

    const-wide/16 v3, 0x4000

    cmp-long v1, v1, v3

    if-gtz v1, :cond_b

    const/4 v1, 0x0

    .line 78
    :try_start_1
    invoke-virtual {p0}, Ljavax/net/ssl/HttpsURLConnection;->getInputStream()Ljava/io/InputStream;

    move-result-object v2
    :try_end_1
    .catchall {:try_start_1 .. :try_end_1} :catchall_2

    :try_start_2
    new-instance v3, Ljava/io/ByteArrayOutputStream;

    invoke-direct {v3}, Ljava/io/ByteArrayOutputStream;-><init>()V
    :try_end_2
    .catchall {:try_start_2 .. :try_end_2} :catchall_1

    const/16 v4, 0x400

    .line 79
    :try_start_3
    new-array v4, v4, [B

    .line 80
    :goto_0
    invoke-virtual {v2, v4}, Ljava/io/InputStream;->read([B)I

    move-result v5

    const/4 v6, -0x1

    if-ne v5, v6, :cond_4

    .line 84
    new-instance v4, Lorg/json/JSONObject;

    new-instance v5, Ljava/lang/String;

    invoke-virtual {v3}, Ljava/io/ByteArrayOutputStream;->toByteArray()[B

    move-result-object v6

    sget-object v7, Ljava/nio/charset/StandardCharsets;->UTF_8:Ljava/nio/charset/Charset;

    invoke-direct {v5, v6, v7}, Ljava/lang/String;-><init>([BLjava/nio/charset/Charset;)V

    invoke-direct {v4, v5}, Lorg/json/JSONObject;-><init>(Ljava/lang/String;)V
    :try_end_3
    .catchall {:try_start_3 .. :try_end_3} :catchall_0

    .line 85
    :try_start_4
    invoke-virtual {v3}, Ljava/io/ByteArrayOutputStream;->close()V
    :try_end_4
    .catchall {:try_start_4 .. :try_end_4} :catchall_1

    if-eqz v2, :cond_0

    :try_start_5
    invoke-virtual {v2}, Ljava/io/InputStream;->close()V
    :try_end_5
    .catchall {:try_start_5 .. :try_end_5} :catchall_2

    .line 86
    :cond_0
    :try_start_6
    const-string v2, "versionCode"

    invoke-static {v4, v2}, Lcom/dubaocheng/toolkit/AppUpdates;->exactLong(Lorg/json/JSONObject;Ljava/lang/String;)J

    move-result-wide v6
    :try_end_6
    .catchall {:try_start_6 .. :try_end_6} :catchall_3

    const-wide/16 v2, 0x0

    cmp-long v2, v6, v2

    if-lez v2, :cond_3

    const-wide/32 v2, 0x7fffffff

    cmp-long v2, v6, v2

    if-gtz v2, :cond_3

    cmp-long p1, v6, p1

    if-gtz p1, :cond_1

    .line 91
    invoke-virtual {p0}, Ljavax/net/ssl/HttpsURLConnection;->disconnect()V

    return-object v1

    .line 89
    :cond_1
    :try_start_7
    invoke-virtual {v4, v0}, Lorg/json/JSONObject;->has(Ljava/lang/String;)Z

    move-result p1

    if-eqz p1, :cond_2

    invoke-static {v4, v0}, Lcom/dubaocheng/toolkit/AppUpdates;->exactString(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object p1

    goto :goto_1

    :cond_2
    const-string p1, "url"

    invoke-static {v4, p1}, Lcom/dubaocheng/toolkit/AppUpdates;->exactString(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object p1

    :goto_1
    move-object v9, p1

    .line 90
    new-instance p1, Lcom/dubaocheng/toolkit/UpdateAsset;

    const-string p2, "versionName"

    invoke-static {v4, p2}, Lcom/dubaocheng/toolkit/AppUpdates;->exactString(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v8

    const-string p2, "sha256"

    invoke-static {v4, p2}, Lcom/dubaocheng/toolkit/AppUpdates;->exactString(Lorg/json/JSONObject;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v10

    const-string p2, "sizeBytes"

    invoke-static {v4, p2}, Lcom/dubaocheng/toolkit/AppUpdates;->exactLong(Lorg/json/JSONObject;Ljava/lang/String;)J

    move-result-wide v11

    move-object v5, p1

    invoke-direct/range {v5 .. v12}, Lcom/dubaocheng/toolkit/UpdateAsset;-><init>(JLjava/lang/String;Ljava/lang/String;Ljava/lang/String;J)V
    :try_end_7
    .catchall {:try_start_7 .. :try_end_7} :catchall_3

    .line 91
    invoke-virtual {p0}, Ljavax/net/ssl/HttpsURLConnection;->disconnect()V

    return-object p1

    .line 87
    :cond_3
    :try_start_8
    new-instance p1, Ljava/io/IOException;

    const-string p2, "version code"

    invoke-direct {p1, p2}, Ljava/io/IOException;-><init>(Ljava/lang/String;)V

    throw p1
    :try_end_8
    .catchall {:try_start_8 .. :try_end_8} :catchall_3

    .line 81
    :cond_4
    :try_start_9
    invoke-virtual {v3}, Ljava/io/ByteArrayOutputStream;->size()I

    move-result v6

    add-int/2addr v6, v5

    const/16 v7, 0x4000

    if-gt v6, v7, :cond_5

    const/4 v6, 0x0

    .line 82
    invoke-virtual {v3, v4, v6, v5}, Ljava/io/ByteArrayOutputStream;->write([BII)V

    goto :goto_0

    .line 81
    :cond_5
    new-instance p1, Ljava/io/IOException;

    const-string p2, "manifest length"

    invoke-direct {p1, p2}, Ljava/io/IOException;-><init>(Ljava/lang/String;)V

    throw p1
    :try_end_9
    .catchall {:try_start_9 .. :try_end_9} :catchall_0

    :catchall_0
    move-exception p1

    move-object v1, p1

    .line 85
    :try_start_a
    invoke-virtual {v3}, Ljava/io/ByteArrayOutputStream;->close()V

    throw v1
    :try_end_a
    .catchall {:try_start_a .. :try_end_a} :catchall_1

    :catchall_1
    move-exception p1

    if-nez v1, :cond_6

    move-object v1, p1

    goto :goto_2

    :cond_6
    if-eq v1, p1, :cond_7

    :try_start_b
    invoke-virtual {v1, p1}, Ljava/lang/Throwable;->addSuppressed(Ljava/lang/Throwable;)V

    :cond_7
    :goto_2
    if-eqz v2, :cond_8

    invoke-virtual {v2}, Ljava/io/InputStream;->close()V

    :cond_8
    throw v1
    :try_end_b
    .catchall {:try_start_b .. :try_end_b} :catchall_2

    :catchall_2
    move-exception p1

    if-eqz v1, :cond_a

    if-eq v1, p1, :cond_9

    :try_start_c
    invoke-virtual {v1, p1}, Ljava/lang/Throwable;->addSuppressed(Ljava/lang/Throwable;)V

    :cond_9
    move-object p1, v1

    :cond_a
    throw p1

    .line 76
    :cond_b
    new-instance p1, Ljava/io/IOException;

    const-string p2, "manifest"

    invoke-direct {p1, p2}, Ljava/io/IOException;-><init>(Ljava/lang/String;)V

    throw p1
    :try_end_c
    .catchall {:try_start_c .. :try_end_c} :catchall_3

    :catchall_3
    move-exception p1

    .line 91
    invoke-virtual {p0}, Ljavax/net/ssl/HttpsURLConnection;->disconnect()V

    throw p1
.end method

.method private showProgress()V
    .locals 4

    .line 123
    invoke-direct {p0}, Lcom/dubaocheng/toolkit/AppUpdates;->live()Z

    move-result v0

    if-eqz v0, :cond_1

    iget-boolean v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->foreground:Z

    if-eqz v0, :cond_1

    iget-object v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->dialog:Landroid/app/AlertDialog;

    if-nez v0, :cond_1

    iget-boolean v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->busy:Z

    if-eqz v0, :cond_1

    iget-object v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->ready:Ljava/io/File;

    if-eqz v0, :cond_0

    goto :goto_0

    .line 124
    :cond_0
    new-instance v0, Landroid/widget/ProgressBar;

    iget-object v1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->activity:Lcom/dubaocheng/toolkit/MainActivity;

    const/4 v2, 0x0

    const v3, 0x1010078

    invoke-direct {v0, v1, v2, v3}, Landroid/widget/ProgressBar;-><init>(Landroid/content/Context;Landroid/util/AttributeSet;I)V

    iput-object v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->bar:Landroid/widget/ProgressBar;

    const/16 v1, 0x64

    .line 125
    invoke-virtual {v0, v1}, Landroid/widget/ProgressBar;->setMax(I)V

    iget-object v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->bar:Landroid/widget/ProgressBar;

    iget v1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->lastPercent:I

    invoke-virtual {v0, v1}, Landroid/widget/ProgressBar;->setProgress(I)V

    .line 126
    new-instance v0, Landroid/app/AlertDialog$Builder;

    iget-object v1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->activity:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-direct {v0, v1}, Landroid/app/AlertDialog$Builder;-><init>(Landroid/content/Context;)V

    const-string v1, "\u6b63\u5728\u4e0b\u8f7d\u66f4\u65b0"

    invoke-virtual {v0, v1}, Landroid/app/AlertDialog$Builder;->setTitle(Ljava/lang/CharSequence;)Landroid/app/AlertDialog$Builder;

    move-result-object v0

    iget-object v1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->bar:Landroid/widget/ProgressBar;

    invoke-virtual {v0, v1}, Landroid/app/AlertDialog$Builder;->setView(Landroid/view/View;)Landroid/app/AlertDialog$Builder;

    move-result-object v0

    .line 127
    new-instance v1, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda20;

    invoke-direct {v1, p0}, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda20;-><init>(Lcom/dubaocheng/toolkit/AppUpdates;)V

    const-string v2, "\u53d6\u6d88\u4e0b\u8f7d"

    invoke-virtual {v0, v2, v1}, Landroid/app/AlertDialog$Builder;->setNegativeButton(Ljava/lang/CharSequence;Landroid/content/DialogInterface$OnClickListener;)Landroid/app/AlertDialog$Builder;

    move-result-object v0

    const/4 v1, 0x0

    invoke-virtual {v0, v1}, Landroid/app/AlertDialog$Builder;->setCancelable(Z)Landroid/app/AlertDialog$Builder;

    move-result-object v0

    .line 126
    invoke-direct {p0, v0}, Lcom/dubaocheng/toolkit/AppUpdates;->open(Landroid/app/AlertDialog$Builder;)V

    :cond_1
    :goto_0
    return-void
.end method

.method private static signatureFlags()I
    .locals 2

    .line 175
    sget v0, Landroid/os/Build$VERSION;->SDK_INT:I

    const/16 v1, 0x1c

    if-lt v0, v1, :cond_0

    const/high16 v0, 0x8000000

    goto :goto_0

    :cond_0
    const/16 v0, 0x40

    :goto_0
    return v0
.end method

.method private static signers(Landroid/content/pm/PackageInfo;)[Landroid/content/pm/Signature;
    .locals 2

    .line 181
    sget v0, Landroid/os/Build$VERSION;->SDK_INT:I

    const/16 v1, 0x1c

    if-lt v0, v1, :cond_1

    iget-object v0, p0, Landroid/content/pm/PackageInfo;->signingInfo:Landroid/content/pm/SigningInfo;

    if-nez v0, :cond_0

    const/4 p0, 0x0

    goto :goto_0

    :cond_0
    iget-object p0, p0, Landroid/content/pm/PackageInfo;->signingInfo:Landroid/content/pm/SigningInfo;

    invoke-virtual {p0}, Landroid/content/pm/SigningInfo;->getApkContentsSigners()[Landroid/content/pm/Signature;

    move-result-object p0

    :goto_0
    return-object p0

    .line 182
    :cond_1
    iget-object p0, p0, Landroid/content/pm/PackageInfo;->signatures:[Landroid/content/pm/Signature;

    return-object p0
.end method

.method private toast(Ljava/lang/String;)V
    .locals 2

    .line 106
    invoke-direct {p0}, Lcom/dubaocheng/toolkit/AppUpdates;->live()Z

    move-result v0

    if-eqz v0, :cond_0

    iget-boolean v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->foreground:Z

    if-eqz v0, :cond_0

    iget-object v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->activity:Lcom/dubaocheng/toolkit/MainActivity;

    const/4 v1, 0x0

    invoke-static {v0, p1, v1}, Landroid/widget/Toast;->makeText(Landroid/content/Context;Ljava/lang/CharSequence;I)Landroid/widget/Toast;

    move-result-object p1

    invoke-virtual {p1}, Landroid/widget/Toast;->show()V

    :cond_0
    return-void
.end method


# virtual methods
.method backgroundReady(Lcom/dubaocheng/toolkit/UpdateAsset;Ljava/io/File;)Z
    .locals 1

    invoke-direct {p0}, Lcom/dubaocheng/toolkit/AppUpdates;->live()Z

    move-result v0

    if-eqz v0, :cond_0

    iget-boolean v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->foreground:Z

    if-eqz v0, :cond_0

    iget-boolean v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->busy:Z

    if-nez v0, :cond_0

    iput-object p1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->offered:Lcom/dubaocheng/toolkit/UpdateAsset;

    iput-object p2, p0, Lcom/dubaocheng/toolkit/AppUpdates;->ready:Ljava/io/File;

    invoke-direct {p0}, Lcom/dubaocheng/toolkit/AppUpdates;->offerInstall()V

    const/4 v0, 0x1

    return v0

    :cond_0
    const/4 v0, 0x0

    return v0
.end method

.method check(Z)V
    .locals 5

    .line 35
    invoke-direct {p0}, Lcom/dubaocheng/toolkit/AppUpdates;->live()Z

    move-result v0

    if-nez v0, :cond_0

    return-void

    :cond_0
    const/4 v0, 0x1

    .line 36
    iput-boolean v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->foreground:Z

    .line 37
    iget-boolean v1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->busy:Z

    if-eqz v1, :cond_1

    invoke-direct {p0}, Lcom/dubaocheng/toolkit/AppUpdates;->showProgress()V

    return-void

    .line 38
    :cond_1
    iget-boolean v1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->openedInstaller:Z

    const/4 v2, 0x0

    if-eqz v1, :cond_3

    if-nez p1, :cond_2

    return-void

    :cond_2
    iput-boolean v2, p0, Lcom/dubaocheng/toolkit/AppUpdates;->openedInstaller:Z

    .line 39
    :cond_3
    iget-object v1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->ready:Ljava/io/File;

    if-eqz v1, :cond_7

    invoke-virtual {v1}, Ljava/io/File;->isFile()Z

    move-result v1

    if-eqz v1, :cond_7

    .line 40
    iget-boolean v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->permissionRequested:Z

    if-eqz v0, :cond_5

    .line 41
    iput-boolean v2, p0, Lcom/dubaocheng/toolkit/AppUpdates;->permissionRequested:Z

    .line 42
    sget v0, Landroid/os/Build$VERSION;->SDK_INT:I

    const/16 v1, 0x1a

    if-lt v0, v1, :cond_4

    iget-object v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->activity:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-virtual {v0}, Lcom/dubaocheng/toolkit/MainActivity;->getPackageManager()Landroid/content/pm/PackageManager;

    move-result-object v0

    invoke-virtual {v0}, Landroid/content/pm/PackageManager;->canRequestPackageInstalls()Z

    move-result v0

    if-eqz v0, :cond_5

    :cond_4
    invoke-direct {p0}, Lcom/dubaocheng/toolkit/AppUpdates;->install()V

    return-void

    :cond_5
    if-eqz p1, :cond_6

    .line 44
    invoke-direct {p0}, Lcom/dubaocheng/toolkit/AppUpdates;->offerInstall()V

    :cond_6
    return-void

    .line 47
    :cond_7
    iget-object v1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->activity:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-static {p0, v1, p1}, Lcom/dubaocheng/toolkit/UpdateBackground;->onResume(Lcom/dubaocheng/toolkit/AppUpdates;Lcom/dubaocheng/toolkit/MainActivity;Z)Z

    move-result v1

    if-eqz v1, :cond_8

    return-void

    :cond_8
    iget-boolean v1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->manual:Z

    or-int/2addr v1, p1

    iput-boolean v1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->manual:Z

    .line 48
    iget-boolean v1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->checking:Z

    if-eqz v1, :cond_9

    return-void

    :cond_9
    if-nez p1, :cond_a

    .line 49
    iget-wide v1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->lastCheck:J

    const-wide/16 v3, 0x0

    cmp-long v1, v1, v3

    if-eqz v1, :cond_a

    invoke-static {}, Landroid/os/SystemClock;->elapsedRealtime()J

    move-result-wide v1

    iget-wide v3, p0, Lcom/dubaocheng/toolkit/AppUpdates;->lastCheck:J

    sub-long/2addr v1, v3

    const-wide/32 v3, 0x493e0

    cmp-long v1, v1, v3

    if-gez v1, :cond_a

    return-void

    .line 50
    :cond_a
    iput-boolean v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->checking:Z

    invoke-static {}, Landroid/os/SystemClock;->elapsedRealtime()J

    move-result-wide v0

    iput-wide v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->lastCheck:J

    if-eqz p1, :cond_b

    .line 51
    const-string p1, "\u6b63\u5728\u68c0\u67e5\u66f4\u65b0\u2026"

    invoke-direct {p0, p1}, Lcom/dubaocheng/toolkit/AppUpdates;->toast(Ljava/lang/String;)V

    .line 52
    :cond_b
    new-instance p1, Ljava/lang/Thread;

    new-instance v0, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda23;

    invoke-direct {v0, p0}, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda23;-><init>(Lcom/dubaocheng/toolkit/AppUpdates;)V

    .line 70
    const-string v1, "tongchat-update-check"

    .line 52
    invoke-direct {p1, v0, v1}, Ljava/lang/Thread;-><init>(Ljava/lang/Runnable;Ljava/lang/String;)V

    .line 70
    invoke-virtual {p1}, Ljava/lang/Thread;->start()V

    return-void
.end method

.method synthetic lambda$0$com-dubaocheng-toolkit-AppUpdates()V
    .locals 8

    .line 0
    const/4 v0, 0x0

    .line 55
    :try_start_0
    invoke-direct {p0}, Lcom/dubaocheng/toolkit/AppUpdates;->installed()Landroid/content/pm/PackageInfo;

    move-result-object v1

    invoke-static {v1}, Lcom/dubaocheng/toolkit/AppUpdates;->code(Landroid/content/pm/PackageInfo;)J

    move-result-wide v1

    .line 56
    sget-object v3, Lcom/dubaocheng/toolkit/UpdateAsset;->ORIGINS:[Ljava/lang/String;

    array-length v4, v3

    move v5, v0

    :goto_0
    if-lt v5, v4, :cond_0

    goto :goto_1

    :cond_0
    aget-object v6, v3, v5
    :try_end_0
    .catch Ljava/lang/Exception; {:try_start_0 .. :try_end_0} :catch_1

    .line 57
    :try_start_1
    invoke-static {v6, v1, v2}, Lcom/dubaocheng/toolkit/AppUpdates;->release(Ljava/lang/String;J)Lcom/dubaocheng/toolkit/UpdateAsset;

    move-result-object v0
    :try_end_1
    .catch Ljava/lang/Exception; {:try_start_1 .. :try_end_1} :catch_0

    const/4 v1, 0x1

    move v7, v1

    move-object v1, v0

    move v0, v7

    goto :goto_2

    :catch_0
    add-int/lit8 v5, v5, 0x1

    goto :goto_0

    :catch_1
    :goto_1
    const/4 v1, 0x0

    .line 61
    :goto_2
    iget-object v2, p0, Lcom/dubaocheng/toolkit/AppUpdates;->activity:Lcom/dubaocheng/toolkit/MainActivity;

    new-instance v3, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda17;

    invoke-direct {v3, p0, v0, v1}, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda17;-><init>(Lcom/dubaocheng/toolkit/AppUpdates;ZLcom/dubaocheng/toolkit/UpdateAsset;)V

    invoke-virtual {v2, v3}, Lcom/dubaocheng/toolkit/MainActivity;->runOnUiThread(Ljava/lang/Runnable;)V

    return-void
.end method

.method synthetic lambda$1$com-dubaocheng-toolkit-AppUpdates(ZLcom/dubaocheng/toolkit/UpdateAsset;)V
    .locals 4

    .line 0
    const/4 v0, 0x0

    .line 62
    iput-boolean v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->checking:Z

    .line 63
    iget-boolean v1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->manual:Z

    .line 64
    iput-boolean v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->manual:Z

    .line 65
    invoke-direct {p0}, Lcom/dubaocheng/toolkit/AppUpdates;->live()Z

    move-result v0

    if-eqz v0, :cond_7

    iget-boolean v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->busy:Z

    if-nez v0, :cond_7

    if-eqz p1, :cond_0

    if-eqz p2, :cond_0

    iget-object v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->activity:Lcom/dubaocheng/toolkit/MainActivity;

    const/4 v2, 0x1

    invoke-static {v0, p2, v2}, Lcom/dubaocheng/toolkit/UpdateBackground;->start(Lcom/dubaocheng/toolkit/MainActivity;Lcom/dubaocheng/toolkit/UpdateAsset;Z)Z

    move-result v0

    if-eqz v0, :cond_0

    iget-wide v2, p2, Lcom/dubaocheng/toolkit/UpdateAsset;->code:J

    iput-wide v2, p0, Lcom/dubaocheng/toolkit/AppUpdates;->lastOffered:J

    return-void

    :cond_0
    iget-boolean v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->foreground:Z

    if-eqz v0, :cond_7

    iget-boolean v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->busy:Z

    if-eqz v0, :cond_1

    goto :goto_0

    :cond_1
    if-nez p1, :cond_3

    if-eqz v1, :cond_2

    .line 66
    const-string p1, "\u6682\u65f6\u65e0\u6cd5\u68c0\u67e5\u66f4\u65b0\uff0c\u8bf7\u7a0d\u540e\u518d\u8bd5"

    invoke-direct {p0, p1}, Lcom/dubaocheng/toolkit/AppUpdates;->toast(Ljava/lang/String;)V

    :cond_2
    return-void

    :cond_3
    if-nez p2, :cond_5

    if-eqz v1, :cond_4

    .line 67
    const-string p1, "\u76ee\u524d\u5df2\u662f\u6700\u65b0\u7248"

    invoke-direct {p0, p1}, Lcom/dubaocheng/toolkit/AppUpdates;->toast(Ljava/lang/String;)V

    :cond_4
    return-void

    :cond_5
    if-nez v1, :cond_6

    .line 68
    iget-wide v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->lastOffered:J

    iget-wide v2, p2, Lcom/dubaocheng/toolkit/UpdateAsset;->code:J

    cmp-long p1, v0, v2

    if-eqz p1, :cond_7

    :cond_6
    iget-object p1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->dialog:Landroid/app/AlertDialog;

    if-nez p1, :cond_7

    invoke-direct {p0, p2}, Lcom/dubaocheng/toolkit/AppUpdates;->offerDownload(Lcom/dubaocheng/toolkit/UpdateAsset;)V

    :cond_7
    :goto_0
    return-void
.end method

.method synthetic lambda$10$com-dubaocheng-toolkit-AppUpdates(Lcom/dubaocheng/toolkit/UpdateAsset;Landroid/content/DialogInterface;I)V
    .locals 0

    .line 163
    iget-object p2, p0, Lcom/dubaocheng/toolkit/AppUpdates;->activity:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-virtual {p2}, Lcom/dubaocheng/toolkit/MainActivity;->getWindow()Landroid/view/Window;

    move-result-object p2

    invoke-virtual {p2}, Landroid/view/Window;->getDecorView()Landroid/view/View;

    move-result-object p2

    new-instance p3, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda13;

    invoke-direct {p3, p0, p1}, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda13;-><init>(Lcom/dubaocheng/toolkit/AppUpdates;Lcom/dubaocheng/toolkit/UpdateAsset;)V

    invoke-virtual {p2, p3}, Landroid/view/View;->post(Ljava/lang/Runnable;)Z

    return-void
.end method

.method synthetic lambda$11$com-dubaocheng-toolkit-AppUpdates(Lcom/dubaocheng/toolkit/UpdateAsset;)V
    .locals 0

    .line 163
    invoke-direct {p0, p1}, Lcom/dubaocheng/toolkit/AppUpdates;->download(Lcom/dubaocheng/toolkit/UpdateAsset;)V

    return-void
.end method

.method synthetic lambda$12$com-dubaocheng-toolkit-AppUpdates(Landroid/content/DialogInterface;I)V
    .locals 0

    .line 169
    iget-object p1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->activity:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-virtual {p1}, Lcom/dubaocheng/toolkit/MainActivity;->getWindow()Landroid/view/Window;

    move-result-object p1

    invoke-virtual {p1}, Landroid/view/Window;->getDecorView()Landroid/view/View;

    move-result-object p1

    new-instance p2, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda4;

    invoke-direct {p2, p0}, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda4;-><init>(Lcom/dubaocheng/toolkit/AppUpdates;)V

    invoke-virtual {p1, p2}, Landroid/view/View;->post(Ljava/lang/Runnable;)Z

    return-void
.end method

.method synthetic lambda$14$com-dubaocheng-toolkit-AppUpdates(Landroid/content/DialogInterface;I)V
    .locals 2

    .line 0
    const/4 p1, 0x1

    .line 200
    :try_start_0
    iput-boolean p1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->permissionRequested:Z

    .line 201
    iget-object p1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->activity:Lcom/dubaocheng/toolkit/MainActivity;

    new-instance p2, Landroid/content/Intent;

    const-string v0, "android.settings.MANAGE_UNKNOWN_APP_SOURCES"

    const-string v1, "package:com.dubaocheng.toolkit"

    invoke-static {v1}, Landroid/net/Uri;->parse(Ljava/lang/String;)Landroid/net/Uri;

    move-result-object v1

    invoke-direct {p2, v0, v1}, Landroid/content/Intent;-><init>(Ljava/lang/String;Landroid/net/Uri;)V

    invoke-virtual {p1, p2}, Lcom/dubaocheng/toolkit/MainActivity;->startActivity(Landroid/content/Intent;)V
    :try_end_0
    .catch Ljava/lang/RuntimeException; {:try_start_0 .. :try_end_0} :catch_0

    goto :goto_0

    :catch_0
    const/4 p1, 0x0

    .line 202
    iput-boolean p1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->permissionRequested:Z

    const-string p1, "\u672a\u80fd\u6253\u5f00\u7cfb\u7edf\u8bbe\u7f6e\u3002"

    invoke-direct {p0, p1}, Lcom/dubaocheng/toolkit/AppUpdates;->installHelp(Ljava/lang/String;)V

    :goto_0
    return-void
.end method

.method synthetic lambda$15$com-dubaocheng-toolkit-AppUpdates(Lcom/dubaocheng/toolkit/UpdateAsset;Ljava/io/File;)V
    .locals 2

    .line 214
    :try_start_0
    new-instance v0, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda21;

    invoke-direct {v0, p0}, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda21;-><init>(Lcom/dubaocheng/toolkit/AppUpdates;)V

    invoke-virtual {p1, p2, v0}, Lcom/dubaocheng/toolkit/UpdateAsset;->verify(Ljava/io/File;Lcom/dubaocheng/toolkit/UpdateAsset$Progress;)V

    .line 215
    invoke-direct {p0, p2, p1}, Lcom/dubaocheng/toolkit/AppUpdates;->checkPackage(Ljava/io/File;Lcom/dubaocheng/toolkit/UpdateAsset;)V
    :try_end_0
    .catch Ljava/lang/Exception; {:try_start_0 .. :try_end_0} :catch_0

    const/4 p1, 0x1

    goto :goto_0

    :catch_0
    const/4 p1, 0x0

    .line 219
    :goto_0
    iget-object v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->activity:Lcom/dubaocheng/toolkit/MainActivity;

    new-instance v1, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda22;

    invoke-direct {v1, p0, p1, p2}, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda22;-><init>(Lcom/dubaocheng/toolkit/AppUpdates;ZLjava/io/File;)V

    invoke-virtual {v0, v1}, Lcom/dubaocheng/toolkit/MainActivity;->runOnUiThread(Ljava/lang/Runnable;)V

    return-void
.end method

.method synthetic lambda$16$com-dubaocheng-toolkit-AppUpdates(J)Z
    .locals 0

    .line 214
    invoke-direct {p0}, Lcom/dubaocheng/toolkit/AppUpdates;->live()Z

    move-result p1

    return p1
.end method

.method synthetic lambda$17$com-dubaocheng-toolkit-AppUpdates(ZLjava/io/File;)V
    .locals 2

    .line 0
    const/4 v0, 0x0

    .line 220
    iput-boolean v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->busy:Z

    .line 221
    invoke-direct {p0}, Lcom/dubaocheng/toolkit/AppUpdates;->dismiss()V

    .line 222
    invoke-direct {p0}, Lcom/dubaocheng/toolkit/AppUpdates;->live()Z

    move-result v0

    if-nez v0, :cond_0

    return-void

    :cond_0
    if-nez p1, :cond_1

    .line 224
    invoke-virtual {p2}, Ljava/io/File;->delete()Z

    const/4 p1, 0x0

    iput-object p1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->ready:Ljava/io/File;

    .line 225
    const-string p1, "\u5df2\u4fdd\u5b58\u7684\u5b89\u88c5\u5305\u672a\u901a\u8fc7\u6821\u9a8c\u3002\u8bf7\u91cd\u65b0\u68c0\u67e5\u66f4\u65b0\u3002"

    invoke-direct {p0, p1}, Lcom/dubaocheng/toolkit/AppUpdates;->installHelp(Ljava/lang/String;)V

    return-void

    .line 228
    :cond_1
    iget-boolean p1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->foreground:Z

    if-nez p1, :cond_2

    return-void

    .line 230
    :cond_2
    :try_start_0
    invoke-static {p2}, Lcom/dubaocheng/toolkit/UpdatePackageProvider;->uri(Ljava/io/File;)Landroid/net/Uri;

    move-result-object p1

    .line 231
    new-instance p2, Landroid/content/Intent;

    const-string v0, "android.intent.action.INSTALL_PACKAGE"

    invoke-direct {p2, v0}, Landroid/content/Intent;-><init>(Ljava/lang/String;)V

    .line 232
    const-string v0, "application/vnd.android.package-archive"

    invoke-virtual {p2, p1, v0}, Landroid/content/Intent;->setDataAndType(Landroid/net/Uri;Ljava/lang/String;)Landroid/content/Intent;

    move-result-object p2

    const/4 v0, 0x1

    .line 233
    invoke-virtual {p2, v0}, Landroid/content/Intent;->addFlags(I)Landroid/content/Intent;

    move-result-object p2

    .line 234
    const-string v1, "\u6f7cChat \u66f4\u65b0"

    invoke-static {v1, p1}, Landroid/content/ClipData;->newRawUri(Ljava/lang/CharSequence;Landroid/net/Uri;)Landroid/content/ClipData;

    move-result-object p1

    invoke-virtual {p2, p1}, Landroid/content/Intent;->setClipData(Landroid/content/ClipData;)V

    .line 236
    iget-object p1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->activity:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-virtual {p1, p2}, Lcom/dubaocheng/toolkit/MainActivity;->startActivity(Landroid/content/Intent;)V

    .line 237
    iput-boolean v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->openedInstaller:Z
    :try_end_0
    .catch Ljava/lang/RuntimeException; {:try_start_0 .. :try_end_0} :catch_0

    goto :goto_0

    .line 239
    :catch_0
    const-string p1, "\u7cfb\u7edf\u6ca1\u6709\u63a5\u53d7\u5b89\u88c5\u8bf7\u6c42\u3002\u4f60\u53ef\u4ee5\u91cd\u8bd5\uff0c\u6216\u4ece\u5b98\u7f51\u4e0b\u8f7d\u540e\u8986\u76d6\u5b89\u88c5\u3002"

    invoke-direct {p0, p1}, Lcom/dubaocheng/toolkit/AppUpdates;->installHelp(Ljava/lang/String;)V

    :goto_0
    return-void
.end method

.method synthetic lambda$18$com-dubaocheng-toolkit-AppUpdates(Landroid/content/DialogInterface;I)V
    .locals 0

    .line 248
    iget-object p1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->activity:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-virtual {p1}, Lcom/dubaocheng/toolkit/MainActivity;->getWindow()Landroid/view/Window;

    move-result-object p1

    invoke-virtual {p1}, Landroid/view/Window;->getDecorView()Landroid/view/View;

    move-result-object p1

    new-instance p2, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda4;

    invoke-direct {p2, p0}, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda4;-><init>(Lcom/dubaocheng/toolkit/AppUpdates;)V

    invoke-virtual {p1, p2}, Landroid/view/View;->post(Ljava/lang/Runnable;)Z

    return-void
.end method

.method synthetic lambda$2$com-dubaocheng-toolkit-AppUpdates(Landroid/app/AlertDialog;Landroid/content/DialogInterface;)V
    .locals 0

    .line 111
    iget-object p2, p0, Lcom/dubaocheng/toolkit/AppUpdates;->dialog:Landroid/app/AlertDialog;

    if-ne p2, p1, :cond_0

    const/4 p1, 0x0

    iput-object p1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->dialog:Landroid/app/AlertDialog;

    iput-object p1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->bar:Landroid/widget/ProgressBar;

    :cond_0
    return-void
.end method

.method synthetic lambda$20$com-dubaocheng-toolkit-AppUpdates(Lcom/dubaocheng/toolkit/UpdateAsset;Landroid/content/DialogInterface;I)V
    .locals 1

    .line 250
    :try_start_0
    iget-object p2, p0, Lcom/dubaocheng/toolkit/AppUpdates;->activity:Lcom/dubaocheng/toolkit/MainActivity;

    new-instance p3, Landroid/content/Intent;

    const-string v0, "android.intent.action.VIEW"

    iget-object p1, p1, Lcom/dubaocheng/toolkit/UpdateAsset;->url:Ljava/lang/String;

    invoke-static {p1}, Landroid/net/Uri;->parse(Ljava/lang/String;)Landroid/net/Uri;

    move-result-object p1

    invoke-direct {p3, v0, p1}, Landroid/content/Intent;-><init>(Ljava/lang/String;Landroid/net/Uri;)V

    invoke-virtual {p2, p3}, Lcom/dubaocheng/toolkit/MainActivity;->startActivity(Landroid/content/Intent;)V
    :try_end_0
    .catch Ljava/lang/RuntimeException; {:try_start_0 .. :try_end_0} :catch_0

    goto :goto_0

    .line 251
    :catch_0
    const-string p1, "\u6ca1\u6709\u53ef\u7528\u7684\u6d4f\u89c8\u5668"

    invoke-direct {p0, p1}, Lcom/dubaocheng/toolkit/AppUpdates;->toast(Ljava/lang/String;)V

    :goto_0
    return-void
.end method

.method synthetic lambda$3$com-dubaocheng-toolkit-AppUpdates(Lcom/dubaocheng/toolkit/UpdateAsset;Landroid/content/DialogInterface;I)V
    .locals 0

    .line 120
    iget-object p2, p0, Lcom/dubaocheng/toolkit/AppUpdates;->activity:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-virtual {p2}, Lcom/dubaocheng/toolkit/MainActivity;->getWindow()Landroid/view/Window;

    move-result-object p2

    invoke-virtual {p2}, Landroid/view/Window;->getDecorView()Landroid/view/View;

    move-result-object p2

    new-instance p3, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda6;

    invoke-direct {p3, p0, p1}, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda6;-><init>(Lcom/dubaocheng/toolkit/AppUpdates;Lcom/dubaocheng/toolkit/UpdateAsset;)V

    invoke-virtual {p2, p3}, Landroid/view/View;->post(Ljava/lang/Runnable;)Z

    return-void
.end method

.method synthetic lambda$4$com-dubaocheng-toolkit-AppUpdates(Lcom/dubaocheng/toolkit/UpdateAsset;)V
    .locals 0

    .line 120
    invoke-direct {p0, p1}, Lcom/dubaocheng/toolkit/AppUpdates;->download(Lcom/dubaocheng/toolkit/UpdateAsset;)V

    return-void
.end method

.method synthetic lambda$5$com-dubaocheng-toolkit-AppUpdates(Landroid/content/DialogInterface;I)V
    .locals 0

    .line 0
    const/4 p1, 0x1

    .line 127
    iput-boolean p1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->cancel:Z

    return-void
.end method

.method synthetic lambda$6$com-dubaocheng-toolkit-AppUpdates(Lcom/dubaocheng/toolkit/UpdateAsset;)V
    .locals 12

    .line 0
    const/4 v0, -0x1

    .line 134
    filled-new-array {v0}, [I

    move-result-object v0

    const/4 v1, 0x0

    const/4 v2, 0x0

    .line 136
    :try_start_0
    new-instance v3, Ljava/io/File;

    iget-object v4, p0, Lcom/dubaocheng/toolkit/AppUpdates;->activity:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-virtual {v4}, Lcom/dubaocheng/toolkit/MainActivity;->getCacheDir()Ljava/io/File;

    move-result-object v4

    const-string v5, "tongchat-updates"

    invoke-direct {v3, v4, v5}, Ljava/io/File;-><init>(Ljava/io/File;Ljava/lang/String;)V

    .line 137
    invoke-virtual {v3}, Ljava/io/File;->isDirectory()Z

    move-result v4

    if-nez v4, :cond_1

    invoke-virtual {v3}, Ljava/io/File;->mkdirs()Z

    move-result v4

    if-eqz v4, :cond_0

    goto :goto_0

    :cond_0
    new-instance v0, Ljava/io/IOException;

    const-string v3, "cache"

    invoke-direct {v0, v3}, Ljava/io/IOException;-><init>(Ljava/lang/String;)V

    throw v0

    .line 138
    :cond_1
    :goto_0
    invoke-virtual {v3}, Ljava/io/File;->listFiles()[Ljava/io/File;

    move-result-object v4

    if-nez v4, :cond_2

    new-array v4, v2, [Ljava/io/File;

    goto :goto_1

    :cond_2
    invoke-virtual {v3}, Ljava/io/File;->listFiles()[Ljava/io/File;

    move-result-object v4

    :goto_1
    array-length v5, v4

    move v6, v2

    :goto_2
    if-lt v6, v5, :cond_5

    .line 140
    invoke-virtual {v3}, Ljava/io/File;->getUsableSpace()J

    move-result-wide v4

    iget-wide v6, p1, Lcom/dubaocheng/toolkit/UpdateAsset;->size:J

    const-wide/16 v8, 0x2

    mul-long/2addr v6, v8

    const-wide/32 v8, 0xa00000

    add-long/2addr v6, v8

    cmp-long v4, v4, v6

    if-ltz v4, :cond_4

    .line 141
    new-instance v4, Ljava/io/File;

    new-instance v5, Ljava/lang/StringBuilder;

    const-string v6, "candidate-"

    invoke-direct {v5, v6}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    invoke-static {}, Ljava/util/UUID;->randomUUID()Ljava/util/UUID;

    move-result-object v6

    invoke-virtual {v5, v6}, Ljava/lang/StringBuilder;->append(Ljava/lang/Object;)Ljava/lang/StringBuilder;

    const-string v6, ".apk"

    invoke-virtual {v5, v6}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    invoke-virtual {v5}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v5

    invoke-direct {v4, v3, v5}, Ljava/io/File;-><init>(Ljava/io/File;Ljava/lang/String;)V
    :try_end_0
    .catch Ljava/lang/Exception; {:try_start_0 .. :try_end_0} :catch_0

    .line 142
    :try_start_1
    invoke-virtual {v4}, Ljava/io/File;->createNewFile()Z

    move-result v3

    if-eqz v3, :cond_3

    .line 143
    new-instance v3, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda7;

    invoke-direct {v3, p0, p1, v0}, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda7;-><init>(Lcom/dubaocheng/toolkit/AppUpdates;Lcom/dubaocheng/toolkit/UpdateAsset;[I)V

    invoke-virtual {p1, v4, v3}, Lcom/dubaocheng/toolkit/UpdateAsset;->fetch(Ljava/io/File;Lcom/dubaocheng/toolkit/UpdateAsset$Progress;)V

    .line 151
    invoke-direct {p0, v4, p1}, Lcom/dubaocheng/toolkit/AppUpdates;->checkPackage(Ljava/io/File;Lcom/dubaocheng/toolkit/UpdateAsset;)V

    .line 152
    iget-boolean v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->cancel:Z

    if-nez v0, :cond_7

    invoke-direct {p0}, Lcom/dubaocheng/toolkit/AppUpdates;->live()Z

    move-result v0

    if-eqz v0, :cond_7

    const/4 v0, 0x1

    move v2, v0

    goto :goto_3

    .line 142
    :cond_3
    new-instance v0, Ljava/io/IOException;

    const-string v3, "cache filename"

    invoke-direct {v0, v3}, Ljava/io/IOException;-><init>(Ljava/lang/String;)V

    throw v0
    :try_end_1
    .catch Ljava/lang/Exception; {:try_start_1 .. :try_end_1} :catch_1

    .line 140
    :cond_4
    :try_start_2
    new-instance v0, Ljava/io/IOException;

    const-string v3, "space"

    invoke-direct {v0, v3}, Ljava/io/IOException;-><init>(Ljava/lang/String;)V

    throw v0

    .line 138
    :cond_5
    aget-object v7, v4, v6

    .line 139
    invoke-virtual {v7}, Ljava/io/File;->isFile()Z

    move-result v8

    if-eqz v8, :cond_6

    invoke-static {}, Ljava/lang/System;->currentTimeMillis()J

    move-result-wide v8

    invoke-virtual {v7}, Ljava/io/File;->lastModified()J

    move-result-wide v10

    sub-long/2addr v8, v10

    const-wide/32 v10, 0x5265c00

    cmp-long v8, v8, v10

    if-lez v8, :cond_6

    invoke-virtual {v7}, Ljava/io/File;->delete()Z
    :try_end_2
    .catch Ljava/lang/Exception; {:try_start_2 .. :try_end_2} :catch_0

    :cond_6
    add-int/lit8 v6, v6, 0x1

    goto :goto_2

    :catch_0
    move-object v4, v1

    :catch_1
    :cond_7
    :goto_3
    if-nez v2, :cond_8

    if-eqz v4, :cond_8

    .line 154
    invoke-virtual {v4}, Ljava/io/File;->delete()Z

    :cond_8
    if-eqz v2, :cond_9

    move-object v1, v4

    .line 156
    :cond_9
    iget-object v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->activity:Lcom/dubaocheng/toolkit/MainActivity;

    new-instance v2, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda8;

    invoke-direct {v2, p0, v1, p1}, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda8;-><init>(Lcom/dubaocheng/toolkit/AppUpdates;Ljava/io/File;Lcom/dubaocheng/toolkit/UpdateAsset;)V

    invoke-virtual {v0, v2}, Lcom/dubaocheng/toolkit/MainActivity;->runOnUiThread(Ljava/lang/Runnable;)V

    return-void
.end method

.method synthetic lambda$7$com-dubaocheng-toolkit-AppUpdates(Lcom/dubaocheng/toolkit/UpdateAsset;[IJ)Z
    .locals 2

    .line 0
    const-wide/16 v0, 0x64

    mul-long/2addr p3, v0

    .line 144
    iget-wide v0, p1, Lcom/dubaocheng/toolkit/UpdateAsset;->size:J

    div-long/2addr p3, v0

    long-to-int p1, p3

    const/4 p3, 0x0

    .line 145
    aget p4, p2, p3

    if-eq p1, p4, :cond_0

    .line 146
    aput p1, p2, p3

    .line 147
    iget-object p2, p0, Lcom/dubaocheng/toolkit/AppUpdates;->activity:Lcom/dubaocheng/toolkit/MainActivity;

    new-instance p4, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda10;

    invoke-direct {p4, p0, p1}, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda10;-><init>(Lcom/dubaocheng/toolkit/AppUpdates;I)V

    invoke-virtual {p2, p4}, Lcom/dubaocheng/toolkit/MainActivity;->runOnUiThread(Ljava/lang/Runnable;)V

    .line 149
    :cond_0
    iget-boolean p1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->cancel:Z

    if-nez p1, :cond_1

    invoke-direct {p0}, Lcom/dubaocheng/toolkit/AppUpdates;->live()Z

    move-result p1

    if-eqz p1, :cond_1

    const/4 p1, 0x1

    return p1

    :cond_1
    return p3
.end method

.method synthetic lambda$8$com-dubaocheng-toolkit-AppUpdates(I)V
    .locals 1

    .line 147
    iput p1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->lastPercent:I

    iget-object v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->bar:Landroid/widget/ProgressBar;

    if-eqz v0, :cond_0

    invoke-virtual {v0, p1}, Landroid/widget/ProgressBar;->setProgress(I)V

    :cond_0
    return-void
.end method

.method synthetic lambda$9$com-dubaocheng-toolkit-AppUpdates(Ljava/io/File;Lcom/dubaocheng/toolkit/UpdateAsset;)V
    .locals 2

    .line 0
    const/4 v0, 0x0

    .line 157
    iput-boolean v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->busy:Z

    .line 158
    invoke-direct {p0}, Lcom/dubaocheng/toolkit/AppUpdates;->dismiss()V

    .line 159
    invoke-direct {p0}, Lcom/dubaocheng/toolkit/AppUpdates;->live()Z

    move-result v0

    if-nez v0, :cond_1

    if-eqz p1, :cond_0

    invoke-virtual {p1}, Ljava/io/File;->delete()Z

    :cond_0
    return-void

    :cond_1
    if-eqz p1, :cond_2

    .line 160
    iput-object p1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->ready:Ljava/io/File;

    invoke-direct {p0}, Lcom/dubaocheng/toolkit/AppUpdates;->offerInstall()V

    return-void

    .line 161
    :cond_2
    iget-boolean p1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->cancel:Z

    if-nez p1, :cond_3

    iget-boolean p1, p0, Lcom/dubaocheng/toolkit/AppUpdates;->foreground:Z

    if-eqz p1, :cond_3

    new-instance p1, Landroid/app/AlertDialog$Builder;

    iget-object v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->activity:Lcom/dubaocheng/toolkit/MainActivity;

    invoke-direct {p1, v0}, Landroid/app/AlertDialog$Builder;-><init>(Landroid/content/Context;)V

    const-string v0, "\u66f4\u65b0\u672a\u4e0b\u8f7d\u5b8c\u6210"

    invoke-virtual {p1, v0}, Landroid/app/AlertDialog$Builder;->setTitle(Ljava/lang/CharSequence;)Landroid/app/AlertDialog$Builder;

    move-result-object p1

    .line 162
    const-string v0, "\u4e0b\u8f7d\u4e2d\u65ad\u3001\u5b89\u88c5\u5305\u6821\u9a8c\u5931\u8d25\u6216\u5b58\u50a8\u7a7a\u95f4\u4e0d\u8db3\u3002\u6ca1\u6709\u5b89\u88c5\u4efb\u4f55\u6587\u4ef6\uff0c\u8bf7\u7a0d\u540e\u91cd\u8bd5\u3002"

    invoke-virtual {p1, v0}, Landroid/app/AlertDialog$Builder;->setMessage(Ljava/lang/CharSequence;)Landroid/app/AlertDialog$Builder;

    move-result-object p1

    .line 163
    const-string v0, "\u53d6\u6d88"

    const/4 v1, 0x0

    invoke-virtual {p1, v0, v1}, Landroid/app/AlertDialog$Builder;->setNegativeButton(Ljava/lang/CharSequence;Landroid/content/DialogInterface$OnClickListener;)Landroid/app/AlertDialog$Builder;

    move-result-object p1

    new-instance v0, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda9;

    invoke-direct {v0, p0, p2}, Lcom/dubaocheng/toolkit/AppUpdates$$ExternalSyntheticLambda9;-><init>(Lcom/dubaocheng/toolkit/AppUpdates;Lcom/dubaocheng/toolkit/UpdateAsset;)V

    const-string p2, "\u91cd\u8bd5"

    invoke-virtual {p1, p2, v0}, Landroid/app/AlertDialog$Builder;->setPositiveButton(Ljava/lang/CharSequence;Landroid/content/DialogInterface$OnClickListener;)Landroid/app/AlertDialog$Builder;

    move-result-object p1

    .line 161
    invoke-direct {p0, p1}, Lcom/dubaocheng/toolkit/AppUpdates;->open(Landroid/app/AlertDialog$Builder;)V

    :cond_3
    return-void
.end method

.method retryUpdateDownload(Lcom/dubaocheng/toolkit/UpdateAsset;)V
    .locals 0
    invoke-direct {p0, p1}, Lcom/dubaocheng/toolkit/AppUpdates;->download(Lcom/dubaocheng/toolkit/UpdateAsset;)V
    return-void
.end method

.method onBackground()V
    .locals 1

    const/4 v0, 0x0

    .line 104
    iput-boolean v0, p0, Lcom/dubaocheng/toolkit/AppUpdates;->foreground:Z

    invoke-static {p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->onBackground(Lcom/dubaocheng/toolkit/AppUpdates;)V

    invoke-direct {p0}, Lcom/dubaocheng/toolkit/AppUpdates;->dismiss()V

    return-void
.end method

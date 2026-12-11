.class final Lcom/dubaocheng/toolkit/UpdateBackground;
.super Ljava/lang/Object;
.source "UpdateBackground.java"


# annotations
.annotation system Ldalvik/annotation/MemberClasses;
    value = {
        Lcom/dubaocheng/toolkit/UpdateBackground$Record;,
        Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;
    }
.end annotation


# static fields
.field static final CHANNEL:Ljava/lang/String; = "tongchat_verified_updates"

.field private static final HELP:Ljava/lang/String; = "\u5373\u5c06\u5f00\u59cb\u66f4\u65b0\uff0c\u66f4\u65b0\u5982\u9047\u5230\u95ee\u9898\u8bf7\u54a8\u8be2 AI \u5ba2\u670d"

.field static final JOB:I = 0x24b52

.field private static final NEXT:Ljava/lang/Runnable;

.field static final NOTICE:I = 0x24b53

.field static final OPEN_ACTION:Ljava/lang/String; = "com.dubaocheng.toolkit.OPEN_VERIFIED_UPDATE"

.field private static final READ:Ljava/util/concurrent/Executor;

.field private static final STORE:Ljava/lang/String; = "tongchat_background_updates"

.field private static final TTL:J = 0xa4cb800L

.field private static final UI:Landroid/os/Handler;

.field private static final VERIFYING:Ljava/util/concurrent/atomic/AtomicLong;

.field private static detail:Landroid/widget/TextView;

.field private static failureShown:J

.field private static force:Z

.field private static generation:I

.field private static hidden:J

.field private static owner:Ljava/lang/ref/WeakReference;
    .annotation system Ldalvik/annotation/Signature;
        value = {
            "Ljava/lang/ref/WeakReference<",
            "Lcom/dubaocheng/toolkit/AppUpdates;",
            ">;"
        }
    .end annotation
.end field

.field private static polling:Z

.field private static progress:Landroid/widget/ProgressBar;

.field private static shown:J

.field private static statusDialog:Landroid/app/AlertDialog;

.field private static visible:Ljava/lang/ref/WeakReference;
    .annotation system Ldalvik/annotation/Signature;
        value = {
            "Ljava/lang/ref/WeakReference<",
            "Lcom/dubaocheng/toolkit/MainActivity;",
            ">;"
        }
    .end annotation
.end field


# direct methods
.method static constructor <clinit>()V
    .locals 4

    .line 23
    new-instance v0, Ljava/lang/ref/WeakReference;

    const/4 v1, 0x0

    invoke-direct {v0, v1}, Ljava/lang/ref/WeakReference;-><init>(Ljava/lang/Object;)V

    sput-object v0, Lcom/dubaocheng/toolkit/UpdateBackground;->owner:Ljava/lang/ref/WeakReference;

    .line 25
    new-instance v0, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda11;

    invoke-direct {v0}, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda11;-><init>()V

    invoke-static {v0}, Ljava/util/concurrent/Executors;->newSingleThreadExecutor(Ljava/util/concurrent/ThreadFactory;)Ljava/util/concurrent/ExecutorService;

    move-result-object v0

    sput-object v0, Lcom/dubaocheng/toolkit/UpdateBackground;->READ:Ljava/util/concurrent/Executor;

    .line 26
    new-instance v0, Ljava/util/concurrent/atomic/AtomicLong;

    const-wide/16 v2, -0x1

    invoke-direct {v0, v2, v3}, Ljava/util/concurrent/atomic/AtomicLong;-><init>(J)V

    sput-object v0, Lcom/dubaocheng/toolkit/UpdateBackground;->VERIFYING:Ljava/util/concurrent/atomic/AtomicLong;

    .line 27
    new-instance v0, Ljava/lang/ref/WeakReference;

    invoke-direct {v0, v1}, Ljava/lang/ref/WeakReference;-><init>(Ljava/lang/Object;)V

    sput-object v0, Lcom/dubaocheng/toolkit/UpdateBackground;->visible:Ljava/lang/ref/WeakReference;

    .line 28
    sput-wide v2, Lcom/dubaocheng/toolkit/UpdateBackground;->shown:J

    sput-wide v2, Lcom/dubaocheng/toolkit/UpdateBackground;->hidden:J

    sput-wide v2, Lcom/dubaocheng/toolkit/UpdateBackground;->failureShown:J

    .line 34
    new-instance v0, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda12;

    invoke-direct {v0}, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda12;-><init>()V

    sput-object v0, Lcom/dubaocheng/toolkit/UpdateBackground;->NEXT:Ljava/lang/Runnable;

    .line 35
    new-instance v0, Landroid/os/Handler;

    invoke-static {}, Landroid/os/Looper;->getMainLooper()Landroid/os/Looper;

    move-result-object v1

    invoke-direct {v0, v1}, Landroid/os/Handler;-><init>(Landroid/os/Looper;)V

    sput-object v0, Lcom/dubaocheng/toolkit/UpdateBackground;->UI:Landroid/os/Handler;

    return-void
.end method

.method constructor <init>()V
    .locals 0

    .line 17
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    return-void
.end method

.method static addSetting(Lcom/dubaocheng/toolkit/MainActivity;Landroid/widget/LinearLayout;)V
    .locals 4

    .line 46
    new-instance v0, Landroid/widget/LinearLayout;

    invoke-direct {v0, p0}, Landroid/widget/LinearLayout;-><init>(Landroid/content/Context;)V

    const/4 v1, 0x1

    invoke-virtual {v0, v1}, Landroid/widget/LinearLayout;->setOrientation(I)V

    .line 47
    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/MainActivity;->getResources()Landroid/content/res/Resources;

    move-result-object v1

    invoke-virtual {v1}, Landroid/content/res/Resources;->getDisplayMetrics()Landroid/util/DisplayMetrics;

    move-result-object v1

    iget v1, v1, Landroid/util/DisplayMetrics;->density:F

    const/high16 v2, 0x41600000    # 14.0f

    mul-float/2addr v1, v2

    float-to-int v1, v1

    .line 48
    invoke-virtual {v0, v1, v1, v1, v1}, Landroid/widget/LinearLayout;->setPadding(IIII)V

    .line 49
    new-instance v1, Landroid/widget/Switch;

    invoke-direct {v1, p0}, Landroid/widget/Switch;-><init>(Landroid/content/Context;)V

    const-string v2, "\u81ea\u52a8\u540e\u53f0\u4e0b\u8f7d\u66f4\u65b0"

    invoke-virtual {v1, v2}, Landroid/widget/Switch;->setText(Ljava/lang/CharSequence;)V

    invoke-static {p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->opted(Landroid/content/Context;)Z

    move-result v2

    invoke-virtual {v1, v2}, Landroid/widget/Switch;->setChecked(Z)V

    .line 50
    new-instance v2, Landroid/widget/TextView;

    invoke-direct {v2, p0}, Landroid/widget/TextView;-><init>(Landroid/content/Context;)V

    const-string v3, "\u5f00\u542f\u540e\uff0c\u65b0\u7248\u672c\u4f1a\u5728\u540e\u53f0\u4e0b\u8f7d\u3002\u53ef\u5728\u901a\u77e5\u680f\u6216\u300c\u5173\u4e8e\u6f7cChat \u2192 \u68c0\u67e5\u66f4\u65b0\u300d\u67e5\u770b\u8fdb\u5ea6\u3002\u6821\u9a8c\u901a\u8fc7\u540e\u7531\u4f60\u786e\u8ba4\u5b89\u88c5\u3002"

    invoke-virtual {v2, v3}, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V

    .line 51
    invoke-virtual {v0, v1}, Landroid/widget/LinearLayout;->addView(Landroid/view/View;)V

    invoke-virtual {v0, v2}, Landroid/widget/LinearLayout;->addView(Landroid/view/View;)V

    invoke-virtual {p1, v0}, Landroid/widget/LinearLayout;->addView(Landroid/view/View;)V

    .line 52
    new-instance p1, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda4;

    invoke-direct {p1, p0}, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda4;-><init>(Lcom/dubaocheng/toolkit/MainActivity;)V

    invoke-virtual {v1, p1}, Landroid/widget/Switch;->setOnCheckedChangeListener(Landroid/widget/CompoundButton$OnCheckedChangeListener;)V

    .line 57
    return-void
.end method

.method private static checkPackage(Landroid/content/Context;Ljava/io/File;Lcom/dubaocheng/toolkit/UpdateAsset;)V
    .locals 6
    .annotation system Ldalvik/annotation/Throws;
        value = {
            Ljava/lang/Exception;
        }
    .end annotation

    .line 325
    invoke-virtual {p0}, Landroid/content/Context;->getPackageManager()Landroid/content/pm/PackageManager;

    move-result-object v0

    sget v1, Landroid/os/Build$VERSION;->SDK_INT:I

    const/16 v2, 0x1c

    if-lt v1, v2, :cond_0

    const/high16 v1, 0x8000000

    goto :goto_0

    :cond_0
    const/16 v1, 0x40

    .line 326
    :goto_0
    invoke-virtual {p0}, Landroid/content/Context;->getPackageName()Ljava/lang/String;

    move-result-object v3

    invoke-virtual {v0, v3, v1}, Landroid/content/pm/PackageManager;->getPackageInfo(Ljava/lang/String;I)Landroid/content/pm/PackageInfo;

    move-result-object v3

    invoke-virtual {p1}, Ljava/io/File;->getAbsolutePath()Ljava/lang/String;

    move-result-object p1

    invoke-virtual {v0, p1, v1}, Landroid/content/pm/PackageManager;->getPackageArchiveInfo(Ljava/lang/String;I)Landroid/content/pm/PackageInfo;

    move-result-object p1

    .line 327
    if-eqz p1, :cond_4

    invoke-virtual {p0}, Landroid/content/Context;->getPackageName()Ljava/lang/String;

    move-result-object p0

    iget-object v0, p1, Landroid/content/pm/PackageInfo;->packageName:Ljava/lang/String;

    invoke-virtual {p0, v0}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result p0

    if-eqz p0, :cond_4

    iget-wide v0, p2, Lcom/dubaocheng/toolkit/UpdateAsset;->code:J

    invoke-static {p1}, Lcom/dubaocheng/toolkit/UpdateBackground;->code(Landroid/content/pm/PackageInfo;)J

    move-result-wide v4

    cmp-long p0, v0, v4

    if-nez p0, :cond_4

    iget-wide v0, p2, Lcom/dubaocheng/toolkit/UpdateAsset;->code:J

    invoke-static {v3}, Lcom/dubaocheng/toolkit/UpdateBackground;->code(Landroid/content/pm/PackageInfo;)J

    move-result-wide v4

    cmp-long p0, v0, v4

    if-lez p0, :cond_4

    iget-object p0, p2, Lcom/dubaocheng/toolkit/UpdateAsset;->version:Ljava/lang/String;

    iget-object p2, p1, Landroid/content/pm/PackageInfo;->versionName:Ljava/lang/String;

    invoke-virtual {p0, p2}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result p0

    if-eqz p0, :cond_4

    .line 328
    sget p0, Landroid/os/Build$VERSION;->SDK_INT:I

    if-lt p0, v2, :cond_1

    iget-object p0, v3, Landroid/content/pm/PackageInfo;->signingInfo:Landroid/content/pm/SigningInfo;

    invoke-virtual {p0}, Landroid/content/pm/SigningInfo;->getApkContentsSigners()[Landroid/content/pm/Signature;

    move-result-object p0

    goto :goto_1

    :cond_1
    iget-object p0, v3, Landroid/content/pm/PackageInfo;->signatures:[Landroid/content/pm/Signature;

    .line 329
    :goto_1
    sget p2, Landroid/os/Build$VERSION;->SDK_INT:I

    if-lt p2, v2, :cond_2

    iget-object p1, p1, Landroid/content/pm/PackageInfo;->signingInfo:Landroid/content/pm/SigningInfo;

    invoke-virtual {p1}, Landroid/content/pm/SigningInfo;->getApkContentsSigners()[Landroid/content/pm/Signature;

    move-result-object p1

    goto :goto_2

    :cond_2
    iget-object p1, p1, Landroid/content/pm/PackageInfo;->signatures:[Landroid/content/pm/Signature;

    .line 330
    :goto_2
    if-eqz p0, :cond_3

    array-length p2, p0

    const/4 v0, 0x1

    if-ne p2, v0, :cond_3

    invoke-static {p0, p1}, Ljava/util/Arrays;->equals([Ljava/lang/Object;[Ljava/lang/Object;)Z

    move-result p0

    if-eqz p0, :cond_3

    .line 331
    return-void

    .line 330
    :cond_3
    new-instance p0, Ljava/io/IOException;

    invoke-direct {p0}, Ljava/io/IOException;-><init>()V

    throw p0

    .line 327
    :cond_4
    new-instance p0, Ljava/io/IOException;

    invoke-direct {p0}, Ljava/io/IOException;-><init>()V

    throw p0
.end method

.method private static declared-synchronized cleanup(Landroid/content/Context;Lcom/dubaocheng/toolkit/UpdateBackground$Record;Z)V
    .locals 5

    const-class v0, Lcom/dubaocheng/toolkit/UpdateBackground;

    monitor-enter v0

    .line 345
    if-eqz p1, :cond_5

    :try_start_0
    iget-wide v1, p1, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->id:J

    const-wide/16 v3, 0x0

    cmp-long v1, v1, v3

    if-gez v1, :cond_0

    goto :goto_3

    .line 346
    :cond_0
    invoke-static {p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->record(Landroid/content/Context;)Lcom/dubaocheng/toolkit/UpdateBackground$Record;

    move-result-object v1

    .line 347
    if-eqz v1, :cond_4

    iget-wide v1, v1, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->id:J

    iget-wide v3, p1, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->id:J

    cmp-long v1, v1, v3

    if-eqz v1, :cond_1

    goto :goto_2

    .line 348
    :cond_1
    iget-object v1, p1, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->name:Ljava/lang/String;

    const-string v2, "candidate-[0-9a-f-]{36}\\.apk"

    invoke-virtual {v1, v2}, Ljava/lang/String;->matches(Ljava/lang/String;)Z

    move-result v1

    if-eqz v1, :cond_2

    invoke-static {p0, p1}, Lcom/dubaocheng/toolkit/UpdateBackground;->saved(Landroid/content/Context;Lcom/dubaocheng/toolkit/UpdateBackground$Record;)Ljava/io/File;

    move-result-object v1

    invoke-virtual {v1}, Ljava/io/File;->delete()Z
    :try_end_0
    .catchall {:try_start_0 .. :try_end_0} :catchall_0

    .line 349
    :cond_2
    :try_start_1
    invoke-static {p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->dm(Landroid/content/Context;)Landroid/app/DownloadManager;

    move-result-object v1

    iget-wide v2, p1, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->id:J

    const/4 p1, 0x1

    new-array p1, p1, [J

    const/4 v4, 0x0

    aput-wide v2, p1, v4

    invoke-virtual {v1, p1}, Landroid/app/DownloadManager;->remove([J)I
    :try_end_1
    .catch Ljava/lang/RuntimeException; {:try_start_1 .. :try_end_1} :catch_0
    .catchall {:try_start_1 .. :try_end_1} :catchall_0

    goto :goto_0

    :catch_0
    move-exception p1

    .line 350
    :goto_0
    :try_start_2
    invoke-static {p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->prefs(Landroid/content/Context;)Landroid/content/SharedPreferences;

    move-result-object p1

    invoke-interface {p1}, Landroid/content/SharedPreferences;->edit()Landroid/content/SharedPreferences$Editor;

    move-result-object p1

    const-string v1, "id"

    invoke-interface {p1, v1}, Landroid/content/SharedPreferences$Editor;->remove(Ljava/lang/String;)Landroid/content/SharedPreferences$Editor;

    move-result-object p1

    const-string v1, "failed_id"

    invoke-interface {p1, v1}, Landroid/content/SharedPreferences$Editor;->remove(Ljava/lang/String;)Landroid/content/SharedPreferences$Editor;

    move-result-object p1

    const-string v1, "name"

    invoke-interface {p1, v1}, Landroid/content/SharedPreferences$Editor;->remove(Ljava/lang/String;)Landroid/content/SharedPreferences$Editor;

    move-result-object p1

    const-string v1, "ready"

    invoke-interface {p1, v1}, Landroid/content/SharedPreferences$Editor;->remove(Ljava/lang/String;)Landroid/content/SharedPreferences$Editor;

    move-result-object p1

    invoke-interface {p1}, Landroid/content/SharedPreferences$Editor;->commit()Z
    :try_end_2
    .catchall {:try_start_2 .. :try_end_2} :catchall_0

    .line 351
    if-nez p2, :cond_3

    :try_start_3
    invoke-static {p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->nm(Landroid/content/Context;)Landroid/app/NotificationManager;

    move-result-object p0

    const p1, 0x24b53

    invoke-virtual {p0, p1}, Landroid/app/NotificationManager;->cancel(I)V
    :try_end_3
    .catch Ljava/lang/RuntimeException; {:try_start_3 .. :try_end_3} :catch_1
    .catchall {:try_start_3 .. :try_end_3} :catchall_0

    goto :goto_1

    :catch_1
    move-exception p0

    .line 352
    :cond_3
    :goto_1
    monitor-exit v0

    return-void

    .line 347
    :cond_4
    :goto_2
    monitor-exit v0

    return-void

    .line 344
    :catchall_0
    move-exception p0

    monitor-exit v0

    throw p0

    .line 345
    :cond_5
    :goto_3
    monitor-exit v0

    return-void
.end method

.method private static closeStatus()V
    .locals 2

    .line 215
    sget-object v0, Lcom/dubaocheng/toolkit/UpdateBackground;->statusDialog:Landroid/app/AlertDialog;

    .line 216
    const/4 v1, 0x0

    sput-object v1, Lcom/dubaocheng/toolkit/UpdateBackground;->statusDialog:Landroid/app/AlertDialog;

    sput-object v1, Lcom/dubaocheng/toolkit/UpdateBackground;->progress:Landroid/widget/ProgressBar;

    sput-object v1, Lcom/dubaocheng/toolkit/UpdateBackground;->detail:Landroid/widget/TextView;

    .line 217
    if-eqz v0, :cond_0

    invoke-virtual {v0}, Landroid/app/AlertDialog;->isShowing()Z

    move-result v1

    if-eqz v1, :cond_0

    invoke-virtual {v0}, Landroid/app/AlertDialog;->dismiss()V

    .line 218
    :cond_0
    return-void
.end method

.method private static code(Landroid/content/pm/PackageInfo;)J
    .locals 2

    .line 39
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

.method static complete(Landroid/content/Context;J)V
    .locals 3

    .line 253
    invoke-static {p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->record(Landroid/content/Context;)Lcom/dubaocheng/toolkit/UpdateBackground$Record;

    move-result-object v0

    .line 254
    invoke-static {p0, v0}, Lcom/dubaocheng/toolkit/UpdateBackground;->valid(Landroid/content/Context;Lcom/dubaocheng/toolkit/UpdateBackground$Record;)Z

    move-result v1

    if-eqz v1, :cond_3

    iget-wide v1, v0, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->id:J

    cmp-long v1, v1, p1

    if-nez v1, :cond_3

    iget-boolean v1, v0, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->ready:Z

    if-nez v1, :cond_3

    iget-boolean v1, v0, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->failed:Z

    if-eqz v1, :cond_0

    goto :goto_0

    .line 255
    :cond_0
    invoke-static {p0, v0}, Lcom/dubaocheng/toolkit/UpdateBackground;->status(Landroid/content/Context;Lcom/dubaocheng/toolkit/UpdateBackground$Record;)Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;

    move-result-object v0

    .line 256
    iget v1, v0, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;->status:I

    const/16 v2, 0x8

    if-eq v1, v2, :cond_1

    iget v0, v0, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;->status:I

    const/16 v1, 0x10

    if-ne v0, v1, :cond_2

    .line 257
    :cond_1
    invoke-static {p0, p1, p2}, Lcom/dubaocheng/toolkit/UpdateBackground;->schedule(Landroid/content/Context;J)V

    .line 258
    sget-object p0, Lcom/dubaocheng/toolkit/UpdateBackground;->UI:Landroid/os/Handler;

    new-instance p1, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda7;

    invoke-direct {p1}, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda7;-><init>()V

    invoke-virtual {p0, p1}, Landroid/os/Handler;->post(Ljava/lang/Runnable;)Z

    .line 260
    :cond_2
    return-void

    .line 254
    :cond_3
    :goto_0
    return-void
.end method

.method private static current(Landroid/content/Context;)J
    .locals 2

    .line 41
    :try_start_0
    invoke-virtual {p0}, Landroid/content/Context;->getPackageManager()Landroid/content/pm/PackageManager;

    move-result-object v0

    invoke-virtual {p0}, Landroid/content/Context;->getPackageName()Ljava/lang/String;

    move-result-object p0

    const/4 v1, 0x0

    invoke-virtual {v0, p0, v1}, Landroid/content/pm/PackageManager;->getPackageInfo(Ljava/lang/String;I)Landroid/content/pm/PackageInfo;

    move-result-object p0

    invoke-static {p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->code(Landroid/content/pm/PackageInfo;)J

    move-result-wide v0
    :try_end_0
    .catch Landroid/content/pm/PackageManager$NameNotFoundException; {:try_start_0 .. :try_end_0} :catch_0

    return-wide v0

    .line 42
    :catch_0
    move-exception p0

    const-wide v0, 0x7fffffffffffffffL

    return-wide v0
.end method

.method private static dm(Landroid/content/Context;)Landroid/app/DownloadManager;
    .locals 1

    .line 37
    const-class v0, Landroid/app/DownloadManager;

    invoke-virtual {p0, v0}, Landroid/content/Context;->getSystemService(Ljava/lang/Class;)Ljava/lang/Object;

    move-result-object p0

    check-cast p0, Landroid/app/DownloadManager;

    return-object p0
.end method

.method private static drawProgress(Lcom/dubaocheng/toolkit/MainActivity;Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;)V
    .locals 9

    .line 220
    iget-object v0, p1, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;->record:Lcom/dubaocheng/toolkit/UpdateBackground$Record;

    .line 221
    sget-object v1, Lcom/dubaocheng/toolkit/UpdateBackground;->statusDialog:Landroid/app/AlertDialog;

    const/4 v2, -0x2

    const/4 v3, 0x1

    const/4 v4, 0x0

    if-nez v1, :cond_0

    .line 222
    new-instance v1, Landroid/widget/LinearLayout;

    invoke-direct {v1, p0}, Landroid/widget/LinearLayout;-><init>(Landroid/content/Context;)V

    .line 223
    invoke-virtual {v1, v3}, Landroid/widget/LinearLayout;->setOrientation(I)V

    .line 224
    invoke-virtual {p0}, Lcom/dubaocheng/toolkit/MainActivity;->getResources()Landroid/content/res/Resources;

    move-result-object v5

    invoke-virtual {v5}, Landroid/content/res/Resources;->getDisplayMetrics()Landroid/util/DisplayMetrics;

    move-result-object v5

    iget v5, v5, Landroid/util/DisplayMetrics;->density:F

    const/high16 v6, 0x41c00000    # 24.0f

    mul-float/2addr v5, v6

    float-to-int v5, v5

    .line 225
    div-int/lit8 v6, v5, 0x2

    invoke-virtual {v1, v5, v6, v5, v6}, Landroid/widget/LinearLayout;->setPadding(IIII)V

    .line 226
    new-instance v5, Landroid/widget/TextView;

    invoke-direct {v5, p0}, Landroid/widget/TextView;-><init>(Landroid/content/Context;)V

    sput-object v5, Lcom/dubaocheng/toolkit/UpdateBackground;->detail:Landroid/widget/TextView;

    .line 227
    sget-object v5, Lcom/dubaocheng/toolkit/UpdateBackground;->detail:Landroid/widget/TextView;

    invoke-virtual {v1, v5}, Landroid/widget/LinearLayout;->addView(Landroid/view/View;)V

    .line 228
    new-instance v5, Landroid/widget/ProgressBar;

    const/4 v7, 0x0

    const v8, 0x1010078

    invoke-direct {v5, p0, v7, v8}, Landroid/widget/ProgressBar;-><init>(Landroid/content/Context;Landroid/util/AttributeSet;I)V

    sput-object v5, Lcom/dubaocheng/toolkit/UpdateBackground;->progress:Landroid/widget/ProgressBar;

    .line 229
    sget-object v5, Lcom/dubaocheng/toolkit/UpdateBackground;->progress:Landroid/widget/ProgressBar;

    const/16 v7, 0x64

    invoke-virtual {v5, v7}, Landroid/widget/ProgressBar;->setMax(I)V

    .line 230
    sget-object v5, Lcom/dubaocheng/toolkit/UpdateBackground;->progress:Landroid/widget/ProgressBar;

    new-instance v7, Landroid/widget/LinearLayout$LayoutParams;

    const/4 v8, -0x1

    invoke-direct {v7, v8, v2}, Landroid/widget/LinearLayout$LayoutParams;-><init>(II)V

    invoke-virtual {v1, v5, v7}, Landroid/widget/LinearLayout;->addView(Landroid/view/View;Landroid/view/ViewGroup$LayoutParams;)V

    .line 231
    new-instance v5, Landroid/widget/TextView;

    invoke-direct {v5, p0}, Landroid/widget/TextView;-><init>(Landroid/content/Context;)V

    .line 232
    invoke-virtual {v5, v4, v6, v4, v4}, Landroid/widget/TextView;->setPadding(IIII)V

    .line 233
    const-string v6, "\u5373\u5c06\u5f00\u59cb\u66f4\u65b0\uff0c\u66f4\u65b0\u5982\u9047\u5230\u95ee\u9898\u8bf7\u54a8\u8be2 AI \u5ba2\u670d"

    invoke-virtual {v5, v6}, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V

    .line 234
    invoke-virtual {v1, v5}, Landroid/widget/LinearLayout;->addView(Landroid/view/View;)V

    .line 235
    new-instance v5, Landroid/app/AlertDialog$Builder;

    invoke-direct {v5, p0}, Landroid/app/AlertDialog$Builder;-><init>(Landroid/content/Context;)V

    new-instance p0, Ljava/lang/StringBuilder;

    const-string v6, "\u6f7cChat \u66f4\u65b0 "

    invoke-direct {p0, v6}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    iget-object v6, v0, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->asset:Lcom/dubaocheng/toolkit/UpdateAsset;

    iget-object v6, v6, Lcom/dubaocheng/toolkit/UpdateAsset;->version:Ljava/lang/String;

    invoke-virtual {p0, v6}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object p0

    invoke-virtual {p0}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object p0

    invoke-virtual {v5, p0}, Landroid/app/AlertDialog$Builder;->setTitle(Ljava/lang/CharSequence;)Landroid/app/AlertDialog$Builder;

    move-result-object p0

    invoke-virtual {p0, v1}, Landroid/app/AlertDialog$Builder;->setView(Landroid/view/View;)Landroid/app/AlertDialog$Builder;

    move-result-object p0

    .line 236
    new-instance v1, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda5;

    invoke-direct {v1, v0}, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda5;-><init>(Lcom/dubaocheng/toolkit/UpdateBackground$Record;)V

    const-string v5, "\u8f6c\u5230\u540e\u53f0\u4e0b\u8f7d"

    invoke-virtual {p0, v5, v1}, Landroid/app/AlertDialog$Builder;->setNegativeButton(Ljava/lang/CharSequence;Landroid/content/DialogInterface$OnClickListener;)Landroid/app/AlertDialog$Builder;

    move-result-object p0

    .line 237
    new-instance v1, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda6;

    invoke-direct {v1, v0}, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda6;-><init>(Lcom/dubaocheng/toolkit/UpdateBackground$Record;)V

    invoke-virtual {p0, v1}, Landroid/app/AlertDialog$Builder;->setOnCancelListener(Landroid/content/DialogInterface$OnCancelListener;)Landroid/app/AlertDialog$Builder;

    move-result-object p0

    invoke-virtual {p0}, Landroid/app/AlertDialog$Builder;->show()Landroid/app/AlertDialog;

    move-result-object p0

    .line 235
    sput-object p0, Lcom/dubaocheng/toolkit/UpdateBackground;->statusDialog:Landroid/app/AlertDialog;

    .line 238
    sget-object p0, Lcom/dubaocheng/toolkit/UpdateBackground;->statusDialog:Landroid/app/AlertDialog;

    invoke-virtual {p0, v4}, Landroid/app/AlertDialog;->setCanceledOnTouchOutside(Z)V

    .line 240
    :cond_0
    iget p0, p1, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;->status:I

    const/16 v1, 0x8

    if-ne p0, v1, :cond_1

    move v4, v3

    .line 241
    :cond_1
    sget-object p0, Lcom/dubaocheng/toolkit/UpdateBackground;->progress:Landroid/widget/ProgressBar;

    invoke-virtual {p0, v4}, Landroid/widget/ProgressBar;->setIndeterminate(Z)V

    .line 242
    iget-wide v5, p1, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;->bytes:J

    iget-object p0, v0, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->asset:Lcom/dubaocheng/toolkit/UpdateAsset;

    iget-wide v7, p0, Lcom/dubaocheng/toolkit/UpdateAsset;->size:J

    invoke-static {v5, v6, v7, v8}, Lcom/dubaocheng/toolkit/UpdateProgress;->percent(JJ)I

    move-result p0

    .line 243
    if-nez v4, :cond_2

    sget-object v1, Lcom/dubaocheng/toolkit/UpdateBackground;->progress:Landroid/widget/ProgressBar;

    invoke-virtual {v1, p0}, Landroid/widget/ProgressBar;->setProgress(I)V

    .line 244
    :cond_2
    if-eqz v4, :cond_3

    sget-object p0, Lcom/dubaocheng/toolkit/UpdateBackground;->detail:Landroid/widget/TextView;

    const-string p1, "\u4e0b\u8f7d\u5b8c\u6210\uff0c\u6b63\u5728\u6838\u9a8c\u5b89\u88c5\u5305\u2026"

    invoke-virtual {p0, p1}, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V

    goto/16 :goto_0

    .line 245
    :cond_3
    iget v1, p1, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;->status:I

    const/4 v4, 0x4

    const-string v5, "%"

    if-ne v1, v4, :cond_4

    sget-object v0, Lcom/dubaocheng/toolkit/UpdateBackground;->detail:Landroid/widget/TextView;

    new-instance v1, Ljava/lang/StringBuilder;

    iget p1, p1, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;->reason:I

    invoke-static {p1}, Lcom/dubaocheng/toolkit/UpdateProgress;->pauseMessage(I)Ljava/lang/String;

    move-result-object p1

    invoke-static {p1}, Ljava/lang/String;->valueOf(Ljava/lang/Object;)Ljava/lang/String;

    move-result-object p1

    invoke-direct {v1, p1}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    const-string p1, " \u00b7 "

    invoke-virtual {v1, p1}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object p1

    invoke-virtual {p1, p0}, Ljava/lang/StringBuilder;->append(I)Ljava/lang/StringBuilder;

    move-result-object p0

    invoke-virtual {p0, v5}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object p0

    invoke-virtual {p0}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object p0

    invoke-virtual {v0, p0}, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V

    goto :goto_0

    .line 246
    :cond_4
    iget v1, p1, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;->status:I

    if-ne v1, v3, :cond_5

    sget-object p1, Lcom/dubaocheng/toolkit/UpdateBackground;->detail:Landroid/widget/TextView;

    new-instance v0, Ljava/lang/StringBuilder;

    const-string v1, "\u7b49\u5f85\u4e0b\u8f7d \u00b7 "

    invoke-direct {v0, v1}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    invoke-virtual {v0, p0}, Ljava/lang/StringBuilder;->append(I)Ljava/lang/StringBuilder;

    move-result-object p0

    invoke-virtual {p0, v5}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object p0

    invoke-virtual {p0}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object p0

    invoke-virtual {p1, p0}, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V

    goto :goto_0

    .line 247
    :cond_5
    iget v1, p1, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;->status:I

    if-ne v1, v2, :cond_6

    sget-object p0, Lcom/dubaocheng/toolkit/UpdateBackground;->detail:Landroid/widget/TextView;

    const-string p1, "\u6b63\u5728\u83b7\u53d6\u4e0b\u8f7d\u8fdb\u5ea6\u2026"

    invoke-virtual {p0, p1}, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V

    goto :goto_0

    .line 248
    :cond_6
    sget-object v1, Lcom/dubaocheng/toolkit/UpdateBackground;->detail:Landroid/widget/TextView;

    sget-object v2, Ljava/util/Locale;->CHINA:Ljava/util/Locale;

    invoke-static {p0}, Ljava/lang/Integer;->valueOf(I)Ljava/lang/Integer;

    move-result-object p0

    iget-wide v3, p1, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;->bytes:J

    long-to-double v3, v3

    const-wide/high16 v5, 0x4130000000000000L    # 1048576.0

    div-double/2addr v3, v5

    invoke-static {v3, v4}, Ljava/lang/Double;->valueOf(D)Ljava/lang/Double;

    move-result-object p1

    iget-object v0, v0, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->asset:Lcom/dubaocheng/toolkit/UpdateAsset;

    iget-wide v3, v0, Lcom/dubaocheng/toolkit/UpdateAsset;->size:J

    long-to-double v3, v3

    div-double/2addr v3, v5

    invoke-static {v3, v4}, Ljava/lang/Double;->valueOf(D)Ljava/lang/Double;

    move-result-object v0

    filled-new-array {p0, p1, v0}, [Ljava/lang/Object;

    move-result-object p0

    const-string p1, "\u6b63\u5728\u4e0b\u8f7d %d%%\uff08%.1f / %.1f MB\uff09"

    invoke-static {v2, p1, p0}, Ljava/lang/String;->format(Ljava/util/Locale;Ljava/lang/String;[Ljava/lang/Object;)Ljava/lang/String;

    move-result-object p0

    invoke-virtual {v1, p0}, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V

    .line 249
    :goto_0
    return-void
.end method

.method private static declared-synchronized fail(Landroid/content/Context;Lcom/dubaocheng/toolkit/UpdateBackground$Record;Z)V
    .locals 6

    const-class v0, Lcom/dubaocheng/toolkit/UpdateBackground;

    monitor-enter v0

    .line 333
    :try_start_0
    invoke-static {p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->record(Landroid/content/Context;)Lcom/dubaocheng/toolkit/UpdateBackground$Record;

    move-result-object v1

    .line 334
    if-eqz v1, :cond_2

    iget-wide v2, v1, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->id:J

    iget-wide v4, p1, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->id:J

    cmp-long v2, v2, v4

    if-nez v2, :cond_2

    iget-boolean v2, v1, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->failed:Z

    if-nez v2, :cond_2

    iget-boolean v1, v1, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->ready:Z

    if-eqz v1, :cond_0

    if-nez p2, :cond_0

    goto :goto_1

    .line 337
    :cond_0
    invoke-static {p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->prefs(Landroid/content/Context;)Landroid/content/SharedPreferences;

    move-result-object p2

    invoke-interface {p2}, Landroid/content/SharedPreferences;->edit()Landroid/content/SharedPreferences$Editor;

    move-result-object p2

    const-string v1, "blocked"

    iget-object v2, p1, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->asset:Lcom/dubaocheng/toolkit/UpdateAsset;

    iget-wide v2, v2, Lcom/dubaocheng/toolkit/UpdateAsset;->code:J

    invoke-interface {p2, v1, v2, v3}, Landroid/content/SharedPreferences$Editor;->putLong(Ljava/lang/String;J)Landroid/content/SharedPreferences$Editor;

    move-result-object p2

    const-string v1, "failed_id"

    iget-wide v2, p1, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->id:J

    invoke-interface {p2, v1, v2, v3}, Landroid/content/SharedPreferences$Editor;->putLong(Ljava/lang/String;J)Landroid/content/SharedPreferences$Editor;

    move-result-object p2

    .line 338
    const-string v1, "id"

    invoke-interface {p2, v1}, Landroid/content/SharedPreferences$Editor;->remove(Ljava/lang/String;)Landroid/content/SharedPreferences$Editor;

    move-result-object p2

    const-string v1, "ready"

    invoke-interface {p2, v1}, Landroid/content/SharedPreferences$Editor;->remove(Ljava/lang/String;)Landroid/content/SharedPreferences$Editor;

    move-result-object p2

    invoke-interface {p2}, Landroid/content/SharedPreferences$Editor;->commit()Z

    move-result p2
    :try_end_0
    .catchall {:try_start_0 .. :try_end_0} :catchall_0

    if-nez p2, :cond_1

    monitor-exit v0

    return-void

    .line 339
    :cond_1
    :try_start_1
    invoke-static {p0, p1}, Lcom/dubaocheng/toolkit/UpdateBackground;->saved(Landroid/content/Context;Lcom/dubaocheng/toolkit/UpdateBackground$Record;)Ljava/io/File;

    move-result-object p2

    invoke-virtual {p2}, Ljava/io/File;->delete()Z
    :try_end_1
    .catchall {:try_start_1 .. :try_end_1} :catchall_0

    .line 340
    const/4 p2, 0x0

    :try_start_2
    invoke-static {p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->dm(Landroid/content/Context;)Landroid/app/DownloadManager;

    move-result-object v1

    iget-wide v2, p1, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->id:J

    const/4 p1, 0x1

    new-array p1, p1, [J

    aput-wide v2, p1, p2

    invoke-virtual {v1, p1}, Landroid/app/DownloadManager;->remove([J)I
    :try_end_2
    .catch Ljava/lang/RuntimeException; {:try_start_2 .. :try_end_2} :catch_0
    .catchall {:try_start_2 .. :try_end_2} :catchall_0

    goto :goto_0

    :catch_0
    move-exception p1

    .line 341
    :goto_0
    :try_start_3
    invoke-static {p0, p2}, Lcom/dubaocheng/toolkit/UpdateBackground;->notifyFinished(Landroid/content/Context;Z)V

    .line 342
    sget-object p0, Lcom/dubaocheng/toolkit/UpdateBackground;->UI:Landroid/os/Handler;

    new-instance p1, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda0;

    invoke-direct {p1}, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda0;-><init>()V

    invoke-virtual {p0, p1}, Landroid/os/Handler;->post(Ljava/lang/Runnable;)Z
    :try_end_3
    .catchall {:try_start_3 .. :try_end_3} :catchall_0

    .line 343
    monitor-exit v0

    return-void

    .line 334
    :cond_2
    :goto_1
    monitor-exit v0

    return-void

    .line 332
    :catchall_0
    move-exception p0

    monitor-exit v0

    throw p0
.end method

.method private static job(Landroid/content/Context;J)Landroid/app/job/JobInfo$Builder;
    .locals 2

    .line 274
    new-instance v0, Landroid/os/PersistableBundle;

    invoke-direct {v0}, Landroid/os/PersistableBundle;-><init>()V

    const-string v1, "id"

    invoke-virtual {v0, v1, p1, p2}, Landroid/os/PersistableBundle;->putLong(Ljava/lang/String;J)V

    .line 275
    new-instance p1, Landroid/app/job/JobInfo$Builder;

    new-instance p2, Landroid/content/ComponentName;

    const-class v1, Lcom/dubaocheng/toolkit/UpdateVerifyJob;

    invoke-direct {p2, p0, v1}, Landroid/content/ComponentName;-><init>(Landroid/content/Context;Ljava/lang/Class;)V

    const p0, 0x24b52

    invoke-direct {p1, p0, p2}, Landroid/app/job/JobInfo$Builder;-><init>(ILandroid/content/ComponentName;)V

    invoke-virtual {p1, v0}, Landroid/app/job/JobInfo$Builder;->setExtras(Landroid/os/PersistableBundle;)Landroid/app/job/JobInfo$Builder;

    move-result-object p0

    return-object p0
.end method

.method static synthetic lambda$0(Ljava/lang/Runnable;)Ljava/lang/Thread;
    .locals 2

    .line 25
    new-instance v0, Ljava/lang/Thread;

    const-string v1, "tongchat-update-status"

    invoke-direct {v0, p0, v1}, Ljava/lang/Thread;-><init>(Ljava/lang/Runnable;Ljava/lang/String;)V

    return-object v0
.end method

.method static synthetic lambda$1()V
    .locals 0

    .line 34
    invoke-static {}, Lcom/dubaocheng/toolkit/UpdateBackground;->poll()V

    return-void
.end method

.method static synthetic lambda$10(J)Z
    .locals 0

    .line 312
    invoke-static {}, Ljava/lang/Thread;->currentThread()Ljava/lang/Thread;

    move-result-object p0

    invoke-virtual {p0}, Ljava/lang/Thread;->isInterrupted()Z

    move-result p0

    xor-int/lit8 p0, p0, 0x1

    return p0
.end method

.method static synthetic lambda$11()V
    .locals 1

    .line 321
    const/4 v0, 0x0

    invoke-static {v0}, Lcom/dubaocheng/toolkit/UpdateBackground;->watch(Z)V

    return-void
.end method

.method static synthetic lambda$12()V
    .locals 1

    .line 342
    const/4 v0, 0x0

    invoke-static {v0}, Lcom/dubaocheng/toolkit/UpdateBackground;->watch(Z)V

    return-void
.end method

.method static synthetic lambda$2(Lcom/dubaocheng/toolkit/MainActivity;Landroid/widget/CompoundButton;Z)V
    .locals 1

    .line 53
    invoke-static {p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->prefs(Landroid/content/Context;)Landroid/content/SharedPreferences;

    move-result-object p1

    invoke-interface {p1}, Landroid/content/SharedPreferences;->edit()Landroid/content/SharedPreferences$Editor;

    move-result-object p1

    const-string v0, "auto"

    invoke-interface {p1, v0, p2}, Landroid/content/SharedPreferences$Editor;->putBoolean(Ljava/lang/String;Z)Landroid/content/SharedPreferences$Editor;

    move-result-object p1

    const-string v0, "blocked"

    invoke-interface {p1, v0}, Landroid/content/SharedPreferences$Editor;->remove(Ljava/lang/String;)Landroid/content/SharedPreferences$Editor;

    move-result-object p1

    invoke-interface {p1}, Landroid/content/SharedPreferences$Editor;->apply()V

    .line 54
    if-eqz p2, :cond_0

    sget p1, Landroid/os/Build$VERSION;->SDK_INT:I

    const/16 p2, 0x21

    if-lt p1, p2, :cond_0

    const-string p1, "android.permission.POST_NOTIFICATIONS"

    invoke-virtual {p0, p1}, Lcom/dubaocheng/toolkit/MainActivity;->checkSelfPermission(Ljava/lang/String;)I

    move-result p2

    if-eqz p2, :cond_0

    .line 55
    filled-new-array {p1}, [Ljava/lang/String;

    move-result-object p1

    const/16 p2, 0x21b9

    invoke-virtual {p0, p1, p2}, Lcom/dubaocheng/toolkit/MainActivity;->requestPermissions([Ljava/lang/String;I)V

    .line 56
    :cond_0
    return-void
.end method

.method static synthetic lambda$3(Landroid/content/Context;I)V
    .locals 2

    .line 147
    nop

    .line 148
    :try_start_0
    invoke-static {p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->read(Landroid/content/Context;)Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;

    move-result-object p0
    :try_end_0
    .catch Ljava/lang/RuntimeException; {:try_start_0 .. :try_end_0} :catch_0

    goto :goto_0

    :catch_0
    move-exception p0

    const/4 p0, 0x0

    .line 149
    :goto_0
    nop

    .line 150
    sget-object v0, Lcom/dubaocheng/toolkit/UpdateBackground;->UI:Landroid/os/Handler;

    new-instance v1, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda10;

    invoke-direct {v1, p1, p0}, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda10;-><init>(ILcom/dubaocheng/toolkit/UpdateBackground$Snapshot;)V

    invoke-virtual {v0, v1}, Landroid/os/Handler;->post(Ljava/lang/Runnable;)Z

    .line 155
    return-void
.end method

.method static synthetic lambda$4(ILcom/dubaocheng/toolkit/UpdateBackground$Snapshot;)V
    .locals 1

    .line 151
    sget v0, Lcom/dubaocheng/toolkit/UpdateBackground;->generation:I

    if-eq p0, v0, :cond_0

    return-void

    .line 152
    :cond_0
    const/4 p0, 0x0

    sput-boolean p0, Lcom/dubaocheng/toolkit/UpdateBackground;->polling:Z

    .line 153
    :try_start_0
    invoke-static {p1}, Lcom/dubaocheng/toolkit/UpdateBackground;->render(Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;)V
    :try_end_0
    .catch Ljava/lang/RuntimeException; {:try_start_0 .. :try_end_0} :catch_0

    goto :goto_0

    :catch_0
    move-exception p0

    .line 154
    :goto_0
    return-void
.end method

.method static synthetic lambda$5(Landroid/content/Context;Lcom/dubaocheng/toolkit/UpdateBackground$Record;)V
    .locals 2

    .line 178
    iget-wide v0, p1, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->id:J

    invoke-static {p0, v0, v1}, Lcom/dubaocheng/toolkit/UpdateBackground;->verifyOwned(Landroid/content/Context;J)V

    return-void
.end method

.method static synthetic lambda$6(Lcom/dubaocheng/toolkit/MainActivity;Lcom/dubaocheng/toolkit/UpdateBackground$Record;Lcom/dubaocheng/toolkit/AppUpdates;Landroid/content/DialogInterface;I)V
    .locals 0

    .line 200
    iget-object p3, p1, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->asset:Lcom/dubaocheng/toolkit/UpdateAsset;

    const/4 p4, 0x0

    invoke-static {p0, p3, p4}, Lcom/dubaocheng/toolkit/UpdateBackground;->start(Lcom/dubaocheng/toolkit/MainActivity;Lcom/dubaocheng/toolkit/UpdateAsset;Z)Z

    move-result p0

    if-nez p0, :cond_0

    iget-object p0, p1, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->asset:Lcom/dubaocheng/toolkit/UpdateAsset;

    invoke-virtual {p2, p0}, Lcom/dubaocheng/toolkit/AppUpdates;->retryUpdateDownload(Lcom/dubaocheng/toolkit/UpdateAsset;)V

    .line 201
    :cond_0
    return-void
.end method

.method static synthetic lambda$7(Lcom/dubaocheng/toolkit/UpdateBackground$Record;Landroid/content/DialogInterface;I)V
    .locals 0

    .line 236
    iget-wide p0, p0, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->id:J

    sput-wide p0, Lcom/dubaocheng/toolkit/UpdateBackground;->hidden:J

    invoke-static {}, Lcom/dubaocheng/toolkit/UpdateBackground;->closeStatus()V

    return-void
.end method

.method static synthetic lambda$8(Lcom/dubaocheng/toolkit/UpdateBackground$Record;Landroid/content/DialogInterface;)V
    .locals 0

    .line 237
    iget-wide p0, p0, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->id:J

    sput-wide p0, Lcom/dubaocheng/toolkit/UpdateBackground;->hidden:J

    invoke-static {}, Lcom/dubaocheng/toolkit/UpdateBackground;->closeStatus()V

    return-void
.end method

.method static synthetic lambda$9()V
    .locals 1

    .line 258
    const/4 v0, 0x0

    invoke-static {v0}, Lcom/dubaocheng/toolkit/UpdateBackground;->watch(Z)V

    return-void
.end method

.method private static nm(Landroid/content/Context;)Landroid/app/NotificationManager;
    .locals 1

    .line 38
    const-class v0, Landroid/app/NotificationManager;

    invoke-virtual {p0, v0}, Landroid/content/Context;->getSystemService(Ljava/lang/Class;)Ljava/lang/Object;

    move-result-object p0

    check-cast p0, Landroid/app/NotificationManager;

    return-object p0
.end method

.method private static notifyFinished(Landroid/content/Context;Z)V
    .locals 6

    .line 355
    :try_start_0
    invoke-static {p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->nm(Landroid/content/Context;)Landroid/app/NotificationManager;

    move-result-object v0

    .line 356
    if-eqz v0, :cond_5

    invoke-virtual {v0}, Landroid/app/NotificationManager;->areNotificationsEnabled()Z

    move-result v1

    if-eqz v1, :cond_5

    sget v1, Landroid/os/Build$VERSION;->SDK_INT:I

    const/16 v2, 0x21

    if-lt v1, v2, :cond_0

    .line 357
    const-string v1, "android.permission.POST_NOTIFICATIONS"

    invoke-virtual {p0, v1}, Landroid/content/Context;->checkSelfPermission(Ljava/lang/String;)I

    move-result v1

    if-eqz v1, :cond_0

    goto :goto_3

    .line 358
    :cond_0
    sget v1, Landroid/os/Build$VERSION;->SDK_INT:I
    :try_end_0
    .catch Ljava/lang/RuntimeException; {:try_start_0 .. :try_end_0} :catch_0

    const-string v2, "tongchat_verified_updates"

    const/16 v3, 0x1a

    if-lt v1, v3, :cond_1

    :try_start_1
    new-instance v1, Landroid/app/NotificationChannel;

    const-string v4, "\u5e94\u7528\u66f4\u65b0"

    const/4 v5, 0x3

    invoke-direct {v1, v2, v4, v5}, Landroid/app/NotificationChannel;-><init>(Ljava/lang/String;Ljava/lang/CharSequence;I)V

    invoke-virtual {v0, v1}, Landroid/app/NotificationManager;->createNotificationChannel(Landroid/app/NotificationChannel;)V

    .line 359
    :cond_1
    new-instance v1, Landroid/content/Intent;

    const-class v4, Lcom/dubaocheng/toolkit/MainActivity;

    invoke-direct {v1, p0, v4}, Landroid/content/Intent;-><init>(Landroid/content/Context;Ljava/lang/Class;)V

    const-string v4, "com.dubaocheng.toolkit.OPEN_VERIFIED_UPDATE"

    invoke-virtual {v1, v4}, Landroid/content/Intent;->setAction(Ljava/lang/String;)Landroid/content/Intent;

    move-result-object v1

    const/high16 v4, 0x24000000

    invoke-virtual {v1, v4}, Landroid/content/Intent;->addFlags(I)Landroid/content/Intent;

    move-result-object v1

    .line 360
    const/high16 v4, 0xc000000

    const v5, 0x24b53

    invoke-static {p0, v5, v1, v4}, Landroid/app/PendingIntent;->getActivity(Landroid/content/Context;ILandroid/content/Intent;I)Landroid/app/PendingIntent;

    move-result-object v1

    .line 361
    sget v4, Landroid/os/Build$VERSION;->SDK_INT:I

    if-lt v4, v3, :cond_2

    new-instance v3, Landroid/app/Notification$Builder;

    invoke-direct {v3, p0, v2}, Landroid/app/Notification$Builder;-><init>(Landroid/content/Context;Ljava/lang/String;)V

    goto :goto_0

    :cond_2
    new-instance v3, Landroid/app/Notification$Builder;

    invoke-direct {v3, p0}, Landroid/app/Notification$Builder;-><init>(Landroid/content/Context;)V

    .line 362
    :goto_0
    if-eqz p1, :cond_3

    const-string p0, "\u6f7cChat \u5b89\u88c5\u5305\u5df2\u6821\u9a8c"

    goto :goto_1

    :cond_3
    const-string p0, "\u6f7cChat \u66f4\u65b0\u672a\u5b8c\u6210"

    :goto_1
    invoke-virtual {v3, p0}, Landroid/app/Notification$Builder;->setContentTitle(Ljava/lang/CharSequence;)Landroid/app/Notification$Builder;

    move-result-object p0

    .line 363
    if-eqz p1, :cond_4

    const-string p1, "\u70b9\u8fd9\u91cc\u8fd4\u56de\u6f7cChat\uff0c\u786e\u8ba4\u5b89\u88c5\u66f4\u65b0\u3002"

    goto :goto_2

    :cond_4
    const-string p1, "\u8bf7\u5728\u6f7cChat\u7684\u5173\u4e8e\u9875\u91cd\u8bd5\u3002"

    :goto_2
    invoke-virtual {p0, p1}, Landroid/app/Notification$Builder;->setContentText(Ljava/lang/CharSequence;)Landroid/app/Notification$Builder;

    move-result-object p0

    .line 364
    invoke-virtual {p0, v1}, Landroid/app/Notification$Builder;->setContentIntent(Landroid/app/PendingIntent;)Landroid/app/Notification$Builder;

    move-result-object p0

    const p1, 0x1080082

    invoke-virtual {p0, p1}, Landroid/app/Notification$Builder;->setSmallIcon(I)Landroid/app/Notification$Builder;

    move-result-object p0

    const/4 p1, 0x1

    invoke-virtual {p0, p1}, Landroid/app/Notification$Builder;->setAutoCancel(Z)Landroid/app/Notification$Builder;

    move-result-object p0

    invoke-virtual {p0}, Landroid/app/Notification$Builder;->build()Landroid/app/Notification;

    move-result-object p0

    .line 362
    invoke-virtual {v0, v5, p0}, Landroid/app/NotificationManager;->notify(ILandroid/app/Notification;)V
    :try_end_1
    .catch Ljava/lang/RuntimeException; {:try_start_1 .. :try_end_1} :catch_0

    goto :goto_4

    .line 357
    :cond_5
    :goto_3
    return-void

    .line 365
    :catch_0
    move-exception p0

    :goto_4
    nop

    .line 366
    return-void
.end method

.method static onBackground(Lcom/dubaocheng/toolkit/AppUpdates;)V
    .locals 1

    .line 126
    sget-object v0, Lcom/dubaocheng/toolkit/UpdateBackground;->owner:Ljava/lang/ref/WeakReference;

    invoke-virtual {v0}, Ljava/lang/ref/WeakReference;->get()Ljava/lang/Object;

    move-result-object v0

    if-eq v0, p0, :cond_0

    return-void

    .line 127
    :cond_0
    sget p0, Lcom/dubaocheng/toolkit/UpdateBackground;->generation:I

    add-int/lit8 p0, p0, 0x1

    sput p0, Lcom/dubaocheng/toolkit/UpdateBackground;->generation:I

    .line 128
    const/4 p0, 0x0

    sput-boolean p0, Lcom/dubaocheng/toolkit/UpdateBackground;->polling:Z

    .line 129
    sput-boolean p0, Lcom/dubaocheng/toolkit/UpdateBackground;->force:Z

    .line 130
    sget-object p0, Lcom/dubaocheng/toolkit/UpdateBackground;->visible:Ljava/lang/ref/WeakReference;

    invoke-virtual {p0}, Ljava/lang/ref/WeakReference;->clear()V

    .line 131
    sget-object p0, Lcom/dubaocheng/toolkit/UpdateBackground;->UI:Landroid/os/Handler;

    sget-object v0, Lcom/dubaocheng/toolkit/UpdateBackground;->NEXT:Ljava/lang/Runnable;

    invoke-virtual {p0, v0}, Landroid/os/Handler;->removeCallbacks(Ljava/lang/Runnable;)V

    .line 132
    invoke-static {}, Lcom/dubaocheng/toolkit/UpdateBackground;->closeStatus()V

    .line 133
    return-void
.end method

.method static onIntent(Lcom/dubaocheng/toolkit/AppUpdates;Landroid/content/Intent;)V
    .locals 1

    .line 110
    if-eqz p0, :cond_0

    if-eqz p1, :cond_0

    const-string v0, "com.dubaocheng.toolkit.OPEN_VERIFIED_UPDATE"

    invoke-virtual {p1}, Landroid/content/Intent;->getAction()Ljava/lang/String;

    move-result-object p1

    invoke-virtual {v0, p1}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result p1

    if-eqz p1, :cond_0

    const/4 p1, 0x1

    invoke-virtual {p0, p1}, Lcom/dubaocheng/toolkit/AppUpdates;->check(Z)V

    :cond_0
    return-void
.end method

.method static onResume(Lcom/dubaocheng/toolkit/AppUpdates;Lcom/dubaocheng/toolkit/MainActivity;Z)Z
    .locals 4

    .line 113
    const/4 v0, 0x0

    :try_start_0
    new-instance v1, Ljava/lang/ref/WeakReference;

    invoke-direct {v1, p0}, Ljava/lang/ref/WeakReference;-><init>(Ljava/lang/Object;)V

    sput-object v1, Lcom/dubaocheng/toolkit/UpdateBackground;->owner:Ljava/lang/ref/WeakReference;

    .line 114
    new-instance p0, Ljava/lang/ref/WeakReference;

    invoke-direct {p0, p1}, Ljava/lang/ref/WeakReference;-><init>(Ljava/lang/Object;)V

    sput-object p0, Lcom/dubaocheng/toolkit/UpdateBackground;->visible:Ljava/lang/ref/WeakReference;

    .line 115
    invoke-virtual {p1}, Lcom/dubaocheng/toolkit/MainActivity;->getIntent()Landroid/content/Intent;

    move-result-object p0

    .line 116
    const/4 v1, 0x1

    if-eqz p0, :cond_0

    const-string v2, "com.dubaocheng.toolkit.OPEN_VERIFIED_UPDATE"

    invoke-virtual {p0}, Landroid/content/Intent;->getAction()Ljava/lang/String;

    move-result-object v3

    invoke-virtual {v2, v3}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v2

    if-eqz v2, :cond_0

    move v2, v1

    goto :goto_0

    :cond_0
    move v2, v0

    .line 117
    :goto_0
    if-eqz v2, :cond_1

    const-string v3, "android.intent.action.MAIN"

    invoke-virtual {p0, v3}, Landroid/content/Intent;->setAction(Ljava/lang/String;)Landroid/content/Intent;

    .line 118
    :cond_1
    invoke-static {p1}, Lcom/dubaocheng/toolkit/UpdateBackground;->record(Landroid/content/Context;)Lcom/dubaocheng/toolkit/UpdateBackground$Record;

    move-result-object p0

    .line 119
    if-nez p0, :cond_2

    return v0

    .line 121
    :cond_2
    if-nez p2, :cond_3

    if-nez v2, :cond_3

    move p0, v0

    goto :goto_1

    :cond_3
    move p0, v1

    :goto_1
    invoke-static {p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->watch(Z)V
    :try_end_0
    .catch Ljava/lang/RuntimeException; {:try_start_0 .. :try_end_0} :catch_0

    .line 122
    return v1

    .line 123
    :catch_0
    move-exception p0

    return v0
.end method

.method static opted(Landroid/content/Context;)Z
    .locals 2

    .line 44
    invoke-static {p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->prefs(Landroid/content/Context;)Landroid/content/SharedPreferences;

    move-result-object p0

    const-string v0, "auto"

    const/4 v1, 0x0

    invoke-interface {p0, v0, v1}, Landroid/content/SharedPreferences;->getBoolean(Ljava/lang/String;Z)Z

    move-result p0

    return p0
.end method

.method private static poll()V
    .locals 4

    .line 141
    sget-object v0, Lcom/dubaocheng/toolkit/UpdateBackground;->visible:Ljava/lang/ref/WeakReference;

    invoke-virtual {v0}, Ljava/lang/ref/WeakReference;->get()Ljava/lang/Object;

    move-result-object v0

    check-cast v0, Lcom/dubaocheng/toolkit/MainActivity;

    .line 142
    if-eqz v0, :cond_1

    invoke-virtual {v0}, Lcom/dubaocheng/toolkit/MainActivity;->isFinishing()Z

    move-result v1

    if-nez v1, :cond_1

    invoke-virtual {v0}, Lcom/dubaocheng/toolkit/MainActivity;->isDestroyed()Z

    move-result v1

    if-nez v1, :cond_1

    sget-boolean v1, Lcom/dubaocheng/toolkit/UpdateBackground;->polling:Z

    if-eqz v1, :cond_0

    goto :goto_0

    .line 143
    :cond_0
    sget v1, Lcom/dubaocheng/toolkit/UpdateBackground;->generation:I

    .line 144
    invoke-virtual {v0}, Lcom/dubaocheng/toolkit/MainActivity;->getApplicationContext()Landroid/content/Context;

    move-result-object v0

    .line 145
    const/4 v2, 0x1

    sput-boolean v2, Lcom/dubaocheng/toolkit/UpdateBackground;->polling:Z

    .line 146
    sget-object v2, Lcom/dubaocheng/toolkit/UpdateBackground;->READ:Ljava/util/concurrent/Executor;

    new-instance v3, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda1;

    invoke-direct {v3, v0, v1}, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda1;-><init>(Landroid/content/Context;I)V

    invoke-interface {v2, v3}, Ljava/util/concurrent/Executor;->execute(Ljava/lang/Runnable;)V

    .line 156
    return-void

    .line 142
    :cond_1
    :goto_0
    return-void
.end method

.method private static prefs(Landroid/content/Context;)Landroid/content/SharedPreferences;
    .locals 2

    .line 36
    const-string v0, "tongchat_background_updates"

    const/4 v1, 0x0

    invoke-virtual {p0, v0, v1}, Landroid/content/Context;->getSharedPreferences(Ljava/lang/String;I)Landroid/content/SharedPreferences;

    move-result-object p0

    return-object p0
.end method

.method private static read(Landroid/content/Context;)Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;
    .locals 12

    .line 158
    invoke-static {p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->record(Landroid/content/Context;)Lcom/dubaocheng/toolkit/UpdateBackground$Record;

    move-result-object v0

    .line 159
    invoke-static {p0, v0}, Lcom/dubaocheng/toolkit/UpdateBackground;->valid(Landroid/content/Context;Lcom/dubaocheng/toolkit/UpdateBackground$Record;)Z

    move-result v1

    const/4 v2, 0x0

    const/4 v3, 0x0

    if-nez v1, :cond_0

    invoke-static {p0, v0, v2}, Lcom/dubaocheng/toolkit/UpdateBackground;->cleanup(Landroid/content/Context;Lcom/dubaocheng/toolkit/UpdateBackground$Record;Z)V

    return-object v3

    .line 160
    :cond_0
    iget-boolean v1, v0, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->failed:Z

    const-wide/16 v4, 0x0

    const/16 v6, 0x10

    if-eqz v1, :cond_1

    new-instance p0, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;

    invoke-direct {p0, v0, v6, v4, v5}, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;-><init>(Lcom/dubaocheng/toolkit/UpdateBackground$Record;IJ)V

    return-object p0

    .line 161
    :cond_1
    iget-boolean v1, v0, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->ready:Z

    const/16 v7, 0x8

    if-eqz v1, :cond_4

    .line 162
    invoke-static {p0, v0}, Lcom/dubaocheng/toolkit/UpdateBackground;->saved(Landroid/content/Context;Lcom/dubaocheng/toolkit/UpdateBackground$Record;)Ljava/io/File;

    move-result-object v1

    invoke-virtual {v1}, Ljava/io/File;->isFile()Z

    move-result v1

    if-eqz v1, :cond_2

    new-instance p0, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;

    iget-object v1, v0, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->asset:Lcom/dubaocheng/toolkit/UpdateAsset;

    iget-wide v1, v1, Lcom/dubaocheng/toolkit/UpdateAsset;->size:J

    invoke-direct {p0, v0, v7, v1, v2}, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;-><init>(Lcom/dubaocheng/toolkit/UpdateBackground$Record;IJ)V

    return-object p0

    .line 163
    :cond_2
    const/4 v1, 0x1

    invoke-static {p0, v0, v1}, Lcom/dubaocheng/toolkit/UpdateBackground;->fail(Landroid/content/Context;Lcom/dubaocheng/toolkit/UpdateBackground$Record;Z)V

    .line 164
    invoke-static {p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->record(Landroid/content/Context;)Lcom/dubaocheng/toolkit/UpdateBackground$Record;

    move-result-object p0

    .line 165
    if-nez p0, :cond_3

    goto :goto_0

    :cond_3
    new-instance v3, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;

    invoke-direct {v3, p0, v6, v4, v5}, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;-><init>(Lcom/dubaocheng/toolkit/UpdateBackground$Record;IJ)V

    :goto_0
    return-object v3

    .line 167
    :cond_4
    invoke-static {p0, v0}, Lcom/dubaocheng/toolkit/UpdateBackground;->status(Landroid/content/Context;Lcom/dubaocheng/toolkit/UpdateBackground$Record;)Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;

    move-result-object v1

    .line 168
    iget v8, v1, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;->status:I

    if-eq v8, v6, :cond_7

    iget v8, v1, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;->status:I

    const/4 v9, -0x1

    if-ne v8, v9, :cond_5

    goto :goto_1

    .line 176
    :cond_5
    iget v2, v1, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;->status:I

    if-ne v2, v7, :cond_6

    sget-object v2, Lcom/dubaocheng/toolkit/UpdateBackground;->VERIFYING:Ljava/util/concurrent/atomic/AtomicLong;

    const-wide/16 v3, -0x1

    iget-wide v5, v0, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->id:J

    invoke-virtual {v2, v3, v4, v5, v6}, Ljava/util/concurrent/atomic/AtomicLong;->compareAndSet(JJ)Z

    move-result v2

    if-eqz v2, :cond_6

    .line 178
    new-instance v2, Ljava/lang/Thread;

    new-instance v3, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda3;

    invoke-direct {v3, p0, v0}, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda3;-><init>(Landroid/content/Context;Lcom/dubaocheng/toolkit/UpdateBackground$Record;)V

    const-string p0, "tongchat-update-verify-active"

    invoke-direct {v2, v3, p0}, Ljava/lang/Thread;-><init>(Ljava/lang/Runnable;Ljava/lang/String;)V

    invoke-virtual {v2}, Ljava/lang/Thread;->start()V

    .line 180
    :cond_6
    return-object v1

    .line 170
    :cond_7
    :goto_1
    invoke-static {p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->record(Landroid/content/Context;)Lcom/dubaocheng/toolkit/UpdateBackground$Record;

    move-result-object v1

    .line 171
    if-eqz v1, :cond_8

    iget-wide v8, v1, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->id:J

    iget-wide v10, v0, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->id:J

    cmp-long v8, v8, v10

    if-nez v8, :cond_8

    iget-boolean v8, v1, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->ready:Z

    if-eqz v8, :cond_8

    new-instance p0, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;

    iget-object v0, v1, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->asset:Lcom/dubaocheng/toolkit/UpdateAsset;

    iget-wide v2, v0, Lcom/dubaocheng/toolkit/UpdateAsset;->size:J

    invoke-direct {p0, v1, v7, v2, v3}, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;-><init>(Lcom/dubaocheng/toolkit/UpdateBackground$Record;IJ)V

    return-object p0

    .line 172
    :cond_8
    invoke-static {p0, v0, v2}, Lcom/dubaocheng/toolkit/UpdateBackground;->fail(Landroid/content/Context;Lcom/dubaocheng/toolkit/UpdateBackground$Record;Z)V

    .line 173
    invoke-static {p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->record(Landroid/content/Context;)Lcom/dubaocheng/toolkit/UpdateBackground$Record;

    move-result-object p0

    .line 174
    if-nez p0, :cond_9

    goto :goto_2

    :cond_9
    new-instance v3, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;

    invoke-direct {v3, p0, v6, v4, v5}, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;-><init>(Lcom/dubaocheng/toolkit/UpdateBackground$Record;IJ)V

    :goto_2
    return-object v3
.end method

.method private static record(Landroid/content/Context;)Lcom/dubaocheng/toolkit/UpdateBackground$Record;
    .locals 8

    .line 69
    const/4 v0, 0x0

    :try_start_0
    invoke-static {p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->prefs(Landroid/content/Context;)Landroid/content/SharedPreferences;

    move-result-object p0

    .line 70
    const-string v1, "id"

    const-wide/16 v2, -0x1

    invoke-interface {p0, v1, v2, v3}, Landroid/content/SharedPreferences;->getLong(Ljava/lang/String;J)J

    move-result-wide v4

    const-wide/16 v6, 0x0

    cmp-long v1, v4, v6

    if-gtz v1, :cond_0

    const-string v1, "failed_id"

    invoke-interface {p0, v1, v2, v3}, Landroid/content/SharedPreferences;->getLong(Ljava/lang/String;J)J

    move-result-wide v1

    cmp-long v1, v1, v6

    if-gtz v1, :cond_0

    return-object v0

    .line 71
    :cond_0
    new-instance v1, Lcom/dubaocheng/toolkit/UpdateBackground$Record;

    invoke-direct {v1, p0}, Lcom/dubaocheng/toolkit/UpdateBackground$Record;-><init>(Landroid/content/SharedPreferences;)V
    :try_end_0
    .catch Ljava/io/IOException; {:try_start_0 .. :try_end_0} :catch_1
    .catch Ljava/lang/RuntimeException; {:try_start_0 .. :try_end_0} :catch_0

    return-object v1

    .line 72
    :catch_0
    move-exception p0

    goto :goto_0

    :catch_1
    move-exception p0

    :goto_0
    return-object v0
.end method

.method private static render(Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;)V
    .locals 9

    .line 183
    sget-object v0, Lcom/dubaocheng/toolkit/UpdateBackground;->visible:Ljava/lang/ref/WeakReference;

    invoke-virtual {v0}, Ljava/lang/ref/WeakReference;->get()Ljava/lang/Object;

    move-result-object v0

    check-cast v0, Lcom/dubaocheng/toolkit/MainActivity;

    .line 184
    sget-object v1, Lcom/dubaocheng/toolkit/UpdateBackground;->owner:Ljava/lang/ref/WeakReference;

    invoke-virtual {v1}, Ljava/lang/ref/WeakReference;->get()Ljava/lang/Object;

    move-result-object v1

    check-cast v1, Lcom/dubaocheng/toolkit/AppUpdates;

    .line 185
    if-eqz v0, :cond_c

    if-eqz v1, :cond_c

    invoke-virtual {v0}, Lcom/dubaocheng/toolkit/MainActivity;->isFinishing()Z

    move-result v2

    if-nez v2, :cond_c

    invoke-virtual {v0}, Lcom/dubaocheng/toolkit/MainActivity;->isDestroyed()Z

    move-result v2

    if-eqz v2, :cond_0

    goto/16 :goto_1

    .line 186
    :cond_0
    sget-boolean v2, Lcom/dubaocheng/toolkit/UpdateBackground;->force:Z

    .line 187
    const/4 v3, 0x0

    sput-boolean v3, Lcom/dubaocheng/toolkit/UpdateBackground;->force:Z

    .line 188
    if-nez p0, :cond_2

    invoke-static {}, Lcom/dubaocheng/toolkit/UpdateBackground;->closeStatus()V

    if-eqz v2, :cond_1

    const/4 p0, 0x1

    invoke-virtual {v1, p0}, Lcom/dubaocheng/toolkit/AppUpdates;->check(Z)V

    :cond_1
    return-void

    .line 189
    :cond_2
    iget-object v3, p0, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;->record:Lcom/dubaocheng/toolkit/UpdateBackground$Record;

    .line 191
    invoke-static {v0}, Lcom/dubaocheng/toolkit/UpdateBackground;->record(Landroid/content/Context;)Lcom/dubaocheng/toolkit/UpdateBackground$Record;

    move-result-object v4

    .line 192
    if-eqz v4, :cond_b

    iget-wide v5, v4, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->id:J

    iget-wide v7, v3, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->id:J

    cmp-long v5, v5, v7

    if-nez v5, :cond_b

    iget-boolean v5, v4, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->failed:Z

    iget-boolean v6, v3, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->failed:Z

    if-ne v5, v6, :cond_b

    iget-boolean v4, v4, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->ready:Z

    iget-boolean v5, v3, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->ready:Z

    if-eq v4, v5, :cond_3

    goto :goto_0

    .line 193
    :cond_3
    iget-boolean v4, v3, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->failed:Z

    if-eqz v4, :cond_6

    .line 194
    invoke-static {}, Lcom/dubaocheng/toolkit/UpdateBackground;->closeStatus()V

    .line 195
    if-nez v2, :cond_4

    sget-wide v4, Lcom/dubaocheng/toolkit/UpdateBackground;->failureShown:J

    iget-wide v6, v3, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->id:J

    cmp-long p0, v4, v6

    if-eqz p0, :cond_5

    .line 196
    :cond_4
    new-instance p0, Landroid/app/AlertDialog$Builder;

    invoke-direct {p0, v0}, Landroid/app/AlertDialog$Builder;-><init>(Landroid/content/Context;)V

    const-string v2, "\u66f4\u65b0\u672a\u5b8c\u6210"

    invoke-virtual {p0, v2}, Landroid/app/AlertDialog$Builder;->setTitle(Ljava/lang/CharSequence;)Landroid/app/AlertDialog$Builder;

    move-result-object p0

    .line 197
    const-string v2, "\u4e0b\u8f7d\u672a\u5b8c\u6210\uff0c\u6216\u5b89\u88c5\u5305\u672a\u901a\u8fc7\u6821\u9a8c\u3002\u8bf7\u68c0\u67e5\u7f51\u7edc\u548c\u53ef\u7528\u7a7a\u95f4\u540e\u91cd\u8bd5\u3002\u66f4\u65b0\u5982\u9047\u5230\u95ee\u9898\u8bf7\u54a8\u8be2 AI \u5ba2\u670d\u3002"

    invoke-virtual {p0, v2}, Landroid/app/AlertDialog$Builder;->setMessage(Ljava/lang/CharSequence;)Landroid/app/AlertDialog$Builder;

    move-result-object p0

    .line 198
    const-string v2, "\u7a0d\u540e"

    const/4 v4, 0x0

    invoke-virtual {p0, v2, v4}, Landroid/app/AlertDialog$Builder;->setNegativeButton(Ljava/lang/CharSequence;Landroid/content/DialogInterface$OnClickListener;)Landroid/app/AlertDialog$Builder;

    move-result-object p0

    .line 199
    new-instance v2, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda2;

    invoke-direct {v2, v0, v3, v1}, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda2;-><init>(Lcom/dubaocheng/toolkit/MainActivity;Lcom/dubaocheng/toolkit/UpdateBackground$Record;Lcom/dubaocheng/toolkit/AppUpdates;)V

    const-string v0, "\u91cd\u8bd5"

    invoke-virtual {p0, v0, v2}, Landroid/app/AlertDialog$Builder;->setPositiveButton(Ljava/lang/CharSequence;Landroid/content/DialogInterface$OnClickListener;)Landroid/app/AlertDialog$Builder;

    move-result-object p0

    .line 201
    invoke-virtual {p0}, Landroid/app/AlertDialog$Builder;->show()Landroid/app/AlertDialog;

    .line 202
    iget-wide v0, v3, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->id:J

    sput-wide v0, Lcom/dubaocheng/toolkit/UpdateBackground;->failureShown:J

    .line 204
    :cond_5
    return-void

    .line 206
    :cond_6
    iget-boolean v4, v3, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->ready:Z

    if-eqz v4, :cond_9

    .line 207
    invoke-static {}, Lcom/dubaocheng/toolkit/UpdateBackground;->closeStatus()V

    .line 208
    if-nez v2, :cond_7

    sget-wide v4, Lcom/dubaocheng/toolkit/UpdateBackground;->shown:J

    iget-wide v6, v3, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->id:J

    cmp-long p0, v4, v6

    if-eqz p0, :cond_8

    :cond_7
    iget-object p0, v3, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->asset:Lcom/dubaocheng/toolkit/UpdateAsset;

    invoke-static {v0, v3}, Lcom/dubaocheng/toolkit/UpdateBackground;->saved(Landroid/content/Context;Lcom/dubaocheng/toolkit/UpdateBackground$Record;)Ljava/io/File;

    move-result-object v0

    invoke-virtual {v1, p0, v0}, Lcom/dubaocheng/toolkit/AppUpdates;->backgroundReady(Lcom/dubaocheng/toolkit/UpdateAsset;Ljava/io/File;)Z

    move-result p0

    if-eqz p0, :cond_8

    iget-wide v0, v3, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->id:J

    sput-wide v0, Lcom/dubaocheng/toolkit/UpdateBackground;->shown:J

    .line 209
    :cond_8
    return-void

    .line 211
    :cond_9
    sget-wide v1, Lcom/dubaocheng/toolkit/UpdateBackground;->hidden:J

    iget-wide v3, v3, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->id:J

    cmp-long v1, v1, v3

    if-eqz v1, :cond_a

    invoke-static {v0, p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->drawProgress(Lcom/dubaocheng/toolkit/MainActivity;Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;)V

    .line 212
    :cond_a
    sget-object p0, Lcom/dubaocheng/toolkit/UpdateBackground;->UI:Landroid/os/Handler;

    sget-object v0, Lcom/dubaocheng/toolkit/UpdateBackground;->NEXT:Ljava/lang/Runnable;

    const-wide/16 v1, 0x3e8

    invoke-virtual {p0, v0, v1, v2}, Landroid/os/Handler;->postDelayed(Ljava/lang/Runnable;J)Z

    .line 213
    return-void

    .line 192
    :cond_b
    :goto_0
    invoke-static {v2}, Lcom/dubaocheng/toolkit/UpdateBackground;->watch(Z)V

    return-void

    .line 185
    :cond_c
    :goto_1
    return-void
.end method

.method private static saved(Landroid/content/Context;Lcom/dubaocheng/toolkit/UpdateBackground$Record;)Ljava/io/File;
    .locals 3

    .line 78
    new-instance v0, Ljava/io/File;

    new-instance v1, Ljava/io/File;

    invoke-virtual {p0}, Landroid/content/Context;->getCacheDir()Ljava/io/File;

    move-result-object p0

    const-string v2, "tongchat-updates"

    invoke-direct {v1, p0, v2}, Ljava/io/File;-><init>(Ljava/io/File;Ljava/lang/String;)V

    iget-object p0, p1, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->name:Ljava/lang/String;

    invoke-direct {v0, v1, p0}, Ljava/io/File;-><init>(Ljava/io/File;Ljava/lang/String;)V

    return-object v0
.end method

.method private static schedule(Landroid/content/Context;J)V
    .locals 5

    .line 262
    const-class v0, Landroid/app/job/JobScheduler;

    invoke-virtual {p0, v0}, Landroid/content/Context;->getSystemService(Ljava/lang/Class;)Ljava/lang/Object;

    move-result-object v0

    check-cast v0, Landroid/app/job/JobScheduler;

    .line 263
    if-eqz v0, :cond_3

    sget-object v1, Lcom/dubaocheng/toolkit/UpdateBackground;->VERIFYING:Ljava/util/concurrent/atomic/AtomicLong;

    invoke-virtual {v1}, Ljava/util/concurrent/atomic/AtomicLong;->get()J

    move-result-wide v1

    cmp-long v1, v1, p1

    if-nez v1, :cond_0

    goto :goto_1

    .line 265
    :cond_0
    const v1, 0x24b52

    :try_start_0
    invoke-virtual {v0, v1}, Landroid/app/job/JobScheduler;->getPendingJob(I)Landroid/app/job/JobInfo;

    move-result-object v1

    .line 266
    if-eqz v1, :cond_1

    invoke-virtual {v1}, Landroid/app/job/JobInfo;->getExtras()Landroid/os/PersistableBundle;

    move-result-object v1

    const-string v2, "id"

    const-wide/16 v3, -0x1

    invoke-virtual {v1, v2, v3, v4}, Landroid/os/PersistableBundle;->getLong(Ljava/lang/String;J)J

    move-result-wide v1
    :try_end_0
    .catch Ljava/lang/RuntimeException; {:try_start_0 .. :try_end_0} :catch_0

    cmp-long v1, v1, p1

    if-nez v1, :cond_1

    return-void

    .line 267
    :catch_0
    move-exception v1

    .line 268
    :cond_1
    sget v1, Landroid/os/Build$VERSION;->SDK_INT:I

    const/16 v2, 0x1f

    if-lt v1, v2, :cond_2

    .line 269
    :try_start_1
    invoke-static {p0, p1, p2}, Lcom/dubaocheng/toolkit/UpdateBackground;->job(Landroid/content/Context;J)Landroid/app/job/JobInfo$Builder;

    move-result-object v1

    const/4 v2, 0x1

    invoke-virtual {v1, v2}, Landroid/app/job/JobInfo$Builder;->setExpedited(Z)Landroid/app/job/JobInfo$Builder;

    move-result-object v1

    invoke-virtual {v1}, Landroid/app/job/JobInfo$Builder;->build()Landroid/app/job/JobInfo;

    move-result-object v1

    invoke-virtual {v0, v1}, Landroid/app/job/JobScheduler;->schedule(Landroid/app/job/JobInfo;)I

    move-result v1
    :try_end_1
    .catch Ljava/lang/RuntimeException; {:try_start_1 .. :try_end_1} :catch_1

    if-ne v1, v2, :cond_2

    return-void

    .line 270
    :catch_1
    move-exception v1

    .line 271
    :cond_2
    :try_start_2
    invoke-static {p0, p1, p2}, Lcom/dubaocheng/toolkit/UpdateBackground;->job(Landroid/content/Context;J)Landroid/app/job/JobInfo$Builder;

    move-result-object p0

    const-wide/16 p1, 0x1388

    invoke-virtual {p0, p1, p2}, Landroid/app/job/JobInfo$Builder;->setOverrideDeadline(J)Landroid/app/job/JobInfo$Builder;

    move-result-object p0

    invoke-virtual {p0}, Landroid/app/job/JobInfo$Builder;->build()Landroid/app/job/JobInfo;

    move-result-object p0

    invoke-virtual {v0, p0}, Landroid/app/job/JobScheduler;->schedule(Landroid/app/job/JobInfo;)I
    :try_end_2
    .catch Ljava/lang/RuntimeException; {:try_start_2 .. :try_end_2} :catch_2

    goto :goto_0

    :catch_2
    move-exception p0

    .line 272
    :goto_0
    return-void

    .line 263
    :cond_3
    :goto_1
    return-void
.end method

.method static declared-synchronized start(Lcom/dubaocheng/toolkit/MainActivity;Lcom/dubaocheng/toolkit/UpdateAsset;Z)Z
    .locals 16

    move-object/from16 v1, p0

    move-object/from16 v0, p1

    const-class v2, Lcom/dubaocheng/toolkit/UpdateBackground;

    monitor-enter v2

    .line 80
    const-wide/16 v3, 0x0

    const/4 v5, 0x0

    if-eqz p2, :cond_1

    :try_start_0
    invoke-static/range {p0 .. p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->opted(Landroid/content/Context;)Z

    move-result v6

    if-eqz v6, :cond_0

    invoke-static/range {p0 .. p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->prefs(Landroid/content/Context;)Landroid/content/SharedPreferences;

    move-result-object v6

    const-string v7, "blocked"

    invoke-interface {v6, v7, v3, v4}, Landroid/content/SharedPreferences;->getLong(Ljava/lang/String;J)J

    move-result-wide v6

    iget-wide v8, v0, Lcom/dubaocheng/toolkit/UpdateAsset;->code:J
    :try_end_0
    .catchall {:try_start_0 .. :try_end_0} :catchall_0

    cmp-long v6, v6, v8

    if-nez v6, :cond_1

    :cond_0
    monitor-exit v2

    return v5

    .line 81
    :cond_1
    :try_start_1
    iget-wide v6, v0, Lcom/dubaocheng/toolkit/UpdateAsset;->code:J

    invoke-static/range {p0 .. p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->current(Landroid/content/Context;)J

    move-result-wide v8

    cmp-long v6, v6, v8

    if-lez v6, :cond_c

    iget-object v6, v0, Lcom/dubaocheng/toolkit/UpdateAsset;->version:Ljava/lang/String;

    iget-object v7, v0, Lcom/dubaocheng/toolkit/UpdateAsset;->url:Ljava/lang/String;

    invoke-static {v6, v7}, Lcom/dubaocheng/toolkit/UpdateAsset;->allowed(Ljava/lang/String;Ljava/lang/String;)Z

    move-result v6

    if-nez v6, :cond_2

    goto/16 :goto_4

    .line 82
    :cond_2
    invoke-static/range {p0 .. p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->record(Landroid/content/Context;)Lcom/dubaocheng/toolkit/UpdateBackground$Record;

    move-result-object v6

    .line 83
    invoke-static {v1, v6}, Lcom/dubaocheng/toolkit/UpdateBackground;->valid(Landroid/content/Context;Lcom/dubaocheng/toolkit/UpdateBackground$Record;)Z

    move-result v7

    const/4 v8, 0x1

    if-eqz v7, :cond_4

    iget-boolean v7, v6, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->failed:Z

    if-nez v7, :cond_4

    .line 84
    if-eqz p2, :cond_3

    goto :goto_0

    :cond_3
    move v5, v8

    :goto_0
    invoke-static {v5}, Lcom/dubaocheng/toolkit/UpdateBackground;->watch(Z)V
    :try_end_1
    .catchall {:try_start_1 .. :try_end_1} :catchall_0

    monitor-exit v2

    return v8

    .line 86
    :cond_4
    :try_start_2
    invoke-static {v1, v6, v5}, Lcom/dubaocheng/toolkit/UpdateBackground;->cleanup(Landroid/content/Context;Lcom/dubaocheng/toolkit/UpdateBackground$Record;Z)V
    :try_end_2
    .catchall {:try_start_2 .. :try_end_2} :catchall_0

    .line 87
    nop

    .line 89
    const-wide/16 v6, -0x1

    :try_start_3
    invoke-static/range {p0 .. p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->dm(Landroid/content/Context;)Landroid/app/DownloadManager;

    move-result-object v9
    :try_end_3
    .catch Ljava/lang/RuntimeException; {:try_start_3 .. :try_end_3} :catch_1
    .catchall {:try_start_3 .. :try_end_3} :catchall_0

    if-nez v9, :cond_5

    monitor-exit v2

    return v5

    .line 90
    :cond_5
    :try_start_4
    sget-object v10, Landroid/os/Environment;->DIRECTORY_DOWNLOADS:Ljava/lang/String;

    invoke-virtual {v1, v10}, Lcom/dubaocheng/toolkit/MainActivity;->getExternalFilesDir(Ljava/lang/String;)Ljava/io/File;

    move-result-object v10

    .line 91
    if-eqz v10, :cond_a

    invoke-virtual {v10}, Ljava/io/File;->getUsableSpace()J

    move-result-wide v10

    iget-wide v12, v0, Lcom/dubaocheng/toolkit/UpdateAsset;->size:J

    const-wide/32 v14, 0xa00000

    add-long/2addr v12, v14

    cmp-long v10, v10, v12

    if-ltz v10, :cond_a

    invoke-virtual/range {p0 .. p0}, Lcom/dubaocheng/toolkit/MainActivity;->getCacheDir()Ljava/io/File;

    move-result-object v10

    invoke-virtual {v10}, Ljava/io/File;->getUsableSpace()J

    move-result-wide v10

    iget-wide v12, v0, Lcom/dubaocheng/toolkit/UpdateAsset;->size:J

    add-long/2addr v12, v14

    cmp-long v10, v10, v12

    if-gez v10, :cond_6

    goto/16 :goto_1

    .line 93
    :cond_6
    new-instance v10, Ljava/lang/StringBuilder;

    const-string v11, "candidate-"

    invoke-direct {v10, v11}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    invoke-static {}, Ljava/util/UUID;->randomUUID()Ljava/util/UUID;

    move-result-object v11

    invoke-virtual {v10, v11}, Ljava/lang/StringBuilder;->append(Ljava/lang/Object;)Ljava/lang/StringBuilder;

    move-result-object v10

    const-string v11, ".apk"

    invoke-virtual {v10, v11}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v10

    invoke-virtual {v10}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v10

    .line 94
    new-instance v11, Landroid/app/DownloadManager$Request;

    iget-object v12, v0, Lcom/dubaocheng/toolkit/UpdateAsset;->url:Ljava/lang/String;

    invoke-static {v12}, Landroid/net/Uri;->parse(Ljava/lang/String;)Landroid/net/Uri;

    move-result-object v12

    invoke-direct {v11, v12}, Landroid/app/DownloadManager$Request;-><init>(Landroid/net/Uri;)V

    .line 95
    new-instance v12, Ljava/lang/StringBuilder;

    const-string v13, "\u6f7cChat \u66f4\u65b0 "

    invoke-direct {v12, v13}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    iget-object v13, v0, Lcom/dubaocheng/toolkit/UpdateAsset;->version:Ljava/lang/String;

    invoke-virtual {v12, v13}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v12

    invoke-virtual {v12}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v12

    invoke-virtual {v11, v12}, Landroid/app/DownloadManager$Request;->setTitle(Ljava/lang/CharSequence;)Landroid/app/DownloadManager$Request;

    move-result-object v11

    const-string v12, "\u5b89\u88c5\u5305\u4e0b\u8f7d\u4e2d\uff0c\u5b8c\u6210\u540e\u5c06\u6838\u9a8c"

    invoke-virtual {v11, v12}, Landroid/app/DownloadManager$Request;->setDescription(Ljava/lang/CharSequence;)Landroid/app/DownloadManager$Request;

    move-result-object v11

    .line 96
    const-string v12, "application/octet-stream"

    invoke-virtual {v11, v12}, Landroid/app/DownloadManager$Request;->setMimeType(Ljava/lang/String;)Landroid/app/DownloadManager$Request;

    move-result-object v11

    invoke-virtual {v11, v5}, Landroid/app/DownloadManager$Request;->setNotificationVisibility(I)Landroid/app/DownloadManager$Request;

    move-result-object v11

    .line 97
    sget-object v12, Landroid/os/Environment;->DIRECTORY_DOWNLOADS:Ljava/lang/String;

    new-instance v13, Ljava/lang/StringBuilder;

    invoke-static {v10}, Ljava/lang/String;->valueOf(Ljava/lang/Object;)Ljava/lang/String;

    move-result-object v14

    invoke-direct {v13, v14}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    const-string v14, ".part"

    invoke-virtual {v13, v14}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v13

    invoke-virtual {v13}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v13

    invoke-virtual {v11, v1, v12, v13}, Landroid/app/DownloadManager$Request;->setDestinationInExternalFilesDir(Landroid/content/Context;Ljava/lang/String;Ljava/lang/String;)Landroid/app/DownloadManager$Request;

    move-result-object v11

    .line 94
    nop

    .line 98
    invoke-virtual {v9, v11}, Landroid/app/DownloadManager;->enqueue(Landroid/app/DownloadManager$Request;)J

    move-result-wide v11
    :try_end_4
    .catch Ljava/lang/RuntimeException; {:try_start_4 .. :try_end_4} :catch_1
    .catchall {:try_start_4 .. :try_end_4} :catchall_0

    .line 99
    cmp-long v13, v11, v3

    if-gtz v13, :cond_7

    monitor-exit v2

    return v5

    .line 100
    :cond_7
    :try_start_5
    invoke-static/range {p0 .. p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->prefs(Landroid/content/Context;)Landroid/content/SharedPreferences;

    move-result-object v13

    invoke-interface {v13}, Landroid/content/SharedPreferences;->edit()Landroid/content/SharedPreferences$Editor;

    move-result-object v13

    const-string v14, "id"

    invoke-interface {v13, v14, v11, v12}, Landroid/content/SharedPreferences$Editor;->putLong(Ljava/lang/String;J)Landroid/content/SharedPreferences$Editor;

    move-result-object v13

    const-string v14, "ts"

    invoke-static {}, Ljava/lang/System;->currentTimeMillis()J

    move-result-wide v3

    invoke-interface {v13, v14, v3, v4}, Landroid/content/SharedPreferences$Editor;->putLong(Ljava/lang/String;J)Landroid/content/SharedPreferences$Editor;

    move-result-object v3

    const-string v4, "name"

    invoke-interface {v3, v4, v10}, Landroid/content/SharedPreferences$Editor;->putString(Ljava/lang/String;Ljava/lang/String;)Landroid/content/SharedPreferences$Editor;

    move-result-object v3

    .line 101
    const-string v4, "code"

    iget-wide v13, v0, Lcom/dubaocheng/toolkit/UpdateAsset;->code:J

    invoke-interface {v3, v4, v13, v14}, Landroid/content/SharedPreferences$Editor;->putLong(Ljava/lang/String;J)Landroid/content/SharedPreferences$Editor;

    move-result-object v3

    const-string v4, "version"

    iget-object v10, v0, Lcom/dubaocheng/toolkit/UpdateAsset;->version:Ljava/lang/String;

    invoke-interface {v3, v4, v10}, Landroid/content/SharedPreferences$Editor;->putString(Ljava/lang/String;Ljava/lang/String;)Landroid/content/SharedPreferences$Editor;

    move-result-object v3

    const-string v4, "url"

    iget-object v10, v0, Lcom/dubaocheng/toolkit/UpdateAsset;->url:Ljava/lang/String;

    invoke-interface {v3, v4, v10}, Landroid/content/SharedPreferences$Editor;->putString(Ljava/lang/String;Ljava/lang/String;)Landroid/content/SharedPreferences$Editor;

    move-result-object v3

    .line 102
    const-string v4, "sha"

    iget-object v10, v0, Lcom/dubaocheng/toolkit/UpdateAsset;->sha:Ljava/lang/String;

    invoke-interface {v3, v4, v10}, Landroid/content/SharedPreferences$Editor;->putString(Ljava/lang/String;Ljava/lang/String;)Landroid/content/SharedPreferences$Editor;

    move-result-object v3

    const-string v4, "size"

    iget-wide v13, v0, Lcom/dubaocheng/toolkit/UpdateAsset;->size:J

    invoke-interface {v3, v4, v13, v14}, Landroid/content/SharedPreferences$Editor;->putLong(Ljava/lang/String;J)Landroid/content/SharedPreferences$Editor;

    move-result-object v0

    const-string v3, "ready"

    invoke-interface {v0, v3, v5}, Landroid/content/SharedPreferences$Editor;->putBoolean(Ljava/lang/String;Z)Landroid/content/SharedPreferences$Editor;

    move-result-object v0

    const-string v3, "failed_id"

    invoke-interface {v0, v3}, Landroid/content/SharedPreferences$Editor;->remove(Ljava/lang/String;)Landroid/content/SharedPreferences$Editor;

    move-result-object v0

    invoke-interface {v0}, Landroid/content/SharedPreferences$Editor;->commit()Z

    move-result v0

    if-nez v0, :cond_8

    .line 103
    new-array v0, v8, [J

    aput-wide v11, v0, v5

    invoke-virtual {v9, v0}, Landroid/app/DownloadManager;->remove([J)I
    :try_end_5
    .catch Ljava/lang/RuntimeException; {:try_start_5 .. :try_end_5} :catch_0
    .catchall {:try_start_5 .. :try_end_5} :catchall_0

    monitor-exit v2

    return v5

    .line 105
    :cond_8
    :try_start_6
    sput-wide v6, Lcom/dubaocheng/toolkit/UpdateBackground;->hidden:J

    .line 106
    sget-object v0, Lcom/dubaocheng/toolkit/UpdateBackground;->visible:Ljava/lang/ref/WeakReference;

    invoke-virtual {v0}, Ljava/lang/ref/WeakReference;->get()Ljava/lang/Object;

    move-result-object v0

    if-ne v0, v1, :cond_9

    invoke-static {v8}, Lcom/dubaocheng/toolkit/UpdateBackground;->watch(Z)V
    :try_end_6
    .catch Ljava/lang/RuntimeException; {:try_start_6 .. :try_end_6} :catch_0
    .catchall {:try_start_6 .. :try_end_6} :catchall_0

    .line 107
    :cond_9
    monitor-exit v2

    return v8

    .line 108
    :catch_0
    move-exception v0

    move-wide v6, v11

    goto :goto_2

    .line 91
    :cond_a
    :goto_1
    monitor-exit v2

    return v5

    .line 108
    :catch_1
    move-exception v0

    :goto_2
    const-wide/16 v3, 0x0

    cmp-long v0, v6, v3

    if-lez v0, :cond_b

    :try_start_7
    invoke-static/range {p0 .. p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->dm(Landroid/content/Context;)Landroid/app/DownloadManager;

    move-result-object v0

    new-array v1, v8, [J

    aput-wide v6, v1, v5

    invoke-virtual {v0, v1}, Landroid/app/DownloadManager;->remove([J)I
    :try_end_7
    .catch Ljava/lang/RuntimeException; {:try_start_7 .. :try_end_7} :catch_2
    .catchall {:try_start_7 .. :try_end_7} :catchall_0

    goto :goto_3

    :catch_2
    move-exception v0

    :cond_b
    :goto_3
    monitor-exit v2

    return v5

    .line 81
    :cond_c
    :goto_4
    monitor-exit v2

    return v5

    .line 79
    :catchall_0
    move-exception v0

    monitor-exit v2

    throw v0
.end method

.method private static status(Landroid/content/Context;Lcom/dubaocheng/toolkit/UpdateBackground$Record;)Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;
    .locals 11

    .line 284
    const/4 v0, -0x2

    const-wide/16 v1, 0x0

    const/4 v3, 0x0

    :try_start_0
    invoke-static {p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->dm(Landroid/content/Context;)Landroid/app/DownloadManager;

    move-result-object p0

    new-instance v4, Landroid/app/DownloadManager$Query;

    invoke-direct {v4}, Landroid/app/DownloadManager$Query;-><init>()V

    iget-wide v5, p1, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->id:J

    const/4 v7, 0x1

    new-array v7, v7, [J

    const/4 v8, 0x0

    aput-wide v5, v7, v8

    invoke-virtual {v4, v7}, Landroid/app/DownloadManager$Query;->setFilterById([J)Landroid/app/DownloadManager$Query;

    move-result-object v4

    invoke-virtual {p0, v4}, Landroid/app/DownloadManager;->query(Landroid/app/DownloadManager$Query;)Landroid/database/Cursor;

    move-result-object p0
    :try_end_0
    .catchall {:try_start_0 .. :try_end_0} :catchall_1

    .line 285
    if-nez p0, :cond_1

    :try_start_1
    new-instance v4, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;

    invoke-direct {v4, p1, v0, v1, v2}, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;-><init>(Lcom/dubaocheng/toolkit/UpdateBackground$Record;IJ)V
    :try_end_1
    .catchall {:try_start_1 .. :try_end_1} :catchall_0

    .line 290
    if-eqz p0, :cond_0

    :try_start_2
    invoke-interface {p0}, Landroid/database/Cursor;->close()V
    :try_end_2
    .catchall {:try_start_2 .. :try_end_2} :catchall_1

    :cond_0
    return-object v4

    .line 286
    :cond_1
    :try_start_3
    invoke-interface {p0}, Landroid/database/Cursor;->moveToFirst()Z

    move-result v4

    if-nez v4, :cond_3

    new-instance v4, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;

    const/4 v5, -0x1

    invoke-direct {v4, p1, v5, v1, v2}, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;-><init>(Lcom/dubaocheng/toolkit/UpdateBackground$Record;IJ)V
    :try_end_3
    .catchall {:try_start_3 .. :try_end_3} :catchall_0

    .line 290
    if-eqz p0, :cond_2

    :try_start_4
    invoke-interface {p0}, Landroid/database/Cursor;->close()V
    :try_end_4
    .catchall {:try_start_4 .. :try_end_4} :catchall_1

    :cond_2
    return-object v4

    .line 287
    :cond_3
    :try_start_5
    new-instance v10, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;

    const-string v4, "status"

    invoke-interface {p0, v4}, Landroid/database/Cursor;->getColumnIndexOrThrow(Ljava/lang/String;)I

    move-result v4

    invoke-interface {p0, v4}, Landroid/database/Cursor;->getInt(I)I

    move-result v6

    .line 288
    const-string v4, "reason"

    invoke-interface {p0, v4}, Landroid/database/Cursor;->getColumnIndexOrThrow(Ljava/lang/String;)I

    move-result v4

    invoke-interface {p0, v4}, Landroid/database/Cursor;->getInt(I)I

    move-result v7

    .line 289
    const-string v4, "bytes_so_far"

    invoke-interface {p0, v4}, Landroid/database/Cursor;->getColumnIndexOrThrow(Ljava/lang/String;)I

    move-result v4

    invoke-interface {p0, v4}, Landroid/database/Cursor;->getLong(I)J

    move-result-wide v8

    .line 287
    move-object v4, v10

    move-object v5, p1

    invoke-direct/range {v4 .. v9}, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;-><init>(Lcom/dubaocheng/toolkit/UpdateBackground$Record;IIJ)V
    :try_end_5
    .catchall {:try_start_5 .. :try_end_5} :catchall_0

    .line 290
    if-eqz p0, :cond_4

    :try_start_6
    invoke-interface {p0}, Landroid/database/Cursor;->close()V

    .line 287
    :cond_4
    return-object v10

    :catchall_0
    move-exception v3

    .line 290
    if-eqz p0, :cond_5

    invoke-interface {p0}, Landroid/database/Cursor;->close()V

    :cond_5
    throw v3
    :try_end_6
    .catchall {:try_start_6 .. :try_end_6} :catchall_1

    :catchall_1
    move-exception p0

    if-eqz v3, :cond_7

    if-eq v3, p0, :cond_6

    :try_start_7
    invoke-virtual {v3, p0}, Ljava/lang/Throwable;->addSuppressed(Ljava/lang/Throwable;)V

    :cond_6
    move-object p0, v3

    :cond_7
    throw p0
    :try_end_7
    .catch Ljava/lang/RuntimeException; {:try_start_7 .. :try_end_7} :catch_0

    :catch_0
    move-exception p0

    new-instance p0, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;

    invoke-direct {p0, p1, v0, v1, v2}, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;-><init>(Lcom/dubaocheng/toolkit/UpdateBackground$Record;IJ)V

    return-object p0
.end method

.method private static valid(Landroid/content/Context;Lcom/dubaocheng/toolkit/UpdateBackground$Record;)Z
    .locals 5

    .line 75
    const/4 v0, 0x0

    if-eqz p1, :cond_2

    iget-wide v1, p1, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->id:J

    const-wide/16 v3, 0x0

    cmp-long v1, v1, v3

    if-ltz v1, :cond_2

    iget-wide v1, p1, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->ts:J

    cmp-long v1, v1, v3

    if-lez v1, :cond_2

    invoke-static {}, Ljava/lang/System;->currentTimeMillis()J

    move-result-wide v1

    iget-wide v3, p1, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->ts:J

    sub-long/2addr v1, v3

    const-wide/32 v3, 0xa4cb800

    cmp-long v1, v1, v3

    if-gez v1, :cond_2

    iget-object v1, p1, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->name:Ljava/lang/String;

    const-string v2, "candidate-[0-9a-f-]{36}\\.apk"

    invoke-virtual {v1, v2}, Ljava/lang/String;->matches(Ljava/lang/String;)Z

    move-result v1

    if-nez v1, :cond_0

    goto :goto_0

    .line 76
    :cond_0
    :try_start_0
    iget-object v1, p1, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->asset:Lcom/dubaocheng/toolkit/UpdateAsset;

    iget-wide v1, v1, Lcom/dubaocheng/toolkit/UpdateAsset;->code:J

    invoke-static {p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->current(Landroid/content/Context;)J

    move-result-wide v3

    cmp-long p0, v1, v3

    if-lez p0, :cond_1

    iget-object p0, p1, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->asset:Lcom/dubaocheng/toolkit/UpdateAsset;

    iget-object p0, p0, Lcom/dubaocheng/toolkit/UpdateAsset;->version:Ljava/lang/String;

    iget-object p1, p1, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->asset:Lcom/dubaocheng/toolkit/UpdateAsset;

    iget-object p1, p1, Lcom/dubaocheng/toolkit/UpdateAsset;->url:Ljava/lang/String;

    invoke-static {p0, p1}, Lcom/dubaocheng/toolkit/UpdateAsset;->allowed(Ljava/lang/String;Ljava/lang/String;)Z

    move-result p0
    :try_end_0
    .catch Ljava/lang/RuntimeException; {:try_start_0 .. :try_end_0} :catch_0

    if-eqz p0, :cond_1

    const/4 p0, 0x1

    return p0

    :cond_1
    return v0

    :catch_0
    move-exception p0

    return v0

    .line 75
    :cond_2
    :goto_0
    return v0
.end method

.method static verify(Landroid/content/Context;J)V
    .locals 3

    .line 293
    const-wide/16 v0, 0x0

    cmp-long v0, p1, v0

    if-lez v0, :cond_0

    sget-object v0, Lcom/dubaocheng/toolkit/UpdateBackground;->VERIFYING:Ljava/util/concurrent/atomic/AtomicLong;

    const-wide/16 v1, -0x1

    invoke-virtual {v0, v1, v2, p1, p2}, Ljava/util/concurrent/atomic/AtomicLong;->compareAndSet(JJ)Z

    move-result v0

    if-eqz v0, :cond_0

    invoke-static {p0, p1, p2}, Lcom/dubaocheng/toolkit/UpdateBackground;->verifyOwned(Landroid/content/Context;J)V

    .line 294
    :cond_0
    return-void
.end method

.method private static verifyFile(Landroid/content/Context;J)V
    .locals 13

    .line 299
    invoke-static {p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->record(Landroid/content/Context;)Lcom/dubaocheng/toolkit/UpdateBackground$Record;

    move-result-object v0

    invoke-static {p0, v0}, Lcom/dubaocheng/toolkit/UpdateBackground;->valid(Landroid/content/Context;Lcom/dubaocheng/toolkit/UpdateBackground$Record;)Z

    move-result v1

    if-eqz v1, :cond_13

    iget-wide v1, v0, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->id:J

    cmp-long v1, v1, p1

    if-nez v1, :cond_13

    iget-boolean v1, v0, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->ready:Z

    if-nez v1, :cond_13

    iget-boolean v1, v0, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->failed:Z

    if-eqz v1, :cond_0

    goto/16 :goto_8

    .line 300
    :cond_0
    invoke-static {p0, v0}, Lcom/dubaocheng/toolkit/UpdateBackground;->status(Landroid/content/Context;Lcom/dubaocheng/toolkit/UpdateBackground$Record;)Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;

    move-result-object v1

    iget v1, v1, Lcom/dubaocheng/toolkit/UpdateBackground$Snapshot;->status:I

    .line 301
    const/16 v2, 0x10

    const/4 v3, 0x0

    if-eq v1, v2, :cond_12

    const/4 v2, -0x1

    if-ne v1, v2, :cond_1

    goto/16 :goto_7

    .line 302
    :cond_1
    const/16 v2, 0x8

    if-eq v1, v2, :cond_2

    return-void

    .line 303
    :cond_2
    invoke-static {p0, v0}, Lcom/dubaocheng/toolkit/UpdateBackground;->saved(Landroid/content/Context;Lcom/dubaocheng/toolkit/UpdateBackground$Record;)Ljava/io/File;

    move-result-object v1

    invoke-virtual {v1}, Ljava/io/File;->getParentFile()Ljava/io/File;

    move-result-object v2

    new-instance v4, Ljava/io/File;

    new-instance v5, Ljava/lang/StringBuilder;

    iget-object v6, v0, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->name:Ljava/lang/String;

    invoke-static {v6}, Ljava/lang/String;->valueOf(Ljava/lang/Object;)Ljava/lang/String;

    move-result-object v6

    invoke-direct {v5, v6}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V

    invoke-static {}, Ljava/util/UUID;->randomUUID()Ljava/util/UUID;

    move-result-object v6

    invoke-virtual {v5, v6}, Ljava/lang/StringBuilder;->append(Ljava/lang/Object;)Ljava/lang/StringBuilder;

    move-result-object v5

    const-string v6, ".tmp.apk"

    invoke-virtual {v5, v6}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v5

    invoke-virtual {v5}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v5

    invoke-direct {v4, v2, v5}, Ljava/io/File;-><init>(Ljava/io/File;Ljava/lang/String;)V

    .line 305
    :try_start_0
    invoke-virtual {v2}, Ljava/io/File;->isDirectory()Z

    move-result v5

    if-nez v5, :cond_4

    invoke-virtual {v2}, Ljava/io/File;->mkdirs()Z

    move-result v2

    if-eqz v2, :cond_3

    goto :goto_0

    :cond_3
    new-instance p1, Ljava/io/IOException;

    invoke-direct {p1}, Ljava/io/IOException;-><init>()V

    throw p1
    :try_end_0
    .catch Ljava/lang/Exception; {:try_start_0 .. :try_end_0} :catch_1
    .catchall {:try_start_0 .. :try_end_0} :catchall_4

    .line 307
    :cond_4
    :goto_0
    const/4 v2, 0x0

    :try_start_1
    new-instance v5, Landroid/os/ParcelFileDescriptor$AutoCloseInputStream;

    invoke-static {p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->dm(Landroid/content/Context;)Landroid/app/DownloadManager;

    move-result-object v6

    invoke-virtual {v6, p1, p2}, Landroid/app/DownloadManager;->openDownloadedFile(J)Landroid/os/ParcelFileDescriptor;

    move-result-object v6

    invoke-direct {v5, v6}, Landroid/os/ParcelFileDescriptor$AutoCloseInputStream;-><init>(Landroid/os/ParcelFileDescriptor;)V
    :try_end_1
    .catchall {:try_start_1 .. :try_end_1} :catchall_3

    .line 308
    :try_start_2
    new-instance v6, Ljava/io/FileOutputStream;

    invoke-direct {v6, v4}, Ljava/io/FileOutputStream;-><init>(Ljava/io/File;)V
    :try_end_2
    .catchall {:try_start_2 .. :try_end_2} :catchall_2

    .line 309
    const/high16 v7, 0x10000

    :try_start_3
    new-array v7, v7, [B

    const-wide/16 v8, 0x0

    :goto_1
    invoke-virtual {v5, v7}, Ljava/io/InputStream;->read([B)I

    move-result v10

    if-gez v10, :cond_a

    .line 310
    iget-object v7, v0, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->asset:Lcom/dubaocheng/toolkit/UpdateAsset;

    iget-wide v10, v7, Lcom/dubaocheng/toolkit/UpdateAsset;->size:J

    cmp-long v7, v8, v10

    if-nez v7, :cond_9

    invoke-virtual {v6}, Ljava/io/FileOutputStream;->getFD()Ljava/io/FileDescriptor;

    move-result-object v7

    invoke-virtual {v7}, Ljava/io/FileDescriptor;->sync()V
    :try_end_3
    .catchall {:try_start_3 .. :try_end_3} :catchall_1

    .line 311
    :try_start_4
    invoke-virtual {v6}, Ljava/io/FileOutputStream;->close()V
    :try_end_4
    .catchall {:try_start_4 .. :try_end_4} :catchall_2

    :try_start_5
    invoke-virtual {v5}, Ljava/io/InputStream;->close()V
    :try_end_5
    .catchall {:try_start_5 .. :try_end_5} :catchall_3

    .line 312
    :try_start_6
    iget-object v2, v0, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->asset:Lcom/dubaocheng/toolkit/UpdateAsset;

    new-instance v5, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda8;

    invoke-direct {v5}, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda8;-><init>()V

    invoke-virtual {v2, v4, v5}, Lcom/dubaocheng/toolkit/UpdateAsset;->verify(Ljava/io/File;Lcom/dubaocheng/toolkit/UpdateAsset$Progress;)V

    .line 313
    iget-object v2, v0, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->asset:Lcom/dubaocheng/toolkit/UpdateAsset;

    invoke-static {p0, v4, v2}, Lcom/dubaocheng/toolkit/UpdateBackground;->checkPackage(Landroid/content/Context;Ljava/io/File;Lcom/dubaocheng/toolkit/UpdateAsset;)V

    .line 314
    invoke-static {}, Ljava/lang/Thread;->currentThread()Ljava/lang/Thread;

    move-result-object v2

    invoke-virtual {v2}, Ljava/lang/Thread;->isInterrupted()Z

    move-result v2
    :try_end_6
    .catch Ljava/lang/Exception; {:try_start_6 .. :try_end_6} :catch_1
    .catchall {:try_start_6 .. :try_end_6} :catchall_4

    if-eqz v2, :cond_5

    .line 322
    invoke-virtual {v4}, Ljava/io/File;->delete()Z

    .line 314
    return-void

    .line 315
    :cond_5
    :try_start_7
    const-class v2, Lcom/dubaocheng/toolkit/UpdateBackground;

    monitor-enter v2
    :try_end_7
    .catch Ljava/lang/Exception; {:try_start_7 .. :try_end_7} :catch_1
    .catchall {:try_start_7 .. :try_end_7} :catchall_4

    .line 316
    :try_start_8
    invoke-static {p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->record(Landroid/content/Context;)Lcom/dubaocheng/toolkit/UpdateBackground$Record;

    move-result-object v5

    invoke-static {p0, v5}, Lcom/dubaocheng/toolkit/UpdateBackground;->valid(Landroid/content/Context;Lcom/dubaocheng/toolkit/UpdateBackground$Record;)Z

    move-result v6

    if-eqz v6, :cond_8

    iget-wide v6, v5, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->id:J

    cmp-long v6, v6, p1

    if-nez v6, :cond_8

    iget-boolean v6, v5, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->ready:Z

    if-nez v6, :cond_8

    iget-boolean v5, v5, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->failed:Z

    if-eqz v5, :cond_6

    goto :goto_3

    .line 317
    :cond_6
    invoke-virtual {v4, v1}, Ljava/io/File;->renameTo(Ljava/io/File;)Z

    move-result v1

    if-eqz v1, :cond_7

    invoke-static {p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->prefs(Landroid/content/Context;)Landroid/content/SharedPreferences;

    move-result-object v1

    invoke-interface {v1}, Landroid/content/SharedPreferences;->edit()Landroid/content/SharedPreferences$Editor;

    move-result-object v1

    const-string v5, "ready"

    const/4 v6, 0x1

    invoke-interface {v1, v5, v6}, Landroid/content/SharedPreferences$Editor;->putBoolean(Ljava/lang/String;Z)Landroid/content/SharedPreferences$Editor;

    move-result-object v1

    invoke-interface {v1}, Landroid/content/SharedPreferences$Editor;->commit()Z

    move-result v1

    if-eqz v1, :cond_7

    .line 315
    monitor-exit v2
    :try_end_8
    .catchall {:try_start_8 .. :try_end_8} :catchall_0

    .line 319
    :try_start_9
    invoke-static {p0}, Lcom/dubaocheng/toolkit/UpdateBackground;->dm(Landroid/content/Context;)Landroid/app/DownloadManager;

    move-result-object v1

    new-array v2, v6, [J

    aput-wide p1, v2, v3

    invoke-virtual {v1, v2}, Landroid/app/DownloadManager;->remove([J)I
    :try_end_9
    .catch Ljava/lang/RuntimeException; {:try_start_9 .. :try_end_9} :catch_0
    .catch Ljava/lang/Exception; {:try_start_9 .. :try_end_9} :catch_1
    .catchall {:try_start_9 .. :try_end_9} :catchall_4

    goto :goto_2

    :catch_0
    move-exception p1

    .line 320
    :goto_2
    :try_start_a
    invoke-static {p0, v6}, Lcom/dubaocheng/toolkit/UpdateBackground;->notifyFinished(Landroid/content/Context;Z)V

    .line 321
    sget-object p1, Lcom/dubaocheng/toolkit/UpdateBackground;->UI:Landroid/os/Handler;

    new-instance p2, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda9;

    invoke-direct {p2}, Lcom/dubaocheng/toolkit/UpdateBackground$$ExternalSyntheticLambda9;-><init>()V

    invoke-virtual {p1, p2}, Landroid/os/Handler;->post(Ljava/lang/Runnable;)Z
    :try_end_a
    .catch Ljava/lang/Exception; {:try_start_a .. :try_end_a} :catch_1
    .catchall {:try_start_a .. :try_end_a} :catchall_4

    goto/16 :goto_5

    .line 317
    :cond_7
    :try_start_b
    new-instance p1, Ljava/io/IOException;

    invoke-direct {p1}, Ljava/io/IOException;-><init>()V

    throw p1

    .line 316
    :cond_8
    :goto_3
    monitor-exit v2
    :try_end_b
    .catchall {:try_start_b .. :try_end_b} :catchall_0

    .line 322
    invoke-virtual {v4}, Ljava/io/File;->delete()Z

    return-void

    .line 315
    :catchall_0
    move-exception p1

    :try_start_c
    monitor-exit v2
    :try_end_c
    .catchall {:try_start_c .. :try_end_c} :catchall_0

    :try_start_d
    throw p1
    :try_end_d
    .catch Ljava/lang/Exception; {:try_start_d .. :try_end_d} :catch_1
    .catchall {:try_start_d .. :try_end_d} :catchall_4

    .line 310
    :cond_9
    :try_start_e
    new-instance p1, Ljava/io/IOException;

    invoke-direct {p1}, Ljava/io/IOException;-><init>()V

    throw p1

    .line 309
    :cond_a
    invoke-static {}, Ljava/lang/Thread;->currentThread()Ljava/lang/Thread;

    move-result-object v11

    invoke-virtual {v11}, Ljava/lang/Thread;->isInterrupted()Z

    move-result v11
    :try_end_e
    .catchall {:try_start_e .. :try_end_e} :catchall_1

    if-eqz v11, :cond_b

    .line 311
    :try_start_f
    invoke-virtual {v6}, Ljava/io/FileOutputStream;->close()V
    :try_end_f
    .catchall {:try_start_f .. :try_end_f} :catchall_2

    :try_start_10
    invoke-virtual {v5}, Ljava/io/InputStream;->close()V
    :try_end_10
    .catchall {:try_start_10 .. :try_end_10} :catchall_3

    .line 322
    invoke-virtual {v4}, Ljava/io/File;->delete()Z

    .line 309
    return-void

    :cond_b
    int-to-long v11, v10

    add-long/2addr v8, v11

    :try_start_11
    iget-object v11, v0, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->asset:Lcom/dubaocheng/toolkit/UpdateAsset;

    iget-wide v11, v11, Lcom/dubaocheng/toolkit/UpdateAsset;->size:J

    cmp-long v11, v8, v11

    if-gtz v11, :cond_c

    invoke-virtual {v6, v7, v3, v10}, Ljava/io/FileOutputStream;->write([BII)V

    goto/16 :goto_1

    :cond_c
    new-instance p1, Ljava/io/IOException;

    invoke-direct {p1}, Ljava/io/IOException;-><init>()V

    throw p1
    :try_end_11
    .catchall {:try_start_11 .. :try_end_11} :catchall_1

    .line 311
    :catchall_1
    move-exception p1

    move-object v2, p1

    :try_start_12
    invoke-virtual {v6}, Ljava/io/FileOutputStream;->close()V

    throw v2
    :try_end_12
    .catchall {:try_start_12 .. :try_end_12} :catchall_2

    :catchall_2
    move-exception p1

    if-eqz v2, :cond_d

    if-eq v2, p1, :cond_e

    :try_start_13
    invoke-virtual {v2, p1}, Ljava/lang/Throwable;->addSuppressed(Ljava/lang/Throwable;)V

    goto :goto_4

    :cond_d
    move-object v2, p1

    :cond_e
    :goto_4
    invoke-virtual {v5}, Ljava/io/InputStream;->close()V

    throw v2
    :try_end_13
    .catchall {:try_start_13 .. :try_end_13} :catchall_3

    :catchall_3
    move-exception p1

    if-eqz v2, :cond_10

    if-eq v2, p1, :cond_f

    :try_start_14
    invoke-virtual {v2, p1}, Ljava/lang/Throwable;->addSuppressed(Ljava/lang/Throwable;)V

    :cond_f
    move-object p1, v2

    :cond_10
    throw p1
    :try_end_14
    .catch Ljava/lang/Exception; {:try_start_14 .. :try_end_14} :catch_1
    .catchall {:try_start_14 .. :try_end_14} :catchall_4

    .line 322
    :catchall_4
    move-exception p0

    goto :goto_6

    :catch_1
    move-exception p1

    :try_start_15
    invoke-static {}, Ljava/lang/Thread;->currentThread()Ljava/lang/Thread;

    move-result-object p1

    invoke-virtual {p1}, Ljava/lang/Thread;->isInterrupted()Z

    move-result p1

    if-nez p1, :cond_11

    invoke-static {p0, v0, v3}, Lcom/dubaocheng/toolkit/UpdateBackground;->fail(Landroid/content/Context;Lcom/dubaocheng/toolkit/UpdateBackground$Record;Z)V
    :try_end_15
    .catchall {:try_start_15 .. :try_end_15} :catchall_4

    :cond_11
    :goto_5
    invoke-virtual {v4}, Ljava/io/File;->delete()Z

    .line 323
    return-void

    .line 322
    :goto_6
    invoke-virtual {v4}, Ljava/io/File;->delete()Z

    throw p0

    .line 301
    :cond_12
    :goto_7
    invoke-static {p0, v0, v3}, Lcom/dubaocheng/toolkit/UpdateBackground;->fail(Landroid/content/Context;Lcom/dubaocheng/toolkit/UpdateBackground$Record;Z)V

    return-void

    .line 299
    :cond_13
    :goto_8
    return-void
.end method

.method private static verifyOwned(Landroid/content/Context;J)V
    .locals 3

    .line 296
    const-wide/16 v0, -0x1

    :try_start_0
    invoke-static {p0, p1, p2}, Lcom/dubaocheng/toolkit/UpdateBackground;->verifyFile(Landroid/content/Context;J)V
    :try_end_0
    .catchall {:try_start_0 .. :try_end_0} :catchall_0

    sget-object p0, Lcom/dubaocheng/toolkit/UpdateBackground;->VERIFYING:Ljava/util/concurrent/atomic/AtomicLong;

    invoke-virtual {p0, p1, p2, v0, v1}, Ljava/util/concurrent/atomic/AtomicLong;->compareAndSet(JJ)Z

    .line 297
    return-void

    .line 296
    :catchall_0
    move-exception p0

    sget-object v2, Lcom/dubaocheng/toolkit/UpdateBackground;->VERIFYING:Ljava/util/concurrent/atomic/AtomicLong;

    invoke-virtual {v2, p1, p2, v0, v1}, Ljava/util/concurrent/atomic/AtomicLong;->compareAndSet(JJ)Z

    throw p0
.end method

.method private static watch(Z)V
    .locals 2

    .line 135
    sget-object v0, Lcom/dubaocheng/toolkit/UpdateBackground;->visible:Ljava/lang/ref/WeakReference;

    invoke-virtual {v0}, Ljava/lang/ref/WeakReference;->get()Ljava/lang/Object;

    move-result-object v0

    if-nez v0, :cond_0

    return-void

    .line 136
    :cond_0
    if-eqz p0, :cond_1

    const/4 p0, 0x1

    sput-boolean p0, Lcom/dubaocheng/toolkit/UpdateBackground;->force:Z

    const-wide/16 v0, -0x1

    sput-wide v0, Lcom/dubaocheng/toolkit/UpdateBackground;->hidden:J

    .line 137
    :cond_1
    sget-object p0, Lcom/dubaocheng/toolkit/UpdateBackground;->UI:Landroid/os/Handler;

    sget-object v0, Lcom/dubaocheng/toolkit/UpdateBackground;->NEXT:Ljava/lang/Runnable;

    invoke-virtual {p0, v0}, Landroid/os/Handler;->removeCallbacks(Ljava/lang/Runnable;)V

    .line 138
    sget-object p0, Lcom/dubaocheng/toolkit/UpdateBackground;->UI:Landroid/os/Handler;

    sget-object v0, Lcom/dubaocheng/toolkit/UpdateBackground;->NEXT:Ljava/lang/Runnable;

    invoke-virtual {p0, v0}, Landroid/os/Handler;->post(Ljava/lang/Runnable;)Z

    .line 139
    return-void
.end method

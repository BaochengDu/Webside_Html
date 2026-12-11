.class final Lcom/dubaocheng/toolkit/UpdateBackground$Record;
.super Ljava/lang/Object;
.source "UpdateBackground.java"


# annotations
.annotation system Ldalvik/annotation/EnclosingClass;
    value = Lcom/dubaocheng/toolkit/UpdateBackground;
.end annotation

.annotation system Ldalvik/annotation/InnerClass;
    accessFlags = 0x1a
    name = "Record"
.end annotation


# instance fields
.field final asset:Lcom/dubaocheng/toolkit/UpdateAsset;

.field final failed:Z

.field final id:J

.field final name:Ljava/lang/String;

.field final ready:Z

.field final ts:J


# direct methods
.method constructor <init>(Landroid/content/SharedPreferences;)V
    .locals 18
    .annotation system Ldalvik/annotation/Throws;
        value = {
            Ljava/io/IOException;
        }
    .end annotation

    .line 60
    move-object/from16 v0, p0

    move-object/from16 v1, p1

    invoke-direct/range {p0 .. p0}, Ljava/lang/Object;-><init>()V

    .line 61
    const-string v2, "failed_id"

    const-wide/16 v3, -0x1

    invoke-interface {v1, v2, v3, v4}, Landroid/content/SharedPreferences;->getLong(Ljava/lang/String;J)J

    move-result-wide v5

    const-string v7, "id"

    invoke-interface {v1, v7, v5, v6}, Landroid/content/SharedPreferences;->getLong(Ljava/lang/String;J)J

    move-result-wide v5

    iput-wide v5, v0, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->id:J

    const-string v5, "ts"

    const-wide/16 v8, 0x0

    invoke-interface {v1, v5, v8, v9}, Landroid/content/SharedPreferences;->getLong(Ljava/lang/String;J)J

    move-result-wide v5

    iput-wide v5, v0, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->ts:J

    const-string v5, "name"

    const-string v6, ""

    invoke-interface {v1, v5, v6}, Landroid/content/SharedPreferences;->getString(Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v5

    iput-object v5, v0, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->name:Ljava/lang/String;

    .line 62
    new-instance v5, Lcom/dubaocheng/toolkit/UpdateAsset;

    const-string v10, "code"

    invoke-interface {v1, v10, v8, v9}, Landroid/content/SharedPreferences;->getLong(Ljava/lang/String;J)J

    move-result-wide v11

    const-string v10, "version"

    invoke-interface {v1, v10, v6}, Landroid/content/SharedPreferences;->getString(Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v13

    const-string v10, "url"

    invoke-interface {v1, v10, v6}, Landroid/content/SharedPreferences;->getString(Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v14

    const-string v10, "sha"

    invoke-interface {v1, v10, v6}, Landroid/content/SharedPreferences;->getString(Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;

    move-result-object v15

    const-string v6, "size"

    invoke-interface {v1, v6, v8, v9}, Landroid/content/SharedPreferences;->getLong(Ljava/lang/String;J)J

    move-result-wide v16

    move-object v10, v5

    invoke-direct/range {v10 .. v17}, Lcom/dubaocheng/toolkit/UpdateAsset;-><init>(JLjava/lang/String;Ljava/lang/String;Ljava/lang/String;J)V

    iput-object v5, v0, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->asset:Lcom/dubaocheng/toolkit/UpdateAsset;

    .line 63
    const-string v5, "ready"

    const/4 v6, 0x0

    invoke-interface {v1, v5, v6}, Landroid/content/SharedPreferences;->getBoolean(Ljava/lang/String;Z)Z

    move-result v5

    iput-boolean v5, v0, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->ready:Z

    .line 64
    invoke-interface {v1, v7, v3, v4}, Landroid/content/SharedPreferences;->getLong(Ljava/lang/String;J)J

    move-result-wide v10

    cmp-long v5, v10, v8

    if-gtz v5, :cond_0

    invoke-interface {v1, v2, v3, v4}, Landroid/content/SharedPreferences;->getLong(Ljava/lang/String;J)J

    move-result-wide v1

    cmp-long v1, v1, v8

    if-lez v1, :cond_0

    const/4 v6, 0x1

    :cond_0
    iput-boolean v6, v0, Lcom/dubaocheng/toolkit/UpdateBackground$Record;->failed:Z

    .line 65
    return-void
.end method

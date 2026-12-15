.class public final Lcom/dubaocheng/toolkit/WalletRewardSheet;
.super Landroid/app/DialogFragment;
.source "WalletRewardSheet.java"

.field private final static IO:Ljava/util/concurrent/ExecutorService;

.field private final static PICK:I = 291

.field private final static TAG:Ljava/lang/String; = "native-wallet-reward"

.field private api:Lcom/dubaocheng/toolkit/Api;

.field private app:Lcom/dubaocheng/toolkit/MainActivity;

.field private body:Landroid/widget/LinearLayout;

.field private busy:Z

.field private card:I

.field private claimed:Z

.field private confirmation:Landroid/app/AlertDialog;

.field private copy:Landroid/widget/TextView;

.field private dismissed:Z

.field private enabled:Z

.field private ink:I

.field private link:Ljava/lang/String;

.field private muted:I

.field private owner:Ljava/lang/String;

.field private panel:I

.field private pickerOpen:Z

.field private retry:Landroid/widget/TextView;

.field private rules:Landroid/widget/TextView;

.field private session:J

.field private status:Landroid/widget/TextView;

.field private upload:Landroid/widget/TextView;

.field private violet:I

.field private yellow:I

.method static constructor <clinit>()V
  .registers 1
  .line 21
    invoke-static { }, Ljava/util/concurrent/Executors;->newSingleThreadExecutor()Ljava/util/concurrent/ExecutorService;
    move-result-object v0
    sput-object v0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->IO:Ljava/util/concurrent/ExecutorService;
    return-void
.end method

.method public constructor <init>()V
  .registers 2
  .line 18
    invoke-direct { p0 }, Landroid/app/DialogFragment;-><init>()V
  .line 24
    const-string v0, ""
    iput-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->link:Ljava/lang/String;
  .line 18
    return-void
.end method

.method private action(Landroid/widget/LinearLayout;Ljava/lang/String;ZLjava/lang/Runnable;)Landroid/widget/TextView;
  .registers 8
  .line 74
    new-instance v0, Landroid/widget/Button;
    iget-object v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->app:Lcom/dubaocheng/toolkit/MainActivity;
    invoke-direct { v0, v1 }, Landroid/widget/Button;-><init>(Landroid/content/Context;)V
    const/4 v1, 0
    invoke-virtual { v0, v1 }, Landroid/widget/Button;->setAllCaps(Z)V
    invoke-virtual { v0, p2 }, Landroid/widget/Button;->setText(Ljava/lang/CharSequence;)V
    if-eqz p3, :L0
    const p2, -14148804
    goto :L1
  :L0
    iget p2, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->violet:I
  :L1
    invoke-virtual { v0, p2 }, Landroid/widget/Button;->setTextColor(I)V
    const/high16 p2, 16752
    invoke-virtual { v0, p2 }, Landroid/widget/Button;->setTextSize(F)V
  .line 75
    const/16 p2, 46
    invoke-direct { p0, p2 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->dp(I)I
    move-result p2
    invoke-virtual { v0, p2 }, Landroid/widget/Button;->setMinHeight(I)V
    new-instance p2, Landroid/graphics/drawable/RippleDrawable;
  .line 76
    const/high16 v1, 9216
    invoke-static { v1 }, Landroid/content/res/ColorStateList;->valueOf(I)Landroid/content/res/ColorStateList;
    move-result-object v1
    if-eqz p3, :L2
    iget p3, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->yellow:I
    goto :L3
  :L2
    iget p3, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->panel:I
  :L3
    const/16 v2, 12
    invoke-direct { p0, p3, v2 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->shape(II)Landroid/graphics/drawable/GradientDrawable;
    move-result-object p3
    const/4 v2, 0
    invoke-direct { p2, v1, p3, v2 }, Landroid/graphics/drawable/RippleDrawable;-><init>(Landroid/content/res/ColorStateList;Landroid/graphics/drawable/Drawable;Landroid/graphics/drawable/Drawable;)V
  .line 75
    invoke-virtual { v0, p2 }, Landroid/widget/Button;->setBackground(Landroid/graphics/drawable/Drawable;)V
  .line 77
    new-instance p2, Lcom/dubaocheng/toolkit/WalletRewardSheet$$ExternalSyntheticLambda4;
    invoke-direct { p2, p4 }, Lcom/dubaocheng/toolkit/WalletRewardSheet$$ExternalSyntheticLambda4;-><init>(Ljava/lang/Runnable;)V
    invoke-virtual { v0, p2 }, Landroid/widget/Button;->setOnClickListener(Landroid/view/View$OnClickListener;)V
    const/16 p2, 9
    invoke-direct { p0, p1, v0, p2 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->place(Landroid/widget/LinearLayout;Landroid/view/View;I)V
    return-object v0
.end method

.method private call(Ljava/lang/String;Lorg/json/JSONObject;)Lorg/json/JSONObject;
  .annotation system Ldalvik/annotation/Throws;
    value = {
      Ljava/lang/Exception;
    }
  .end annotation
  .registers 9
  .line 90
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->api:Lcom/dubaocheng/toolkit/Api;
    iget-object v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->owner:Ljava/lang/String;
    iget-wide v2, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->session:J
    new-instance v4, Lorg/json/JSONObject;
    invoke-direct { v4 }, Lorg/json/JSONObject;-><init>()V
    const-string v5, "action"
    invoke-virtual { v4, v5, p1 }, Lorg/json/JSONObject;->put(Ljava/lang/String;Ljava/lang/Object;)Lorg/json/JSONObject;
    move-result-object p1
    const-string v4, "args"
    invoke-virtual { p1, v4, p2 }, Lorg/json/JSONObject;->put(Ljava/lang/String;Ljava/lang/Object;)Lorg/json/JSONObject;
    move-result-object p1
    invoke-virtual { v0, v1, v2, v3, p1 }, Lcom/dubaocheng/toolkit/Api;->travelNative(Ljava/lang/String;JLorg/json/JSONObject;)Lorg/json/JSONObject;
    move-result-object p1
    return-object p1
.end method

.method private confirm(Landroid/graphics/Bitmap;)V
  .registers 7
  .line 161
    new-instance v0, Landroid/widget/ImageView;
    iget-object v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->app:Lcom/dubaocheng/toolkit/MainActivity;
    invoke-direct { v0, v1 }, Landroid/widget/ImageView;-><init>(Landroid/content/Context;)V
    sget-object v1, Landroid/widget/ImageView$ScaleType;->FIT_CENTER:Landroid/widget/ImageView$ScaleType;
    invoke-virtual { v0, v1 }, Landroid/widget/ImageView;->setScaleType(Landroid/widget/ImageView$ScaleType;)V
  .line 162
    const/16 v1, 210
    invoke-direct { p0, v1 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->dp(I)I
    move-result v1
    invoke-virtual { v0, v1 }, Landroid/widget/ImageView;->setMinimumHeight(I)V
    const/16 v1, 255
    invoke-direct { p0, v1 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->dp(I)I
    move-result v1
    invoke-virtual { v0, v1 }, Landroid/widget/ImageView;->setMaxHeight(I)V
    const/4 v1, 1
    invoke-virtual { v0, v1 }, Landroid/widget/ImageView;->setAdjustViewBounds(Z)V
  .line 163
    const-string v2, "\u5f85\u4e0a\u4f20\u7684\u5206\u4eab\u622a\u56fe"
    invoke-virtual { v0, v2 }, Landroid/widget/ImageView;->setContentDescription(Ljava/lang/CharSequence;)V
    invoke-virtual { v0, p1 }, Landroid/widget/ImageView;->setImageBitmap(Landroid/graphics/Bitmap;)V
  .line 164
    new-array v1, v1, [Z
  .line 165
    new-instance v2, Landroid/app/AlertDialog$Builder;
    iget-object v3, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->app:Lcom/dubaocheng/toolkit/MainActivity;
    invoke-direct { v2, v3 }, Landroid/app/AlertDialog$Builder;-><init>(Landroid/content/Context;)V
    const-string v3, "\u786e\u8ba4\u4e0a\u4f20\u5206\u4eab\u622a\u56fe"
    invoke-virtual { v2, v3 }, Landroid/app/AlertDialog$Builder;->setTitle(Ljava/lang/CharSequence;)Landroid/app/AlertDialog$Builder;
    move-result-object v2
  .line 166
    const-string v3, "\u8bf7\u5148\u786e\u8ba4\u622a\u56fe\u6ca1\u6709\u4e0d\u60f3\u5206\u4eab\u7684\u804a\u5929\u5185\u5bb9\u6216\u4e2a\u4eba\u4fe1\u606f\u3002"
    invoke-virtual { v2, v3 }, Landroid/app/AlertDialog$Builder;->setMessage(Ljava/lang/CharSequence;)Landroid/app/AlertDialog$Builder;
    move-result-object v2
  .line 167
    invoke-virtual { v2, v0 }, Landroid/app/AlertDialog$Builder;->setView(Landroid/view/View;)Landroid/app/AlertDialog$Builder;
    move-result-object v2
    const-string v3, "\u53d6\u6d88"
    const/4 v4, 0
    invoke-virtual { v2, v3, v4 }, Landroid/app/AlertDialog$Builder;->setNegativeButton(Ljava/lang/CharSequence;Landroid/content/DialogInterface$OnClickListener;)Landroid/app/AlertDialog$Builder;
    move-result-object v2
    new-instance v3, Lcom/dubaocheng/toolkit/WalletRewardSheet$$ExternalSyntheticLambda8;
    invoke-direct { v3, p0, v1, p1 }, Lcom/dubaocheng/toolkit/WalletRewardSheet$$ExternalSyntheticLambda8;-><init>(Lcom/dubaocheng/toolkit/WalletRewardSheet;[ZLandroid/graphics/Bitmap;)V
    const-string v4, "\u786e\u8ba4\u4e0a\u4f20"
    invoke-virtual { v2, v4, v3 }, Landroid/app/AlertDialog$Builder;->setPositiveButton(Ljava/lang/CharSequence;Landroid/content/DialogInterface$OnClickListener;)Landroid/app/AlertDialog$Builder;
    move-result-object v2
  .line 169
    invoke-virtual { v2 }, Landroid/app/AlertDialog$Builder;->create()Landroid/app/AlertDialog;
    move-result-object v2
  .line 165
    iput-object v2, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->confirmation:Landroid/app/AlertDialog;
  .line 170
    iget-object v2, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->confirmation:Landroid/app/AlertDialog;
    new-instance v3, Lcom/dubaocheng/toolkit/WalletRewardSheet$$ExternalSyntheticLambda9;
    invoke-direct { v3, p0, v0, v1, p1 }, Lcom/dubaocheng/toolkit/WalletRewardSheet$$ExternalSyntheticLambda9;-><init>(Lcom/dubaocheng/toolkit/WalletRewardSheet;Landroid/widget/ImageView;[ZLandroid/graphics/Bitmap;)V
    invoke-virtual { v2, v3 }, Landroid/app/AlertDialog;->setOnDismissListener(Landroid/content/DialogInterface$OnDismissListener;)V
  .line 171
    iget-object p1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->confirmation:Landroid/app/AlertDialog;
    invoke-virtual { p1 }, Landroid/app/AlertDialog;->show()V
  .line 172
    iget-object p1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->status:Landroid/widget/TextView;
    const-string v0, ""
    invoke-virtual { p1, v0 }, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V
  .line 173
    return-void
.end method

.method private copyLink()V
  .registers 4
  .line 118
    invoke-direct { p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->live()Z
    move-result v0
    if-eqz v0, :L2
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->link:Ljava/lang/String;
    invoke-static { v0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->validLink(Ljava/lang/String;)Z
    move-result v0
    if-nez v0, :L0
    goto :L2
  :L0
  .line 119
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->app:Lcom/dubaocheng/toolkit/MainActivity;
    const-string v1, "clipboard"
    invoke-virtual { v0, v1 }, Lcom/dubaocheng/toolkit/MainActivity;->getSystemService(Ljava/lang/String;)Ljava/lang/Object;
    move-result-object v0
    check-cast v0, Landroid/content/ClipboardManager;
  .line 120
    if-nez v0, :L1
    return-void
  :L1
  .line 121
    const-string v1, "\u6f7cChat \u9080\u8bf7\u94fe\u63a5"
    iget-object v2, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->link:Ljava/lang/String;
    invoke-static { v1, v2 }, Landroid/content/ClipData;->newPlainText(Ljava/lang/CharSequence;Ljava/lang/CharSequence;)Landroid/content/ClipData;
    move-result-object v1
    invoke-virtual { v0, v1 }, Landroid/content/ClipboardManager;->setPrimaryClip(Landroid/content/ClipData;)V
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->status:Landroid/widget/TextView;
    const-string v1, "\u5df2\u590d\u5236\uff0c\u53ef\u4ee5\u53d1\u7ed9\u597d\u53cb\u3002"
    invoke-virtual { v0, v1 }, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V
  .line 122
    return-void
  :L2
  .line 118
    return-void
.end method

.method private dp(I)I
  .registers 3
  .line 66
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->app:Lcom/dubaocheng/toolkit/MainActivity;
    invoke-virtual { v0, p1 }, Lcom/dubaocheng/toolkit/MainActivity;->dp(I)I
    move-result p1
    return p1
.end method

.method static synthetic lambda$3(Ljava/lang/Runnable;Landroid/view/View;)V
  .registers 2
  .line 77
    invoke-interface { p0 }, Ljava/lang/Runnable;->run()V
    return-void
.end method

.method private line(Landroid/widget/LinearLayout;Ljava/lang/String;IIZ)Landroid/widget/TextView;
  .registers 8
  .line 70
    new-instance v0, Landroid/widget/TextView;
    iget-object v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->app:Lcom/dubaocheng/toolkit/MainActivity;
    invoke-direct { v0, v1 }, Landroid/widget/TextView;-><init>(Landroid/content/Context;)V
    invoke-virtual { v0, p2 }, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V
    int-to-float p2, p3
    invoke-virtual { v0, p2 }, Landroid/widget/TextView;->setTextSize(F)V
    invoke-virtual { v0, p4 }, Landroid/widget/TextView;->setTextColor(I)V
  .line 71
    if-eqz p5, :L0
    const/4 p2, 0
    const/4 p3, 1
    invoke-virtual { v0, p2, p3 }, Landroid/widget/TextView;->setTypeface(Landroid/graphics/Typeface;I)V
  :L0
    invoke-virtual { p1 }, Landroid/widget/LinearLayout;->getChildCount()I
    move-result p2
    if-nez p2, :L1
    const/4 p2, 0
    goto :L2
  :L1
    const/4 p2, 7
  :L2
    invoke-direct { p0, p1, v0, p2 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->place(Landroid/widget/LinearLayout;Landroid/view/View;I)V
    return-object v0
.end method

.method private live()Z
  .registers 2
  .line 81
    iget-boolean v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->dismissed:Z
    if-nez v0, :L0
    invoke-virtual { p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->isAdded()Z
    move-result v0
    if-eqz v0, :L0
    invoke-virtual { p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->getDialog()Landroid/app/Dialog;
    move-result-object v0
    if-eqz v0, :L0
    invoke-direct { p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->validAccount()Z
    move-result v0
    if-eqz v0, :L0
    const/4 v0, 1
    return v0
  :L0
    const/4 v0, 0
    return v0
.end method

.method private load()V
  .registers 3
  .line 93
    iget-boolean v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->busy:Z
    if-nez v0, :L1
    invoke-direct { p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->validAccount()Z
    move-result v0
    if-nez v0, :L0
    goto :L1
  :L0
  .line 94
    const/4 v0, 1
    iput-boolean v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->busy:Z
    invoke-direct { p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->refresh()V
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->status:Landroid/widget/TextView;
    const-string v1, "\u6b63\u5728\u52a0\u8f7d\u4e13\u5c5e\u94fe\u63a5\u2026"
    invoke-virtual { v0, v1 }, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->retry:Landroid/widget/TextView;
    const/16 v1, 8
    invoke-virtual { v0, v1 }, Landroid/widget/TextView;->setVisibility(I)V
  .line 95
    sget-object v0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->IO:Ljava/util/concurrent/ExecutorService;
    new-instance v1, Lcom/dubaocheng/toolkit/WalletRewardSheet$$ExternalSyntheticLambda3;
    invoke-direct { v1, p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet$$ExternalSyntheticLambda3;-><init>(Lcom/dubaocheng/toolkit/WalletRewardSheet;)V
    invoke-interface { v0, v1 }, Ljava/util/concurrent/ExecutorService;->execute(Ljava/lang/Runnable;)V
  .line 115
    return-void
  :L1
  .line 93
    return-void
.end method

.method static open(Lcom/dubaocheng/toolkit/MainActivity;)V
  .registers 4
  .line 33
    invoke-virtual { p0 }, Lcom/dubaocheng/toolkit/MainActivity;->isFinishing()Z
    move-result v0
    if-nez v0, :L4
    invoke-virtual { p0 }, Lcom/dubaocheng/toolkit/MainActivity;->isDestroyed()Z
    move-result v0
    if-nez v0, :L4
    sget v0, Landroid/os/Build$VERSION;->SDK_INT:I
    const/16 v1, 26
    if-lt v0, v1, :L0
    invoke-virtual { p0 }, Lcom/dubaocheng/toolkit/MainActivity;->getFragmentManager()Landroid/app/FragmentManager;
    move-result-object v0
    invoke-virtual { v0 }, Landroid/app/FragmentManager;->isStateSaved()Z
    move-result v0
    if-eqz v0, :L0
    goto :L4
  :L0
  .line 34
    iget-object v0, p0, Lcom/dubaocheng/toolkit/MainActivity;->api:Lcom/dubaocheng/toolkit/Api;
    if-eqz v0, :L3
    iget-object v0, p0, Lcom/dubaocheng/toolkit/MainActivity;->api:Lcom/dubaocheng/toolkit/Api;
    invoke-virtual { v0 }, Lcom/dubaocheng/toolkit/Api;->username()Ljava/lang/String;
    move-result-object v0
    invoke-static { v0 }, Landroid/text/TextUtils;->isEmpty(Ljava/lang/CharSequence;)Z
    move-result v0
    if-eqz v0, :L1
    goto :L3
  :L1
  .line 35
    invoke-virtual { p0 }, Lcom/dubaocheng/toolkit/MainActivity;->getFragmentManager()Landroid/app/FragmentManager;
    move-result-object v0
    const-string v1, "native-wallet-reward"
    invoke-virtual { v0, v1 }, Landroid/app/FragmentManager;->findFragmentByTag(Ljava/lang/String;)Landroid/app/Fragment;
    move-result-object v0
    if-eqz v0, :L2
    return-void
  :L2
  .line 36
    new-instance v0, Lcom/dubaocheng/toolkit/WalletRewardSheet;
    invoke-direct { v0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;-><init>()V
    invoke-virtual { p0 }, Lcom/dubaocheng/toolkit/MainActivity;->getFragmentManager()Landroid/app/FragmentManager;
    move-result-object v2
    invoke-virtual { v0, v2, v1 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->show(Landroid/app/FragmentManager;Ljava/lang/String;)V
  .line 37
    invoke-virtual { p0 }, Lcom/dubaocheng/toolkit/MainActivity;->getFragmentManager()Landroid/app/FragmentManager;
    move-result-object p0
    invoke-virtual { p0 }, Landroid/app/FragmentManager;->executePendingTransactions()Z
  .line 38
    return-void
  :L3
  .line 34
    const-string v0, "\u8bf7\u5148\u767b\u5f55\uff0c\u518d\u83b7\u53d6\u6f7c\u5e01"
    invoke-virtual { p0, v0 }, Lcom/dubaocheng/toolkit/MainActivity;->toast(Ljava/lang/String;)V
    return-void
  :L4
  .line 33
    return-void
.end method

.method private pick()V
  .catch Landroid/content/ActivityNotFoundException; { :L1 .. :L2 } :L3
  .registers 3
  .line 124
    invoke-direct { p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->live()Z
    move-result v0
    if-eqz v0, :L5
    iget-boolean v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->busy:Z
    if-nez v0, :L5
    iget-boolean v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->pickerOpen:Z
    if-nez v0, :L5
    iget-boolean v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->enabled:Z
    if-eqz v0, :L5
    iget-boolean v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->claimed:Z
    if-eqz v0, :L0
    goto :L5
  :L0
  .line 125
    new-instance v0, Landroid/content/Intent;
    const-string v1, "android.intent.action.GET_CONTENT"
    invoke-direct { v0, v1 }, Landroid/content/Intent;-><init>(Ljava/lang/String;)V
    const-string v1, "image/*"
    invoke-virtual { v0, v1 }, Landroid/content/Intent;->setType(Ljava/lang/String;)Landroid/content/Intent;
    move-result-object v0
    const-string v1, "android.intent.category.OPENABLE"
    invoke-virtual { v0, v1 }, Landroid/content/Intent;->addCategory(Ljava/lang/String;)Landroid/content/Intent;
    move-result-object v0
  .line 126
    const/4 v1, 1
  :L1
    iput-boolean v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->pickerOpen:Z
    invoke-direct { p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->refresh()V
    const/16 v1, 291
    invoke-virtual { p0, v0, v1 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->startActivityForResult(Landroid/content/Intent;I)V
  :L2
    goto :L4
  :L3
  .line 127
    move-exception v0
    const/4 v0, 0
    iput-boolean v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->pickerOpen:Z
    invoke-direct { p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->refresh()V
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->status:Landroid/widget/TextView;
    const-string v1, "\u624b\u673a\u6ca1\u6709\u53ef\u7528\u7684\u56fe\u7247\u9009\u62e9\u5668\u3002"
    invoke-virtual { v0, v1 }, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V
  :L4
  .line 128
    return-void
  :L5
  .line 124
    return-void
.end method

.method private place(Landroid/widget/LinearLayout;Landroid/view/View;I)V
  .registers 7
  .line 68
    new-instance v0, Landroid/widget/LinearLayout$LayoutParams;
    const/4 v1, -1
    const/4 v2, -2
    invoke-direct { v0, v1, v2 }, Landroid/widget/LinearLayout$LayoutParams;-><init>(II)V
    invoke-direct { p0, p3 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->dp(I)I
    move-result p3
    iput p3, v0, Landroid/widget/LinearLayout$LayoutParams;->topMargin:I
    invoke-virtual { p1, p2, v0 }, Landroid/widget/LinearLayout;->addView(Landroid/view/View;Landroid/view/ViewGroup$LayoutParams;)V
    return-void
.end method

.method static readImage(Landroid/content/ContentResolver;Landroid/net/Uri;)Landroid/graphics/Bitmap;
  .annotation system Ldalvik/annotation/Throws;
    value = {
      Ljava/io/IOException;
    }
  .end annotation
  .catchall { :L0 .. :L1 } :L30
  .catchall { :L2 .. :L3 } :L25
  .catchall { :L4 .. :L5 } :L30
  .catchall { :L7 .. :L8 } :L20
  .catchall { :L9 .. :L10 } :L15
  .catchall { :L11 .. :L12 } :L20
  .catchall { :L16 .. :L17 } :L15
  .catchall { :L18 .. :L20 } :L20
  .catchall { :L26 .. :L27 } :L25
  .catchall { :L28 .. :L30 } :L30
  .registers 8
  .line 149
    new-instance v0, Landroid/graphics/BitmapFactory$Options;
    invoke-direct { v0 }, Landroid/graphics/BitmapFactory$Options;-><init>()V
    const/4 v1, 1
    iput-boolean v1, v0, Landroid/graphics/BitmapFactory$Options;->inJustDecodeBounds:Z
  .line 150
    const/4 v2, 0
  :L0
    invoke-virtual { p0, p1 }, Landroid/content/ContentResolver;->openInputStream(Landroid/net/Uri;)Ljava/io/InputStream;
    move-result-object v3
  :L1
    if-eqz v3, :L26
  :L2
    invoke-static { v3, v2, v0 }, Landroid/graphics/BitmapFactory;->decodeStream(Ljava/io/InputStream;Landroid/graphics/Rect;Landroid/graphics/BitmapFactory$Options;)Landroid/graphics/Bitmap;
  :L3
    if-eqz v3, :L5
  :L4
    invoke-virtual { v3 }, Ljava/io/InputStream;->close()V
  :L5
  .line 151
    iget v3, v0, Landroid/graphics/BitmapFactory$Options;->outWidth:I
    if-lez v3, :L24
    iget v3, v0, Landroid/graphics/BitmapFactory$Options;->outHeight:I
    if-lez v3, :L24
    iget v3, v0, Landroid/graphics/BitmapFactory$Options;->outWidth:I
    iget v4, v0, Landroid/graphics/BitmapFactory$Options;->outHeight:I
    invoke-static { v3, v4 }, Ljava/lang/Math;->max(II)I
    move-result v3
    const/16 v4, 32000
    if-gt v3, v4, :L24
  .line 152
    iput v1, v0, Landroid/graphics/BitmapFactory$Options;->inSampleSize:I
  :L6
    iget v3, v0, Landroid/graphics/BitmapFactory$Options;->outWidth:I
    iget v4, v0, Landroid/graphics/BitmapFactory$Options;->outHeight:I
    invoke-static { v3, v4 }, Ljava/lang/Math;->max(II)I
    move-result v3
    iget v4, v0, Landroid/graphics/BitmapFactory$Options;->inSampleSize:I
    div-int/2addr v3, v4
    const/16 v4, 2400
    if-gt v3, v4, :L23
  .line 153
    const/4 v3, 0
    iput-boolean v3, v0, Landroid/graphics/BitmapFactory$Options;->inJustDecodeBounds:Z
  :L7
  .line 154
    invoke-virtual { p0, p1 }, Landroid/content/ContentResolver;->openInputStream(Landroid/net/Uri;)Ljava/io/InputStream;
    move-result-object p0
  :L8
    if-eqz p0, :L16
  :L9
    invoke-static { p0, v2, v0 }, Landroid/graphics/BitmapFactory;->decodeStream(Ljava/io/InputStream;Landroid/graphics/Rect;Landroid/graphics/BitmapFactory$Options;)Landroid/graphics/Bitmap;
    move-result-object p1
  :L10
    if-eqz p0, :L12
  :L11
    invoke-virtual { p0 }, Ljava/io/InputStream;->close()V
  :L12
  .line 155
    if-eqz p1, :L14
  .line 156
    invoke-virtual { p1 }, Landroid/graphics/Bitmap;->getWidth()I
    move-result p0
    invoke-virtual { p1 }, Landroid/graphics/Bitmap;->getHeight()I
    move-result v0
    invoke-static { p0, v0 }, Ljava/lang/Math;->max(II)I
    move-result v2
    int-to-double v2, v2
    const-wide v4, 4652992471259676672L
    div-double/2addr v4, v2
    const-wide/high16 v2, 16368
    invoke-static { v2, v3, v4, v5 }, Ljava/lang/Math;->min(DD)D
    move-result-wide v2
  .line 157
    int-to-double v4, p0
    mul-double/2addr v4, v2
    double-to-int p0, v4
    invoke-static { v1, p0 }, Ljava/lang/Math;->max(II)I
    move-result p0
    int-to-double v4, v0
    mul-double/2addr v4, v2
    double-to-int v0, v4
    invoke-static { v1, v0 }, Ljava/lang/Math;->max(II)I
    move-result v0
    invoke-static { p1, p0, v0, v1 }, Landroid/graphics/Bitmap;->createScaledBitmap(Landroid/graphics/Bitmap;IIZ)Landroid/graphics/Bitmap;
    move-result-object p0
  .line 158
    if-eq p0, p1, :L13
    invoke-virtual { p1 }, Landroid/graphics/Bitmap;->recycle()V
  :L13
    return-object p0
  :L14
  .line 155
    new-instance p0, Ljava/io/IOException;
    invoke-direct { p0 }, Ljava/io/IOException;-><init>()V
    throw p0
  :L15
  .line 154
    move-exception p1
    move-object v2, p1
    goto :L17
  :L16
    new-instance p1, Ljava/io/IOException;
    invoke-direct { p1 }, Ljava/io/IOException;-><init>()V
    throw p1
  :L17
    if-eqz p0, :L19
  :L18
    invoke-virtual { p0 }, Ljava/io/InputStream;->close()V
  :L19
    throw v2
  :L20
    move-exception p0
    if-eqz v2, :L22
    if-eq v2, p0, :L21
    invoke-virtual { v2, p0 }, Ljava/lang/Throwable;->addSuppressed(Ljava/lang/Throwable;)V
  :L21
    move-object p0, v2
  :L22
    throw p0
  :L23
  .line 152
    iget v3, v0, Landroid/graphics/BitmapFactory$Options;->inSampleSize:I
    mul-int/lit8 v3, v3, 2
    iput v3, v0, Landroid/graphics/BitmapFactory$Options;->inSampleSize:I
    goto :L6
  :L24
  .line 151
    new-instance p0, Ljava/io/IOException;
    invoke-direct { p0 }, Ljava/io/IOException;-><init>()V
    throw p0
  :L25
  .line 150
    move-exception p0
    move-object v2, p0
    goto :L27
  :L26
    new-instance p0, Ljava/io/IOException;
    invoke-direct { p0 }, Ljava/io/IOException;-><init>()V
    throw p0
  :L27
    if-eqz v3, :L29
  :L28
    invoke-virtual { v3 }, Ljava/io/InputStream;->close()V
  :L29
    throw v2
  :L30
    move-exception p0
    if-eqz v2, :L32
    if-eq v2, p0, :L31
    invoke-virtual { v2, p0 }, Ljava/lang/Throwable;->addSuppressed(Ljava/lang/Throwable;)V
  :L31
    move-object p0, v2
  :L32
    throw p0
.end method

.method private refresh()V
  .registers 6
  .line 83
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->copy:Landroid/widget/TextView;
    iget-boolean v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->busy:Z
    const/4 v2, 0
    const/4 v3, 1
    if-nez v1, :L0
    iget-object v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->link:Ljava/lang/String;
    invoke-virtual { v1 }, Ljava/lang/String;->isEmpty()Z
    move-result v1
    if-nez v1, :L0
    move v1, v3
    goto :L1
  :L0
    move v1, v2
  :L1
    invoke-virtual { v0, v1 }, Landroid/widget/TextView;->setEnabled(Z)V
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->copy:Landroid/widget/TextView;
    iget-object v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->copy:Landroid/widget/TextView;
    invoke-virtual { v1 }, Landroid/widget/TextView;->isEnabled()Z
    move-result v1
    const/high16 v4, 16256
    if-eqz v1, :L2
    move v1, v4
    goto :L3
  :L2
    const v1, 1057635697
  :L3
    invoke-virtual { v0, v1 }, Landroid/widget/TextView;->setAlpha(F)V
  .line 84
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->upload:Landroid/widget/TextView;
    iget-boolean v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->claimed:Z
    if-eqz v1, :L4
    const-string v1, "\u622a\u56fe\u5956\u52b1\u5df2\u9886\u53d6"
    goto :L5
  :L4
    const-string v1, "\u5df2\u5206\u4eab \u00b7 \u9009\u62e9\u622a\u56fe"
  :L5
    invoke-virtual { v0, v1 }, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V
  .line 85
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->upload:Landroid/widget/TextView;
    iget-boolean v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->busy:Z
    if-nez v1, :L6
    iget-boolean v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->pickerOpen:Z
    if-nez v1, :L6
    iget-object v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->link:Ljava/lang/String;
    invoke-virtual { v1 }, Ljava/lang/String;->isEmpty()Z
    move-result v1
    if-nez v1, :L6
    iget-boolean v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->enabled:Z
    if-eqz v1, :L6
    iget-boolean v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->claimed:Z
    if-nez v1, :L6
    move v2, v3
  :L6
    invoke-virtual { v0, v2 }, Landroid/widget/TextView;->setEnabled(Z)V
  .line 86
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->upload:Landroid/widget/TextView;
    iget-object v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->upload:Landroid/widget/TextView;
    invoke-virtual { v1 }, Landroid/widget/TextView;->isEnabled()Z
    move-result v1
    if-eqz v1, :L7
    goto :L8
  :L7
    const v4, 1057803469
  :L8
    invoke-virtual { v0, v4 }, Landroid/widget/TextView;->setAlpha(F)V
  .line 87
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->retry:Landroid/widget/TextView;
    if-eqz v0, :L9
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->retry:Landroid/widget/TextView;
    iget-boolean v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->busy:Z
    xor-int/2addr v1, v3
    invoke-virtual { v0, v1 }, Landroid/widget/TextView;->setEnabled(Z)V
  :L9
  .line 88
    return-void
.end method

.method private shape(II)Landroid/graphics/drawable/GradientDrawable;
  .registers 4
  .line 67
    new-instance v0, Landroid/graphics/drawable/GradientDrawable;
    invoke-direct { v0 }, Landroid/graphics/drawable/GradientDrawable;-><init>()V
    invoke-virtual { v0, p1 }, Landroid/graphics/drawable/GradientDrawable;->setColor(I)V
    invoke-direct { p0, p2 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->dp(I)I
    move-result p1
    int-to-float p1, p1
    invoke-virtual { v0, p1 }, Landroid/graphics/drawable/GradientDrawable;->setCornerRadius(F)V
    return-object v0
.end method

.method private submit(Landroid/graphics/Bitmap;)V
  .registers 4
  .line 175
    const/4 v0, 1
    iput-boolean v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->busy:Z
    invoke-direct { p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->refresh()V
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->status:Landroid/widget/TextView;
    const-string v1, "\u6b63\u5728\u63d0\u4ea4\u622a\u56fe\u2026"
    invoke-virtual { v0, v1 }, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V
  .line 176
    sget-object v0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->IO:Ljava/util/concurrent/ExecutorService;
    new-instance v1, Lcom/dubaocheng/toolkit/WalletRewardSheet$$ExternalSyntheticLambda0;
    invoke-direct { v1, p0, p1 }, Lcom/dubaocheng/toolkit/WalletRewardSheet$$ExternalSyntheticLambda0;-><init>(Lcom/dubaocheng/toolkit/WalletRewardSheet;Landroid/graphics/Bitmap;)V
    invoke-interface { v0, v1 }, Ljava/util/concurrent/ExecutorService;->execute(Ljava/lang/Runnable;)V
  .line 201
    return-void
.end method

.method private validAccount()Z
  .registers 5
  .line 79
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->app:Lcom/dubaocheng/toolkit/MainActivity;
    if-eqz v0, :L0
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->app:Lcom/dubaocheng/toolkit/MainActivity;
    invoke-virtual { v0 }, Lcom/dubaocheng/toolkit/MainActivity;->isFinishing()Z
    move-result v0
    if-nez v0, :L0
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->app:Lcom/dubaocheng/toolkit/MainActivity;
    invoke-virtual { v0 }, Lcom/dubaocheng/toolkit/MainActivity;->isDestroyed()Z
    move-result v0
    if-nez v0, :L0
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->api:Lcom/dubaocheng/toolkit/Api;
    if-eqz v0, :L0
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->owner:Ljava/lang/String;
    invoke-static { v0 }, Landroid/text/TextUtils;->isEmpty(Ljava/lang/CharSequence;)Z
    move-result v0
    if-nez v0, :L0
  .line 80
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->api:Lcom/dubaocheng/toolkit/Api;
    iget-object v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->app:Lcom/dubaocheng/toolkit/MainActivity;
    iget-object v1, v1, Lcom/dubaocheng/toolkit/MainActivity;->api:Lcom/dubaocheng/toolkit/Api;
    if-ne v0, v1, :L0
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->owner:Ljava/lang/String;
    iget-object v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->api:Lcom/dubaocheng/toolkit/Api;
    invoke-virtual { v1 }, Lcom/dubaocheng/toolkit/Api;->username()Ljava/lang/String;
    move-result-object v1
    invoke-virtual { v0, v1 }, Ljava/lang/String;->equals(Ljava/lang/Object;)Z
    move-result v0
    if-eqz v0, :L0
    iget-wide v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->session:J
    iget-object v2, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->api:Lcom/dubaocheng/toolkit/Api;
    invoke-virtual { v2 }, Lcom/dubaocheng/toolkit/Api;->subtitleCloudSession()J
    move-result-wide v2
    cmp-long v0, v0, v2
    if-nez v0, :L0
  .line 79
    const/4 v0, 1
    return v0
  :L0
    const/4 v0, 0
    return v0
.end method

.method static validLink(Ljava/lang/String;)Z
  .registers 2
  .line 116
    if-eqz p0, :L0
    const-string v0, "https://duyuetong\\.com/referral\\.html\\?r=[0-9a-f]{32}"
    invoke-virtual { p0, v0 }, Ljava/lang/String;->matches(Ljava/lang/String;)Z
    move-result p0
    if-eqz p0, :L0
    const/4 p0, 1
    return p0
  :L0
    const/4 p0, 0
    return p0
.end method

.method synthetic lambda$0$com\u002ddubaocheng\u002dtoolkit\u002dWalletRewardSheet()V
  .registers 1
  .line 54
    invoke-direct { p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->copyLink()V
    return-void
.end method

.method synthetic lambda$1$com\u002ddubaocheng\u002dtoolkit\u002dWalletRewardSheet()V
  .registers 1
  .line 55
    invoke-direct { p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->pick()V
    return-void
.end method

.method synthetic lambda$10$com\u002ddubaocheng\u002dtoolkit\u002dWalletRewardSheet(Landroid/graphics/Bitmap;)V
  .catch Ljava/lang/Exception; { :L0 .. :L5 } :L9
  .catchall { :L0 .. :L5 } :L8
  .registers 7
  .line 177
    nop
  .line 179
    nop
  .line 180
    const/16 v0, 52
    const/16 v1, 88
    const/16 v2, 76
    const/16 v3, 64
  :L0
    filled-new-array { v1, v2, v3, v0 }, [I
    move-result-object v0
    const/4 v1, 0
  :L1
    const/4 v2, 4
    if-lt v1, v2, :L2
    const/4 v0, 0
    goto :L3
  :L2
    aget v2, v0, v1
  .line 181
    new-instance v3, Ljava/io/ByteArrayOutputStream;
    invoke-direct { v3 }, Ljava/io/ByteArrayOutputStream;-><init>()V
  .line 182
    sget-object v4, Landroid/graphics/Bitmap$CompressFormat;->JPEG:Landroid/graphics/Bitmap$CompressFormat;
    invoke-virtual { p1, v4, v2, v3 }, Landroid/graphics/Bitmap;->compress(Landroid/graphics/Bitmap$CompressFormat;ILjava/io/OutputStream;)Z
    move-result v2
    if-eqz v2, :L7
    invoke-virtual { v3 }, Ljava/io/ByteArrayOutputStream;->size()I
    move-result v2
    const v4, 409600
    if-gt v2, v4, :L7
    invoke-virtual { v3 }, Ljava/io/ByteArrayOutputStream;->toByteArray()[B
    move-result-object v0
  :L3
  .line 184
    if-nez v0, :L4
    const-string v0, "invalid"
    goto :L6
  :L4
  .line 185
    const-string v1, "referral_screenshot"
    new-instance v2, Lorg/json/JSONObject;
    invoke-direct { v2 }, Lorg/json/JSONObject;-><init>()V
    const-string v3, "shared"
    const/4 v4, 1
    invoke-virtual { v2, v3, v4 }, Lorg/json/JSONObject;->put(Ljava/lang/String;Z)Lorg/json/JSONObject;
    move-result-object v2
    const-string v3, "image_b64"
    const/4 v4, 2
    invoke-static { v0, v4 }, Landroid/util/Base64;->encodeToString([BI)Ljava/lang/String;
    move-result-object v0
    invoke-virtual { v2, v3, v0 }, Lorg/json/JSONObject;->put(Ljava/lang/String;Ljava/lang/Object;)Lorg/json/JSONObject;
    move-result-object v0
    invoke-direct { p0, v1, v0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->call(Ljava/lang/String;Lorg/json/JSONObject;)Lorg/json/JSONObject;
    move-result-object v0
    const-string v1, "status"
    invoke-virtual { v0, v1 }, Lorg/json/JSONObject;->optString(Ljava/lang/String;)Ljava/lang/String;
    move-result-object v0
  :L5
  .line 186
    nop
  :L6
    invoke-virtual { p1 }, Landroid/graphics/Bitmap;->recycle()V
    goto :L10
  :L7
  .line 180
    add-int/lit8 v1, v1, 1
    goto :L1
  :L8
  .line 186
    move-exception v0
    invoke-virtual { p1 }, Landroid/graphics/Bitmap;->recycle()V
    throw v0
  :L9
    move-exception v0
    invoke-virtual { p1 }, Landroid/graphics/Bitmap;->recycle()V
    const-string v0, ""
  :L10
  .line 187
    nop
  .line 188
    iget-object p1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->app:Lcom/dubaocheng/toolkit/MainActivity;
    new-instance v1, Lcom/dubaocheng/toolkit/WalletRewardSheet$$ExternalSyntheticLambda1;
    invoke-direct { v1, p0, v0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet$$ExternalSyntheticLambda1;-><init>(Lcom/dubaocheng/toolkit/WalletRewardSheet;Ljava/lang/String;)V
    invoke-virtual { p1, v1 }, Lcom/dubaocheng/toolkit/MainActivity;->runOnUiThread(Ljava/lang/Runnable;)V
  .line 200
    return-void
.end method

.method synthetic lambda$11$com\u002ddubaocheng\u002dtoolkit\u002dWalletRewardSheet(Ljava/lang/String;)V
  .registers 5
  .line 189
    invoke-direct { p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->live()Z
    move-result v0
    if-nez v0, :L0
    return-void
  :L0
  .line 190
    const/4 v0, 0
    iput-boolean v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->busy:Z
  .line 191
    const-string v1, "awarded"
    invoke-virtual { v1, p1 }, Ljava/lang/String;->equals(Ljava/lang/Object;)Z
    move-result v2
    if-nez v2, :L6
    const-string v2, "already"
    invoke-virtual { v2, p1 }, Ljava/lang/String;->equals(Ljava/lang/Object;)Z
    move-result v2
    if-eqz v2, :L1
    goto :L6
  :L1
  .line 193
    const-string v1, "already_proof"
    invoke-virtual { v1, p1 }, Ljava/lang/String;->equals(Ljava/lang/Object;)Z
    move-result v1
    if-eqz v1, :L2
    iget-object p1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->status:Landroid/widget/TextView;
    const-string v0, "\u8fd9\u5f20\u622a\u56fe\u5df2\u7ecf\u63d0\u4ea4\u8fc7\uff0c\u8bf7\u6362\u4e00\u5f20\u3002"
    invoke-virtual { p1, v0 }, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V
    goto :L9
  :L2
  .line 194
    const-string v1, "disabled"
    invoke-virtual { v1, p1 }, Ljava/lang/String;->equals(Ljava/lang/Object;)Z
    move-result v1
    if-eqz v1, :L3
    iput-boolean v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->enabled:Z
    iget-object p1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->status:Landroid/widget/TextView;
    const-string v0, "\u622a\u56fe\u5956\u52b1\u6682\u672a\u5f00\u653e\u3002"
    invoke-virtual { p1, v0 }, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V
    goto :L9
  :L3
  .line 195
    const-string v0, "capacity"
    invoke-virtual { v0, p1 }, Ljava/lang/String;->equals(Ljava/lang/Object;)Z
    move-result v0
    if-eqz v0, :L4
    iget-object p1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->status:Landroid/widget/TextView;
    const-string v0, "\u5956\u52b1\u6682\u65f6\u65e0\u6cd5\u53d1\u653e\uff0c\u8bf7\u7a0d\u540e\u518d\u8bd5\u3002"
    invoke-virtual { p1, v0 }, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V
    goto :L9
  :L4
  .line 196
    const-string v0, "invalid"
    invoke-virtual { v0, p1 }, Ljava/lang/String;->equals(Ljava/lang/Object;)Z
    move-result p1
    if-eqz p1, :L5
    iget-object p1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->status:Landroid/widget/TextView;
    const-string v0, "\u622a\u56fe\u65e0\u6cd5\u5904\u7406\uff0c\u8bf7\u6362\u4e00\u5f20\u56fe\u7247\u3002"
    invoke-virtual { p1, v0 }, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V
    goto :L9
  :L5
  .line 197
    iget-object p1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->status:Landroid/widget/TextView;
    const-string v0, "\u6ca1\u6709\u6536\u5230\u63d0\u4ea4\u7ed3\u679c\uff0c\u8bf7\u7a0d\u540e\u91cd\u8bd5\u3002\u91cd\u590d\u63d0\u4ea4\u4e0d\u4f1a\u91cd\u590d\u9886\u53d6\u3002"
    invoke-virtual { p1, v0 }, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V
    goto :L9
  :L6
  .line 192
    const/4 v0, 1
    iput-boolean v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->claimed:Z
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->status:Landroid/widget/TextView;
    invoke-virtual { v1, p1 }, Ljava/lang/String;->equals(Ljava/lang/Object;)Z
    move-result p1
    if-eqz p1, :L7
    const-string p1, "\u622a\u56fe\u5df2\u63d0\u4ea4\uff0c\u5230\u8d26 1 \u6f7c\u5e01\u3002"
    goto :L8
  :L7
    const-string p1, "\u8fd9\u4e2a\u8d26\u53f7\u5df2\u7ecf\u9886\u8fc7\u622a\u56fe\u5956\u52b1\uff0c\u4e0d\u4f1a\u91cd\u590d\u53d1\u653e\u3002"
  :L8
    invoke-virtual { v0, p1 }, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V
  .line 193
    nop
  :L9
  .line 198
    invoke-direct { p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->refresh()V
  .line 199
    return-void
.end method

.method synthetic lambda$2$com\u002ddubaocheng\u002dtoolkit\u002dWalletRewardSheet()V
  .registers 1
  .line 57
    invoke-direct { p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->load()V
    return-void
.end method

.method synthetic lambda$4$com\u002ddubaocheng\u002dtoolkit\u002dWalletRewardSheet()V
  .catch Ljava/lang/Exception; { :L0 .. :L1 } :L2
  .registers 4
  .line 96
    nop
  :L0
  .line 97
    const-string v0, "referral_link"
    new-instance v1, Lorg/json/JSONObject;
    invoke-direct { v1 }, Lorg/json/JSONObject;-><init>()V
    invoke-direct { p0, v0, v1 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->call(Ljava/lang/String;Lorg/json/JSONObject;)Lorg/json/JSONObject;
    move-result-object v0
  :L1
    goto :L3
  :L2
    move-exception v0
    const/4 v0, 0
  :L3
  .line 98
    nop
  .line 99
    iget-object v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->app:Lcom/dubaocheng/toolkit/MainActivity;
    new-instance v2, Lcom/dubaocheng/toolkit/WalletRewardSheet$$ExternalSyntheticLambda11;
    invoke-direct { v2, p0, v0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet$$ExternalSyntheticLambda11;-><init>(Lcom/dubaocheng/toolkit/WalletRewardSheet;Lorg/json/JSONObject;)V
    invoke-virtual { v1, v2 }, Lcom/dubaocheng/toolkit/MainActivity;->runOnUiThread(Ljava/lang/Runnable;)V
  .line 114
    return-void
.end method

.method synthetic lambda$5$com\u002ddubaocheng\u002dtoolkit\u002dWalletRewardSheet(Lorg/json/JSONObject;)V
  .registers 5
  .line 100
    invoke-direct { p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->live()Z
    move-result v0
    if-nez v0, :L0
    return-void
  :L0
  .line 101
    const/4 v0, 0
    iput-boolean v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->busy:Z
  .line 102
    if-eqz p1, :L5
    const-string v1, "status"
    invoke-virtual { p1, v1 }, Lorg/json/JSONObject;->optString(Ljava/lang/String;)Ljava/lang/String;
    move-result-object v1
    const-string v2, "ok"
    invoke-virtual { v2, v1 }, Ljava/lang/String;->equals(Ljava/lang/Object;)Z
    move-result v1
    if-eqz v1, :L5
    const-string v1, "url"
    invoke-virtual { p1, v1 }, Lorg/json/JSONObject;->optString(Ljava/lang/String;)Ljava/lang/String;
    move-result-object v2
    invoke-static { v2 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->validLink(Ljava/lang/String;)Z
    move-result v2
    if-nez v2, :L1
    goto :L5
  :L1
  .line 105
    invoke-virtual { p1, v1 }, Lorg/json/JSONObject;->optString(Ljava/lang/String;)Ljava/lang/String;
    move-result-object v0
    iput-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->link:Ljava/lang/String;
    const-string v0, "screenshot_enabled"
    invoke-virtual { p1, v0 }, Lorg/json/JSONObject;->optBoolean(Ljava/lang/String;)Z
    move-result v0
    iput-boolean v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->enabled:Z
    const-string v0, "screenshot_claimed"
    invoke-virtual { p1, v0 }, Lorg/json/JSONObject;->optBoolean(Ljava/lang/String;)Z
    move-result v0
    iput-boolean v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->claimed:Z
  .line 106
    new-instance v0, Ljava/lang/StringBuilder;
    const-string v1, "\u6bcf\u4e2a\u8d26\u53f7\u6709\u81ea\u5df1\u7684\u56fa\u5b9a\u9080\u8bf7\u94fe\u63a5\u3002"
    invoke-direct { v0, v1 }, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V
  .line 107
    iget-boolean v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->enabled:Z
    if-eqz v1, :L2
    const-string v1, "\n\u5df2\u5206\u4eab\u540e\u4e0a\u4f20\u622a\u56fe\uff0c\u672c\u8d26\u53f7\u53ef\u9886 1 \u6f7c\u5e01\uff0c\u4ec5\u9650\u4e00\u6b21\u3002"
    invoke-virtual { v0, v1 }, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;
  :L2
  .line 108
    const-string v1, "visit_enabled"
    invoke-virtual { p1, v1 }, Lorg/json/JSONObject;->optBoolean(Ljava/lang/String;)Z
    move-result v1
    if-eqz v1, :L3
    const-string v1, "\n\u7b26\u5408\u6761\u4ef6\u7684\u8bbf\u95ee\u53ef\u4e3a\u4f60\u83b7\u5f97 1 \u6f7c\u5e01\u3002"
    invoke-virtual { v0, v1 }, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;
  :L3
  .line 109
    const-string v1, "registration_enabled"
    invoke-virtual { p1, v1 }, Lorg/json/JSONObject;->optBoolean(Ljava/lang/String;)Z
    move-result p1
    if-eqz p1, :L4
    const-string p1, "\n\u597d\u53cb\u901a\u8fc7\u94fe\u63a5\u5b8c\u6210\u6ce8\u518c\uff0c\u4f60\u5f97 10 \u6f7c\u5e01\uff0c\u597d\u53cb\u5f97 5 \u6f7c\u5e01\u3002"
    invoke-virtual { v0, p1 }, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;
  :L4
  .line 110
    iget-object p1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->rules:Landroid/widget/TextView;
    invoke-virtual { v0 }, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;
    move-result-object v0
    invoke-virtual { p1, v0 }, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V
    iget-object p1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->status:Landroid/widget/TextView;
    const-string v0, ""
    invoke-virtual { p1, v0 }, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V
    goto :L6
  :L5
  .line 103
    iget-object p1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->status:Landroid/widget/TextView;
    const-string v1, "\u6682\u65f6\u65e0\u6cd5\u83b7\u53d6\u9080\u8bf7\u94fe\u63a5\uff0c\u8bf7\u91cd\u8bd5\u3002"
    invoke-virtual { p1, v1 }, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V
    iget-object p1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->retry:Landroid/widget/TextView;
    invoke-virtual { p1, v0 }, Landroid/widget/TextView;->setVisibility(I)V
  .line 104
    nop
  :L6
  .line 112
    invoke-direct { p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->refresh()V
  .line 113
    return-void
.end method

.method synthetic lambda$6$com\u002ddubaocheng\u002dtoolkit\u002dWalletRewardSheet(Landroid/net/Uri;)V
  .catch Ljava/lang/Exception; { :L0 .. :L1 } :L3
  .catch Ljava/lang/OutOfMemoryError; { :L0 .. :L1 } :L2
  .registers 4
  .line 137
    nop
  :L0
  .line 138
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->app:Lcom/dubaocheng/toolkit/MainActivity;
    invoke-virtual { v0 }, Lcom/dubaocheng/toolkit/MainActivity;->getContentResolver()Landroid/content/ContentResolver;
    move-result-object v0
    invoke-static { v0, p1 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->readImage(Landroid/content/ContentResolver;Landroid/net/Uri;)Landroid/graphics/Bitmap;
    move-result-object p1
  :L1
    goto :L5
  :L2
    move-exception p1
    goto :L4
  :L3
    move-exception p1
  :L4
    const/4 p1, 0
  :L5
  .line 139
    nop
  .line 140
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->app:Lcom/dubaocheng/toolkit/MainActivity;
    new-instance v1, Lcom/dubaocheng/toolkit/WalletRewardSheet$$ExternalSyntheticLambda2;
    invoke-direct { v1, p0, p1 }, Lcom/dubaocheng/toolkit/WalletRewardSheet$$ExternalSyntheticLambda2;-><init>(Lcom/dubaocheng/toolkit/WalletRewardSheet;Landroid/graphics/Bitmap;)V
    invoke-virtual { v0, v1 }, Lcom/dubaocheng/toolkit/MainActivity;->runOnUiThread(Ljava/lang/Runnable;)V
  .line 146
    return-void
.end method

.method synthetic lambda$7$com\u002ddubaocheng\u002dtoolkit\u002dWalletRewardSheet(Landroid/graphics/Bitmap;)V
  .registers 3
  .line 141
    invoke-direct { p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->live()Z
    move-result v0
    if-nez v0, :L1
    if-eqz p1, :L0
    invoke-virtual { p1 }, Landroid/graphics/Bitmap;->recycle()V
  :L0
    return-void
  :L1
  .line 142
    const/4 v0, 0
    iput-boolean v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->busy:Z
    invoke-direct { p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->refresh()V
  .line 143
    if-nez p1, :L2
    iget-object p1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->status:Landroid/widget/TextView;
    const-string v0, "\u65e0\u6cd5\u8bfb\u53d6\u8fd9\u5f20\u56fe\u7247\uff0c\u8bf7\u6362\u4e00\u5f20\u622a\u56fe\u3002"
    invoke-virtual { p1, v0 }, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V
    return-void
  :L2
  .line 144
    invoke-direct { p0, p1 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->confirm(Landroid/graphics/Bitmap;)V
  .line 145
    return-void
.end method

.method synthetic lambda$8$com\u002ddubaocheng\u002dtoolkit\u002dWalletRewardSheet([ZLandroid/graphics/Bitmap;Landroid/content/DialogInterface;I)V
  .registers 5
  .line 168
    invoke-direct { p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->live()Z
    move-result p3
    if-eqz p3, :L0
    iget-boolean p3, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->busy:Z
    if-nez p3, :L0
    iget-boolean p3, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->claimed:Z
    if-nez p3, :L0
    const/4 p3, 0
    const/4 p4, 1
    aput-boolean p4, p1, p3
    invoke-direct { p0, p2 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->submit(Landroid/graphics/Bitmap;)V
  :L0
  .line 169
    return-void
.end method

.method synthetic lambda$9$com\u002ddubaocheng\u002dtoolkit\u002dWalletRewardSheet(Landroid/widget/ImageView;[ZLandroid/graphics/Bitmap;Landroid/content/DialogInterface;)V
  .registers 5
  .line 170
    const/4 p4, 0
    invoke-virtual { p1, p4 }, Landroid/widget/ImageView;->setImageDrawable(Landroid/graphics/drawable/Drawable;)V
    const/4 p1, 0
    aget-boolean p1, p2, p1
    if-nez p1, :L0
    invoke-virtual { p3 }, Landroid/graphics/Bitmap;->recycle()V
  :L0
    iput-object p4, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->confirmation:Landroid/app/AlertDialog;
    return-void
.end method

.method public onActivityResult(IILandroid/content/Intent;)V
  .registers 5
  .line 130
    invoke-super { p0, p1, p2, p3 }, Landroid/app/DialogFragment;->onActivityResult(IILandroid/content/Intent;)V
  .line 131
    const/16 v0, 291
    if-eq p1, v0, :L0
    return-void
  :L0
    const/4 p1, 0
    iput-boolean p1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->pickerOpen:Z
  .line 132
    invoke-direct { p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->live()Z
    move-result p1
    if-nez p1, :L1
    return-void
  :L1
    invoke-direct { p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->refresh()V
  .line 133
    const/4 p1, -1
    if-ne p2, p1, :L4
    if-eqz p3, :L4
    invoke-virtual { p3 }, Landroid/content/Intent;->getData()Landroid/net/Uri;
    move-result-object p1
    if-eqz p1, :L4
    iget-boolean p1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->claimed:Z
    if-nez p1, :L4
    iget-boolean p1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->enabled:Z
    if-eqz p1, :L4
    iget-boolean p1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->busy:Z
    if-eqz p1, :L2
    goto :L4
  :L2
  .line 134
    invoke-virtual { p3 }, Landroid/content/Intent;->getData()Landroid/net/Uri;
    move-result-object p1
    const-string p2, "content"
    invoke-virtual { p1 }, Landroid/net/Uri;->getScheme()Ljava/lang/String;
    move-result-object p3
    invoke-virtual { p2, p3 }, Ljava/lang/String;->equals(Ljava/lang/Object;)Z
    move-result p2
    if-nez p2, :L3
    iget-object p1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->status:Landroid/widget/TextView;
    const-string p2, "\u8bf7\u9009\u62e9\u624b\u673a\u91cc\u7684\u622a\u56fe\u3002"
    invoke-virtual { p1, p2 }, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V
    return-void
  :L3
  .line 135
    const/4 p2, 1
    iput-boolean p2, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->busy:Z
    invoke-direct { p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->refresh()V
    iget-object p2, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->status:Landroid/widget/TextView;
    const-string p3, "\u6b63\u5728\u8bfb\u53d6\u622a\u56fe\u2026"
    invoke-virtual { p2, p3 }, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V
  .line 136
    sget-object p2, Lcom/dubaocheng/toolkit/WalletRewardSheet;->IO:Ljava/util/concurrent/ExecutorService;
    new-instance p3, Lcom/dubaocheng/toolkit/WalletRewardSheet$$ExternalSyntheticLambda10;
    invoke-direct { p3, p0, p1 }, Lcom/dubaocheng/toolkit/WalletRewardSheet$$ExternalSyntheticLambda10;-><init>(Lcom/dubaocheng/toolkit/WalletRewardSheet;Landroid/net/Uri;)V
    invoke-interface { p2, p3 }, Ljava/util/concurrent/ExecutorService;->execute(Ljava/lang/Runnable;)V
  .line 147
    return-void
  :L4
  .line 133
    return-void
.end method

.method public onCreateDialog(Landroid/os/Bundle;)Landroid/app/Dialog;
  .registers 12
  .line 40
    invoke-virtual { p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->getActivity()Landroid/app/Activity;
    move-result-object v0
    check-cast v0, Lcom/dubaocheng/toolkit/MainActivity;
    iput-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->app:Lcom/dubaocheng/toolkit/MainActivity;
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->app:Lcom/dubaocheng/toolkit/MainActivity;
    iget-object v0, v0, Lcom/dubaocheng/toolkit/MainActivity;->api:Lcom/dubaocheng/toolkit/Api;
    iput-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->api:Lcom/dubaocheng/toolkit/Api;
  .line 41
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->api:Lcom/dubaocheng/toolkit/Api;
    if-nez v0, :L0
    const-string v0, ""
    goto :L1
  :L0
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->api:Lcom/dubaocheng/toolkit/Api;
    invoke-virtual { v0 }, Lcom/dubaocheng/toolkit/Api;->username()Ljava/lang/String;
    move-result-object v0
  :L1
    iput-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->owner:Ljava/lang/String;
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->api:Lcom/dubaocheng/toolkit/Api;
    if-nez v0, :L2
    const-wide/16 v0, -1
    goto :L3
  :L2
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->api:Lcom/dubaocheng/toolkit/Api;
    invoke-virtual { v0 }, Lcom/dubaocheng/toolkit/Api;->subtitleCloudSession()J
    move-result-wide v0
  :L3
    iput-wide v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->session:J
  .line 42
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->app:Lcom/dubaocheng/toolkit/MainActivity;
    invoke-virtual { v0 }, Lcom/dubaocheng/toolkit/MainActivity;->getResources()Landroid/content/res/Resources;
    move-result-object v0
    invoke-virtual { v0 }, Landroid/content/res/Resources;->getConfiguration()Landroid/content/res/Configuration;
    move-result-object v0
    iget v0, v0, Landroid/content/res/Configuration;->uiMode:I
    and-int/lit8 v0, v0, 48
    const/16 v1, 32
    const/4 v6, 0
    const/4 v7, 1
    if-ne v0, v1, :L4
    move v0, v7
    goto :L5
  :L4
    move v0, v6
  :L5
  .line 43
    if-eqz v0, :L6
    const v1, -659713
    goto :L7
  :L6
    const v1, -14148804
  :L7
    iput v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->ink:I
    if-eqz v0, :L8
    const v1, -3819817
    goto :L9
  :L8
    const v1, -10005129
  :L9
    iput v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->muted:I
  .line 44
    if-eqz v0, :L10
    const v1, -12898224
    goto :L11
  :L10
    const v1, -1120518
  :L11
    iput v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->card:I
    if-eqz v0, :L12
    const v1, -2046721
    goto :L13
  :L12
    const v1, -11127927
  :L13
    iput v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->violet:I
  .line 45
    const/16 v1, -7288
    iput v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->yellow:I
    if-eqz v0, :L14
    const v0, -14081991
    goto :L15
  :L14
    const/16 v0, -1025
  :L15
    iput v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->panel:I
  .line 46
    new-instance v8, Landroid/widget/ScrollView;
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->app:Lcom/dubaocheng/toolkit/MainActivity;
    invoke-direct { v8, v0 }, Landroid/widget/ScrollView;-><init>(Landroid/content/Context;)V
    invoke-virtual { v8, v7 }, Landroid/widget/ScrollView;->setFillViewport(Z)V
  .line 47
    new-instance v0, Landroid/widget/LinearLayout;
    iget-object v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->app:Lcom/dubaocheng/toolkit/MainActivity;
    invoke-direct { v0, v1 }, Landroid/widget/LinearLayout;-><init>(Landroid/content/Context;)V
    iput-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->body:Landroid/widget/LinearLayout;
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->body:Landroid/widget/LinearLayout;
    invoke-virtual { v0, v7 }, Landroid/widget/LinearLayout;->setOrientation(I)V
  .line 48
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->body:Landroid/widget/LinearLayout;
    const/16 v1, 20
    invoke-direct { p0, v1 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->dp(I)I
    move-result v2
    const/16 v3, 17
    invoke-direct { p0, v3 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->dp(I)I
    move-result v3
    invoke-direct { p0, v1 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->dp(I)I
    move-result v1
    const/16 v4, 12
    invoke-direct { p0, v4 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->dp(I)I
    move-result v4
    invoke-virtual { v0, v2, v3, v1, v4 }, Landroid/widget/LinearLayout;->setPadding(IIII)V
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->body:Landroid/widget/LinearLayout;
    iget v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->panel:I
    invoke-virtual { v0, v1 }, Landroid/widget/LinearLayout;->setBackgroundColor(I)V
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->body:Landroid/widget/LinearLayout;
    invoke-virtual { v8, v0 }, Landroid/widget/ScrollView;->addView(Landroid/view/View;)V
  .line 49
    iget-object v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->body:Landroid/widget/LinearLayout;
    iget v4, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->ink:I
    const/4 v5, 1
    const-string v2, "\u83b7\u53d6\u6f7c\u5e01"
    const/16 v3, 23
    move-object v0, p0
    invoke-direct/range { v0 .. v5 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->line(Landroid/widget/LinearLayout;Ljava/lang/String;IIZ)Landroid/widget/TextView;
  .line 50
    iget-object v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->body:Landroid/widget/LinearLayout;
    iget v4, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->muted:I
    const/4 v5, 0
    const-string v2, "\u901a\u8fc7\u5206\u4eab\u9080\u8bf7\u597d\u53cb"
    const/16 v3, 14
    invoke-direct/range { v0 .. v5 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->line(Landroid/widget/LinearLayout;Ljava/lang/String;IIZ)Landroid/widget/TextView;
  .line 51
    new-instance v9, Landroid/widget/LinearLayout;
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->app:Lcom/dubaocheng/toolkit/MainActivity;
    invoke-direct { v9, v0 }, Landroid/widget/LinearLayout;-><init>(Landroid/content/Context;)V
    invoke-virtual { v9, v7 }, Landroid/widget/LinearLayout;->setOrientation(I)V
    const/16 v0, 13
    invoke-direct { p0, v0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->dp(I)I
    move-result v1
    invoke-direct { p0, v0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->dp(I)I
    move-result v2
    invoke-direct { p0, v0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->dp(I)I
    move-result v3
    invoke-direct { p0, v0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->dp(I)I
    move-result v0
    invoke-virtual { v9, v1, v2, v3, v0 }, Landroid/widget/LinearLayout;->setPadding(IIII)V
    iget v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->card:I
    const/16 v1, 16
    invoke-direct { p0, v0, v1 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->shape(II)Landroid/graphics/drawable/GradientDrawable;
    move-result-object v0
    invoke-virtual { v9, v0 }, Landroid/widget/LinearLayout;->setBackground(Landroid/graphics/drawable/Drawable;)V
  .line 52
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->body:Landroid/widget/LinearLayout;
    const/16 v1, 14
    invoke-direct { p0, v0, v9, v1 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->place(Landroid/widget/LinearLayout;Landroid/view/View;I)V
    iget v4, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->ink:I
    const/4 v5, 1
    const-string v2, "\u5206\u4eab\u4e13\u5c5e\u9080\u8bf7\u94fe\u63a5"
    const/16 v3, 17
    move-object v0, p0
    move-object v1, v9
    invoke-direct/range { v0 .. v5 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->line(Landroid/widget/LinearLayout;Ljava/lang/String;IIZ)Landroid/widget/TextView;
  .line 53
    iget v4, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->muted:I
    const/4 v5, 0
    const-string v2, "\u6b63\u5728\u52a0\u8f7d\u5956\u52b1\u65b9\u5f0f\u2026"
    const/16 v3, 14
    invoke-direct/range { v0 .. v5 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->line(Landroid/widget/LinearLayout;Ljava/lang/String;IIZ)Landroid/widget/TextView;
    move-result-object v0
    iput-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->rules:Landroid/widget/TextView;
  .line 54
    new-instance v0, Lcom/dubaocheng/toolkit/WalletRewardSheet$$ExternalSyntheticLambda5;
    invoke-direct { v0, p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet$$ExternalSyntheticLambda5;-><init>(Lcom/dubaocheng/toolkit/WalletRewardSheet;)V
    const-string v1, "\u590d\u5236\u5206\u4eab\u94fe\u63a5"
    invoke-direct { p0, v9, v1, v7, v0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->action(Landroid/widget/LinearLayout;Ljava/lang/String;ZLjava/lang/Runnable;)Landroid/widget/TextView;
    move-result-object v0
    iput-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->copy:Landroid/widget/TextView;
  .line 55
    new-instance v0, Lcom/dubaocheng/toolkit/WalletRewardSheet$$ExternalSyntheticLambda6;
    invoke-direct { v0, p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet$$ExternalSyntheticLambda6;-><init>(Lcom/dubaocheng/toolkit/WalletRewardSheet;)V
    const-string v1, "\u5df2\u5206\u4eab \u00b7 \u9009\u62e9\u622a\u56fe"
    invoke-direct { p0, v9, v1, v6, v0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->action(Landroid/widget/LinearLayout;Ljava/lang/String;ZLjava/lang/Runnable;)Landroid/widget/TextView;
    move-result-object v0
    iput-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->upload:Landroid/widget/TextView;
  .line 56
    iget-object v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->body:Landroid/widget/LinearLayout;
    iget v4, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->muted:I
    const-string v2, ""
    move-object v0, p0
    invoke-direct/range { v0 .. v5 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->line(Landroid/widget/LinearLayout;Ljava/lang/String;IIZ)Landroid/widget/TextView;
    move-result-object v0
    iput-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->status:Landroid/widget/TextView;
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->status:Landroid/widget/TextView;
    invoke-virtual { v0, v7 }, Landroid/widget/TextView;->setAccessibilityLiveRegion(I)V
  .line 57
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->body:Landroid/widget/LinearLayout;
    new-instance v1, Lcom/dubaocheng/toolkit/WalletRewardSheet$$ExternalSyntheticLambda7;
    invoke-direct { v1, p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet$$ExternalSyntheticLambda7;-><init>(Lcom/dubaocheng/toolkit/WalletRewardSheet;)V
    const-string v2, "\u91cd\u65b0\u52a0\u8f7d"
    invoke-direct { p0, v0, v2, v6, v1 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->action(Landroid/widget/LinearLayout;Ljava/lang/String;ZLjava/lang/Runnable;)Landroid/widget/TextView;
    move-result-object v0
    iput-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->retry:Landroid/widget/TextView;
  .line 58
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->retry:Landroid/widget/TextView;
    const/16 v1, 8
    invoke-virtual { v0, v1 }, Landroid/widget/TextView;->setVisibility(I)V
    invoke-direct { p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->refresh()V
  .line 59
    new-instance v0, Landroid/app/AlertDialog$Builder;
    iget-object v1, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->app:Lcom/dubaocheng/toolkit/MainActivity;
    invoke-direct { v0, v1 }, Landroid/app/AlertDialog$Builder;-><init>(Landroid/content/Context;)V
    invoke-virtual { v0, v8 }, Landroid/app/AlertDialog$Builder;->setView(Landroid/view/View;)Landroid/app/AlertDialog$Builder;
    move-result-object v0
    const-string v1, "\u5173\u95ed"
    const/4 v2, 0
    invoke-virtual { v0, v1, v2 }, Landroid/app/AlertDialog$Builder;->setNegativeButton(Ljava/lang/CharSequence;Landroid/content/DialogInterface$OnClickListener;)Landroid/app/AlertDialog$Builder;
    move-result-object v0
    invoke-virtual { v0 }, Landroid/app/AlertDialog$Builder;->create()Landroid/app/AlertDialog;
    move-result-object v0
    return-object v0
.end method

.method public onDestroyView()V
  .registers 2
  .line 203
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->confirmation:Landroid/app/AlertDialog;
    if-eqz v0, :L0
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->confirmation:Landroid/app/AlertDialog;
    invoke-virtual { v0 }, Landroid/app/AlertDialog;->dismiss()V
  :L0
    invoke-super { p0 }, Landroid/app/DialogFragment;->onDestroyView()V
    return-void
.end method

.method public onDismiss(Landroid/content/DialogInterface;)V
  .registers 3
  .line 202
    const/4 v0, 1
    iput-boolean v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->dismissed:Z
    invoke-super { p0, p1 }, Landroid/app/DialogFragment;->onDismiss(Landroid/content/DialogInterface;)V
    return-void
.end method

.method public onStart()V
  .registers 2
  .line 62
    invoke-super { p0 }, Landroid/app/DialogFragment;->onStart()V
  .line 63
    invoke-direct { p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->validAccount()Z
    move-result v0
    if-nez v0, :L0
    invoke-virtual { p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->dismissAllowingStateLoss()V
    return-void
  :L0
  .line 64
    iget-object v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->link:Ljava/lang/String;
    invoke-virtual { v0 }, Ljava/lang/String;->isEmpty()Z
    move-result v0
    if-eqz v0, :L1
    iget-boolean v0, p0, Lcom/dubaocheng/toolkit/WalletRewardSheet;->busy:Z
    if-nez v0, :L1
    invoke-direct { p0 }, Lcom/dubaocheng/toolkit/WalletRewardSheet;->load()V
  :L1
  .line 65
    return-void
.end method

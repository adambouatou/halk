.class Lcom/android/documentsui/HorizontalBreadcrumb$HorizontalBreadcrumbLinearLayoutManager;
.super Landroidx/recyclerview/widget/LinearLayoutManager;
.source "HorizontalBreadcrumb.java"


# annotations
.annotation system Ldalvik/annotation/EnclosingClass;
    value = Lcom/android/documentsui/HorizontalBreadcrumb;
.end annotation

.annotation system Ldalvik/annotation/InnerClass;
    accessFlags = 0xa
    name = "HorizontalBreadcrumbLinearLayoutManager"
.end annotation


# direct methods
.method constructor <init>(Landroid/content/Context;IZ)V
    .locals 0

    .line 263
    invoke-direct {p0, p1, p2, p3}, Landroidx/recyclerview/widget/LinearLayoutManager;-><init>(Landroid/content/Context;IZ)V

    return-void
.end method


# virtual methods
.method public supportsPredictiveItemAnimations()Z
    .locals 0

    const/4 p0, 0x0

    return p0
.end method

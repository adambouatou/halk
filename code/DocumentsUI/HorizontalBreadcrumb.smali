.class public final Lcom/android/documentsui/HorizontalBreadcrumb;
.super Landroidx/recyclerview/widget/RecyclerView;
.source "HorizontalBreadcrumb.java"

# interfaces
.implements Lcom/android/documentsui/NavigationViewManager$Breadcrumb;


# annotations
.annotation system Ldalvik/annotation/MemberClasses;
    value = {
        Lcom/android/documentsui/HorizontalBreadcrumb$HorizontalBreadcrumbLinearLayoutManager;,
        Lcom/android/documentsui/HorizontalBreadcrumb$ClickListener;,
        Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;
    }
.end annotation


# instance fields
.field private mAdapter:Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;

.field private mClickListener:Ljava/util/function/IntConsumer;

.field private mLayoutManager:Landroidx/recyclerview/widget/LinearLayoutManager;


# direct methods
.method public static synthetic $r8$lambda$F2vV4uFFKnktB9QgVyrhpurwn9s(Lcom/android/documentsui/HorizontalBreadcrumb;Landroid/view/View;ILandroid/view/KeyEvent;)Z
    .locals 0

    invoke-direct {p0, p1, p2, p3}, Lcom/android/documentsui/HorizontalBreadcrumb;->onKey(Landroid/view/View;ILandroid/view/KeyEvent;)Z

    move-result p0

    return p0
.end method

.method public static synthetic $r8$lambda$RMXCfhCJMFpu7vGhy2zBNH4dl4o(Lcom/android/documentsui/HorizontalBreadcrumb;Landroid/view/MotionEvent;)V
    .locals 0

    invoke-direct {p0, p1}, Lcom/android/documentsui/HorizontalBreadcrumb;->onSingleTapUp(Landroid/view/MotionEvent;)V

    return-void
.end method

.method public static synthetic $r8$lambda$qUiGyVFO60nJLj_CkHN-tRi4EoQ(Lcom/android/documentsui/HorizontalBreadcrumb;Landroid/view/View;)Ljava/lang/Boolean;
    .locals 0

    invoke-direct {p0, p1}, Lcom/android/documentsui/HorizontalBreadcrumb;->lambda$setup$0(Landroid/view/View;)Ljava/lang/Boolean;

    move-result-object p0

    return-object p0
.end method

.method public constructor <init>(Landroid/content/Context;)V
    .locals 0

    .line 58
    invoke-direct {p0, p1}, Landroidx/recyclerview/widget/RecyclerView;-><init>(Landroid/content/Context;)V

    return-void
.end method

.method public constructor <init>(Landroid/content/Context;Landroid/util/AttributeSet;)V
    .locals 0

    .line 54
    invoke-direct {p0, p1, p2}, Landroidx/recyclerview/widget/RecyclerView;-><init>(Landroid/content/Context;Landroid/util/AttributeSet;)V

    return-void
.end method

.method public constructor <init>(Landroid/content/Context;Landroid/util/AttributeSet;I)V
    .locals 0

    .line 50
    invoke-direct {p0, p1, p2, p3}, Landroidx/recyclerview/widget/RecyclerView;-><init>(Landroid/content/Context;Landroid/util/AttributeSet;I)V

    return-void
.end method

.method private hasUserDefineScrollOffset()Z
    .locals 2

    .line 116
    invoke-virtual {p0}, Landroidx/recyclerview/widget/RecyclerView;->computeHorizontalScrollRange()I

    move-result v0

    invoke-virtual {p0}, Landroidx/recyclerview/widget/RecyclerView;->computeHorizontalScrollExtent()I

    move-result v1

    sub-int/2addr v0, v1

    .line 117
    invoke-virtual {p0}, Landroidx/recyclerview/widget/RecyclerView;->computeHorizontalScrollOffset()I

    move-result p0

    sub-int/2addr v0, p0

    const/4 p0, 0x5

    if-le v0, p0, :cond_0

    const/4 p0, 0x1

    goto :goto_0

    :cond_0
    const/4 p0, 0x0

    :goto_0
    return p0
.end method

.method private synthetic lambda$setup$0(Landroid/view/View;)Ljava/lang/Boolean;
    .locals 0

    .line 77
    invoke-direct {p0, p1}, Lcom/android/documentsui/HorizontalBreadcrumb;->onAccessibilityClick(Landroid/view/View;)Z

    move-result p0

    invoke-static {p0}, Ljava/lang/Boolean;->valueOf(Z)Ljava/lang/Boolean;

    move-result-object p0

    return-object p0
.end method

.method private onAccessibilityClick(Landroid/view/View;)Z
    .locals 2

    .line 121
    invoke-virtual {p0, p1}, Landroidx/recyclerview/widget/RecyclerView;->getChildAdapterPosition(Landroid/view/View;)I

    move-result p1

    .line 122
    invoke-virtual {p0}, Landroidx/recyclerview/widget/RecyclerView;->getAdapter()Landroidx/recyclerview/widget/RecyclerView$Adapter;

    move-result-object v0

    invoke-virtual {v0}, Landroidx/recyclerview/widget/RecyclerView$Adapter;->getItemCount()I

    move-result v0

    const/4 v1, 0x1

    sub-int/2addr v0, v1

    if-eq p1, v0, :cond_0

    .line 123
    iget-object p0, p0, Lcom/android/documentsui/HorizontalBreadcrumb;->mClickListener:Ljava/util/function/IntConsumer;

    invoke-interface {p0, p1}, Ljava/util/function/IntConsumer;->accept(I)V

    return v1

    :cond_0
    const/4 p0, 0x0

    return p0
.end method

.method private onKey(Landroid/view/View;ILandroid/view/KeyEvent;)Z
    .locals 0

    const/16 p3, 0x42

    if-eq p2, p3, :cond_0

    const/4 p0, 0x0

    return p0

    .line 132
    :cond_0
    invoke-direct {p0, p1}, Lcom/android/documentsui/HorizontalBreadcrumb;->onAccessibilityClick(Landroid/view/View;)Z

    move-result p0

    return p0
.end method

.method private onSingleTapUp(Landroid/view/MotionEvent;)V
    .locals 1

    .line 143
    invoke-virtual {p1}, Landroid/view/MotionEvent;->getX()F

    move-result v0

    invoke-virtual {p1}, Landroid/view/MotionEvent;->getY()F

    move-result p1

    invoke-virtual {p0, v0, p1}, Landroidx/recyclerview/widget/RecyclerView;->findChildViewUnder(FF)Landroid/view/View;

    move-result-object p1

    .line 144
    invoke-virtual {p0, p1}, Landroidx/recyclerview/widget/RecyclerView;->getChildAdapterPosition(Landroid/view/View;)I

    move-result p1

    .line 145
    iget-object v0, p0, Lcom/android/documentsui/HorizontalBreadcrumb;->mAdapter:Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;

    invoke-virtual {v0}, Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;->getItemCount()I

    move-result v0

    add-int/lit8 v0, v0, -0x1

    if-eq p1, v0, :cond_0

    const/4 v0, -0x1

    if-eq p1, v0, :cond_0

    .line 146
    iget-object p0, p0, Lcom/android/documentsui/HorizontalBreadcrumb;->mClickListener:Ljava/util/function/IntConsumer;

    invoke-interface {p0, p1}, Ljava/util/function/IntConsumer;->accept(I)V

    :cond_0
    return-void
.end method


# virtual methods
.method public postUpdate()V
    .locals 0

    return-void
.end method

.method public setup(Lcom/android/documentsui/NavigationViewManager$Environment;Lcom/android/documentsui/base/State;Ljava/util/function/IntConsumer;)V
    .locals 2

    .line 66
    iput-object p3, p0, Lcom/android/documentsui/HorizontalBreadcrumb;->mClickListener:Ljava/util/function/IntConsumer;

    .line 67
    new-instance p3, Lcom/android/documentsui/HorizontalBreadcrumb$HorizontalBreadcrumbLinearLayoutManager;

    .line 68
    invoke-virtual {p0}, Landroid/view/ViewGroup;->getContext()Landroid/content/Context;

    move-result-object v0

    const/4 v1, 0x0

    invoke-direct {p3, v0, v1, v1}, Lcom/android/documentsui/HorizontalBreadcrumb$HorizontalBreadcrumbLinearLayoutManager;-><init>(Landroid/content/Context;IZ)V

    iput-object p3, p0, Lcom/android/documentsui/HorizontalBreadcrumb;->mLayoutManager:Landroidx/recyclerview/widget/LinearLayoutManager;

    .line 69
    new-instance p3, Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;

    new-instance v0, Lcom/android/documentsui/HorizontalBreadcrumb$$ExternalSyntheticLambda0;

    invoke-direct {v0, p0}, Lcom/android/documentsui/HorizontalBreadcrumb$$ExternalSyntheticLambda0;-><init>(Lcom/android/documentsui/HorizontalBreadcrumb;)V

    invoke-direct {p3, p2, p1, v0}, Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;-><init>(Lcom/android/documentsui/base/State;Lcom/android/documentsui/NavigationViewManager$Environment;Landroid/view/View$OnKeyListener;)V

    iput-object p3, p0, Lcom/android/documentsui/HorizontalBreadcrumb;->mAdapter:Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;

    .line 75
    new-instance p1, Lcom/android/documentsui/dirlist/AccessibilityEventRouter;

    new-instance p2, Lcom/android/documentsui/HorizontalBreadcrumb$$ExternalSyntheticLambda2;

    invoke-direct {p2, p0}, Lcom/android/documentsui/HorizontalBreadcrumb$$ExternalSyntheticLambda2;-><init>(Lcom/android/documentsui/HorizontalBreadcrumb;)V

    const/4 p3, 0x0

    invoke-direct {p1, p0, p2, p3}, Lcom/android/documentsui/dirlist/AccessibilityEventRouter;-><init>(Landroidx/recyclerview/widget/RecyclerView;Ljava/util/function/Function;Ljava/util/function/Function;)V

    invoke-virtual {p0, p1}, Landroidx/recyclerview/widget/RecyclerView;->setAccessibilityDelegateCompat(Landroidx/recyclerview/widget/RecyclerViewAccessibilityDelegate;)V

    .line 79
    iget-object p1, p0, Lcom/android/documentsui/HorizontalBreadcrumb;->mLayoutManager:Landroidx/recyclerview/widget/LinearLayoutManager;

    invoke-virtual {p0, p1}, Landroidx/recyclerview/widget/RecyclerView;->setLayoutManager(Landroidx/recyclerview/widget/RecyclerView$LayoutManager;)V

    const/4 p1, 0x0

    invoke-virtual {p0, p1}, Landroidx/recyclerview/widget/RecyclerView;->setItemAnimator(Landroidx/recyclerview/widget/RecyclerView$ItemAnimator;)V

    .line 80
    new-instance p1, Lcom/android/documentsui/HorizontalBreadcrumb$ClickListener;

    invoke-virtual {p0}, Landroid/view/ViewGroup;->getContext()Landroid/content/Context;

    move-result-object p2

    new-instance p3, Lcom/android/documentsui/HorizontalBreadcrumb$$ExternalSyntheticLambda1;

    invoke-direct {p3, p0}, Lcom/android/documentsui/HorizontalBreadcrumb$$ExternalSyntheticLambda1;-><init>(Lcom/android/documentsui/HorizontalBreadcrumb;)V

    invoke-direct {p1, p2, p3}, Lcom/android/documentsui/HorizontalBreadcrumb$ClickListener;-><init>(Landroid/content/Context;Ljava/util/function/Consumer;)V

    invoke-virtual {p0, p1}, Landroidx/recyclerview/widget/RecyclerView;->addOnItemTouchListener(Landroidx/recyclerview/widget/RecyclerView$OnItemTouchListener;)V

    return-void
.end method

.method public show(Z)V
    .locals 3

    if-eqz p1, :cond_3

    const/4 p1, 0x0

    .line 86
    invoke-virtual {p0, p1}, Landroid/view/ViewGroup;->setVisibility(I)V

    .line 87
    invoke-direct {p0}, Lcom/android/documentsui/HorizontalBreadcrumb;->hasUserDefineScrollOffset()Z

    move-result p1

    xor-int/lit8 p1, p1, 0x1

    .line 88
    invoke-virtual {p0}, Landroidx/recyclerview/widget/RecyclerView;->getAdapter()Landroidx/recyclerview/widget/RecyclerView$Adapter;

    move-result-object v0

    if-nez v0, :cond_0

    .line 89
    iget-object v0, p0, Lcom/android/documentsui/HorizontalBreadcrumb;->mAdapter:Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;

    invoke-virtual {p0, v0}, Landroidx/recyclerview/widget/RecyclerView;->setAdapter(Landroidx/recyclerview/widget/RecyclerView$Adapter;)V

    goto :goto_0

    .line 91
    :cond_0
    iget-object v0, p0, Lcom/android/documentsui/HorizontalBreadcrumb;->mAdapter:Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;

    invoke-virtual {v0}, Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;->getItemCount()I

    move-result v0

    .line 92
    iget-object v1, p0, Lcom/android/documentsui/HorizontalBreadcrumb;->mAdapter:Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;

    invoke-virtual {v1}, Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;->getLastItemSize()I

    move-result v1

    if-le v0, v1, :cond_1

    .line 94
    iget-object v2, p0, Lcom/android/documentsui/HorizontalBreadcrumb;->mAdapter:Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;

    sub-int/2addr v0, v1

    invoke-virtual {v2, v1, v0}, Landroidx/recyclerview/widget/RecyclerView$Adapter;->notifyItemRangeInserted(II)V

    .line 96
    iget-object v0, p0, Lcom/android/documentsui/HorizontalBreadcrumb;->mAdapter:Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;

    add-int/lit8 v1, v1, -0x1

    invoke-virtual {v0, v1}, Landroidx/recyclerview/widget/RecyclerView$Adapter;->notifyItemChanged(I)V

    goto :goto_0

    :cond_1
    if-ge v0, v1, :cond_2

    .line 98
    iget-object v2, p0, Lcom/android/documentsui/HorizontalBreadcrumb;->mAdapter:Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;

    sub-int/2addr v1, v0

    invoke-virtual {v2, v0, v1}, Landroidx/recyclerview/widget/RecyclerView$Adapter;->notifyItemRangeRemoved(II)V

    .line 100
    iget-object v1, p0, Lcom/android/documentsui/HorizontalBreadcrumb;->mAdapter:Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;

    add-int/lit8 v0, v0, -0x1

    invoke-virtual {v1, v0}, Landroidx/recyclerview/widget/RecyclerView$Adapter;->notifyItemChanged(I)V

    goto :goto_0

    .line 102
    :cond_2
    iget-object v1, p0, Lcom/android/documentsui/HorizontalBreadcrumb;->mAdapter:Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;

    add-int/lit8 v0, v0, -0x1

    invoke-virtual {v1, v0}, Landroidx/recyclerview/widget/RecyclerView$Adapter;->notifyItemChanged(I)V

    :goto_0
    if-eqz p1, :cond_4

    .line 106
    iget-object p1, p0, Lcom/android/documentsui/HorizontalBreadcrumb;->mLayoutManager:Landroidx/recyclerview/widget/LinearLayoutManager;

    iget-object v0, p0, Lcom/android/documentsui/HorizontalBreadcrumb;->mAdapter:Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;

    invoke-virtual {v0}, Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;->getItemCount()I

    move-result v0

    add-int/lit8 v0, v0, -0x1

    invoke-virtual {p1, v0}, Landroidx/recyclerview/widget/LinearLayoutManager;->scrollToPosition(I)V

    goto :goto_1

    :cond_3
    const/16 p1, 0x8

    .line 109
    invoke-virtual {p0, p1}, Landroid/view/ViewGroup;->setVisibility(I)V

    const/4 p1, 0x0

    .line 110
    invoke-virtual {p0, p1}, Landroidx/recyclerview/widget/RecyclerView;->setAdapter(Landroidx/recyclerview/widget/RecyclerView$Adapter;)V

    .line 112
    :cond_4
    :goto_1
    iget-object p0, p0, Lcom/android/documentsui/HorizontalBreadcrumb;->mAdapter:Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;

    invoke-virtual {p0}, Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;->updateLastItemSize()V

    return-void
.end method

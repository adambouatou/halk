.class final Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;
.super Landroidx/recyclerview/widget/RecyclerView$Adapter;
.source "HorizontalBreadcrumb.java"


# annotations
.annotation system Ldalvik/annotation/EnclosingClass;
    value = Lcom/android/documentsui/HorizontalBreadcrumb;
.end annotation

.annotation system Ldalvik/annotation/InnerClass;
    accessFlags = 0x1a
    name = "BreadcrumbAdapter"
.end annotation

.annotation system Ldalvik/annotation/Signature;
    value = {
        "Landroidx/recyclerview/widget/RecyclerView$Adapter<",
        "Lcom/android/documentsui/BreadcrumbHolder;",
        ">;"
    }
.end annotation


# instance fields
.field private final mClickListener:Landroid/view/View$OnKeyListener;

.field private final mEnv:Lcom/android/documentsui/NavigationViewManager$Environment;

.field private mLastItemSize:I

.field private final mState:Lcom/android/documentsui/base/State;


# direct methods
.method public constructor <init>(Lcom/android/documentsui/base/State;Lcom/android/documentsui/NavigationViewManager$Environment;Landroid/view/View$OnKeyListener;)V
    .locals 0

    .line 161
    invoke-direct {p0}, Landroidx/recyclerview/widget/RecyclerView$Adapter;-><init>()V

    .line 162
    iput-object p1, p0, Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;->mState:Lcom/android/documentsui/base/State;

    .line 163
    iput-object p2, p0, Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;->mEnv:Lcom/android/documentsui/NavigationViewManager$Environment;

    .line 164
    iput-object p3, p0, Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;->mClickListener:Landroid/view/View$OnKeyListener;

    .line 165
    invoke-virtual {p0}, Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;->getItemCount()I

    move-result p1

    iput p1, p0, Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;->mLastItemSize:I

    return-void
.end method


# virtual methods
.method public getItemCount()I
    .locals 1

    .line 198
    iget-object v0, p0, Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;->mState:Lcom/android/documentsui/base/State;

    iget-object v0, v0, Lcom/android/documentsui/base/State;->stack:Lcom/android/documentsui/base/DocumentStack;

    invoke-virtual {v0}, Lcom/android/documentsui/base/DocumentStack;->isRecents()Z

    move-result v0

    if-eqz v0, :cond_0

    const/4 p0, 0x0

    return p0

    .line 202
    :cond_0
    iget-object v0, p0, Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;->mState:Lcom/android/documentsui/base/State;

    invoke-virtual {v0}, Lcom/android/documentsui/base/State;->supportsCrossProfile()Z

    move-result v0

    if-eqz v0, :cond_1

    iget-object v0, p0, Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;->mState:Lcom/android/documentsui/base/State;

    iget-object v0, v0, Lcom/android/documentsui/base/State;->stack:Lcom/android/documentsui/base/DocumentStack;

    .line 203
    invoke-virtual {v0}, Lcom/android/documentsui/base/DocumentStack;->size()I

    move-result v0

    if-nez v0, :cond_1

    iget-object v0, p0, Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;->mState:Lcom/android/documentsui/base/State;

    iget-object v0, v0, Lcom/android/documentsui/base/State;->stack:Lcom/android/documentsui/base/DocumentStack;

    .line 204
    invoke-virtual {v0}, Lcom/android/documentsui/base/DocumentStack;->getRoot()Lcom/android/documentsui/base/RootInfo;

    move-result-object v0

    if-eqz v0, :cond_1

    iget-object v0, p0, Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;->mState:Lcom/android/documentsui/base/State;

    iget-object v0, v0, Lcom/android/documentsui/base/State;->stack:Lcom/android/documentsui/base/DocumentStack;

    .line 205
    invoke-virtual {v0}, Lcom/android/documentsui/base/DocumentStack;->getRoot()Lcom/android/documentsui/base/RootInfo;

    move-result-object v0

    invoke-virtual {v0}, Lcom/android/documentsui/base/RootInfo;->supportsCrossProfile()Z

    move-result v0

    if-eqz v0, :cond_1

    const/4 p0, 0x1

    return p0

    .line 208
    :cond_1
    iget-object p0, p0, Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;->mState:Lcom/android/documentsui/base/State;

    iget-object p0, p0, Lcom/android/documentsui/base/State;->stack:Lcom/android/documentsui/base/DocumentStack;

    invoke-virtual {p0}, Lcom/android/documentsui/base/DocumentStack;->size()I

    move-result p0

    return p0
.end method

.method public getLastItemSize()I
    .locals 0

    .line 212
    iget p0, p0, Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;->mLastItemSize:I

    return p0
.end method

.method public bridge synthetic onBindViewHolder(Landroidx/recyclerview/widget/RecyclerView$ViewHolder;I)V
    .locals 0

    .line 150
    check-cast p1, Lcom/android/documentsui/BreadcrumbHolder;

    invoke-virtual {p0, p1, p2}, Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;->onBindViewHolder(Lcom/android/documentsui/BreadcrumbHolder;I)V

    return-void
.end method

.method public onBindViewHolder(Lcom/android/documentsui/BreadcrumbHolder;I)V
    .locals 6

    .line 177
    iget-object v0, p1, Landroidx/recyclerview/widget/RecyclerView$ViewHolder;->itemView:Landroid/view/View;

    invoke-virtual {v0}, Landroid/view/View;->getResources()Landroid/content/res/Resources;

    move-result-object v0

    const v1, 0x7f060068

    .line 178
    invoke-virtual {v0, v1}, Landroid/content/res/Resources;->getDimension(I)F

    move-result v0

    float-to-int v0, v0

    const/4 v1, 0x1

    const/4 v2, 0x0

    if-nez p2, :cond_0

    move v3, v1

    goto :goto_0

    :cond_0
    move v3, v2

    .line 182
    :goto_0
    invoke-virtual {p0}, Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;->getItemCount()I

    move-result v4

    sub-int/2addr v4, v1

    if-ne p2, v4, :cond_1

    goto :goto_1

    :cond_1
    move v1, v2

    .line 184
    :goto_1
    iget-object v4, p1, Lcom/android/documentsui/BreadcrumbHolder;->mTitle:Landroid/widget/TextView;

    if-eqz v3, :cond_2

    .line 185
    iget-object p2, p0, Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;->mEnv:Lcom/android/documentsui/NavigationViewManager$Environment;

    invoke-interface {p2}, Lcom/android/documentsui/NavigationViewManager$Environment;->getCurrentRoot()Lcom/android/documentsui/base/RootInfo;

    move-result-object p2

    iget-object p2, p2, Lcom/android/documentsui/base/RootInfo;->title:Ljava/lang/String;

    goto :goto_2

    :cond_2
    iget-object v5, p0, Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;->mState:Lcom/android/documentsui/base/State;

    iget-object v5, v5, Lcom/android/documentsui/base/State;->stack:Lcom/android/documentsui/base/DocumentStack;

    invoke-virtual {v5, p2}, Lcom/android/documentsui/base/DocumentStack;->get(I)Lcom/android/documentsui/base/DocumentInfo;

    move-result-object p2

    iget-object p2, p2, Lcom/android/documentsui/base/DocumentInfo;->displayName:Ljava/lang/String;

    .line 184
    :goto_2
    invoke-virtual {v4, p2}, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V

    .line 186
    iget-object p2, p1, Lcom/android/documentsui/BreadcrumbHolder;->mTitle:Landroid/widget/TextView;

    invoke-virtual {p2, v1}, Landroid/widget/TextView;->setEnabled(Z)V

    .line 187
    iget-object p2, p1, Lcom/android/documentsui/BreadcrumbHolder;->mTitle:Landroid/widget/TextView;

    if-eqz v3, :cond_3

    mul-int/lit8 v3, v0, 0x3

    goto :goto_3

    :cond_3
    move v3, v0

    :goto_3
    if-eqz v1, :cond_4

    mul-int/lit8 v4, v0, 0x2

    goto :goto_4

    :cond_4
    move v4, v0

    :goto_4
    invoke-virtual {p2, v3, v0, v4, v0}, Landroid/widget/TextView;->setPadding(IIII)V

    .line 189
    iget-object p2, p1, Lcom/android/documentsui/BreadcrumbHolder;->mArrow:Landroid/widget/ImageView;

    if-eqz v1, :cond_5

    const/16 v2, 0x8

    :cond_5
    invoke-virtual {p2, v2}, Landroid/widget/ImageView;->setVisibility(I)V

    .line 191
    iget-object p2, p1, Landroidx/recyclerview/widget/RecyclerView$ViewHolder;->itemView:Landroid/view/View;

    iget-object p0, p0, Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;->mClickListener:Landroid/view/View$OnKeyListener;

    invoke-virtual {p2, p0}, Landroid/view/View;->setOnKeyListener(Landroid/view/View$OnKeyListener;)V

    .line 192
    invoke-virtual {p1, v1}, Lcom/android/documentsui/BreadcrumbHolder;->setLast(Z)V

    return-void
.end method

.method public bridge synthetic onCreateViewHolder(Landroid/view/ViewGroup;I)Landroidx/recyclerview/widget/RecyclerView$ViewHolder;
    .locals 0

    .line 150
    invoke-virtual {p0, p1, p2}, Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;->onCreateViewHolder(Landroid/view/ViewGroup;I)Lcom/android/documentsui/BreadcrumbHolder;

    move-result-object p0

    return-object p0
.end method

.method public onCreateViewHolder(Landroid/view/ViewGroup;I)Lcom/android/documentsui/BreadcrumbHolder;
    .locals 0

    .line 170
    invoke-virtual {p1}, Landroid/view/ViewGroup;->getContext()Landroid/content/Context;

    move-result-object p0

    invoke-static {p0}, Landroid/view/LayoutInflater;->from(Landroid/content/Context;)Landroid/view/LayoutInflater;

    move-result-object p0

    const p1, 0x7f0c007a

    const/4 p2, 0x0

    .line 171
    invoke-virtual {p0, p1, p2}, Landroid/view/LayoutInflater;->inflate(ILandroid/view/ViewGroup;)Landroid/view/View;

    move-result-object p0

    .line 172
    new-instance p1, Lcom/android/documentsui/BreadcrumbHolder;

    invoke-direct {p1, p0}, Lcom/android/documentsui/BreadcrumbHolder;-><init>(Landroid/view/View;)V

    return-object p1
.end method

.method public updateLastItemSize()V
    .locals 1

    .line 216
    invoke-virtual {p0}, Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;->getItemCount()I

    move-result v0

    iput v0, p0, Lcom/android/documentsui/HorizontalBreadcrumb$BreadcrumbAdapter;->mLastItemSize:I

    return-void
.end method

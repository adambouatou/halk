.class Lcom/android/documentsui/HorizontalBreadcrumb$ClickListener$1;
.super Landroid/view/GestureDetector$SimpleOnGestureListener;
.source "HorizontalBreadcrumb.java"


# annotations
.annotation system Ldalvik/annotation/EnclosingMethod;
    value = Lcom/android/documentsui/HorizontalBreadcrumb$ClickListener;-><init>(Landroid/content/Context;Ljava/util/function/Consumer;)V
.end annotation

.annotation system Ldalvik/annotation/InnerClass;
    accessFlags = 0x0
    name = null
.end annotation


# instance fields
.field final synthetic val$listener:Ljava/util/function/Consumer;


# direct methods
.method constructor <init>(Ljava/util/function/Consumer;)V
    .locals 0

    .line 224
    iput-object p1, p0, Lcom/android/documentsui/HorizontalBreadcrumb$ClickListener$1;->val$listener:Ljava/util/function/Consumer;

    invoke-direct {p0}, Landroid/view/GestureDetector$SimpleOnGestureListener;-><init>()V

    return-void
.end method


# virtual methods
.method public onSingleTapUp(Landroid/view/MotionEvent;)Z
    .locals 0

    .line 227
    iget-object p0, p0, Lcom/android/documentsui/HorizontalBreadcrumb$ClickListener$1;->val$listener:Ljava/util/function/Consumer;

    invoke-interface {p0, p1}, Ljava/util/function/Consumer;->accept(Ljava/lang/Object;)V

    const/4 p0, 0x1

    return p0
.end method

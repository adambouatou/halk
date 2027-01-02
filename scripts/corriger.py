#!/usr/bin/env python3
"""Corrections du code d'Android : chaque correction remplace un passage precis, trouve une seule fois ; sinon la fabrication s'arrete.
usage : corriger.py <nom> <dossier apktool>        affiche les dossiers smali modifies (rien si deja corrige)"""
import glob, sys
nom, D = sys.argv[1:]
faits = set()
FENETRES = '''.class final Lcom/android/server/wm/HalkFenetres;
.super Ljava/lang/Object;

.method static mode(ILcom/android/server/wm/LaunchParamsController$LaunchParams;Lcom/android/server/wm/LaunchParamsController$LaunchParams;Lcom/android/server/wm/DisplayContent;Lcom/android/server/wm/ActivityRecord;)I
    .locals 3

    if-nez p0, :fin

    invoke-virtual {p3}, Lcom/android/server/wm/DisplayContent;->inFreeformWindowingMode()Z

    move-result v0

    if-eqz v0, :fin

    invoke-virtual {p4}, Lcom/android/server/wm/ActivityRecord;->isActivityTypeStandardOrUndefined()Z

    move-result v0

    if-eqz v0, :fin

    invoke-virtual {p1}, Lcom/android/server/wm/LaunchParamsController$LaunchParams;->hasWindowingMode()Z

    move-result v0

    if-nez v0, :fin

    iget-object v0, p1, Lcom/android/server/wm/LaunchParamsController$LaunchParams;->mBounds:Landroid/graphics/Rect;

    invoke-virtual {v0}, Landroid/graphics/Rect;->isEmpty()Z

    move-result v0

    if-eqz v0, :fin

    iget-object v0, p2, Lcom/android/server/wm/LaunchParamsController$LaunchParams;->mBounds:Landroid/graphics/Rect;

    invoke-virtual {v0}, Landroid/graphics/Rect;->isEmpty()Z

    move-result v0

    if-eqz v0, :fin

    invoke-virtual {p3}, Lcom/android/server/wm/DisplayContent;->getDisplayInfo()Landroid/view/DisplayInfo;

    move-result-object v0

    iget v1, v0, Landroid/view/DisplayInfo;->logicalWidth:I

    const/16 v2, 0x400

    if-le v1, v2, :petit

    iget v1, v0, Landroid/view/DisplayInfo;->logicalHeight:I

    const/16 v2, 0x258

    if-gt v1, v2, :fin

    :petit

    const/4 p0, 0x1

    :fin

    return p0
.end method

.method private static place(Lcom/android/server/wm/TaskDisplayArea;Landroid/graphics/Rect;)V
    .locals 4

    invoke-virtual {p0, p1}, Lcom/android/server/wm/TaskDisplayArea;->getStableRect(Landroid/graphics/Rect;)V

    invoke-virtual {p1}, Landroid/graphics/Rect;->width()I

    move-result v0

    mul-int/lit8 v0, v0, 0xd

    div-int/lit8 v0, v0, 0x64

    invoke-virtual {p1}, Landroid/graphics/Rect;->height()I

    move-result v1

    mul-int/lit8 v2, v1, 0x9

    div-int/lit8 v2, v2, 0x64

    mul-int/lit8 v3, v1, 0xd

    div-int/lit8 v3, v3, 0x64

    iget v1, p1, Landroid/graphics/Rect;->left:I

    add-int/2addr v1, v0

    iput v1, p1, Landroid/graphics/Rect;->left:I

    iget v1, p1, Landroid/graphics/Rect;->right:I

    sub-int/2addr v1, v0

    iput v1, p1, Landroid/graphics/Rect;->right:I

    iget v1, p1, Landroid/graphics/Rect;->top:I

    add-int/2addr v1, v2

    iput v1, p1, Landroid/graphics/Rect;->top:I

    iget v1, p1, Landroid/graphics/Rect;->bottom:I

    sub-int/2addr v1, v3

    iput v1, p1, Landroid/graphics/Rect;->bottom:I

    return-void
.end method

.method static defaut(Landroid/content/pm/ActivityInfo;Lcom/android/server/wm/TaskDisplayArea;Landroid/content/pm/ActivityInfo$WindowLayout;ILandroid/graphics/Rect;)Z
    .locals 2

    if-nez p2, :non

    iget v0, p0, Landroid/content/pm/ActivityInfo;->screenOrientation:I

    const/4 v1, 0x1

    if-eq v0, v1, :non

    const/4 v1, 0x7

    if-eq v0, v1, :non

    const/16 v1, 0x9

    if-eq v0, v1, :non

    const/16 v1, 0xc

    if-eq v0, v1, :non

    invoke-virtual {p0}, Landroid/content/pm/ActivityInfo;->getMaxAspectRatio()F

    move-result v0

    const/high16 v1, 0x3f800000

    cmpl-float v0, v0, v1

    if-gez v0, :non

    invoke-static {p1, p4}, Lcom/android/server/wm/HalkFenetres;->place(Lcom/android/server/wm/TaskDisplayArea;Landroid/graphics/Rect;)V

    const/4 v0, 0x1

    return v0

    :non

    const/4 v0, 0x0

    return v0
.end method

.method static souple(Landroid/content/pm/ActivityInfo;)V
    .locals 2

    if-eqz p0, :fin

    iget-object v0, p0, Landroid/content/pm/ActivityInfo;->packageName:Ljava/lang/String;

    const-string v1, "com.amaze.filemanager"

    invoke-virtual {v1, v0}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z

    move-result v0

    if-eqz v0, :fin

    iget v0, p0, Landroid/content/pm/ActivityInfo;->configChanges:I

    const v1, 0x40000d80

    or-int/2addr v0, v1

    iput v0, p0, Landroid/content/pm/ActivityInfo;->configChanges:I

    :fin
    return-void
.end method

.method static taille(Lcom/android/server/wm/Task;)V
    .locals 2

    iget-object v0, p0, Lcom/android/server/wm/Task;->mLastNonFullscreenBounds:Landroid/graphics/Rect;

    if-eqz v0, :vide

    invoke-virtual {v0}, Landroid/graphics/Rect;->isEmpty()Z

    move-result v0

    if-eqz v0, :fin

    :vide

    invoke-virtual {p0}, Lcom/android/server/wm/Task;->getHasBeenVisible()Z

    move-result v0

    if-eqz v0, :fin

    invoke-virtual {p0}, Lcom/android/server/wm/Task;->isActivityTypeStandardOrUndefined()Z

    move-result v0

    if-eqz v0, :fin

    invoke-virtual {p0}, Lcom/android/server/wm/Task;->getRequestedOverrideBounds()Landroid/graphics/Rect;

    move-result-object v0

    invoke-virtual {v0}, Landroid/graphics/Rect;->isEmpty()Z

    move-result v0

    if-eqz v0, :fin

    invoke-virtual {p0}, Lcom/android/server/wm/Task;->getDisplayArea()Lcom/android/server/wm/TaskDisplayArea;

    move-result-object v0

    if-eqz v0, :fin

    new-instance v1, Landroid/graphics/Rect;

    invoke-direct {v1}, Landroid/graphics/Rect;-><init>()V

    invoke-static {v0, v1}, Lcom/android/server/wm/HalkFenetres;->place(Lcom/android/server/wm/TaskDisplayArea;Landroid/graphics/Rect;)V

    iput-object v1, p0, Lcom/android/server/wm/Task;->mLastNonFullscreenBounds:Landroid/graphics/Rect;

    :fin

    return-void
.end method
'''
PONT = '''.class public final Lorg/halk/Pont;
.super Ljava/lang/Object;

.method public static montre(Landroid/content/Context;Ljava/lang/String;)Z
    .locals 5

    const/4 v4, 0x0

    :try_debut
    invoke-virtual {p0}, Landroid/content/Context;->getContentResolver()Landroid/content/ContentResolver;

    move-result-object v0

    const-string v1, "halk_panneaux"

    const/4 v2, -0x1

    invoke-static {v0, v1, v2}, Landroid/provider/Settings$Global;->getInt(Landroid/content/ContentResolver;Ljava/lang/String;I)I

    move-result v1

    if-ltz v1, :non

    const-string v2, "boot_count"

    const/4 v3, -0x2

    invoke-static {v0, v2, v3}, Landroid/provider/Settings$Global;->getInt(Landroid/content/ContentResolver;Ljava/lang/String;I)I

    move-result v0

    if-ne v0, v1, :non

    const-string v0, "keyguard"

    invoke-virtual {p0, v0}, Landroid/content/Context;->getSystemService(Ljava/lang/String;)Ljava/lang/Object;

    move-result-object v0

    check-cast v0, Landroid/app/KeyguardManager;

    invoke-virtual {v0}, Landroid/app/KeyguardManager;->isKeyguardLocked()Z

    move-result v0

    if-nez v0, :non

    new-instance v0, Landroid/content/Intent;

    invoke-direct {v0, p1}, Landroid/content/Intent;-><init>(Ljava/lang/String;)V

    const-string v1, "org.halk.shell"

    invoke-virtual {v0, v1}, Landroid/content/Intent;->setPackage(Ljava/lang/String;)Landroid/content/Intent;

    const/high16 v1, 0x50000000

    invoke-virtual {v0, v1}, Landroid/content/Intent;->addFlags(I)Landroid/content/Intent;

    invoke-virtual {p0, v0}, Landroid/content/Context;->sendBroadcast(Landroid/content/Intent;)V
    :try_fin
    .catch Ljava/lang/RuntimeException; {:try_debut .. :try_fin} :non

    const/4 v4, 0x1

    return v4

    :non
    return v4
.end method
'''
def corrige(classe, debut, change, deja):
    f = glob.glob(f'{D}/smali*/{glob.escape(classe)}.smali'); assert len(f) == 1, (classe, f); f = f[0]; s = open(f).read(); assert s.count(debut) == 1, debut; i = s.index(debut); j = s.index('.end method', i); m = s[i:j]
    if deja(m): return # deja corrige dans une fabrication precedente
    n = change(m); assert n != m; open(f, 'w').write(s[:i] + n + s[j:]); faits.add(f[len(D) + 1:].split('/')[0]); print('corrige :', classe, file=sys.stderr)
def un(m, a, b): assert m.count(a) == 1, a; return m.replace(a, b)
if nom == 'services.jar':
    # reseau filaire : si l'application prevenue est arretee ou se trompe, son erreur ne doit pas arreter tout Android
    def filaire(m):
        m = un(m, '.catch Landroid/os/RemoteException;', '.catch Ljava/lang/Exception;'); k = m.index('    move-exception p1'); l = m.index('\n', k)
        return m[:l] + '\n\n    const-string p2, "halk : application prevenue du reseau filaire absente"\n\n    const-string v0, "BlissEthernetService"\n\n    invoke-static {v0, p2, p1}, Landroid/util/Log;->w(Ljava/lang/String;Ljava/lang/String;Ljava/lang/Throwable;)I\n\n    return-void\n'
    corrige('org/blissos/server/ethernet/BlissEthernetService$1$1', '.method public onAvailabilityChanged(Ljava/lang/String;Z)V', filaire, lambda m: '.catch Ljava/lang/Exception;' in m)
    # partage de connexion par USB : un ordinateur n'a pas ce port ; la demande est ignoree au lieu d'arreter Android
    def usb(m):
        i = m.index('    if-eqz v0, :cond_0\n'); fin = 'Preconditions;->checkState(Z)V\n'; j = m.index(fin, i) + len(fin)
        return m[:i] + '    if-eqz v0, :halk\n' + m[j:] + '\n    :halk\n    return-void\n'
    corrige('com/android/server/usb/UsbService', '.method public setCurrentFunctions(J)V', usb, lambda m: 'checkState' not in m)
    # application ouverte pendant que l'image de depart d'une autre est deja retiree : Android refusait le lancement et l'application s'arretait
    a = '    iget-object v5, p1, Lcom/android/server/wm/ActivityRecord;->mStartingSurface:Lcom/android/server/policy/WindowManagerPolicy$StartingSurface;\n\n    if-eqz v5, :cond_9\n'
    corrige('com/android/server/wm/ActivityRecord', '.method private transferStartingWindow(', lambda m: un(m, a, a + '\n    invoke-virtual {v0}, Lcom/android/server/wm/WindowState;->getParent()Lcom/android/server/wm/WindowContainer;\n\n    move-result-object v5\n\n    if-nez v5, :halk\n\n    return v3\n\n    :halk\n'), lambda m: '->getParent()' in m)
    W = 'Lcom/android/server/wm/WindowManagerService;'; w = 'com/android/server/wm/WindowManagerService'; appel = '    invoke-virtual {p0}, ' + W + '->halkFin()V\n'
    # fin du demarrage : l'ecran s'allume des que le bureau est pret ; les taches de fond (dizaines de programmes prevenus que le demarrage est fini) attendent que la barre soit visible, 2 min au plus
    corrige(w, '.method private performEnableScreen()V', lambda m: un(m, '    iget-object v0, p0, ' + W + '->mActivityManager:Landroid/app/IActivityManager;\n\n    invoke-interface {v0}, Landroid/app/IActivityManager;->bootAnimationComplete()V\n', appel), lambda m: 'halkFin' in m)
    corrige(w, '.method public performBootTimeout()V', lambda m: un(m.replace('    return-void\n', appel + '\n    return-void\n', 1), '    .locals 6\n', '    .locals 6\n\n    invoke-virtual {p0}, ' + W + '->halkProtege()Z\n\n    move-result v0\n\n    if-eqz v0, :halk\n\n    iget-object v0, p0, ' + W + '->mH:Lcom/android/server/wm/WindowManagerService$H;\n\n    const/16 v1, 0x17\n\n    const-wide/16 v2, 0x3e8\n\n    invoke-virtual {v0, v1, v2, v3}, Lcom/android/server/wm/WindowManagerService$H;->sendEmptyMessageDelayed(IJ)Z\n\n    return-void\n\n    :halk\n'), lambda m: 'halkProtege' in m)
    # ordinateur protege par un code : le bureau n'est jamais montre avant l'ecran de verrouillage
    corrige(w, '.method public enableScreenAfterBoot()V', lambda m: m.replace('    .line ', '    invoke-virtual {p0}, ' + W + '->halkSecurise()V\n\n    .line ', 1), lambda m: 'halkSecurise' in m)
    corrige('com/android/server/wm/DisplayContent', '.method shouldWaitForSystemDecorWindowsOnBoot()Z', lambda m: un(m, '    :cond_7\n    return v1\n', '    :cond_7\n    iget-object v0, p0, Lcom/android/server/wm/DisplayContent;->mWmService:' + W + '\n\n    invoke-virtual {v0}, ' + W + '->halkProtege()Z\n\n    move-result v0\n\n    return v0\n'), lambda m: 'halkProtege' in m)
    f = glob.glob(f'{D}/smali*/{w}.smali')[0]; t = open(f).read()
    if '.method public halkSecurise()V' not in t:
        i = t.index('.field '); t = t[:i] + '.field private mHalkDebut:J\n\n.field private mHalkVu:J\n\n.field private mHalkSecurise:Z\n\n' + t[i:] + """
.method public halkSecurise()V
    .locals 2

    const/4 v0, 0x1

    :try_a
    iget-object v1, p0, @W@->mContext:Landroid/content/Context;

    const-class v0, Landroid/app/KeyguardManager;

    invoke-virtual {v1, v0}, Landroid/content/Context;->getSystemService(Ljava/lang/Class;)Ljava/lang/Object;

    move-result-object v1

    check-cast v1, Landroid/app/KeyguardManager;

    invoke-virtual {v1}, Landroid/app/KeyguardManager;->isDeviceSecure()Z

    move-result v0
    :try_b
    .catch Ljava/lang/RuntimeException; {:try_a .. :try_b} :erreur

    :suite
    iput-boolean v0, p0, @W@->mHalkSecurise:Z

    return-void

    :erreur
    move-exception v1

    const/4 v0, 0x1

    goto :suite
.end method

.method public halkProtege()Z
    .locals 6

    const/4 v5, 0x0

    iget-boolean v0, p0, @W@->mHalkSecurise:Z

    if-eqz v0, :non

    invoke-virtual {p0}, @W@->getDefaultDisplayContentLocked()Lcom/android/server/wm/DisplayContent;

    move-result-object v0

    if-eqz v0, :oui

    invoke-virtual {v0}, Lcom/android/server/wm/DisplayContent;->getDisplayPolicy()Lcom/android/server/wm/DisplayPolicy;

    move-result-object v0

    invoke-virtual {v0}, Lcom/android/server/wm/DisplayPolicy;->getNotificationShade()Lcom/android/server/wm/WindowState;

    move-result-object v0

    if-eqz v0, :oui

    invoke-virtual {v0}, Lcom/android/server/wm/WindowState;->isDrawn()Z

    move-result v0

    if-eqz v0, :oui

    iget-object v0, p0, @W@->mAtmService:Lcom/android/server/wm/ActivityTaskManagerService;

    iget-object v0, v0, Lcom/android/server/wm/ActivityTaskManagerService;->mKeyguardController:Lcom/android/server/wm/KeyguardController;

    invoke-virtual {v0}, Lcom/android/server/wm/KeyguardController;->isKeyguardLocked()Z

    move-result v0

    if-nez v0, :non

    :oui
    invoke-static {}, Landroid/os/SystemClock;->uptimeMillis()J

    move-result-wide v0

    const-wide/32 v2, 0x927c0

    cmp-long v4, v0, v2

    if-gtz v4, :non

    const/4 v5, 0x1

    :non
    return v5
.end method

.method public halkFin()V
    .locals 8

    invoke-static {}, Landroid/os/SystemClock;->uptimeMillis()J

    move-result-wide v0

    iget-wide v2, p0, @W@->mHalkDebut:J

    const-wide/16 v4, 0x0

    cmp-long v6, v2, v4

    if-ltz v6, :fini

    if-nez v6, :suite

    iput-wide v0, p0, @W@->mHalkDebut:J

    move-wide v2, v0

    :suite
    sub-long v2, v0, v2

    const-wide/32 v4, 0x1d4c0

    cmp-long v6, v2, v4

    if-gtz v6, :pret

    invoke-virtual {p0}, @W@->getDefaultDisplayContentLocked()Lcom/android/server/wm/DisplayContent;

    move-result-object v6

    if-eqz v6, :attend

    invoke-virtual {v6}, Lcom/android/server/wm/DisplayContent;->getDisplayPolicy()Lcom/android/server/wm/DisplayPolicy;

    move-result-object v6

    invoke-virtual {v6}, Lcom/android/server/wm/DisplayPolicy;->getStatusBar()Lcom/android/server/wm/WindowState;

    move-result-object v6

    if-eqz v6, :attend

    iget-object v6, p0, @W@->mPolicy:Lcom/android/server/policy/WindowManagerPolicy;

    invoke-interface {v6}, Lcom/android/server/policy/WindowManagerPolicy;->isKeyguardShowingAndNotOccluded()Z

    move-result v6

    if-eqz v6, :pret

    iget-wide v2, p0, @W@->mHalkVu:J

    const-wide/16 v4, 0x0

    cmp-long v6, v2, v4

    if-nez v6, :vu

    iput-wide v0, p0, @W@->mHalkVu:J

    goto :attend

    :vu
    sub-long v2, v0, v2

    const-wide/16 v4, 0x1f40

    cmp-long v6, v2, v4

    if-gtz v6, :pret

    :attend
    iget-object v6, p0, @W@->mH:Lcom/android/server/wm/WindowManagerService$H;

    const/16 v7, 0x17

    const-wide/16 v4, 0x3e8

    invoke-virtual {v6, v7, v4, v5}, Lcom/android/server/wm/WindowManagerService$H;->sendEmptyMessageDelayed(IJ)Z

    return-void

    :pret
    const-wide/16 v2, -0x1

    iput-wide v2, p0, @W@->mHalkDebut:J

    :try_a
    iget-object v6, p0, @W@->mActivityManager:Landroid/app/IActivityManager;

    invoke-interface {v6}, Landroid/app/IActivityManager;->bootAnimationComplete()V
    :try_b
    .catch Landroid/os/RemoteException; {:try_a .. :try_b} :erreur

    :fini
    return-void

    :erreur
    move-exception v6

    return-void
.end method
""".replace('@W@', W); open(f, 'w').write(t); faits.add(f[len(D) + 1:].split('/')[0]); print('corrige :', w, 'protection au demarrage', file=sys.stderr)
    # hauteur de la barre d'etat d'Android (cachee par HALK) : Android la lisait parfois avant l'habillage de HALK et decalait les fenetres de 24 points. Relue a l'arrivee de cette barre
    Q = 'Lcom/android/server/wm/DisplayPolicy;'
    corrige('com/android/server/wm/DisplayPolicy', '.method addWindowLw(', lambda m: un(m, '    .locals 7\n', '    .locals 7\n\n    iget v0, p2, Landroid/view/WindowManager$LayoutParams;->type:I\n\n    const/16 v1, 0x7d0\n\n    if-ne v0, v1, :halk\n\n    invoke-direct {p0}, ' + Q + '->updateCurrentUserResources()V\n\n    invoke-virtual {p0}, ' + Q + '->onConfigurationChanged()V\n\n    :halk\n'), lambda m: ':halk' in m)
    # une page deja fermee recevait encore des messages (fin de l'ecran d'attente, changement de taille) et son application s'arretait : le Navigateur, dont la page d'accueil ne vit qu'un instant
    A = 'Lcom/android/server/wm/ActivityRecord'; I = 'Landroid/os/IBinder;'
    corrige('com/android/server/wm/ClientLifecycleManager', '.method scheduleTransaction(Landroid/app/IApplicationThread;' + I + 'Landroid/app/servertransaction/ClientTransactionItem;)V', lambda m: un(un(m, '    .locals 0\n', '    .locals 3\n'), '    invoke-static {p1, p2, p3}', '    if-eqz p2, :halk\n\n    invoke-static {p2}, ' + A + ';->forTokenLocked(' + I + ')' + A + ';\n\n    move-result-object v0\n\n    if-eqz v0, :halk\n\n    sget-object v1, ' + A + '$State;->DESTROYING:' + A + '$State;\n\n    sget-object v2, ' + A + '$State;->DESTROYED:' + A + '$State;\n\n    invoke-virtual {v0, v1, v2}, ' + A + ';->isState(' + A + '$State;' + A + '$State;)Z\n\n    move-result v0\n\n    if-eqz v0, :halk\n\n    return-void\n\n    :halk\n    invoke-static {p1, p2, p3}'), lambda m: ':halk' in m)
    # Fichiers (Amaze) se recreait entierement a chaque changement de taille. Il change maintenant de taille sans se recreer, donc sans attente ni selection perdue. De meme pour la taille du texte : deux recreations de suite l'arretaient ; le nouveau texte vient a sa prochaine ouverture
    corrige('com/android/server/wm/ActivityTaskSupervisor', '.method resolveActivity(Landroid/content/Intent;Landroid/content/pm/ResolveInfo;I', lambda m: un(m, '    :cond_3\n    return-object p2\n', '    :cond_3\n    invoke-static {p2}, Lcom/android/server/wm/HalkFenetres;->souple(Landroid/content/pm/ActivityInfo;)V\n\n    return-object p2\n'), lambda m: 'souple' in m)
    # touches de son : Android attendait 150 ms une seconde touche avant d'agir. Elles agissent tout de suite ; les combinaisons avec le bouton d'alimentation marchent toujours
    corrige('com/android/server/policy/KeyCombinationManager', '.method getKeyInterceptTimeout(I)J', lambda m: un(m, '    .locals 5\n', '    .locals 5\n\n    const/16 v0, 0x18\n\n    if-eq p1, v0, :halk\n\n    const/16 v0, 0x19\n\n    if-ne p1, v0, :suite\n\n    :halk\n    const-wide/16 v0, 0x0\n\n    return-wide v0\n\n    :suite\n'), lambda m: ':halk' in m)
    # fenetres : l'ecran accepte des fenetres libres ; sur un petit ecran une application s'ouvre agrandie la premiere fois, puis Android retient son etat ; une fenetre jamais reduite recoit une taille
    T = 'Lcom/android/server/wm/'; w = 'com/android/server/wm/'; H = T + 'HalkFenetres;'; fait = lambda m: 'Lcom/android/server/wm/HalkFenetres;' in m
    corrige(w + 'DisplayWindowSettings', '.method private getWindowingModeLocked(', lambda m: un(m, '    iget-boolean p1, p1, ' + T + 'WindowManagerService;->mIsPc:Z\n', '    const/4 p1, 0x1\n'), lambda m: 'mIsPc' not in m)
    # Android refuse les fenetres aux appareils a peu de memoire. Seule cette interdiction est levee : image dans l'image, ecran partage et ecrans multiples restent coupes, les economies de memoire aussi
    v = '    iget-object v1, v0, ' + T + 'ActivityTaskManagerService;->mGlobalLock:' + T + 'WindowManagerGlobalLock;\n'
    corrige(w + 'ActivityTaskManagerService', '.method public retrieveSettings(', lambda m: un(m, v, '    const/4 v2, 0x1\n\n    const/4 v5, 0x1\n\n    const/4 v8, 0x0\n\n' + v), lambda m: 'const/4 v5, 0x1' in m)
    P = T + 'LaunchParamsController$LaunchParams;'
    corrige(w + 'TaskLaunchParamsModifier', '.method private calculate(', lambda m: un(m, '    :goto_b\n', f'    :goto_b\n    move-object/from16 v0, p3\n\n    invoke-static {{v4, v13, v14, v0, v15}}, {H}->mode(I{P}{P}{T}DisplayContent;{T}ActivityRecord;)I\n\n    move-result v4\n\n'), fait)
    A = 'Landroid/content/pm/ActivityInfo'
    corrige(w + 'TaskLaunchParamsModifier', '.method private getDefaultFreeformSize(', lambda m: un(m, '    .locals 7\n', f'    .locals 7\n\n    invoke-static/range {{p1 .. p5}}, {H}->defaut({A};{T}TaskDisplayArea;{A}$WindowLayout;ILandroid/graphics/Rect;)Z\n\n    move-result v0\n\n    if-eqz v0, :halk\n\n    return-void\n\n    :halk\n'), fait)
    c = '    iget-object v0, p0, ' + T + 'Task;->mLastNonFullscreenBounds:Landroid/graphics/Rect;\n\n    if-eqz v0, :cond_1\n'
    corrige(w + 'Task', '.method private onConfigurationChangedInner(', lambda m: un(m, c, f'    invoke-static {{p0}}, {H}->taille({T}Task;)V\n\n' + c), fait)
    # Android decalait chaque fenetre de la largeur de son ombre, puis la coupait a sa taille sans ombre : le bord droit et le bas des applications manquaient. Plus de decalage ici, plus de coupe dans SystemUI
    corrige(w + 'Task', '.method getTaskOutset()I', lambda m: un(m, '    .locals 4\n', '    .locals 4\n\n    const/4 v0, 0x0\n\n    return v0\n    # halk\n'), lambda m: 'return v0\n' in m[:120])
    # applications en forme de telephone (calculatrice) : plus toute la hauteur de l'ecran
    corrige(w + 'TaskLaunchParamsModifier', '.method private getDefaultFreeformSize(', lambda m: un(m, '    :goto_6\n', '    :goto_6\n    mul-int/lit8 p2, p2, 0x54\n\n    div-int/lit8 p2, p2, 0x64\n\n'), lambda m: 'mul-int/lit8 p2, p2, 0x54' in m)
    # une nouvelle fenetre decalee pour ne pas couvrir les autres ne doit pas passer sous la barre des taches
    b = '->adjustBoundsToAvoidConflict(Landroid/graphics/Rect;Ljava/util/List;Landroid/graphics/Rect;)V\n'
    def borne(m): m = un(m, '    .locals 3\n', '    .locals 4\n\n    move-object v3, p1\n'); return un(m, '\n    return-void\n', '\n    invoke-direct {p0, v3, p2}, ' + T + 'TaskLaunchParamsModifier;->adjustBoundsToFitInDisplayArea(' + T + 'TaskDisplayArea;Landroid/graphics/Rect;)V\n\n    return-void\n')
    # seules les fenetres visibles comptent : une fenetre reduite ne deplace plus la place retenue d'une autre
    corrige(w + 'TaskLaunchParamsModifier', '.method static synthetic lambda$adjustBoundsToAvoidConflictInDisplayArea$1(', lambda m: un(m, '    .locals 2\n', '    .locals 2\n\n    const/4 v0, 0x0\n\n    invoke-virtual {p1, v0}, ' + T + 'Task;->shouldBeVisible(' + T + 'ActivityRecord;)Z\n\n    move-result v0\n\n    if-nez v0, :halk\n\n    return-void\n\n    :halk\n'), lambda m: ':halk' in m)
    corrige(w + 'TaskLaunchParamsModifier', '.method private adjustBoundsToAvoidConflictInDisplayArea(', borne, lambda m: 'adjustBoundsToFit' in m)
    # fenetres a la souris, code de composants/serveur : deplacer depuis le plein ecran, ranger contre un bord avec un apercu, cotes et coins plus justes, taille minimale utile
    V = T + 'HalkServeur;'; serveur = lambda m: V in m; P2 = T + 'TaskPositioner;'
    f = glob.glob(f'{D}/smali*/{w}TaskPositioner.smali')[0]; t = open(f).read()
    for c in ('mCtrlType:I', 'mDisplayContent:' + T + 'DisplayContent;', 'mMinVisibleHeight:I', 'mMinVisibleWidth:I', 'mStartDragX:F', 'mStartDragY:F'): t = un(t, '.field private ' + c, '.field ' + c)
    for c in ('mWindowDragBounds', 'mWindowOriginalBounds'): t = un(t, '.field private final ' + c, '.field final ' + c)
    open(f, 'w').write(t)
    def saisie(m): k = m.index('    move-result-object p1\n') + len('    move-result-object p1\n'); return m[:k] + '\n    invoke-static {p1, p2, p3}, ' + V + '->saisit(' + T + 'WindowState;FF)V\n' + m[k:]
    corrige(w + 'TaskPositioningController', '.method startMovingTask(', saisie, serveur)
    corrige(w + 'TaskPositioner', '.method startDrag(ZZFF)V', lambda m: un(m, '    if-eqz p1, :cond_5\n', '    if-eqz p1, :cond_5\n\n    invoke-static {p0, v0}, ' + V + '->commence(' + P2 + 'Landroid/graphics/Rect;)V\n\n    goto :cond_3\n'), serveur)
    corrige(w + 'TaskPositioner', '.method notifyMoveLocked(FF)Z', lambda m: un(m, '    if-eqz v0, :cond_0\n', '    if-eqz v0, :cond_0\n' + ''.join(f'\n    invoke-static {{p0, p{i}}}, {V}->borne{c}({P2}F)F\n\n    move-result p{i}\n' for i, c in ((1, 'X'), (2, 'Y')))), serveur)
    corrige(w + 'TaskPositioner', '.method private updateWindowDragBounds(', lambda m: un(m, '    .locals 4\n', '    .locals 4\n\n    invoke-static {p0, p1, p2, p3}, ' + V + '->bouge(' + P2 + 'IILandroid/graphics/Rect;)V\n\n    return-void\n'), serveur)
    fin = '    invoke-static {v4}, ' + P2 + '->access$400(' + P2 + ')V\n'
    corrige(w + 'TaskPositioner$WindowPositionerEventReceiver', '.method public onInputEvent(', lambda m: un(m, fin, fin + '\n    invoke-static {v4}, ' + V + '->pose(' + P2 + ')V\n'), serveur)
    for c, d in (('DisplayContent', '.method findTaskForResizePoint('), ('DisplayContent', '.method updateTouchExcludeRegion('), ('WindowState', '.method private adjustRegionInFreefromWindowMode(')): corrige(w + c, d, lambda m: un(m, 'const/16 v1, 0x1e\n', 'const/16 v1, 0xa\n'), lambda m: 'const/16 v1, 0xa\n' in m)
    o = '    invoke-virtual {v1, v0, p1}, Landroid/graphics/Rect;->contains(II)Z\n\n    move-result v1\n\n    if-nez v1, :cond_8\n'
    corrige(w + 'TaskTapPointerEventListener', '.method public onPointerEvent(', lambda m: un(m, o, o + '\n    iget-object v1, p0, ' + T + 'TaskTapPointerEventListener;->mTmpRect:Landroid/graphics/Rect;\n\n    iget-object v3, p0, ' + T + 'TaskTapPointerEventListener;->mDisplayContent:' + T + 'DisplayContent;\n\n    invoke-static {v1, v0, p1, v3}, ' + V + '->fleche(Landroid/graphics/Rect;II' + T + 'DisplayContent;)I\n\n    move-result v3\n\n    goto :goto_2\n'), serveur)
    # ordinateur : clavier et souris seulement
    import re
    def tete(code, n=2):
        def f(m): k = re.search(r'    \.locals (\d+)\n', m); return m[:k.start()] + f'    .locals {max(n, int(k[1]))}\n\n{code}\n    # halk\n' + m[k.end():]
        return f
    marque = lambda m: '# halk\n' in m; W = 'Lcom/android/server/policy/PhoneWindowManager;'; W0 = 'com/android/server/policy/PhoneWindowManager'
    dit = lambda a: f'    iget-object v0, p0, {W}->mContext:Landroid/content/Context;\n\n    const-string v1, "{a}"\n\n    invoke-static {{v0, v1}}, {V}->annonce(Landroid/content/Context;Ljava/lang/String;)Z\n\n    move-result v0\n\n    if-eqz v0, :halk\n\n    return-void\n\n    :halk\n'
    corrige(W0, '.method private showRecentApps(Z)V', tete(dit('org.halk.ALTTAB')), marque); corrige(W0, '.method private toggleRecentApps()V', tete(dit('org.halk.ALTTAB')), marque); corrige(W0, '.method private hideRecentApps(ZZ)V', tete('    if-eqz p1, :halk\n\n' + dit('org.halk.ALTFIN')), marque); corrige(W0, '.method private preloadRecentApps()V', tete('    return-void\n'), marque)
    # l'ecran ne tourne jamais, quoi que demande une application ou un capteur
    corrige(w + 'DisplayRotation', '.method rotationForOrientation(II)I', tete('    const/4 v0, 0x0\n\n    return v0\n'), marque); corrige(w + 'DisplayRotation', '.method private needSensorRunning()Z', tete('    const/4 v0, 0x0\n\n    return v0\n'), marque)
    # glisser depuis un bord n'ouvre plus les barres d'Android
    corrige(w + 'SystemGesturesPointerEventListener', '.method private detectSwipe(Landroid/view/MotionEvent;)I', tete('    const/4 v0, 0x0\n\n    return v0\n'), marque)
    # la disposition du clavier se choisit dans les Parametres de HALK : plus de notification d'Android a ce sujet
    corrige('com/android/server/input/InputManagerService', '.method private showMissingKeyboardLayoutNotification(', tete('    return-void\n'), marque)
    f = glob.glob(f'{D}/smali*/{w}TaskLaunchParamsModifier.smali')[0].replace('TaskLaunchParamsModifier', 'HalkFenetres')
    if any('smali' in x for x in faits): open(f, 'w').write(FENETRES)
elif nom == 'SystemUI.apk':
    # touches de son et bouton d'alimentation : HALK montre ses propres panneaux. Android garde les siens sur l'ecran verrouille, avant que HALK soit pret et quand l'accueil de secours a pris la main
    V = 'Lcom/android/systemui/volume/VolumeDialogImpl;'; G = 'Lcom/android/systemui/globalactions/GlobalActionsImpl;'; M = 'Lcom/android/systemui/plugins/GlobalActions$GlobalActionsManager;'
    pont = lambda c, a: f'\n    iget-object v0, p0, {c}->mContext:Landroid/content/Context;\n\n    const-string v1, "{a}"\n\n    invoke-static {{v0, v1}}, Lorg/halk/Pont;->montre(Landroid/content/Context;Ljava/lang/String;)Z\n\n    move-result v0\n\n    if-eqz v0, :halk\n'
    corrige('com/android/systemui/volume/VolumeDialogImpl', '.method private showH(I)V', lambda m: un(m, '    .locals 4\n', '    .locals 4\n' + pont(V, 'org.halk.VOLUME') + '\n    # sans cela, Android croit le volume cache et chaque pression ne fait que le montrer\n    iget-object v0, p0, ' + V + '->mController:Lcom/android/systemui/plugins/VolumeDialogController;\n\n    const/4 v1, 0x1\n\n    invoke-interface {v0, v1}, Lcom/android/systemui/plugins/VolumeDialogController;->notifyVisible(Z)V\n\n    return-void\n\n    :halk\n'), lambda m: 'Lorg/halk/Pont;' in m)
    corrige('com/android/systemui/globalactions/GlobalActionsImpl', '.method public showGlobalActions(' + M + ')V', lambda m: un(m, '    .locals 2\n', '    .locals 2\n\n    iget-boolean v0, p0, ' + G + '->mDisabled:Z\n\n    if-nez v0, :halk\n' + pont(G, 'org.halk.EXTINCTION') + '\n    invoke-interface {p1}, ' + M + '->onGlobalActionsShown()V\n\n    invoke-interface {p1}, ' + M + '->onGlobalActionsHidden()V\n\n    return-void\n\n    :halk\n'), lambda m: 'Lorg/halk/Pont;' in m)
    # Super+/ : la liste des raccourcis est dans les Parametres de HALK
    for g in ('toggle', 'show'): corrige('com/android/systemui/statusbar/KeyboardShortcuts', f'.method public static {g}(Landroid/content/Context;I)V', lambda m: m[:m.index('.locals')] + '.locals ' + str(max(2, int(m[m.index('.locals') + 8:m.index('\n', m.index('.locals'))]))) + '\n\n    const-string v0, "org.halk.RACCOURCIS"\n\n    invoke-static {p0, v0}, Lorg/halk/Pont;->montre(Landroid/content/Context;Ljava/lang/String;)Z\n\n    move-result v0\n\n    if-eqz v0, :halk\n\n    return-void\n\n    :halk\n' + m[m.index('\n', m.index('.locals')) + 1:], lambda m: 'Lorg/halk/Pont;' in m)
    # fenetres : ne plus les couper a leur taille, l'ombre et les bords ont besoin de la place
    import re; k = 0
    for f in glob.glob(f'{D}/smali*/com/android/wm/shell/freeform/*.smali'):
        s = open(f).read(); c = re.compile(r'( *)(invoke-virtual \{[vp]\d+, [vp]\d+, ([vp]\d+), ([vp]\d+)\}, Landroid/view/SurfaceControl\$Transaction;->setWindowCrop\(Landroid/view/SurfaceControl;II\))')
        for m in c.finditer(s): print('decoupe :', f[len(D):], s[max(0, m.start() - 900):m.end() + 400], file=sys.stderr); k += 1
        n = c.sub(lambda m: f'{m[1]}const/4 {m[3]}, 0x0\n\n{m[1]}const/4 {m[4]}, 0x0\n\n{m[1]}{m[2]}' if f'const/4 {m[4]}, 0x0\n\n{m[1]}{m[2]}' not in s else m[0], s)
        if n != s: open(f, 'w').write(n); faits.add(f[len(D) + 1:].split('/')[0])
    assert k, 'decoupe des fenetres introuvable'
    f = glob.glob(f'{D}/smali*/com/android/systemui/volume/VolumeDialogImpl.smali')[0].split('/com/')[0] + '/org/halk/Pont.smali'
    if faits: import os; os.makedirs(os.path.dirname(f), exist_ok=True); open(f, 'w').write(PONT)
elif nom == 'DocumentsUI.apk':
    # chemin du dossier, en haut : des clics rapides pendant son animation arretaient l'application. Il change maintenant sans animation
    a = '    invoke-virtual {p0, p1}, Landroidx/recyclerview/widget/RecyclerView;->setLayoutManager(Landroidx/recyclerview/widget/RecyclerView$LayoutManager;)V\n'
    corrige('com/android/documentsui/HorizontalBreadcrumb', '.method public setup(', lambda m: un(m, a, a + '\n    const/4 p1, 0x0\n\n    invoke-virtual {p0, p1}, Landroidx/recyclerview/widget/RecyclerView;->setItemAnimator(Landroidx/recyclerview/widget/RecyclerView$ItemAnimator;)V\n'), lambda m: 'setItemAnimator' in m)
    # selection a la souris commencee dans un dossier vide
    b = '    iget-object v0, p0, Landroidx/recyclerview/selection/GridModel;->mRelPointer:Landroidx/recyclerview/selection/GridModel$RelativePoint;\n'
    corrige('androidx/recyclerview/selection/GridModel', '.method private updateModel()V', lambda m: un(m, b, '    iget-object v0, p0, Landroidx/recyclerview/selection/GridModel;->mRelOrigin:Landroidx/recyclerview/selection/GridModel$RelativePoint;\n\n    if-eqz v0, :halk_fin\n\n    invoke-direct {p0}, Landroidx/recyclerview/selection/GridModel;->isEmpty()Z\n\n    move-result v0\n\n    if-eqz v0, :halk\n\n    :halk_fin\n    return-void\n\n    :halk\n' + b), lambda m: 'isEmpty' in m)
    # clic droit dans le vide de la colonne de gauche
    a = '    iget-object p2, p0, Lcom/android/documentsui/sidebar/RootsFragment;->mAdapter:Lcom/android/documentsui/sidebar/RootsAdapter;\n'
    corrige('com/android/documentsui/sidebar/RootsFragment', '.method private onRightClick(', lambda m: un(m, a, '    if-gez p1, :halk\n\n    const/4 p0, 0x0\n\n    return p0\n\n    :halk\n' + a), lambda m: 'if-gez p1' in m)
    # clic droit dans un dossier pas encore ouvert
    d = '    move-result-object p0\n\n    invoke-virtual {p0}, Lcom/android/documentsui/base/DocumentInfo;->isCreateSupported()Z\n'
    corrige('com/android/documentsui/MenuManager$DirectoryDetails', '.method public canCreateDoc()Z', lambda m: un(m, d, d.replace('    invoke', '    if-nez p0, :halk\n\n    const/4 p0, 0x0\n\n    return p0\n\n    :halk\n    invoke')), lambda m: 'if-nez p0' in m)
elif nom == 'DeskClock.apk':
    # choix de sonnerie quitte avant la fin du chargement de la liste : elle est encore vide
    a = '    invoke-virtual {p0}, Lcom/android/deskclock/ItemAdapter;->getItems()Ljava/util/List;\n\n    move-result-object p0\n'
    corrige('com/android/deskclock/ringtone/RingtonePickerActivity', '.method private getRingtoneHolder(', lambda m: un(m, a, a + '\n    if-nez p0, :halk\n\n    const/4 p0, 0x0\n\n    return-object p0\n\n    :halk\n'), lambda m: ':halk' in m)
elif nom == 'Jellyfish.apk':
    # page qui se recharge pendant un clic : le navigateur designait un element deja retire et s'arretait
    e = '    :cond_0\n    add-int/lit8 p1, p1, -0x1\n'
    corrige('androidx/swiperefreshlayout/widget/SwipeRefreshLayout', '.method public final getChildDrawingOrder(II)I', lambda m: un(m, e, '    :cond_0\n    if-lt v0, p1, :halk\n\n    return p2\n\n    :halk\n    add-int/lit8 p1, p1, -0x1\n'), lambda m: 'if-lt v0, p1' in m)
elif nom == 'Settings.apk':
    # page Batterie : l'historique est garde par une application de Google absente de HALK. Android s'arretait en la cherchant
    corrige('com/google/android/settings/fuelgauge/DatabaseUtils', '.method static isContentProviderEnabled(', lambda m: un(m, '    .locals 3\n', '    .locals 3\n\n    const/4 v0, 0x0\n\n    return v0\n\n    # halk\n'), lambda m: '# halk' in m or 'return v0\n' in m[:200])
    # pages Batterie et Urgence : elles demandent des applications absentes de HALK
    a = '    invoke-virtual {v1, v0, v2, p0}, Landroid/content/ContentResolver;->registerContentObserver(Landroid/net/Uri;ZLandroid/database/ContentObserver;)V\n'
    corrige('com/android/settings/fuelgauge/PowerUsageAdvanced', '.method public onResume()V', lambda m: un(m, a, '    :halk_a\n' + a + '    :halk_b\n    .catch Ljava/lang/SecurityException; {:halk_a .. :halk_b} :halk_c\n\n    goto :cond_0\n\n    :halk_c\n    move-exception v0\n'), lambda m: 'SecurityException' in m)
    # page d'une application : sa ligne Batterie demande une application de Google absente
    c = '    invoke-interface {v2, p0}, Lcom/android/settings/fuelgauge/PowerUsageFeatureProvider;->getBatteryHistory(Landroid/content/Context;)Ljava/util/Map;\n\n    move-result-object v2\n'
    corrige('com/android/settings/fuelgauge/BatteryChartPreferenceController', '.method public static getBatteryLast24HrUsageData(', lambda m: un(m, c, '    :halk_a\n' + c + '    :halk_b\n    .catch Ljava/lang/RuntimeException; {:halk_a .. :halk_b} :halk_c\n\n    :halk_d\n') + '\n    :halk_c\n    move-exception v2\n\n    const/4 v2, 0x0\n\n    goto :halk_d\n', lambda m: '.catch Ljava/lang/RuntimeException;' in m)
    def urgence(m):
        k = m.index('Landroid/content/ContentResolver;->call('); i = m.rindex('\n', 0, k) + 1; r = m.index('\n', m.index('    move-result-object p0', k)) + 1
        return m[:i] + '    :halk_a\n' + m[i:r] + '    :halk_b\n    .catch Ljava/lang/IllegalArgumentException; {:halk_a .. :halk_b} :halk_c\n' + m[r:] + '\n    :halk_c\n    move-exception v0\n\n    const/4 v0, 0x0\n\n    return v0\n'
    for t in ('Gesture', 'GestureSound'): corrige('com/android/settingslib/emergencynumber/EmergencyNumberUtils', f'.method public getEmergency{t}Enabled()Z', urgence, lambda m: 'IllegalArgumentException' in m)
    def numero(m):
        k = m.index('Landroid/content/ContentResolver;->call('); i = m.rindex('\n', 0, k) + 1; r = m.index('\n', m.index('    move-result-object p0', k)) + 1
        return m[:i] + '    :halk_a\n' + m[i:r] + '    :halk_b\n    .catch Ljava/lang/IllegalArgumentException; {:halk_a .. :halk_b} :halk_c\n' + m[r:] + '\n    :halk_c\n    move-exception v0\n\n    const/4 v0, 0x0\n\n    return-object v0\n'
    corrige('com/android/settingslib/emergencynumber/EmergencyNumberUtils', '.method private getEmergencyNumberOverride()', numero, lambda m: 'IllegalArgumentException' in m)
    def reglage(m):
        k = m.index('Landroid/content/ContentResolver;->call('); i = m.rindex('\n', 0, k) + 1; r = m.index('\n', k) + 1
        return m[:i] + '    :halk_a\n' + m[i:r] + '    :halk_b\n    .catch Ljava/lang/IllegalArgumentException; {:halk_a .. :halk_b} :halk_c\n' + m[r:] + '\n    :halk_c\n    move-exception v0\n\n    return-void\n'
    for t in ('EmergencyGestureEnabled(Z)V', 'EmergencyNumberOverride(', 'EmergencySoundEnabled(Z)V'): corrige('com/android/settingslib/emergencynumber/EmergencyNumberUtils', '.method public set' + t, reglage, lambda m: 'IllegalArgumentException' in m)
    # page du geste d'urgence : elle surveillait une application absente ; rien a surveiller, la demande est retiree
    corrige('com/android/settings/emergency/EmergencyGestureNumberOverridePreferenceController', '.method public onStart()V', lambda m: ''.join(l for l in m.splitlines(True) if 'ContentResolver;->registerContentObserver(' not in l), lambda m: 'registerContentObserver' not in m)
elif nom == 'Gallery2.apk':
    # dans une fenetre, sa surface change de taille avant la premiere image ; Android attendait alors pour toujours un signal perdu (defaut de GLSurfaceView) et la Galerie restait noire
    f = glob.glob(f'{D}/smali*/com/android/gallery3d/ui/GLRootView.smali')[0]; s = open(f).read(); assert '.super Landroid/opengl/GLSurfaceView;' in s
    if 'surfaceRedrawNeededAsync' not in s:
        open(f, 'w').write(s + '\n.method public surfaceRedrawNeededAsync(Landroid/view/SurfaceHolder;Ljava/lang/Runnable;)V\n    .locals 0\n\n    invoke-virtual {p0}, Lcom/android/gallery3d/ui/GLRootView;->requestRender()V\n\n    invoke-interface {p2}, Ljava/lang/Runnable;->run()V\n\n    return-void\n.end method\n'); faits.add(f[len(D) + 1:].split('/')[0])
    # coins du bas arrondis en fenetre : image avec transparence, coins effaces apres chaque dessin (org.halk.fenetres.Coins)
    G = 'com/android/gallery3d/ui/GLRootView'; halk = lambda m: 'Lorg/halk/fenetres/Coins;' in m
    def naissance(m):
        m = un(m, '    const/16 v3, 0x8\n\n    const/4 v4, 0x0\n', '    const/16 v3, 0x8\n\n    const/16 v4, 0x8\n')
        return un(m, '\n    return-void\n', '\n    invoke-static {p0}, Lorg/halk/fenetres/Coins;->format(Landroid/opengl/GLSurfaceView;)V\n\n    return-void\n')
    corrige(G, '.method public constructor <init>(Landroid/content/Context;Landroid/util/AttributeSet;)V', naissance, halk)
    corrige(G, '.method public onDrawFrame(', lambda m: un(m, 'GL10;)V\n    :try_end_0\n', 'GL10;)V\n\n    invoke-static {p0}, Lorg/halk/fenetres/Coins;->coupe(Landroid/opengl/GLSurfaceView;)V\n    :try_end_0\n'), halk)
    # photo regardee : plein ecran entier, barre des taches comprise ; un clic la fait revenir
    corrige('com/android/gallery3d/ui/GLRootView', '.method public setLightsOutMode(Z)V', lambda m: un(m, '    const/16 v0, 0x105\n', '    const/16 v0, 0xb07\n'), lambda m: '0xb07' in m)
    # la barre d'outils des photos (partager, supprimer...) n'apparaissait jamais sur un ordinateur sans ecran tactile
    def outils(m): i = m.index('    iget-object p0, p0, Lcom/android/gallery3d/app/ActivityState;->mActivity:'); return m[:i] + '    const/4 p0, 0x1\n\n    return p0\n    # halk\n'
    corrige('com/android/gallery3d/app/PhotoPage', '.method private canShowBars()Z', outils, lambda m: 'touchscreen' not in m)
else: sys.exit('inconnu : ' + nom)
if faits: print('\n'.join(sorted(faits)))

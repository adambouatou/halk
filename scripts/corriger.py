#!/usr/bin/env python3
"""Corrections du code d'Android : chaque correction remplace un passage precis, trouve une seule fois ; sinon la fabrication s'arrete.
usage : corriger.py <nom> <dossier apktool>        affiche les dossiers smali modifies (rien si deja corrige)"""
import glob, sys
nom, D = sys.argv[1:]
faits = set()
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
elif nom == 'DocumentsUI.apk':
    # selection a la souris commencee dans un dossier vide
    b = '    iget-object v0, p0, Landroidx/recyclerview/selection/GridModel;->mRelPointer:Landroidx/recyclerview/selection/GridModel$RelativePoint;\n'
    corrige('androidx/recyclerview/selection/GridModel', '.method private updateModel()V', lambda m: un(m, b, '    iget-object v0, p0, Landroidx/recyclerview/selection/GridModel;->mRelOrigin:Landroidx/recyclerview/selection/GridModel$RelativePoint;\n\n    if-eqz v0, :halk_fin\n\n    invoke-direct {p0}, Landroidx/recyclerview/selection/GridModel;->isEmpty()Z\n\n    move-result v0\n\n    if-eqz v0, :halk\n\n    :halk_fin\n    return-void\n\n    :halk\n' + b), lambda m: 'isEmpty' in m)
    # clic droit dans le vide de la colonne de gauche
    a = '    iget-object p2, p0, Lcom/android/documentsui/sidebar/RootsFragment;->mAdapter:Lcom/android/documentsui/sidebar/RootsAdapter;\n'
    corrige('com/android/documentsui/sidebar/RootsFragment', '.method private onRightClick(', lambda m: un(m, a, '    if-gez p1, :halk\n\n    const/4 p0, 0x0\n\n    return p0\n\n    :halk\n' + a), lambda m: 'if-gez p1' in m)
    # clic droit dans un dossier pas encore ouvert
    d = '    move-result-object p0\n\n    invoke-virtual {p0}, Lcom/android/documentsui/base/DocumentInfo;->isCreateSupported()Z\n'
    corrige('com/android/documentsui/MenuManager$DirectoryDetails', '.method public canCreateDoc()Z', lambda m: un(m, d, d.replace('    invoke', '    if-nez p0, :halk\n\n    const/4 p0, 0x0\n\n    return p0\n\n    :halk\n    invoke')), lambda m: 'if-nez p0' in m)
elif nom == 'Jellyfish.apk':
    # page qui se recharge pendant un clic : le navigateur designait un element deja retire et s'arretait
    e = '    :cond_0\n    add-int/lit8 p1, p1, -0x1\n'
    corrige('androidx/swiperefreshlayout/widget/SwipeRefreshLayout', '.method public final getChildDrawingOrder(II)I', lambda m: un(m, e, '    :cond_0\n    if-lt v0, p1, :halk\n\n    return p2\n\n    :halk\n    add-int/lit8 p1, p1, -0x1\n'), lambda m: 'if-lt v0, p1' in m)
elif nom == 'Settings.apk':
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
    # photo regardee : plein ecran entier, barre des taches comprise ; un clic la fait revenir
    corrige('com/android/gallery3d/ui/GLRootView', '.method public setLightsOutMode(Z)V', lambda m: un(m, '    const/16 v0, 0x105\n', '    const/16 v0, 0xb07\n'), lambda m: '0xb07' in m)
    # la barre d'outils des photos (partager, supprimer...) n'apparaissait jamais sur un ordinateur sans ecran tactile
    def outils(m): i = m.index('    iget-object p0, p0, Lcom/android/gallery3d/app/ActivityState;->mActivity:'); return m[:i] + '    const/4 p0, 0x1\n\n    return p0\n    # halk\n'
    corrige('com/android/gallery3d/app/PhotoPage', '.method private canShowBars()Z', outils, lambda m: 'touchscreen' not in m)
else: sys.exit('inconnu : ' + nom)
if faits: print('\n'.join(sorted(faits)))

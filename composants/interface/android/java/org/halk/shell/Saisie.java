package org.halk.shell;
import android.inputmethodservice.InputMethodService; import android.view.View;
/** Saisie au clavier de l'ordinateur. Android veut une methode de saisie pour que toutes les applications acceptent du texte ; celle-ci n'affiche jamais de clavier a l'ecran, ne lit et ne garde aucune frappe. */
public final class Saisie extends InputMethodService {
    @Override public boolean onEvaluateInputViewShown() { return false; } @Override public boolean onEvaluateFullscreenMode() { return false; } @Override public boolean onShowInputRequested(int f, boolean c) { return false; } @Override public View onCreateInputView() { return null; } @Override public View onCreateCandidatesView() { return null; }
}

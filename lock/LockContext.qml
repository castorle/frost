import QtQuick
import Quickshell
import Quickshell.Services.Pam

// État partagé entre les écrans verrouillés : saisie, authentification PAM, erreurs.
// Le mot de passe n'est jamais journalisé ni conservé après la tentative.
QtObject {
    id: root

    property string currentText: ""
    property bool busy: pam.active
    property string error: ""
    // Incrémenté à chaque échec : déclenche la secousse du champ
    property int failures: 0

    signal unlocked

    function tryUnlock(): void {
        if (currentText === "" || pam.active)
            return;
        error = "";
        pam.start();
    }

    property PamContext pam: PamContext {
        configDirectory: Quickshell.shellPath("lock/pam")
        config: "password.conf"

        onPamMessage: {
            if (responseRequired)
                respond(root.currentText);
        }

        onCompleted: result => {
            if (result === PamResult.Success) {
                root.currentText = "";
                root.unlocked();
                return;
            }
            root.currentText = "";
            root.error = result === PamResult.MaxTries ? "Trop de tentatives" : "Mot de passe incorrect";
            root.failures++;
        }

        onError: err => {
            root.currentText = "";
            root.error = "Erreur d'authentification";
            root.failures++;
            console.warn("frost: erreur PAM :", PamError.toString(err));
        }
    }
}

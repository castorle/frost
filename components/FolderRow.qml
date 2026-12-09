import QtQuick
import qs.config
import qs.services

// Ligne de réglage d'un dossier (clé de state.json) : sélecteur de fichiers (zenity),
// « Par défaut » quand un dossier est choisi. Vide : dossier par défaut du service.
// Le sélecteur ferme les Paramètres (services/Picker.qml) : le choix est repris à leur
// réouverture.
SettingRow {
    id: root

    required property string key
    required property string current

    function takeFolder(): void {
        const dir = Picker.take(`state:${key}`);
        if (dir !== "")
            Config.state[key] = dir;
    }

    Component.onCompleted: takeFolder()

    Connections {
        target: Picker

        function onPicked(): void {
            root.takeFolder();
        }
    }

    description: current.replace(/^\/home\/[^/]+/, "~")

    TextButton {
        visible: Config.state[root.key] !== ""
        icon: "rotate-ccw"
        text: "Par défaut"
        onClicked: Config.state[root.key] = ""
    }

    TextButton {
        icon: "folder"
        text: Picker.running ? "…" : "Choisir…"
        enabled: !Picker.running
        onClicked: Picker.folder(`state:${root.key}`, root.current, "Choisir un dossier")
    }
}

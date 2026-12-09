pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services
import qs.theme

// Paramètres → Fichiers synchronisés : dossier proposé par un appareil. « Accepter »
// demande où le mettre (~/<nom du dossier> proposé, sélecteur zenity) ; un dossier déjà
// synchronisé ici sous le même identifiant est seulement partagé avec l'appareil.
// Le sélecteur ferme les Paramètres : à leur réouverture, le choix est repris ici.
ColumnLayout {
    id: root

    // « dossier|appareil »
    required property string inviteKey
    readonly property var p: Syncthing.pendingFolders.find(x => `${x.id}|${x.device}` === inviteKey) ?? null
    readonly property string name: p ? (p.label || p.id) : ""
    readonly property bool known: p !== null && Syncthing.folderIds.indexOf(p.id) !== -1
    property bool choosing: false
    readonly property string pickKey: `syncthing-invite|${inviteKey}`

    function takeFolder(): void {
        const dir = Picker.take(pickKey);
        if (dir === "")
            return;
        path.text = Syncthing.tilde(dir);
        choosing = true;
    }

    Layout.fillWidth: true
    spacing: 6

    Component.onCompleted: takeFolder()

    Connections {
        target: Picker

        function onPicked(): void {
            root.takeFolder();
        }
    }

    SettingRow {
        title: root.p ? `${root.p.deviceName} partage « ${root.name} »` : ""
        description: root.known ? "Déjà synchronisé ici : il sera aussi partagé avec cet appareil" : root.choosing ? "Où le mettre sur cette machine ?" : "Dossier proposé"

        TextButton {
            visible: !root.choosing
            text: "Ignorer"
            onClicked: Syncthing.ignoreFolder(root.p.id, root.p.device)
        }

        TextButton {
            visible: !root.choosing
            primary: true
            text: "Accepter"
            onClicked: {
                if (root.known) {
                    Syncthing.acceptFolder(root.p.id, root.p.device, "", root.p.label);
                    return;
                }
                path.text = `~/${root.name.replace(/\//g, "-")}`;
                root.choosing = true;
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.bottomMargin: 8
        visible: root.choosing
        spacing: 6

        InputField {
            id: path

            Layout.fillWidth: true
            placeholder: "~/Dossier"
            onAccepted: accept.clicked(null)
        }

        TextButton {
            icon: "folder"
            text: Picker.running ? "…" : "Choisir…"
            enabled: !Picker.running
            onClicked: Picker.folder(root.pickKey, Syncthing.home, "Où mettre le dossier partagé ?")
        }

        TextButton {
            text: "Annuler"
            onClicked: root.choosing = false
        }

        TextButton {
            id: accept

            primary: true
            text: "Accepter"
            enabled: /^(~|\/)/.test(path.text.trim())
            onClicked: {
                Syncthing.acceptFolder(root.p.id, root.p.device, Syncthing.expand(path.text.trim()), root.p.label);
                root.choosing = false;
            }
        }
    }
}

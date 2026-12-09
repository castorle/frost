pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services
import qs.theme

// Paramètres → Fichiers synchronisés : un dossier. Nom, chemin, appareils, état ; au survol,
// ouvrir, rescanner, pause. Un clic déplie le détail : nom, appareils partagés, versions
// des fichiers, fichiers ignorés (.stignore), conflits, erreurs, « Ne plus synchroniser ».
ColumnLayout {
    id: root

    required property string folderId
    property bool expanded: false
    property bool removing: false
    readonly property var f: Syncthing.folders.find(x => x.id === folderId) ?? ({
            id: folderId,
            label: folderId,
            path: "",
            state: "unknown",
            paused: false,
            syncing: false,
            completion: 1,
            progress: 1,
            needBytes: 0,
            needFiles: 0,
            error: "",
            errors: [],
            conflicts: [],
            lastSync: 0,
            devices: [],
            versioning: "",
            keepsVersions: false
        })
    readonly property bool failing: f.error !== "" || f.errors.length > 0
    // Conflits, recopiés seulement quand la liste change (confirmations en cours gardées)
    property var conflicts: []
    // .stignore lu à l'ouverture du détail ; null : pas encore lu
    property var ignoresLoaded: null
    readonly property var templates: ["node_modules", ".cache", "*.tmp", ".git"]

    signal clicked

    Layout.fillWidth: true
    spacing: 4

    onFChanged: {
        if (f.conflicts.join("\n") !== conflicts.join("\n"))
            conflicts = f.conflicts.slice();
    }

    onExpandedChanged: {
        removing = false;
        if (!expanded)
            return;
        labelField.text = f.label;
        ignoresLoaded = null;
        Syncthing.getIgnores(folderId, lines => {
            if (lines === null)
                return;
            root.ignoresLoaded = lines.join("\n");
            editor.text = root.ignoresLoaded;
        });
    }

    function hasLine(line: string): bool {
        return editor.text.split("\n").some(l => l.trim() === line);
    }

    function addLine(line: string): void {
        editor.text = editor.text.replace(/\s+$/, "") + (editor.text.trim() !== "" ? "\n" : "") + line;
    }

    // Puce d'appareil (en-tête)
    component Chip: Rectangle {
        property string text
        property bool lit: false

        implicitWidth: chipText.implicitWidth + 14
        implicitHeight: 18
        radius: 9
        color: Theme.soft2

        StyledText {
            id: chipText

            anchors.centerIn: parent
            text: parent.text
            color: parent.lit ? Theme.fg2 : Theme.muted
            font.pixelSize: Theme.fontSizeSmall - 1
            font.weight: Font.Bold
        }
    }

    component Badge: Rectangle {
        property string text
        property bool danger: false

        implicitWidth: badgeText.implicitWidth + 16
        implicitHeight: 20
        radius: 10
        color: danger ? Theme.alpha(Theme.danger, 0.16) : Theme.accentSoft

        StyledText {
            id: badgeText

            anchors.centerIn: parent
            text: parent.text
            color: parent.danger ? Theme.danger : Theme.accentText
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.Bold
        }
    }

    component Subtitle: StyledText {
        Layout.fillWidth: true
        Layout.topMargin: 6
        color: Theme.sub
        font.pixelSize: Theme.fontSizeSmall
        font.weight: Font.ExtraBold
        font.letterSpacing: 0.6
    }

    // ── En-tête ──────────────────────────────────────────────────────────────

    MouseArea {
        id: head

        Layout.fillWidth: true
        implicitHeight: headRow.implicitHeight + 18
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()

        RowLayout {
            id: headRow

            anchors {
                left: parent.left
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            spacing: 12

            Icon {
                Layout.alignment: Qt.AlignTop
                Layout.topMargin: 1
                name: root.failing ? "triangle-alert" : root.f.syncing ? "folder-sync" : "folder"
                size: 18
                color: root.failing ? Theme.danger : Theme.fg2
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3

                StyledText {
                    Layout.fillWidth: true
                    text: root.f.label
                    elide: Text.ElideRight
                }

                StyledText {
                    Layout.fillWidth: true
                    text: Syncthing.tilde(root.f.path)
                    color: Theme.muted
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Medium
                    elide: Text.ElideMiddle
                }

                Flow {
                    Layout.fillWidth: true
                    Layout.topMargin: 2
                    spacing: 4

                    Repeater {
                        model: root.f.devices

                        delegate: Chip {
                            required property string modelData

                            text: Syncthing.deviceName(modelData)
                            lit: Syncthing.devices.some(d => d.id === modelData && d.connected)
                        }
                    }
                }

                StyledText {
                    Layout.fillWidth: true
                    text: Syncthing.folderStatus(root.f)
                    color: root.f.error !== "" ? Theme.danger : Theme.muted
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                }

                ProgressBar {
                    Layout.fillWidth: true
                    Layout.topMargin: 2
                    visible: root.f.syncing && root.f.needBytes > 0
                    value: root.f.progress
                }
            }

            Badge {
                visible: root.f.conflicts.length > 0
                text: Syncthing.plural(root.f.conflicts.length, "conflit")
            }

            Badge {
                visible: root.f.error === "" && root.f.errors.length > 0
                danger: true
                text: `${root.f.errors.length} en échec`
            }

            // Actions au survol (gardées dans la mise en page : rien ne bouge)
            RowLayout {
                spacing: 0
                opacity: head.containsMouse || root.expanded ? 1 : 0
                enabled: opacity > 0

                IconButton {
                    icon: "folder-open"
                    onClicked: Syncthing.openFolder(root.f.path)
                }

                IconButton {
                    icon: "refresh-cw"
                    enabled: !root.f.paused
                    opacity: enabled ? 1 : 0.4
                    onClicked: Syncthing.rescan(root.folderId)
                }

                IconButton {
                    icon: root.f.paused ? "play" : "pause"
                    onClicked: Syncthing.setFolderPaused(root.folderId, !root.f.paused)
                }
            }

            Icon {
                name: root.expanded ? "chevron-up" : "chevron-down"
                size: 14
                color: Theme.muted
            }
        }
    }

    // ── Détail ───────────────────────────────────────────────────────────────

    ColumnLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 30
        Layout.bottomMargin: 10
        visible: root.expanded
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            InputField {
                id: labelField

                Layout.fillWidth: true
                placeholder: "Nom du dossier"
                onAccepted: rename.clicked(null)
            }

            TextButton {
                id: rename

                visible: labelField.text.trim() !== "" && labelField.text.trim() !== root.f.label
                text: "Renommer"
                onClicked: Syncthing.setFolderLabel(root.folderId, labelField.text.trim())
            }
        }

        // Appareils partagés
        Subtitle {
            text: "APPAREILS PARTAGÉS"
        }

        Hint {
            visible: Syncthing.deviceIds.length === 0
            text: "Aucun autre appareil : ajoute-en un dans la carte Appareils."
        }

        Repeater {
            model: Syncthing.deviceIds

            delegate: RowLayout {
                id: share

                required property string modelData
                readonly property bool shared: root.f.devices.indexOf(modelData) !== -1

                Layout.fillWidth: true
                spacing: 10

                StyledText {
                    Layout.fillWidth: true
                    text: Syncthing.deviceName(share.modelData)
                    elide: Text.ElideRight
                }

                Switch {
                    checked: share.shared
                    onToggled: Syncthing.setFolderDevices(root.folderId, share.shared ? root.f.devices.filter(d => d !== share.modelData) : root.f.devices.concat([share.modelData]))
                }
            }
        }

        // Versions des fichiers
        SettingRow {
            title: "Versions des fichiers"
            description: "Garde les anciennes versions dans .stversions"

            Segmented {
                model: [
                    { id: "", label: "Aucune" },
                    { id: "trashcan", label: "Corbeille" },
                    { id: "staggered", label: "Échelonnées" }
                ]
                current: root.f.versioning
                onSelected: id => Syncthing.setVersioning(root.folderId, id)
            }
        }

        // Fichiers ignorés (.stignore)
        Subtitle {
            text: "FICHIERS IGNORÉS"
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: Math.max(84, editor.contentHeight + 20)
            radius: 10
            color: Theme.soft
            border.width: 1
            border.color: editor.activeFocus ? Theme.accentLine : Theme.line

            TextEdit {
                id: editor

                anchors {
                    fill: parent
                    margins: 10
                }
                enabled: root.ignoresLoaded !== null
                color: Theme.fg
                selectionColor: Theme.accentSoft
                selectedTextColor: Theme.fg
                selectByMouse: true
                wrapMode: TextEdit.WrapAnywhere
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeSmall + 1
            }

            StyledText {
                anchors {
                    left: parent.left
                    top: parent.top
                    margins: 10
                }
                visible: editor.text === ""
                text: root.ignoresLoaded === null ? "Lecture…" : "Un motif par ligne : node_modules, *.tmp…"
                color: Theme.muted
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeSmall + 1
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 4

            Repeater {
                model: root.templates

                delegate: TextButton {
                    required property string modelData

                    icon: "plus"
                    text: modelData
                    enabled: root.ignoresLoaded !== null && !root.hasLine(modelData)
                    onClicked: root.addLine(modelData)
                }
            }

            Item {
                Layout.fillWidth: true
            }

            TextButton {
                primary: true
                visible: root.ignoresLoaded !== null && editor.text !== root.ignoresLoaded
                text: "Enregistrer"
                onClicked: {
                    const text = editor.text;
                    const lines = text.trim() === "" ? [] : text.replace(/\s+$/, "").split("\n").map(l => l.replace(/\s+$/, ""));
                    Syncthing.setIgnores(root.folderId, lines, ok => {
                        if (!ok)
                            return;
                        root.ignoresLoaded = text;
                        Feedback.toast("Fichiers ignorés enregistrés", "check");
                    });
                }
            }
        }

        Hint {
            text: ".git : synchroniser un dépôt git ouvert sur deux machines peut le corrompre ; mieux vaut l'ignorer et passer par git."
        }

        // Conflits
        Subtitle {
            visible: root.conflicts.length > 0
            text: "CONFLITS"
        }

        Hint {
            visible: root.conflicts.length > 0
            text: root.f.keepsVersions ? "Le même fichier a changé sur deux machines. « Garder » remplace l'original, mis de côté dans .stversions." : "Le même fichier a changé sur deux machines. « Garder » remplace l'original, qui est supprimé (ce dossier ne garde pas d'anciennes versions)."
        }

        Repeater {
            model: root.conflicts

            delegate: RowLayout {
                id: conflict

                required property string modelData
                // "keep" ou "delete" : deuxième clic attendu
                property string confirming: ""
                readonly property string original: Syncthing.originalOf(modelData)

                Layout.fillWidth: true
                spacing: 6

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    StyledText {
                        Layout.fillWidth: true
                        text: conflict.original.slice(root.f.path.length + 1)
                        elide: Text.ElideMiddle
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: conflict.confirming === "keep" ? "L'original sera supprimé" : conflict.confirming === "delete" ? "Cette version sera supprimée" : Syncthing.conflictInfo(conflict.modelData)
                        color: conflict.confirming !== "" ? Theme.danger : Theme.muted
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }
                }

                IconButton {
                    icon: "folder-open"
                    onClicked: Syncthing.openFolder(conflict.modelData.slice(0, conflict.modelData.lastIndexOf("/")))
                }

                TextButton {
                    visible: conflict.confirming !== ""
                    text: "Annuler"
                    onClicked: conflict.confirming = ""
                }

                TextButton {
                    visible: conflict.confirming !== "delete"
                    danger: conflict.confirming === "keep"
                    text: conflict.confirming === "keep" ? "Confirmer" : "Garder ce fichier"
                    onClicked: {
                        if (root.f.keepsVersions || conflict.confirming === "keep") {
                            conflict.confirming = "";
                            Syncthing.keepConflict(root.folderId, conflict.modelData, null);
                        } else
                            conflict.confirming = "keep";
                    }
                }

                TextButton {
                    visible: conflict.confirming !== "keep"
                    danger: true
                    icon: conflict.confirming === "delete" ? "" : "trash-2"
                    text: conflict.confirming === "delete" ? "Confirmer" : "Supprimer"
                    onClicked: {
                        if (conflict.confirming === "delete") {
                            conflict.confirming = "";
                            Syncthing.deleteConflict(root.folderId, conflict.modelData);
                        } else
                            conflict.confirming = "delete";
                    }
                }
            }
        }

        // Fichiers en échec
        Subtitle {
            visible: root.f.errors.length > 0
            text: "FICHIERS NON SYNCHRONISÉS"
        }

        Repeater {
            model: root.f.errors.slice(0, 5)

            delegate: ColumnLayout {
                required property var modelData

                Layout.fillWidth: true
                spacing: 1

                StyledText {
                    Layout.fillWidth: true
                    text: modelData.path
                    elide: Text.ElideMiddle
                }

                StyledText {
                    Layout.fillWidth: true
                    text: Syncthing.translate(modelData.error)
                    color: Theme.danger
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                }
            }
        }

        Hint {
            visible: root.f.errors.length > 5
            text: `Et ${root.f.errors.length - 5} autres (liste complète dans l'interface web).`
        }

        // Actions
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 6
            spacing: 6

            TextButton {
                icon: "refresh-cw"
                text: "Rescanner"
                enabled: !root.f.paused
                onClicked: Syncthing.rescan(root.folderId)
            }

            TextButton {
                icon: root.f.paused ? "play" : "pause"
                text: root.f.paused ? "Reprendre" : "Mettre en pause"
                onClicked: Syncthing.setFolderPaused(root.folderId, !root.f.paused)
            }

            Item {
                Layout.fillWidth: true
            }

            TextButton {
                visible: root.removing
                text: "Annuler"
                onClicked: root.removing = false
            }

            // Deux clics : pas de retrait par erreur
            TextButton {
                danger: true
                icon: "folder-x"
                text: root.removing ? "Confirmer" : "Ne plus synchroniser"
                onClicked: {
                    if (root.removing)
                        Syncthing.removeFolder(root.folderId);
                    root.removing = !root.removing;
                }
            }
        }

        Hint {
            visible: root.removing
            text: "Les fichiers restent sur cette machine : seule la synchro s'arrête."
        }
    }
}

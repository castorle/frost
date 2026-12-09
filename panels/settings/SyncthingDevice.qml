pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services
import qs.theme

// Paramètres → Fichiers synchronisés : un autre appareil. Point vert s'il est connecté,
// « Direct » ou « Par relais », « Vu il y a 2 h » hors ligne. Un clic déplie : renommer,
// mettre en pause, retirer (deux clics).
ColumnLayout {
    id: root

    required property string deviceId
    property bool expanded: false
    property bool removing: false
    readonly property var d: Syncthing.devices.find(x => x.id === deviceId) ?? ({
            id: deviceId,
            name: deviceId.slice(0, 7),
            connected: false,
            paused: false,
            type: "",
            local: false,
            address: "",
            completion: 1,
            lastSeen: 0
        })

    signal clicked

    Layout.fillWidth: true
    spacing: 4

    onExpandedChanged: {
        removing = false;
        if (expanded)
            nameField.text = d.name;
    }

    MouseArea {
        id: head

        Layout.fillWidth: true
        implicitHeight: 48
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()

        RowLayout {
            anchors {
                left: parent.left
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            spacing: 12

            Item {
                implicitWidth: 18
                implicitHeight: 18

                Icon {
                    anchors.centerIn: parent
                    name: "laptop"
                    size: 18
                    color: Theme.fg2
                }

                Rectangle {
                    anchors {
                        right: parent.right
                        bottom: parent.bottom
                        margins: -2
                    }
                    width: 9
                    height: 9
                    radius: 4.5
                    color: root.d.connected ? Theme.accent : Theme.sub
                    opacity: root.d.connected ? 1 : 0.6
                    border.width: 1.5
                    border.color: Theme.card
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                StyledText {
                    Layout.fillWidth: true
                    text: root.d.name
                    elide: Text.ElideRight
                }

                StyledText {
                    id: status

                    Layout.fillWidth: true
                    text: Syncthing.deviceStatus(root.d)
                    color: Theme.muted
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                }
            }

            Icon {
                name: root.expanded ? "chevron-up" : "chevron-down"
                size: 14
                color: Theme.muted
            }
        }

        // Par relais : ce n'est pas une erreur, seulement plus lent
        Tooltip {
            target: status
            hovered: head.containsMouse && root.d.connected && root.d.type === "relais"
            text: "Pas de connexion directe (réseau de la résidence ?) :\nla synchro marche, mais plus lentement"
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 30
        Layout.bottomMargin: 8
        visible: root.expanded
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            InputField {
                id: nameField

                Layout.fillWidth: true
                placeholder: "Nom de l'appareil"
                onAccepted: rename.clicked(null)
            }

            TextButton {
                id: rename

                visible: nameField.text.trim() !== "" && nameField.text.trim() !== root.d.name
                text: "Renommer"
                onClicked: Syncthing.setDeviceName(root.deviceId, nameField.text.trim())
            }
        }

        StyledText {
            Layout.fillWidth: true
            text: root.deviceId
            color: Theme.muted
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeSmall
            wrapMode: Text.WrapAnywhere
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            TextButton {
                icon: root.d.paused ? "play" : "pause"
                text: root.d.paused ? "Reprendre" : "Mettre en pause"
                onClicked: Syncthing.setDevicePaused(root.deviceId, !root.d.paused)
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
                icon: "trash-2"
                text: root.removing ? "Confirmer" : "Retirer"
                onClicked: {
                    if (root.removing)
                        Syncthing.removeDevice(root.deviceId);
                    root.removing = !root.removing;
                }
            }
        }

        Hint {
            visible: root.removing
            text: "Cet appareil ne recevra plus rien de cette machine. Les fichiers restent des deux côtés."
        }
    }
}

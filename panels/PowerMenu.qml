import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services
import qs.theme

// Menu session (SPEC §7) : grille 3×2 sous le bouton power.
Panel {
    id: root

    name: "session"
    contentWidth: 300

    GridLayout {
        Layout.fillWidth: true
        columns: 3
        rowSpacing: Theme.gap
        columnSpacing: Theme.gap

        Repeater {
            model: [
                { icon: "lock", label: "Verrouiller", run: () => Session.lock() },
                { icon: "moon-star", label: "Veille", run: () => Session.suspend() },
                { icon: "log-out", label: "Déconnexion", run: () => Session.logout() },
                { icon: "rotate-ccw", label: "Redémarrer", run: () => Session.reboot() },
                { icon: "power", label: "Éteindre", run: () => Session.poweroff(), danger: true },
                { icon: "x", label: "Annuler", run: () => {} }
            ]

            delegate: SessionButton {}
        }
    }

    // Portable en dual-boot, entrée Windows détectée
    TextButton {
        Layout.fillWidth: true
        Layout.preferredHeight: 40
        visible: Session.canRebootToWindows
        icon: "monitor"
        text: "Redémarrer sous Windows"
        onClicked: {
            Panels.close();
            Session.rebootToWindows();
        }
    }

    component SessionButton: MouseArea {
        id: button

        required property var modelData
        readonly property bool danger: modelData.danger === true
        readonly property color tint: danger && containsMouse ? Theme.danger : Theme.fg

        Layout.fillWidth: true
        Layout.preferredHeight: 76
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            Panels.close();
            modelData.run();
        }

        Rectangle {
            anchors.fill: parent
            radius: Theme.tileRadius
            color: button.danger && button.containsMouse ? Theme.alpha(Theme.danger, 0.16) : button.pressed ? Theme.soft2 : button.containsMouse ? Theme.hover : Theme.soft
            border.width: 1
            border.color: button.danger && button.containsMouse ? Theme.alpha(Theme.danger, 0.4) : Theme.line

            Behavior on color {
                ColorAnimation {
                    duration: Theme.durFast
                    easing.type: Theme.easing
                }
            }
        }

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 6

            Icon {
                Layout.alignment: Qt.AlignHCenter
                name: button.modelData.icon
                size: 20
                color: button.tint
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: button.modelData.label
                color: button.tint
                font.pixelSize: Theme.fontSizeSmall + 1
            }
        }
    }
}

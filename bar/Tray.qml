pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.config
import qs.theme

// Zone de notification (SPEC §5.7). Clic gauche : activer, droit : menu,
// milieu : action secondaire, molette : défilement.
Row {
    id: root

    required property var bar

    spacing: 0
    visible: Config.state.showTray && repeater.count > 0

    Repeater {
        id: repeater

        model: SystemTray.items.values.filter(i => i.status !== Status.Passive)

        delegate: MouseArea {
            id: cell

            required property SystemTrayItem modelData

            width: 26
            height: Theme.barButtonHeight
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: mouse => {
                if (mouse.button === Qt.MiddleButton)
                    modelData.secondaryActivate();
                else if (mouse.button === Qt.RightButton || modelData.onlyMenu)
                    menu.open();
                else
                    modelData.activate();
            }
            // Pavé tactile : petits pas cumulés jusqu'à un cran entier (scroll attend un entier)
            property real wheelRest: 0

            onWheel: wheel => {
                wheelRest += wheel.angleDelta.y / 120;
                const steps = Math.trunc(wheelRest);
                if (steps !== 0) {
                    wheelRest -= steps;
                    modelData.scroll(steps, false);
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: Theme.barButtonRadius
                color: cell.containsMouse ? Theme.hover : "transparent"
            }

            IconImage {
                anchors.centerIn: parent
                implicitSize: 16
                source: cell.modelData.icon
                asynchronous: true
            }

            QsMenuAnchor {
                id: menu

                menu: cell.modelData.menu
                anchor.item: cell
                anchor.edges: Edges.Bottom
                anchor.gravity: Edges.Bottom
                anchor.margins.top: 6
            }
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// Coins actifs d'un écran (services/HotCorners.qml) : une surface de 2 × 2 px par coin
// utilisé, sous les fenêtres en plein écran (couche Top : rien ne se déclenche en jeu).
// L'action part après un court arrêt dans le coin, une fois par passage.
Scope {
    id: root

    required property ShellScreen modelData

    Variants {
        model: HotCorners.active

        PanelWindow {
            id: corner

            required property string modelData

            screen: root.modelData
            anchors {
                top: modelData.startsWith("t")
                bottom: modelData.startsWith("b")
                left: modelData.endsWith("l")
                right: modelData.endsWith("r")
            }
            exclusionMode: ExclusionMode.Ignore
            implicitWidth: 2
            implicitHeight: 2
            color: "transparent"

            WlrLayershell.namespace: "frost-hotcorner"
            WlrLayershell.layer: WlrLayer.Top

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                onEntered: dwell.restart()
                onExited: dwell.stop()
            }

            Timer {
                id: dwell

                interval: 150
                onTriggered: {
                    if (!Idle.fullscreen)
                        HotCorners.trigger(corner.modelData, root.modelData);
                }
            }
        }
    }
}

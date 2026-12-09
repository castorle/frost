import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.components
import qs.theme

// Avatar rond de l'écran de verrouillage : image de profil (~/.face) dans un anneau
// d'accent ; logo Arch sur dégradé d'accent si l'image manque.
Item {
    id: root

    property real size: 96

    implicitWidth: size
    implicitHeight: size

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: Theme.alpha(Theme.card, 0.4)
        border.width: 2
        border.color: Theme.accent
    }

    ClippingRectangle {
        anchors {
            fill: parent
            margins: 5
        }
        radius: width / 2
        color: Theme.soft2

        Image {
            id: face

            anchors.fill: parent
            source: `file://${Quickshell.env("HOME")}/.face`
            sourceSize: Qt.size(root.size * 2, root.size * 2)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
        }

        Rectangle {
            anchors.fill: parent
            visible: face.status !== Image.Ready
            gradient: Gradient {
                GradientStop {
                    position: 0
                    color: Theme.accent
                }
                GradientStop {
                    position: 1
                    color: Theme.dark ? Theme.accentText : Qt.lighter(Theme.accent, 1.2)
                }
            }

            Icon {
                anchors.centerIn: parent
                name: "archlinux"
                size: root.size * 0.4
                color: Theme.textOnAccent
            }
        }
    }
}

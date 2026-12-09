import QtQuick
import qs.theme

// Barre d'avancement fine : value de 0 à 1
Rectangle {
    id: root

    property real value: 0

    implicitHeight: 4
    radius: height / 2
    color: Theme.soft2

    Rectangle {
        width: parent.width * Math.max(0, Math.min(1, root.value))
        height: parent.height
        radius: parent.radius
        color: Theme.accent

        Behavior on width {
            NumberAnimation {
                duration: Theme.durNormal
                easing.type: Theme.easing
            }
        }
    }
}

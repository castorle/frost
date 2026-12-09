import QtQuick
import qs.theme

// Slider horizontal 0 → 1. `moved(v)` à chaque geste ; pendant le glissement,
// l'affichage suit la souris plutôt que la valeur liée.
Item {
    id: root

    property real value: 0
    property real dragValue: 0
    readonly property real shown: area.pressed ? dragValue : clamp(value)

    signal moved(real value)

    function clamp(v: real): real {
        return Math.max(0, Math.min(1, v));
    }

    implicitWidth: 200
    implicitHeight: 24

    Rectangle {
        id: track

        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 6
        radius: 3
        color: Theme.soft2

        Rectangle {
            width: Math.max(height, track.width * root.shown)
            height: parent.height
            radius: 3
            color: Theme.accent
        }
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: (root.width - width) * root.shown
        width: area.pressed || area.containsMouse ? 16 : 14
        height: width
        radius: width / 2
        color: Theme.accent
        border.width: 2
        border.color: Theme.card

        Behavior on width {
            NumberAnimation {
                duration: Theme.durFast
                easing.type: Theme.easing
            }
        }
    }

    MouseArea {
        id: area

        function update(x: real): void {
            root.dragValue = root.clamp(x / width);
            root.moved(root.dragValue);
        }

        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        onPressed: mouse => update(mouse.x)
        onPositionChanged: mouse => {
            if (pressed)
                update(mouse.x);
        }
        onWheel: wheel => root.moved(root.clamp(root.value + (wheel.angleDelta.y > 0 ? 0.05 : -0.05)))
    }
}

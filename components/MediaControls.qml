import QtQuick
import QtQuick.Layouts
import qs.services
import qs.theme

// Précédent / lecture-pause / suivant.
RowLayout {
    property bool large: false

    spacing: large ? 12 : 4

    IconButton {
        icon: "skip-back"
        size: parent.large ? 40 : 30
        iconSize: parent.large ? 20 : 16
        enabled: Media.player?.canGoPrevious ?? false
        opacity: enabled ? 1 : 0.4
        onClicked: Media.previous()
    }

    MouseArea {
        id: play

        implicitWidth: parent.large ? 52 : 34
        implicitHeight: implicitWidth
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: Media.toggle()

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: play.containsMouse ? Qt.lighter(Theme.accent, 1.06) : Theme.accent
        }

        Icon {
            anchors.centerIn: parent
            name: Media.playing ? "pause" : "play"
            size: play.width * 0.42
            color: Theme.textOnAccent
        }
    }

    IconButton {
        icon: "skip-forward"
        size: parent.large ? 40 : 30
        iconSize: parent.large ? 20 : 16
        enabled: Media.player?.canGoNext ?? false
        opacity: enabled ? 1 : 0.4
        onClicked: Media.next()
    }
}

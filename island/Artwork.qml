import QtQuick
import Quickshell.Widgets
import qs.components
import qs.services
import qs.theme

// Pochette du morceau ; sans image : vinyle (musique) ou icône vidéo (navigateur).
// ClippingRectangle : découpe l'image selon les coins arrondis (un simple
// Rectangle { clip: true } ne coupe qu'au rectangle englobant).
ClippingRectangle {
    id: root

    property real size: 48

    implicitWidth: size
    implicitHeight: size
    radius: Math.round(size * 0.22)
    color: Theme.soft2

    Image {
        id: img

        anchors.fill: parent
        source: Media.art
        sourceSize: Qt.size(root.size * 2, root.size * 2)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: status === Image.Ready
    }

    Icon {
        anchors.centerIn: parent
        visible: !img.visible
        name: Media.fromBrowser ? "video" : "disc-3"
        size: Math.round(root.size * 0.45)
        color: Theme.muted
    }
}

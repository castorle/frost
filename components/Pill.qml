import QtQuick
import QtQuick.Effects
import qs.theme

// Pilule de verre flottante (OSD, toasts). Comme les panneaux : la pilule se déplie
// (taille animée, suivie par le flou de la fenêtre) et le contenu apparaît en fondu.
// `attached` : onglet sans fond qui descend de la barre (surface « blob »), seule la
// hauteur s'anime ; le fond est dessiné par la barre.
GlassSurface {
    id: root

    property bool attached: false
    readonly property int fullHeight: attached ? 40 : 44
    property bool visibleState: false
    property real reveal: visibleState ? 1 : 0
    readonly property real fullWidth: holder.childrenRect.width + 36
    default property alias content: holder.data

    bare: attached
    width: attached ? fullWidth : fullWidth * (0.9 + 0.1 * reveal)
    height: fullHeight * (attached ? reveal : 0.9 + 0.1 * reveal)
    radius: attached ? 0 : height / 2
    visible: reveal > 0
    clip: true

    layer.enabled: Theme.shadows && !attached
    layer.effect: MultiEffect {
        shadowEnabled: true
        shadowColor: Qt.rgba(0, 0, 0, Theme.dark ? 0.45 : 0.18)
        shadowBlur: 0.8
        shadowVerticalOffset: 3
        blurMax: 20
    }

    Behavior on reveal {
        NumberAnimation {
            duration: Theme.durNormal
            easing.type: Theme.easing
        }
    }

    Item {
        id: holder

        x: (root.width - width) / 2
        y: ((root.attached ? root.fullHeight : root.height) - height) / 2
        width: childrenRect.width
        height: childrenRect.height
        opacity: root.reveal
    }
}

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.theme

// Fond d'écran dessiné par le shell, fondu enchaîné à chaque changement.
PanelWindow {
    id: root

    required property ShellScreen modelData
    property bool frontIsA: true

    function load(path: string): void {
        if (path === "")
            return;
        const back = frontIsA ? b : a;
        back.source = `file://${path}`;
    }

    screen: modelData
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "black"

    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "frost-wallpaper"

    Component.onCompleted: load(Wallpaper.current)

    Connections {
        target: Wallpaper

        function onCurrentChanged(): void {
            root.load(Wallpaper.current);
        }
    }

    component Layer: Image {
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(root.modelData.width, root.modelData.height)
        // Décodage synchrone : en asynchrone, le fil de décodage gardait ~20 Mo de réserve
        // (mesuré) ; une image d'écran se décode en quelques dizaines de ms
        asynchronous: false
        cache: false

        // 600 ms à vitesse normale, instantané si les animations sont coupées
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durNormal * 3
                easing.type: Easing.InOutQuad
            }
        }
    }

    Layer {
        id: a

        opacity: root.frontIsA ? 1 : 0
        onStatusChanged: {
            if (status === Image.Ready && !root.frontIsA)
                root.frontIsA = true;
        }
    }

    Layer {
        id: b

        opacity: root.frontIsA ? 0 : 1
        onStatusChanged: {
            if (status === Image.Ready && root.frontIsA)
                root.frontIsA = false;
        }
    }
}

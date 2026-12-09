import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.components
import qs.services
import qs.theme

// Launcher (SPEC §9) : carte de verre centrée à ~140 px du haut, le reste de l'écran
// reste visible. Vues : recherche, raccourcis, fonds d'écran, thème.
// Échap ou clic extérieur ferme. La carte se déplie (taille animée, suivie par le flou).
// Surface « blob » (BLOB_SPEC) : le lanceur monte du bas de l'écran, raccordé au bord par
// des arrondis inversés, fond dessiné par la barre (services/Surface.qml). Le contenu est
// collé en bas (champ de recherche fixe), la hauteur suit les résultats en douceur.
// Carte flottante en plein écran ou réglage coupé.
PanelWindow {
    id: root

    readonly property string view: Panels.launcherViews.includes(Panels.open) ? Panels.open : Panels.closing
    readonly property bool open: Panels.launcherViews.includes(Panels.open)
    readonly property int shadowPad: 32
    readonly property int fullWidth: ({ launcher: 640, themes: 600, clipboard: 640 })[view] ?? 800
    readonly property real fullHeight: loader.height + 28
    property bool ready: false
    property real reveal: ready && open ? 1 : 0
    readonly property bool attached: Surface.attachedOn(screen)
    // Hauteur affichée en mode attaché : suit le contenu avec une courte animation, sinon
    // le bord haut sauterait à chaque frappe
    property real shownHeight: fullHeight

    Behavior on shownHeight {
        enabled: root.attached && root.reveal > 0.99
        NumberAnimation {
            duration: Theme.durFast
            easing.type: Theme.easing
        }
    }

    Behavior on reveal {
        NumberAnimation {
            duration: Theme.durNormal
            easing.type: Theme.easing
        }
    }

    screen: Panels.screen
    anchors.top: !attached
    anchors.bottom: attached
    margins.top: attached ? 0 : Theme.launcherTop - shadowPad
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: fullWidth + 2 * shadowPad
    // Attaché : hauteur fixe (tout l'écran sous la barre), la fenêtre ne change pas de
    // taille à chaque image quand la carte s'anime ; seule la carte capte les clics
    implicitHeight: attached ? (screen?.height ?? 1080) - Theme.barHeight : fullHeight + 2 * shadowPad
    color: "transparent"

    WlrLayershell.namespace: "frost-launcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    mask: Region {
        item: card.visible ? card : null
    }
    BackgroundEffect.blurRegion: Region {
        item: card.visible && !root.attached ? card : null
        radius: card.radius
    }

    SurfaceItem {
        screen: root.screen
        active: root.attached && card.visible
        opening: root.open
        x: ((root.screen?.width ?? root.width) - card.width) / 2
        y: (root.screen?.height ?? root.height) - card.height
        width: card.width
        height: card.height
        radius: card.radius
    }

    HyprlandFocusGrab {
        active: root.open
        windows: [root]
        onCleared: Panels.close()
    }

    Item {
        id: card

        readonly property real radius: 22

        x: (root.width - width) / 2
        // Attaché : posé sur le bas de l'écran, seule la hauteur s'anime
        y: root.attached ? root.height - height : root.shadowPad
        width: root.attached ? root.fullWidth : root.fullWidth * (0.96 + 0.04 * root.reveal)
        height: root.attached ? root.shownHeight * root.reveal : root.fullHeight * (0.9 + 0.1 * root.reveal)
        clip: true
        // Rien tant que le contenu n'est pas mis en page : sinon la carte apparaît
        // réduite à l'en-tête puis saute à sa hauteur
        visible: root.ready && (root.open || root.reveal > 0.01)

        // Carte flottante (mode détaché)
        GlassSurface {
            anchors.fill: parent
            visible: !root.attached
            radius: card.radius

            layer.enabled: Theme.shadows
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: Qt.rgba(0, 0, 0, Theme.dark ? 0.55 : 0.22)
                shadowBlur: 1
                shadowVerticalOffset: 10
                blurMax: 40
            }
        }

        Loader {
            id: loader

            x: (card.width - root.fullWidth) / 2 + 14
            // Attaché : collé au bas de la carte, le haut se découvre
            y: root.attached ? card.height - 14 - height : 14
            width: root.fullWidth - 28
            height: item?.implicitHeight ?? 0
            opacity: root.reveal
            focus: true
            // Un tour de boucle pour la mise en page ; la fenêtre peut s'être fermée entre-temps
            onLoaded: readyLater.restart()
            sourceComponent: ({
                    launcher: appList,
                    keybinds: keybinds,
                    wallpapers: wallpapers,
                    themes: themes,
                    clipboard: clipboard
                })[root.view] ?? appList
        }
    }

    Timer {
        id: readyLater

        interval: 0
        onTriggered: root.ready = true
    }

    Component {
        id: appList

        AppList {
            fromBottom: root.attached
        }
    }

    Component {
        id: keybinds

        Keybinds {}
    }

    Component {
        id: wallpapers

        WallpaperPicker {}
    }

    Component {
        id: clipboard

        ClipboardView {}
    }

    Component {
        id: themes

        ThemePicker {}
    }
}

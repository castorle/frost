pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.components
import qs.services
import qs.theme

// Îlot central (ISLAND_SPEC) : carte de verre de 400 px sous la pilule, dont seule la
// hauteur s'anime (léger dépassement) ; le contenu apparaît en fondu à chaque vue.
// Fenêtre de taille fixe, seule la carte capte les clics. Clic ailleurs : fermé ;
// Échap : un niveau en arrière.
// Surface « blob » (BLOB_SPEC) : collé à la barre, l'îlot ne dessine pas de fond, la barre
// le dessine (services/Surface.qml) ; carte flottante sinon (plein écran, réglage coupé).
PanelWindow {
    id: root

    readonly property bool open: Island.open
    readonly property int shadowPad: 24
    readonly property int pad: Theme.islandPadding
    readonly property real fullHeight: (views.item?.implicitHeight ?? 0) + 2 * pad
    property bool ready: false
    readonly property real targetHeight: ready && open ? fullHeight : 0
    readonly property bool attached: Surface.attachedOn(screen)

    screen: Panels.screen
    anchors.top: true
    margins.top: Theme.barHeight
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: Theme.islandWidth + 2 * shadowPad
    implicitHeight: Theme.panelMarginTop - Theme.barHeight + 560 + shadowPad
    color: "transparent"

    WlrLayershell.namespace: "frost-island"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    mask: Region {
        item: card.visible ? card : null
    }
    BackgroundEffect.blurRegion: Region {
        item: card.visible && !root.attached ? card : null
        radius: card.radius
    }

    // Fond dessiné par la barre, à la géométrie animée de la carte
    SurfaceItem {
        screen: root.screen
        active: root.attached && card.visible
        opening: root.open
        x: ((root.screen?.width ?? root.width) - card.width) / 2
        y: Theme.barHeight
        width: card.width
        height: card.height
        radius: Theme.islandRadius
    }

    Component.onCompleted: ready = true

    // Hauteur pilotée à la main : la courbe (dépassement à l'ouverture, sortie franche à
    // la fermeture) se choisit quand la cible change, après la mise à jour de `open`
    onTargetHeightChanged: {
        heightAnim.stop();
        heightAnim.to = targetHeight;
        heightAnim.duration = open ? Theme.durIsland : Theme.durNormal;
        heightAnim.easing.type = open ? Easing.BezierSpline : Easing.OutCubic;
        heightAnim.start();
    }

    NumberAnimation {
        id: heightAnim

        target: card
        property: "height"
        easing.bezierCurve: [0.2, 0.9, 0.1, 1.05, 1, 1]
    }

    HyprlandFocusGrab {
        active: root.open
        windows: [root, Panels.barFor(root.screen)].filter(w => w)
        onCleared: Panels.close()
    }

    // Les paroles se cherchent pendant que l'îlot est ouvert
    Binding {
        target: Lyrics
        property: "wanted"
        value: root.open
    }

    // La position MPRIS n'est pas poussée : relue pendant la lecture, plus souvent pour
    // les paroles synchronisées
    Timer {
        running: root.open && Media.playing && (Island.detail === "media" || Island.detail === "overview")
        repeat: true
        interval: Island.detail === "media" ? 250 : 1000
        triggeredOnStart: true
        onTriggered: Media.player?.positionChanged()
    }

    Item {
        id: card

        readonly property real radius: Math.min(Theme.islandRadius, height / 2)

        x: (root.width - width) / 2
        y: root.attached ? 0 : Theme.panelMarginTop - Theme.barHeight
        width: Theme.islandWidth
        height: 0
        clip: true
        visible: height > 0.5

        // Carte flottante (mode détaché)
        GlassSurface {
            anchors.fill: parent
            visible: !root.attached
            radius: card.radius

            layer.enabled: Theme.shadows
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: Qt.rgba(0, 0, 0, Theme.dark ? 0.5 : 0.2)
                shadowBlur: 1
                shadowVerticalOffset: 6
                blurMax: 32
            }
        }

        // Clic dans la carte hors d'une tuile : ne ferme rien
        MouseArea {
            anchors.fill: parent
        }

        FocusScope {
            x: root.pad
            y: root.pad
            width: Theme.islandWidth - 2 * root.pad
            height: root.fullHeight - 2 * root.pad
            focus: true
            opacity: root.open ? 1 : 0
            Keys.onEscapePressed: Island.back()

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.durFast
                    easing.type: Theme.easing
                }
            }

            Loader {
                id: views

                width: parent.width
                // Les touches vont d'abord à la vue (←/→ du calendrier), Échap remonte ici
                focus: true
                sourceComponent: ({ overview: overview, media: mediaFocus, clock: clockFocus, weather: weatherFocus })[Island.detail] ?? overview
                onLoaded: enter.restart()

                // Changement de vue : fondu + 3 px vers le bas
                ParallelAnimation {
                    id: enter

                    NumberAnimation {
                        target: views
                        property: "opacity"
                        from: 0
                        to: 1
                        duration: Theme.durIslandContent
                        easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        target: views
                        property: "y"
                        from: -3
                        to: 0
                        duration: Theme.durIslandContent
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }
    }

    Component {
        id: overview

        Overview {}
    }

    Component {
        id: mediaFocus

        MediaFocus {}
    }

    Component {
        id: clockFocus

        ClockFocus {}
    }

    Component {
        id: weatherFocus

        WeatherFocus {}
    }
}

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.components
import qs.services
import qs.theme

// Base des panneaux (SPEC §4) : à 6 px du bord droit et 40 px du haut, rayon 16,
// padding 16, flou + ombre douce. Clic à l'extérieur ou Échap pour fermer.
// Animation : la carte se déplie (taille animée, que la région floutée suit image
// par image) et le contenu apparaît en fondu. Pas d'opacité sur la carte ni
// d'animation de couche Hyprland : le flou ne suivrait pas.
// Surface « blob » (BLOB_SPEC) : collé à la barre et au bord droit, le panneau ne dessine
// pas de fond, la barre le dessine (services/Surface.qml) ; il descend de la barre (seule
// la hauteur s'anime). Carte flottante sinon (plein écran, réglage coupé).
PanelWindow {
    id: root

    required property string name
    property int contentWidth: Theme.panelWidth
    // Centré sous la barre plutôt que collé au bord droit
    property bool centered: false
    // Volet : toute la hauteur sous la barre, collé au bord droit, glisse depuis la droite
    property bool drawer: false
    // Au-delà, le contenu défile
    property int maxContentHeight: (screen?.height ?? 1080) - Theme.panelMarginTop - 2 * Theme.panelPadding - 40
    default property alias content: inner.data

    readonly property bool open: Panels.open === name
    // Marge réservée autour de la carte pour dessiner l'ombre
    readonly property int shadowPad: 24
    property bool ready: false
    // 0 → 1 à l'ouverture, 1 → 0 à la fermeture
    property real reveal: ready && open ? 1 : 0
    readonly property real fullHeight: drawer ? height : flick.height + 2 * Theme.panelPadding
    readonly property bool attached: Surface.attachedOn(screen)

    Behavior on reveal {
        enabled: !root.drawer
        NumberAnimation {
            duration: Theme.durNormal
            easing.type: Theme.easing
        }
    }

    // Volet : glissement seul, sans fondu. Courbe choisie selon le sens : décélération à
    // l'ouverture, accélération à la fermeture (une sortie en OutCubic saute d'une
    // centaine de pixels à la première image puis traîne, ce qui se lit comme du lag)
    onRevealChanged: {
        if (!drawer)
            return;
        slideAnim.stop();
        slideAnim.to = reveal;
        slideAnim.duration = reveal > 0 ? Math.round(Theme.durNormal * 1.3) : Theme.durNormal;
        slideAnim.easing.bezierCurve = reveal > 0 ? [0.05, 0.7, 0.1, 1, 1, 1] : [0.3, 0, 0.8, 0.15, 1, 1];
        slideAnim.start();
    }

    property real slide: 0

    NumberAnimation {
        id: slideAnim

        target: root
        property: "slide"
        easing.type: Easing.BezierSpline
    }

    screen: Panels.screen
    anchors {
        top: true
        right: !centered
        bottom: drawer
    }
    margins.top: Theme.barHeight
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: contentWidth + (centered ? 2 * shadowPad : drawer ? shadowPad : Theme.panelMarginRight + shadowPad)
    implicitHeight: drawer ? (screen?.height ?? 1080) - Theme.barHeight : Theme.panelMarginTop - Theme.barHeight + fullHeight + shadowPad
    color: "transparent"

    WlrLayershell.namespace: "frost-panel"
    // Au-dessus de la surface (couche Top), et des fenêtres en plein écran
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    // Une fois la carte repliée : ni flou ni zone cliquable (image vide avant destruction)
    mask: Region {
        item: card.visible ? card : null
    }
    BackgroundEffect.blurRegion: Region {
        item: card.visible && !root.attached ? card : null
        radius: Theme.panelRadius
    }

    // Fond dessiné par la barre, à la géométrie animée de la carte (volet : partie
    // entrée à l'écran)
    SurfaceItem {
        readonly property real sw: root.screen?.width ?? 0

        screen: root.screen
        active: root.attached && card.visible
        opening: root.open
        x: root.drawer ? sw - width : root.centered ? (sw - card.width) / 2 : sw - card.width
        y: Theme.barHeight
        width: root.drawer ? root.slide * root.contentWidth : card.width
        height: card.height
        radius: Theme.panelRadius
    }

    function scrollToTop(): void {
        flick.contentY = 0;
    }

    Component.onCompleted: ready = true

    HyprlandFocusGrab {
        active: root.open
        windows: [root, Panels.barFor(root.screen)].filter(w => w)
        onCleared: Panels.close()
    }

    Item {
        id: card

        // Volet : déborde à droite d'un rayon (coins droits hors de la fenêtre) et glisse
        // depuis le bord de l'écran. Attaché : collé au bord, sans débord, et le popup
        // descend de la barre à pleine largeur ; détaché : la carte se déplie.
        x: root.drawer ? (root.attached ? root.width - root.slide * root.contentWidth : root.shadowPad + (1 - root.slide) * (root.contentWidth + root.shadowPad)) : root.centered ? (root.width - width) / 2 : root.width - (root.attached ? 0 : Theme.panelMarginRight) - width
        y: root.drawer || root.attached ? 0 : Theme.panelMarginTop - Theme.barHeight
        width: root.drawer ? root.contentWidth + (root.attached ? 0 : Theme.panelRadius) : root.attached ? root.contentWidth : root.contentWidth * (0.94 + 0.06 * root.reveal)
        height: root.drawer ? root.height : root.attached ? root.fullHeight * root.reveal : root.fullHeight * (0.86 + 0.14 * root.reveal)
        clip: true
        visible: root.drawer ? root.slide > 0.001 : root.open || root.reveal > 0.01

        // Carte flottante (mode détaché)
        GlassSurface {
            anchors.fill: parent
            visible: !root.attached
            radius: Theme.panelRadius

            layer.enabled: Theme.shadows
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: Qt.rgba(0, 0, 0, Theme.dark ? 0.5 : 0.2)
                shadowBlur: 1
                shadowVerticalOffset: 6
                blurMax: 32
            }
        }

        // Contenu à sa taille finale, centré dans la carte qui se déplie
        FocusScope {
            x: root.drawer ? 0 : (card.width - root.contentWidth) / 2
            width: root.contentWidth
            height: root.fullHeight
            opacity: root.drawer ? 1 : root.reveal
            focus: true
            Keys.onEscapePressed: Panels.close()

            Flickable {
                id: flick

                x: Theme.panelPadding
                y: Theme.panelPadding
                width: root.contentWidth - 2 * Theme.panelPadding
                height: root.drawer ? root.height - 2 * Theme.panelPadding : Math.min(inner.implicitHeight, root.maxContentHeight)
                contentHeight: inner.implicitHeight
                interactive: contentHeight > height
                boundsBehavior: Flickable.StopAtBounds
                clip: true

                ColumnLayout {
                    id: inner

                    width: flick.width
                    spacing: Theme.gap
                }
            }
        }
    }
}

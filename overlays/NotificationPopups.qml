pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Wayland
import qs.components
import qs.config
import qs.services
import qs.theme

// Popups de notifications (SPEC §12) dans un coin (en haut à droite sous la barre par
// défaut, Paramètres → Notifications), masquées en DND. En bas, la plus récente est la
// plus proche du bord.
// Surface « blob » (BLOB_SPEC) : en haut, la pile est un seul élément qui descend de la
// barre, collé au bord de l'écran ; la barre dessine son fond (services/Surface.qml) et
// les notifications y sont des tuiles. Il grandit et se rétracte avec la pile. Sinon
// (en bas, réglage coupé, plein écran) : cartes de verre flottantes.
PanelWindow {
    id: root

    readonly property bool atTop: Config.state.notifPosition.startsWith("top")
    readonly property bool atLeft: Config.state.notifPosition.endsWith("left")
    readonly property bool attached: atTop && Surface.attachedOn(screen)
    readonly property int cardWidth: 360
    // Marge intérieure du blob autour des tuiles
    readonly property int pad: Theme.gap + 2
    // Masquées sous un panneau ouvert au même endroit : disparaissent sans se replier
    readonly property bool hiddenByPanel: Notifs.popups.length > 0 && !Notifs.popupsVisible

    screen: Panels.focusedScreen()
    anchors {
        top: root.atTop
        bottom: !root.atTop
        left: root.atLeft
        right: !root.atLeft
    }
    margins.top: atTop ? Theme.barHeight : 0
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: attached ? cardWidth + 2 * pad : cardWidth + Theme.panelMarginRight + 24
    implicitHeight: Math.max(1, attached ? list.contentHeight + 2 * pad + 24 : list.y + list.contentHeight + 24)
    color: "transparent"

    // Régions floutées des cartes affichées (mode flottant : chaque carte enregistre la sienne)
    property list<Region> blurs

    WlrLayershell.namespace: "frost-notifications"
    WlrLayershell.layer: WlrLayer.Overlay

    mask: Region {
        item: root.attached ? (stack.height > 0.5 ? stack : null) : (Notifs.popupsVisible ? list : null)
    }
    BackgroundEffect.blurRegion: Region {
        regions: !root.attached && Notifs.popupsVisible ? root.blurs : []
    }

    // Fond du blob, dessiné par la barre à la géométrie animée de la pile
    SurfaceItem {
        readonly property real sw: root.screen?.width ?? 0

        screen: root.screen
        active: root.attached && stack.height > 0.5
        opening: Notifs.popupsVisible
        x: root.atLeft ? 0 : sw - stack.width
        y: Theme.barHeight
        width: stack.width
        height: stack.height
        radius: Theme.panelRadius
    }

    // Conteneur : en mode attaché, il prend la hauteur de la pile (animée) et coupe le
    // contenu pendant qu'il grandit ou se rétracte dans la barre
    Item {
        id: stack

        readonly property real target: root.attached && Notifs.popupsVisible && list.contentHeight > 0 ? list.contentHeight + 2 * root.pad : 0

        x: root.attached ? (root.atLeft ? 0 : root.width - width) : 0
        y: 0
        width: root.attached ? root.cardWidth + 2 * root.pad : root.width
        height: root.attached ? target : root.height
        clip: root.attached

        Behavior on height {
            enabled: root.attached && !root.hiddenByPanel

            NumberAnimation {
                duration: Theme.durNormal
                easing.type: Theme.easing
            }
        }

        ListView {
            id: list

            x: root.attached ? root.pad : root.atLeft ? Theme.panelMarginRight : root.width - Theme.panelMarginRight - width
            y: root.attached ? root.pad : root.atTop ? Theme.panelMarginTop - Theme.barHeight : 0
            width: root.cardWidth
            height: contentHeight
            visible: root.attached ? stack.height > 0.5 : Notifs.popupsVisible
            spacing: root.attached ? Theme.gap : Theme.gap + 4
            interactive: false
            verticalLayoutDirection: root.atTop ? ListView.TopToBottom : ListView.BottomToTop

            model: ScriptModel {
                values: Notifs.popups
            }

            // Flottant : glissement latéral, sans fondu sur la carte (le flou ne suivrait pas ;
            // le contenu, lui, apparaît en fondu).
            // Attaché : la nouvelle tuile sort de la barre (coupée par le blob) pendant que
            // les autres descendent, sans jamais se superposer.
            add: Transition {
                id: addTransition

                NumberAnimation {
                    property: "x"
                    from: root.attached ? 0 : root.atLeft ? -24 : 24
                    to: 0
                    duration: Theme.durNormal
                    easing.type: Theme.easing
                }

                NumberAnimation {
                    property: "y"
                    from: addTransition.ViewTransition.destination.y - (root.attached ? addTransition.ViewTransition.item.height + root.pad : 0)
                    to: addTransition.ViewTransition.destination.y
                    duration: Theme.durNormal
                    easing.type: Theme.easing
                }
            }
            // Flottant : les cartes déjà affichées se décalent d'un coup (un glissement les
            // ferait passer sous la nouvelle carte, deux couches de verre superposées).
            // Attaché : des tuiles sans flou propre, elles glissent pendant que le blob grandit.
            displaced: Transition {
                enabled: root.attached

                NumberAnimation {
                    property: "y"
                    duration: Theme.durNormal
                    easing.type: Theme.easing
                }
            }

            delegate: NotificationCard {
                id: card

                required property var modelData

                width: ListView.view.width
                notif: modelData
                popup: true
                tile: root.attached

                Region {
                    id: blurArea

                    item: card
                    radius: Theme.tileRadius + 2
                }

                Component.onCompleted: root.blurs = Array.from(root.blurs).concat([blurArea])
                Component.onDestruction: root.blurs = Array.from(root.blurs).filter(r => r !== blurArea)

                // Survol : le délai est suspendu ; rien si la notification a été détruite
                Timer {
                    running: card.notif !== null && !card.containsMouse && card.notif.urgency !== NotificationUrgency.Critical
                    interval: Notifs.popupTimeout(card.notif)
                    onTriggered: Notifs.popupExpired(card.notif)
                }
            }
        }
    }
}

import QtQuick
import Quickshell
import qs.components
import qs.services
import qs.theme

// Groupe de statut (SPEC §5.9) : un seul bouton qui ouvre le centre de contrôle.
// N'affiche que ce qui est pertinent.
BarButton {
    id: root

    required property ShellScreen screen

    spacing: 9
    padding: 10
    highlighted: Panels.isOpen("control", screen)
    onClicked: Panels.toggle("control", screen)

    Icon {
        visible: !Modes.isDefault && Modes.current !== null
        name: Modes.current?.icon ?? ""
        color: Theme.accentText
    }

    Icon {
        visible: NightLight.enabled
        name: "moon"
    }

    Icon {
        visible: Idle.caffeine
        name: "coffee"
    }

    Icon {
        visible: Network.available
        name: Network.icon
        color: Network.connected ? Theme.fg2 : Theme.sub
        opacity: Network.connected ? 1 : 0.6
    }

    // VPN : bouclier tant qu'il protège ; rouge quand le kill switch bloque Internet
    Icon {
        visible: Vpn.active || Vpn.blocking
        name: Vpn.icon
        color: Vpn.blocking ? Theme.danger : Vpn.connected ? Theme.fg2 : Theme.sub
        opacity: Vpn.connected || Vpn.blocking ? 1 : 0.6
    }

    Icon {
        visible: Bluetooth.enabled
        name: Bluetooth.connectedCount > 0 ? "bluetooth-connected" : "bluetooth"
    }

    Icon {
        visible: Audio.ready
        name: Audio.icon
    }

    // Micro : seulement pendant qu'une appli l'utilise (barré s'il est coupé)
    Icon {
        visible: Audio.micInUse
        name: Audio.micMuted ? "mic-off" : "mic"
        color: Audio.micMuted ? Theme.sub : Theme.danger
    }

    Icon {
        visible: Battery.available
        name: Battery.icon
        color: Battery.percent <= 15 && !Battery.charging ? Theme.danger : Theme.fg2
    }

    StyledText {
        visible: Battery.available
        text: `${Battery.percent} %`
        color: Theme.fg2
        font.family: Theme.fontMono
        font.pixelSize: Theme.fontSizeSmall
    }

    Icon {
        visible: Notifs.dnd
        name: "bell-off"
    }

    Rectangle {
        visible: !Notifs.dnd && Notifs.count > 0
        implicitWidth: Math.max(16, badge.implicitWidth + 8)
        implicitHeight: 16
        radius: 8
        color: Theme.accent

        StyledText {
            id: badge

            anchors.centerIn: parent
            text: Notifs.count > 99 ? "99+" : Notifs.count
            color: Theme.textOnAccent
            font.family: Theme.fontMono
            font.pixelSize: 10
            font.weight: Font.Bold
        }
    }
}

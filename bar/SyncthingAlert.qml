import QtQuick
import Quickshell
import qs.components
import qs.config
import qs.services
import qs.theme

// Fichiers synchronisés : rien tant que tout va bien, y compris pendant une synchro ou en
// pause. Une icône seulement si quelque chose demande une action : erreur (rouge),
// conflit ou invitation. Clic : Paramètres → Fichiers synchronisés.
BarButton {
    id: root

    required property ShellScreen screen

    visible: Config.state.showSyncthing && Syncthing.needsAttention
    icon: Syncthing.hasErrors ? "triangle-alert" : "folder-sync"
    iconColor: Syncthing.hasErrors ? Theme.danger : Theme.fg2
    highlighted: Panels.isOpen("settings", screen)
    onClicked: Panels.showSettings("syncthing")

    Tooltip {
        target: root
        hovered: root.containsMouse
        text: Syncthing.attention
    }
}

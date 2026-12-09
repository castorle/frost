import QtQuick
import Quickshell
import qs.components
import qs.services
import qs.theme

// Mises à jour disponibles (paquets, +1 si le rice en a) : icône et nombre, seulement
// s'il y en a ; clic : panneau
BarButton {
    id: root

    required property ShellScreen screen

    visible: Updates.total > 0 || Updates.upgrading || Updates.riceUpdating
    icon: "package"
    iconColor: Theme.accentText
    text: Updates.upgrading || Updates.riceUpdating ? "…" : String(Updates.total)
    textColor: Theme.fg2
    mono: true
    highlighted: Panels.isOpen("updates", screen)
    onClicked: Panels.toggle("updates", screen)
}

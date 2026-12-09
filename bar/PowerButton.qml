import Quickshell
import qs.components
import qs.services

BarButton {
    required property ShellScreen screen

    icon: "power"
    highlighted: Panels.isOpen("session", screen)
    onClicked: Panels.toggle("session", screen)
}

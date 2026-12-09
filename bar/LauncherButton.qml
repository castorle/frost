import Quickshell
import qs.components
import qs.config
import qs.services
import qs.theme

BarButton {
    required property ShellScreen screen

    icon: Config.state.launcherIcon
    iconColor: Theme.accentText
    onClicked: Panels.toggle("launcher", screen)
}

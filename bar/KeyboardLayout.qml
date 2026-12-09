import qs.components
import qs.config
import qs.services
import qs.theme

// « FR » / « US », clic pour basculer (SPEC §5.6)
BarButton {
    visible: Config.state.showKeyboard && Keyboard.available
    text: Keyboard.layout
    textColor: Theme.fg2
    onClicked: Keyboard.toggle()
}

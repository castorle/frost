import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.components
import qs.services
import qs.theme

// Toast (SPEC §7) : confirmation d'une action, en bas au centre, ~3 s.
// Remonte au-dessus de l'OSD quand les deux sont affichés.
PanelWindow {
    id: root

    property bool shown: false

    screen: Panels.focusedScreen()
    anchors.bottom: true
    margins.bottom: Feedback.osdVisible ? 104 : 48
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: pill.fullWidth + 40
    implicitHeight: 84
    color: "transparent"

    WlrLayershell.namespace: "frost-toast"
    WlrLayershell.layer: WlrLayer.Overlay

    mask: Region {}
    // Flou seulement sous la pilule visible
    BackgroundEffect.blurRegion: Region {
        item: pill.visible ? pill : null
        radius: pill.radius
    }

    Component.onCompleted: shown = true

    Pill {
        id: pill

        anchors.centerIn: parent
        visibleState: root.shown && Feedback.toastVisible

        RowLayout {
            spacing: 10

            Icon {
                visible: Feedback.toastIcon !== ""
                name: Feedback.toastIcon
                size: 16
                color: Theme.accentText
            }

            StyledText {
                Layout.maximumWidth: 420
                text: Feedback.toastText
                elide: Text.ElideRight
            }
        }
    }
}

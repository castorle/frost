import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.components
import qs.services
import qs.theme

// OSD (SPEC §7) : pilule en bas au centre, icône + barre + %, ~1,4 s.
PanelWindow {
    id: root

    property bool shown: false

    screen: Panels.focusedScreen()
    anchors.bottom: true
    margins.bottom: 48
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: pill.fullWidth + 40
    implicitHeight: 84
    color: "transparent"

    WlrLayershell.namespace: "frost-osd"
    WlrLayershell.layer: WlrLayer.Overlay

    // Ne capte aucun clic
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
        visibleState: root.shown && Feedback.osdVisible

        RowLayout {
            spacing: 12

            Icon {
                name: Feedback.osdIcon
                size: 18
                color: Theme.fg
            }

            Rectangle {
                Layout.preferredWidth: 160
                Layout.preferredHeight: 6
                radius: 3
                color: Theme.soft2

                Rectangle {
                    width: Math.max(height, parent.width * Math.min(1, Feedback.osdValue))
                    height: parent.height
                    radius: 3
                    color: Theme.accent

                    Behavior on width {
                        NumberAnimation {
                            duration: Theme.durFast
                            easing.type: Theme.easing
                        }
                    }
                }
            }

            StyledText {
                Layout.preferredWidth: 40
                horizontalAlignment: Text.AlignRight
                text: `${Math.round(Feedback.osdValue * 100)} %`
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeSmall + 1
            }
        }
    }
}

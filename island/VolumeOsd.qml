import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.components
import qs.services
import qs.theme

// Volume du lecteur réglé à la molette sur la pilule, îlot fermé : petite pilule juste
// sous la barre, ~1 s. Ne capte aucun clic. Surface « blob » : onglet qui descend de la
// barre, fond dessiné par celle-ci (services/Surface.qml).
PanelWindow {
    id: root

    property bool shown: false
    readonly property bool attached: Surface.attachedOn(screen)

    screen: Island.osdScreen ?? Panels.focusedScreen()
    anchors.top: true
    margins.top: Theme.barHeight
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: pill.fullWidth + 40
    implicitHeight: 6 + 44 + 20
    color: "transparent"

    WlrLayershell.namespace: "frost-osd"
    WlrLayershell.layer: WlrLayer.Overlay

    mask: Region {}
    BackgroundEffect.blurRegion: Region {
        item: pill.visible && !root.attached ? pill : null
        radius: pill.radius
    }

    SurfaceItem {
        screen: root.screen
        active: root.attached && pill.visible
        opening: pill.visibleState
        x: ((root.screen?.width ?? root.width) - pill.width) / 2
        y: Theme.barHeight
        width: pill.width
        height: pill.height
        radius: pill.fullHeight / 2
    }

    Component.onCompleted: shown = true

    Pill {
        id: pill

        anchors.horizontalCenter: parent.horizontalCenter
        y: root.attached ? 0 : 6
        attached: root.attached
        visibleState: root.shown && Island.osdVisible

        RowLayout {
            spacing: 10

            Icon {
                name: Audio.volumeIcon(Island.osdValue, false)
                size: 16
                color: Theme.fg
            }

            Rectangle {
                Layout.preferredWidth: 120
                Layout.preferredHeight: 5
                radius: 2.5
                color: Theme.soft2

                Rectangle {
                    width: Math.max(height, parent.width * Math.min(1, Island.osdValue))
                    height: parent.height
                    radius: 2.5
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
                Layout.preferredWidth: 36
                horizontalAlignment: Text.AlignRight
                text: `${Math.round(Island.osdValue * 100)} %`
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeSmall
            }
        }
    }
}

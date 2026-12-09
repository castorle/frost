import QtQuick
import qs.components
import qs.services
import qs.theme

// Pendant un enregistrement (SPEC §5.8) : point rouge clignotant + chrono ; clic = arrêter.
BarButton {
    visible: Recorder.recording
    onClicked: Recorder.stop()

    Rectangle {
        implicitWidth: 8
        implicitHeight: 8
        radius: 4
        color: Theme.danger

        SequentialAnimation on opacity {
            running: Recorder.recording
            loops: Animation.Infinite

            NumberAnimation {
                to: 0.25
                duration: 600
            }
            NumberAnimation {
                to: 1
                duration: 600
            }
        }
    }

    StyledText {
        text: Recorder.clock
        color: Theme.danger
        font.family: Theme.fontMono
    }
}

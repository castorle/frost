import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services
import qs.theme

// Sous-page Enregistrement : zone, audio système, micro, démarrer / arrêter.
ColumnLayout {
    id: root

    // Intégrée à la fenêtre Paramètres : pas de retour ni de titre
    property bool embedded: false

    signal back

    spacing: 10

    PageHeader {
        compact: root.embedded
        title: "Enregistrement"
        onBack: root.back()
    }

    SectionTitle {
        text: "Zone"
    }

    Segmented {
        Layout.fillWidth: true
        enabled: !Recorder.recording
        model: [{ id: "screen", label: "Écran entier" }, { id: "region", label: "Sélection" }]
        current: Recorder.target
        onSelected: id => Recorder.target = id
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 4

        StyledText {
            Layout.fillWidth: true
            text: "Audio système"
        }

        Switch {
            checked: Recorder.systemAudio
            enabled: !Recorder.recording
            onToggled: Recorder.systemAudio = !Recorder.systemAudio
        }
    }

    RowLayout {
        Layout.fillWidth: true

        StyledText {
            Layout.fillWidth: true
            text: "Micro"
        }

        Switch {
            checked: Recorder.mic
            enabled: !Recorder.recording
            onToggled: Recorder.mic = !Recorder.mic
        }
    }

    StyledText {
        Layout.fillWidth: true
        text: `gpu-screen-recorder (encodage GPU), MP4 60 i/s dans ${Recorder.dir.replace(/^\/home\/[^/]+/, "~")}`
        color: Theme.muted
        font.pixelSize: Theme.fontSizeSmall
        font.weight: Font.Medium
        wrapMode: Text.Wrap
    }

    TextButton {
        Layout.alignment: Qt.AlignRight
        primary: !Recorder.recording
        danger: Recorder.recording
        icon: Recorder.recording ? "circle-dot" : "video"
        text: Recorder.recording ? `Arrêter (${Recorder.clock})` : "Démarrer"
        onClicked: Recorder.toggle()
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Widgets
import qs.components
import qs.services
import qs.theme

// Sous-page Audio : volume général, sortie, entrée, volume par application.
ColumnLayout {
    id: root

    // Intégrée à la fenêtre Paramètres : pas de retour ni de titre
    property bool embedded: false

    signal back

    spacing: Theme.gap

    // Lie les flux pour lire et régler leur volume, seulement tant que la page est ouverte
    PwObjectTracker {
        objects: Audio.streams
    }

    PageHeader {
        compact: root.embedded
        title: "Audio"
        onBack: root.back()
    }

    VolumeRow {}

    SectionTitle {
        text: "Sortie"
    }

    Repeater {
        model: Audio.sinks

        delegate: ListRow {
            required property PwNode modelData

            icon: Audio.deviceIcon(modelData)
            title: Audio.nodeName(modelData)
            highlighted: modelData === Audio.sink
            onClicked: Audio.setSink(modelData)
        }
    }

    SectionTitle {
        text: "Entrée"

        IconButton {
            visible: Audio.micAvailable
            icon: Audio.micMuted ? "mic-off" : "mic"
            iconColor: Audio.micMuted ? Theme.danger : Theme.fg2
            onClicked: Audio.toggleMic()
        }
    }

    Repeater {
        model: Audio.sources

        delegate: ListRow {
            required property PwNode modelData

            icon: "mic"
            title: Audio.nodeName(modelData)
            highlighted: modelData === Audio.source
            onClicked: Audio.setSource(modelData)
        }
    }

    SectionTitle {
        text: "Applications"
    }

    StyledText {
        Layout.leftMargin: 12
        visible: Audio.streams.length === 0
        text: "Aucune application ne joue de son"
        color: Theme.muted
        font.weight: Font.Medium
    }

    Repeater {
        model: Audio.streams

        delegate: RowLayout {
            id: stream

            required property PwNode modelData

            Layout.fillWidth: true
            Layout.leftMargin: 6
            spacing: 10

            IconImage {
                implicitSize: 20
                source: Audio.appIcon(stream.modelData)
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                StyledText {
                    Layout.fillWidth: true
                    text: Audio.appName(stream.modelData)
                    font.pixelSize: Theme.fontSizeSmall + 1
                    elide: Text.ElideRight
                }

                Slider {
                    Layout.fillWidth: true
                    value: stream.modelData.audio?.volume ?? 0
                    onMoved: v => {
                        if (stream.modelData.audio)
                            stream.modelData.audio.volume = v;
                    }
                }
            }

            StyledText {
                Layout.preferredWidth: 40
                horizontalAlignment: Text.AlignRight
                text: `${Math.round((stream.modelData.audio?.volume ?? 0) * 100)} %`
                color: Theme.fg2
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeSmall
            }
        }
    }
}

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services
import qs.theme

// Volume de la sortie par défaut : icône (sourdine), slider, %, flèche optionnelle.
RowLayout {
    id: root

    property bool hasPage: false

    signal pageRequested

    Layout.fillWidth: true
    visible: Audio.ready
    spacing: 6

    IconButton {
        icon: Audio.icon
        onClicked: Audio.toggleMute()
    }

    Slider {
        Layout.fillWidth: true
        value: Audio.muted ? 0 : Audio.volume
        onMoved: v => Audio.setVolume(v)
    }

    StyledText {
        Layout.preferredWidth: 40
        horizontalAlignment: Text.AlignRight
        text: `${Math.round((Audio.muted ? 0 : Audio.volume) * 100)} %`
        color: Theme.fg2
        font.family: Theme.fontMono
        font.pixelSize: Theme.fontSizeSmall
    }

    IconButton {
        visible: root.hasPage
        icon: "chevron-right"
        onClicked: root.pageRequested()
    }
}

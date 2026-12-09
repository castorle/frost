import QtQuick
import QtQuick.Layouts
import qs.theme

// Slider sur une plage quelconque avec pas et valeur affichée.
RowLayout {
    id: root

    property real from: 0
    property real to: 1
    property real step: 0.01
    property real value: 0
    // Mise en forme de la valeur affichée
    property var format: v => String(v)

    signal moved(real value)

    spacing: 10

    Slider {
        Layout.preferredWidth: 200
        value: (root.value - root.from) / (root.to - root.from)
        onMoved: v => {
            const raw = root.from + v * (root.to - root.from);
            const snapped = Math.round(raw / root.step) * root.step;
            root.moved(Number(snapped.toFixed(4)));
        }
    }

    StyledText {
        Layout.preferredWidth: 52
        horizontalAlignment: Text.AlignRight
        text: root.format(root.value)
        color: Theme.fg2
        font.family: Theme.fontMono
        font.pixelSize: Theme.fontSizeSmall
    }
}

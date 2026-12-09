import QtQuick
import QtQuick.Layouts
import qs.theme

// En-tête de sous-page : retour + titre ; les enfants s'ajoutent à droite.
// `compact` (page intégrée aux Paramètres) : seulement les éléments de droite.
RowLayout {
    id: root

    property string title
    property bool compact: false
    default property alias trailing: trail.data

    signal back

    Layout.fillWidth: true
    visible: !compact || trail.children.length > 0
    spacing: 6

    IconButton {
        visible: !root.compact
        icon: "arrow-left"
        onClicked: root.back()
    }

    StyledText {
        Layout.fillWidth: true
        visible: !root.compact
        text: root.title
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Font.Bold
    }

    Item {
        Layout.fillWidth: true
        visible: root.compact
    }

    RowLayout {
        id: trail

        spacing: 6
    }
}

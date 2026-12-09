import QtQuick
import QtQuick.Layouts
import qs.theme

// Titre de section en capitales (couleur `sub`) ; les enfants s'ajoutent à droite.
RowLayout {
    id: root

    property string text
    default property alias trailing: trail.data

    Layout.fillWidth: true
    Layout.topMargin: 4

    StyledText {
        Layout.fillWidth: true
        text: root.text.toUpperCase()
        color: Theme.sub
        font.pixelSize: Theme.fontSizeSmall
        font.weight: Font.ExtraBold
        font.letterSpacing: 0.8
    }

    RowLayout {
        id: trail

        spacing: 6
    }
}

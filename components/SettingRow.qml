import QtQuick
import QtQuick.Layouts
import qs.theme

// Ligne de réglage : titre, description, contrôle à droite (enfants).
RowLayout {
    id: root

    property string title
    property string description: ""
    default property alias control: holder.data

    Layout.fillWidth: true
    Layout.minimumHeight: 46
    spacing: 16

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 1

        StyledText {
            Layout.fillWidth: true
            text: root.title
            elide: Text.ElideRight
        }

        StyledText {
            Layout.fillWidth: true
            visible: root.description !== ""
            text: root.description
            color: Theme.muted
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.Medium
            wrapMode: Text.Wrap
        }
    }

    RowLayout {
        id: holder

        spacing: 8
    }
}

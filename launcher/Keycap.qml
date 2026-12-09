import QtQuick
import qs.components
import qs.theme

// Touche de clavier stylisée (aides en pied du launcher, préfixes).
Rectangle {
    property string text

    implicitWidth: Math.max(implicitHeight, label.implicitWidth + 10)
    implicitHeight: 20
    radius: 5
    color: Theme.soft2
    border.width: 1
    border.color: Theme.line

    StyledText {
        id: label

        anchors.centerIn: parent
        text: parent.text
        color: Theme.fg2
        font.family: Theme.fontMono
        font.pixelSize: Theme.fontSizeSmall
        font.weight: Font.Bold
    }
}

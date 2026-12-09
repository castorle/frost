import QtQuick
import QtQuick.Layouts
import qs.components
import qs.theme

// Texte d'aide discret sous une ligne (pages des Paramètres)
StyledText {
    Layout.fillWidth: true
    color: Theme.muted
    font.pixelSize: Theme.fontSizeSmall
    font.weight: Font.Medium
    wrapMode: Text.Wrap
}

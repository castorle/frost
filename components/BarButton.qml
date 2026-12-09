import QtQuick
import QtQuick.Layouts
import qs.theme

// Bouton de barre : 28 px de haut, rayon 8, fond au survol. Icône et/ou texte,
// les enfants supplémentaires s'ajoutent à la suite dans la rangée.
MouseArea {
    id: root

    property string icon: ""
    property string text: ""
    property color iconColor: Theme.fg2
    property color textColor: Theme.fg
    property bool mono: false
    property bool highlighted: false
    property real padding: 8
    property real spacing: 6
    default property alias content: row.data

    implicitWidth: row.implicitWidth + 2 * padding
    implicitHeight: Theme.barButtonHeight
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    // Pastille de verre au survol, plus marquée quand le panneau associé est ouvert
    Rectangle {
        anchors.fill: parent
        radius: Theme.barButtonRadius
        color: root.pressed ? Theme.soft2 : root.highlighted ? Theme.hover : root.containsMouse ? Theme.soft : "transparent"
        border.width: root.highlighted || root.containsMouse ? 1 : 0
        border.color: root.highlighted ? Theme.alpha(Theme.glassEdge, 0.35) : Theme.line

        Behavior on color {
            ColorAnimation {
                duration: Theme.durFast
                easing.type: Theme.easing
            }
        }
    }

    RowLayout {
        id: row

        anchors.centerIn: parent
        spacing: root.spacing

        Icon {
            visible: root.icon !== ""
            name: root.icon
            color: root.iconColor
        }

        StyledText {
            visible: root.text !== ""
            text: root.text
            color: root.textColor
            font.family: root.mono ? Theme.fontMono : Theme.fontUi
        }
    }
}

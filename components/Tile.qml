import QtQuick
import QtQuick.Layouts
import qs.theme

// Tuile du centre de contrôle (SPEC §6) : 58 px, rayon 14, remplie d'accent si active.
// Clic sur le corps = action rapide ; la flèche (hasPage) ouvre la sous-page.
// `wide` : bandeau sur toute la largeur de la grille, avec un détail à droite (drapeau
// et lieu du VPN). Une tuile seule sur sa ligne s'élargit aussi (grille de MainPage).
MouseArea {
    id: root

    property string icon
    property string title
    property string subtitle
    property bool active: false
    property bool hasPage: false
    property bool wide: false
    property string emoji: ""
    property string detail: ""
    property bool detailMuted: false
    readonly property color ink: active ? Theme.textOnAccent : Theme.fg
    readonly property color inkSub: active ? Theme.alpha(Theme.textOnAccent, 0.72) : Theme.muted

    signal pageRequested

    Layout.fillWidth: true
    Layout.preferredWidth: 1
    Layout.columnSpan: wide || (parent?.spanned ?? []).indexOf(root) !== -1 ? 2 : 1
    implicitHeight: Theme.tileHeight
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    Rectangle {
        anchors.fill: parent
        radius: Theme.tileRadius
        color: root.active ? (root.containsMouse ? Qt.lighter(Theme.accent, 1.06) : Theme.accent) : root.containsMouse ? Theme.hover : Theme.soft
        border.width: root.active ? 0 : 1
        border.color: Theme.line

        Behavior on color {
            ColorAnimation {
                duration: Theme.durFast
                easing.type: Theme.easing
            }
        }
    }

    RowLayout {
        anchors {
            fill: parent
            leftMargin: 14
            rightMargin: root.hasPage ? 6 : 14
        }
        spacing: 10

        Icon {
            name: root.icon
            size: 18
            color: root.ink
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1

            StyledText {
                Layout.fillWidth: true
                text: root.title
                color: root.ink
                font.weight: Font.Bold
                elide: Text.ElideRight
            }

            StyledText {
                Layout.fillWidth: true
                visible: root.subtitle !== ""
                text: root.subtitle
                color: root.inkSub
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
                elide: Text.ElideRight
            }
        }

        // Bandeau : détail à droite (drapeau, lieu)
        RowLayout {
            visible: root.wide && root.detail !== ""
            spacing: 7

            StyledText {
                visible: root.emoji !== ""
                text: root.emoji
                font.pixelSize: 17
            }

            StyledText {
                Layout.maximumWidth: root.width * 0.5
                text: root.detail
                color: root.detailMuted ? root.inkSub : root.ink
                font.weight: Font.Bold
                elide: Text.ElideRight
            }
        }

        MouseArea {
            id: arrow

            visible: root.hasPage
            Layout.preferredWidth: 30
            Layout.preferredHeight: 42
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.pageRequested()

            Rectangle {
                anchors.fill: parent
                radius: 10
                color: arrow.containsMouse ? (root.active ? Theme.alpha(Theme.textOnAccent, 0.12) : Theme.hover) : "transparent"
            }

            Icon {
                anchors.centerIn: parent
                name: "chevron-right"
                color: root.ink
            }
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.theme

// Carte des Paramètres : titre et explication facultatifs au-dessus, lignes (enfants)
// sur un fond léger, séparées par un filet. `actions` : boutons à droite du titre.
ColumnLayout {
    id: root

    property string title: ""
    property string description: ""
    default property alias content: body.data
    property alias actions: trail.data

    // Lignes affichées (les Repeater, vides, n'en sont pas)
    readonly property var rows: Array.prototype.filter.call(body.visibleChildren, c => c.height > 0)

    Layout.fillWidth: true
    spacing: 6

    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 4
        visible: root.title !== "" || trail.children.length > 0

        StyledText {
            Layout.fillWidth: true
            text: root.title.toUpperCase()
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

    StyledText {
        Layout.fillWidth: true
        Layout.leftMargin: 4
        Layout.rightMargin: 4
        visible: root.description !== ""
        text: root.description
        color: Theme.muted
        font.pixelSize: Theme.fontSizeSmall
        font.weight: Font.Medium
        wrapMode: Text.Wrap
    }

    Rectangle {
        id: box

        Layout.fillWidth: true
        // Pas de `visible` : il masquerait les lignes, dont il dépend (boucle)
        implicitHeight: root.rows.length > 0 ? body.implicitHeight + 12 : 0
        opacity: root.rows.length > 0 ? 1 : 0
        radius: Theme.tileRadius + 2
        color: Theme.soft
        border.width: 1
        border.color: Theme.line

        ColumnLayout {
            id: body

            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                leftMargin: 14
                rightMargin: 10
                topMargin: 6
            }
            spacing: 6
        }

        Repeater {
            model: Math.max(0, root.rows.length - 1)

            delegate: Rectangle {
                required property int index

                x: 14
                y: body.y + root.rows[index + 1].y - 3
                width: box.width - 28
                height: 1
                color: Theme.line
            }
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.theme

// Choix exclusif en pilules : model = [{ id, label }].
RowLayout {
    id: root

    property var model: []
    property var current

    signal selected(var id)

    spacing: 4

    Repeater {
        model: root.model

        delegate: TextButton {
            required property var modelData

            Layout.fillWidth: true
            text: modelData.label
            primary: modelData.id === root.current
            onClicked: root.selected(modelData.id)
        }
    }
}

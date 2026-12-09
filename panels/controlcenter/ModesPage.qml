pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services
import qs.theme

// Sous-page Mode : liste des modes avec description et coche (SPEC §8).
ColumnLayout {
    id: root

    // Intégrée à la fenêtre Paramètres : pas de retour ni de titre
    property bool embedded: false

    signal back

    spacing: Theme.gap

    PageHeader {
        compact: root.embedded
        title: Modes.label
        onBack: root.back()
    }

    Repeater {
        model: Modes.list

        delegate: ListRow {
            id: row

            required property var modelData

            implicitHeight: 54
            icon: modelData.icon
            title: modelData.name
            subtitle: modelData.description
            highlighted: modelData === Modes.current
            onClicked: Modes.set(modelData.id)

            Icon {
                visible: row.highlighted
                name: "check"
                color: Theme.accentText
            }
        }
    }
}

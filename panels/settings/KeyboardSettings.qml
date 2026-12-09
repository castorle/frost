pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.components
import qs.config
import qs.launcher
import qs.panels.controlcenter
import qs.services
import qs.theme

// Paramètres → Appareils → Clavier (sorti de panels/Settings.qml).
// `root.s` et `root.go()` gardent le sens qu'ils avaient dans la fenêtre : la page
// les reçoit de `settings` (la fenêtre Paramètres).
Section {
    id: root

    required property var settings
    readonly property var s: Config.state

    function go(id: string): void {
        settings.go(id);
    }

    property string layoutFilter: ""

    Component.onCompleted: Keyboard.loadCatalog()

    SettingsCard {
        title: "Dispositions"
        description: "Alt + Maj passe à la suivante ; la première est celle du démarrage. Clic : l'utiliser maintenant."

        Repeater {
            model: Keyboard.layouts

            delegate: ListRow {
                id: kbRow

                required property var modelData
                required property int index

                Layout.fillWidth: true
                icon: "keyboard"
                title: Keyboard.describe(modelData)
                subtitle: (modelData.variant ? `${modelData.layout} · ${modelData.variant}` : modelData.layout) + (index === 0 ? " · au démarrage" : "")
                highlighted: index === Keyboard.activeIndex
                onClicked: Keyboard.select(index)

                IconButton {
                    visible: kbRow.index > 0
                    icon: "chevron-up"
                    onClicked: Keyboard.raiseLayout(kbRow.index)
                }

                IconButton {
                    visible: Keyboard.layouts.length > 1
                    icon: "x"
                    onClicked: Keyboard.removeLayout(kbRow.index)
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.topMargin: 2
            Layout.bottomMargin: 4
            visible: Keyboard.layouts.length < 4
            spacing: 2

            InputField {
                Layout.fillWidth: true
                placeholder: "Ajouter une disposition (français, bépo, dvorak…)"
                onTextChanged: root.layoutFilter = text
            }

            Repeater {
                model: {
                    const q = root.layoutFilter.trim().toLowerCase();
                    if (q.length < 2)
                        return [];
                    return Keyboard.catalog.filter(c => c.name.toLowerCase().includes(q) || c.layout === q || c.variant.toLowerCase() === q).slice(0, 8);
                }

                delegate: ListRow {
                    required property var modelData

                    Layout.fillWidth: true
                    icon: "plus"
                    title: modelData.name
                    subtitle: modelData.variant ? `${modelData.layout} · ${modelData.variant}` : modelData.layout
                    onClicked: Keyboard.addLayout(modelData)
                }
            }
        }
    }

    SettingsCard {
        title: "Touches"

        Repeater {
            model: Keyboard.optionChoices

            delegate: SettingRow {
                id: kbOption

                required property var modelData

                title: modelData.title
                description: modelData.group === "compose" ? "Puis deux touches : e + ' → é, o + e → œ…" : "Échap est pratique dans vim et les jeux"

                Segmented {
                    Layout.preferredWidth: 340
                    model: kbOption.modelData.choices
                    current: Keyboard.optionOf(kbOption.modelData.group)
                    onSelected: id => Keyboard.setOption(kbOption.modelData.group, id)
                }
            }
        }

        SettingRow {
            title: "Raccourcis clavier"
            description: "Liste générée depuis Hyprland (Super + F1)"

            TextButton {
                icon: "keyboard"
                text: "Afficher"
                onClicked: Panels.show("keybinds", null)
            }
        }
    }
}

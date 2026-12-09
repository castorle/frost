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

// Paramètres → Bureau → Applis (sorti de panels/Settings.qml).
// `root.s` et `root.go()` gardent le sens qu'ils avaient dans la fenêtre : la page
// les reçoit de `settings` (la fenêtre Paramètres).
Section {
    id: root

    required property var settings
    readonly property var s: Config.state

    function go(id: string): void {
        settings.go(id);
    }

    property string filter: ""

    SettingsCard {
        title: "Applis par défaut"
        description: "Lancées par les raccourcis clavier"

        Repeater {
            model: Prefs.roles

            delegate: ChoiceChips {
                id: role

                required property var modelData

                title: modelData.label
                description: modelData.shortcut
                model: Prefs.candidates(modelData).map(c => ({ id: c.id, label: c.name }))
                current: Prefs.appId(modelData)
                onSelected: id => Prefs.setApp(role.modelData, id)
            }
        }
    }

    SettingsCard {
        title: "Recherche web"

        ChoiceChips {
            title: "Moteur de recherche"
            description: "Dernière ligne des résultats du lanceur, ou « ? » devant la recherche ; dans le navigateur choisi au-dessus"
            model: Search.engines.map(e => ({ id: e.id, label: e.label }))
            current: Search.engine.id
            onSelected: id => root.s.searchEngine = id
        }
    }

    SettingsCard {
        title: "Au démarrage"
        description: "Lancées à l'ouverture de session. Discord, Spotify et Obsidian vont dans leur workspace spécial."

        Repeater {
            model: root.s.autostart.map(id => Prefs.entry(id)).filter(e => e)

            delegate: ListRow {
                id: started

                required property var modelData

                Layout.fillWidth: true
                icon: "play"
                title: modelData.name
                subtitle: modelData.genericName || modelData.comment || ""
                cursorShape: Qt.ArrowCursor

                IconButton {
                    icon: "x"
                    onClicked: Prefs.toggleAutostart(started.modelData.id)
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.topMargin: 2
            Layout.bottomMargin: 4
            spacing: 2

            InputField {
                Layout.fillWidth: true
                placeholder: "Ajouter une appli…"
                onTextChanged: root.filter = text
            }

            Repeater {
                model: {
                    const q = root.filter.trim().toLowerCase();
                    if (q === "")
                        return [];
                    return Prefs.entries.filter(e => !e.noDisplay && !root.s.autostart.includes(e.id) && e.name.toLowerCase().includes(q)).slice(0, 6);
                }

                delegate: ListRow {
                    required property var modelData

                    Layout.fillWidth: true
                    icon: "plus"
                    title: modelData.name
                    subtitle: modelData.genericName || modelData.comment || ""
                    onClicked: Prefs.toggleAutostart(modelData.id)
                }
            }
        }
    }
}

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

// Paramètres → Personnalisation → Thème et fond d'écran (sorti de panels/Settings.qml).
// `root.s` et `root.go()` gardent le sens qu'ils avaient dans la fenêtre : la page
// les reçoit de `settings` (la fenêtre Paramètres).
Section {
    id: root

    required property var settings
    readonly property var s: Config.state

    function go(id: string): void {
        settings.go(id);
    }

    SettingsCard {
        title: "Couleurs"

        SettingRow {
            title: "Thème"
            description: Appearance.theme === "auto" ? "Auto : couleurs tirées du fond d'écran (matugen)" : "Couleur d'accent fixe"

            Repeater {
                model: [
                    { id: "auto", color: (Theme.generated ?? Theme.accents.mint).accent, label: "Auto" },
                    { id: "mint", color: Theme.accents.mint.accent, label: "Menthe" },
                    { id: "lavender", color: Theme.accents.lavender.accent, label: "Lavande" },
                    { id: "ocean", color: Theme.accents.ocean.accent, label: "Océan" },
                    { id: "peach", color: Theme.accents.peach.accent, label: "Pêche" }
                ]

                delegate: MouseArea {
                    id: swatch

                    required property var modelData
                    readonly property bool selected: Appearance.theme === modelData.id

                    implicitWidth: 30
                    implicitHeight: 30
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Appearance.setTheme(modelData.id)

                    Rectangle {
                        anchors.fill: parent
                        radius: 15
                        color: "transparent"
                        border.width: swatch.selected ? 2 : swatch.containsMouse ? 1 : 0
                        border.color: swatch.selected ? Theme.fg : Theme.fg2
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: 20
                        height: 20
                        radius: 10
                        color: swatch.modelData.color

                        Icon {
                            anchors.centerIn: parent
                            visible: swatch.modelData.id === "auto"
                            name: "sparkles"
                            size: 12
                            color: Theme.textOnAccent
                        }
                    }
                }
            }
        }

        SettingRow {
            title: "Mode"
            description: root.s.darkAuto ? "Clair le jour, sombre la nuit" : ""

            Segmented {
                Layout.preferredWidth: 300
                model: [{ id: true, label: "Sombre" }, { id: false, label: "Clair" }, { id: "auto", label: "Soleil" }]
                current: root.s.darkAuto ? "auto" : Appearance.dark
                onSelected: id => {
                    if (id === "auto") {
                        Appearance.setDarkAuto(true);
                    } else {
                        Appearance.setDarkAuto(false);
                        Appearance.setDark(id);
                    }
                }
            }
        }
    }

    SettingsCard {
        title: "Fond d'écran"

        SettingRow {
            title: "Fond d'écran"
            description: "Dossier Wallpapers, ou fond aléatoire Wallhaven"

            TextButton {
                icon: "image"
                text: "Choisir…"
                onClicked: Panels.show("wallpapers", null)
            }
        }

        ChoiceChips {
            title: "Fonds aléatoires"
            description: "Parmi les plus aimés de l'année sur Wallhaven, au moins à la taille de l'écran"
            model: [{ id: "", label: "Tous" }, { id: "landscape", label: "Paysages" }, { id: "space", label: "Espace" }, { id: "abstract", label: "Abstrait" }, { id: "minimalism", label: "Minimaliste" }, { id: "anime", label: "Anime" }, { id: "city night", label: "Ville de nuit" }, { id: "nature", label: "Nature" }]
            current: root.s.wallhavenTheme
            onSelected: id => root.s.wallhavenTheme = id
        }
    }

    SettingsCard {
        title: "Curseur et texte"

        ChoiceChips {
            title: "Thème du curseur"
            model: Design.cursorThemes.map(t => ({ id: t, label: t }))
            current: root.s.cursorTheme
            onSelected: id => Design.set("cursorTheme", id)
        }

        SettingRow {
            title: "Taille du curseur"

            Segmented {
                Layout.preferredWidth: 240
                model: [24, 32, 40, 48].map(v => ({ id: v, label: `${v}` }))
                current: root.s.cursorSize
                onSelected: id => Design.set("cursorSize", id)
            }
        }

        SettingRow {
            title: "Taille du texte"
            description: "Dans tout le shell"

            ValueSlider {
                from: 0.85
                to: 1.25
                step: 0.05
                value: root.s.fontScale
                format: v => `${Math.round(v * 100)} %`
                onMoved: v => Design.set("fontScale", v)
            }
        }
    }
}

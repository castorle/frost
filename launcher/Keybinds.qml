pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import qs.components
import qs.services
import qs.theme

// Liste des raccourcis (SPEC §9), générée depuis `hyprctl binds -j` : seuls les binds
// dont la description commence par Général, Fenêtres, Workspaces ou Outils.
FocusScope {
    id: root

    property var groups: ({})
    readonly property var codes: ({ 10: "&", 11: "é", 12: "\"", 13: "'", 14: "(", 15: "-", 16: "è", 17: "_", 18: "ç", 19: "à" })
    readonly property var names: ({ Return: "Entrée", Escape: "Échap", space: "Espace", Space: "Espace", TAB: "Tab", Tab: "Tab", SUPER_L: "Super", Print: "Impr", "mouse:272": "Clic gauche", "mouse:273": "Clic droit", Left: "←", Right: "→", Up: "↑", Down: "↓" })

    function keyName(b: var): string {
        if (b.key === "" && root.codes[b.keycode])
            return root.codes[b.keycode];
        return root.names[b.key] ?? (b.key.length === 1 ? b.key.toUpperCase() : b.key);
    }

    function combo(b: var): var {
        const key = keyName(b);
        if (key === "Super")
            return ["Super"];
        const mods = [];
        if (b.modmask & 64)
            mods.push("Super");
        if (b.modmask & 4)
            mods.push("Ctrl");
        if (b.modmask & 8)
            mods.push("Alt");
        if (b.modmask & 1)
            mods.push("Maj");
        return mods.concat([key]);
    }

    function build(binds: var): var {
        const out = {};
        for (const b of binds) {
            const m = /^(Général|Fenêtres|Workspaces|Outils): (.+)$/.exec(b.description ?? "");
            if (!m)
                continue;
            const list = out[m[1]] ?? (out[m[1]] = []);
            const keys = combo(b);
            const same = list.find(i => i.desc === m[2]);
            if (same) {
                same.combos.push(keys);
                continue;
            }
            // « Aller au workspace 1 » … « 6 » : une seule ligne, touches regroupées
            const num = /^(.*\D)(\d+)$/.exec(m[2]);
            const series = num ? list.find(i => i.base === num[1] && i.mods === keys.slice(0, -1).join("+")) : null;
            if (series) {
                series.last = num[2];
                series.desc = `${num[1]}${series.first} à ${series.last}`;
                series.combos[0][series.combos[0].length - 1] += `  ${keys[keys.length - 1]}`;
                continue;
            }
            list.push({ desc: m[2], combos: [keys], base: num ? num[1] : null, first: num ? num[2] : null, mods: keys.slice(0, -1).join("+") });
        }
        return out;
    }

    implicitHeight: column.implicitHeight
    focus: true
    Keys.onEscapePressed: Panels.close()

    Process {
        running: true
        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.groups = root.build(JSON.parse(text));
                } catch (e) {
                    console.warn("frost: hyprctl binds illisible :", e);
                }
            }
        }
    }

    ColumnLayout {
        id: column

        width: parent.width
        spacing: 8

        PageHeader {
            title: "Raccourcis clavier"
            onBack: Panels.show("launcher", null)
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(implicitHeight, 620)
            spacing: 20

            Repeater {
                model: [["Général", "Fenêtres"], ["Workspaces", "Outils"]]

                delegate: ColumnLayout {
                    id: col

                    required property var modelData

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.alignment: Qt.AlignTop
                    spacing: 4

                    Repeater {
                        model: col.modelData

                        delegate: ColumnLayout {
                            id: group

                            required property string modelData

                            Layout.fillWidth: true
                            spacing: 2

                            SectionTitle {
                                Layout.leftMargin: 6
                                text: group.modelData
                            }

                            Repeater {
                                model: root.groups[group.modelData] ?? []

                                delegate: RowLayout {
                                    id: line

                                    required property var modelData

                                    Layout.fillWidth: true
                                    Layout.leftMargin: 6
                                    Layout.preferredHeight: 28
                                    spacing: 8

                                    StyledText {
                                        Layout.fillWidth: true
                                        text: line.modelData.desc
                                        color: Theme.fg2
                                        font.pixelSize: Theme.fontSizeSmall + 1
                                        font.weight: Font.Medium
                                        elide: Text.ElideRight
                                    }

                                    Repeater {
                                        model: line.modelData.combos

                                        delegate: Row {
                                            id: combo

                                            required property var modelData
                                            required property int index

                                            spacing: 3

                                            StyledText {
                                                visible: combo.index > 0
                                                text: "/"
                                                color: Theme.muted
                                                font.pixelSize: Theme.fontSizeSmall
                                            }

                                            Repeater {
                                                model: combo.modelData

                                                delegate: Rectangle {
                                                    required property string modelData

                                                    width: keyText.implicitWidth + 12
                                                    height: 20
                                                    radius: 6
                                                    color: Theme.soft2

                                                    StyledText {
                                                        id: keyText

                                                        anchors.centerIn: parent
                                                        text: parent.modelData
                                                        font.family: Theme.fontMono
                                                        font.pixelSize: Theme.fontSizeSmall
                                                        font.weight: Font.Bold
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

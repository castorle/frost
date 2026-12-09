pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.components
import qs.services
import qs.theme

// Vue recherche. Requête vide : préfixes et grille d'applications. Sinon : résultats
// (applications, commandes sur mot-clé, puis le web) ; « > » commandes, « = » calcul,
// « : » emoji, « ? » web.
// `fromBottom` (lanceur qui monte du bas de l'écran) : champ de recherche en bas, juste
// au-dessus du bord, préfixes au-dessus de lui, résultats plus haut.
FocusScope {
    id: root

    property bool fromBottom: false

    readonly property string query: input.text
    readonly property string mode: query.startsWith(">") ? "commands" : query.startsWith("=") ? "calc" : query.startsWith(":") ? "emoji" : query.startsWith("?") ? "web" : query.trim() === "" ? "grid" : "search"
    readonly property var modeLabels: ({ commands: "Commandes", calc: "Calcul", emoji: "Emoji", web: "Web" })
    readonly property int columns: 6
    readonly property var results: {
        const q = query;
        switch (mode) {
        case "commands":
            return section("Commandes", Search.commands(q.slice(1), false));
        case "calc":
            return section("Calcul", Search.calc(q.slice(1)));
        case "emoji":
            return section("Emoji", Search.emojis(q.slice(1))).concat(section("Kaomoji", Search.kaomojis(q.slice(1))));
        case "web":
            return section("Web", Search.web(q.slice(1)));
        case "grid":
            return Search.apps("");
        default:
            // Le web en dernier : Entrée lance toujours d'abord l'appli trouvée
            return section("Applications", Search.apps(q)).concat(section("Commandes", Search.commands(q, true))).concat(section("Web", Search.web(q)));
        }
    }
    readonly property var selectable: results.filter(r => r.kind !== "header")
    // Index dans `results` de chaque entrée sélectionnable. Les délégués reçoivent des
    // copies des objets du modèle : on compare des index, jamais des objets.
    readonly property var listIndex: results.reduce((acc, r, i) => r.kind === "header" ? acc : acc.concat([i]), [])
    property int current: 0

    function section(title: string, items: var): var {
        return items.length === 0 ? [] : [{ kind: "header", title, count: items.length }].concat(items);
    }

    function move(delta: int): void {
        const n = selectable.length;
        if (n === 0)
            return;
        current = Math.max(0, Math.min(n - 1, current + delta));
    }

    function kindLabel(kind: string): string {
        return ({ app: "Application", command: "Commande", calc: "Calcul", web: "Web" })[kind] ?? "";
    }

    implicitHeight: column.implicitHeight
    focus: true
    Component.onCompleted: {
        if (Panels.launcherQuery !== "") {
            input.text = Panels.launcherQuery;
            Panels.launcherQuery = "";
        }
        input.forceActiveFocus();
    }
    onQueryChanged: current = 0

    Keys.onPressed: event => {
        const grid = mode === "grid";
        if (event.key === Qt.Key_Down)
            move(grid ? columns : 1);
        else if (event.key === Qt.Key_Up)
            move(grid ? -columns : -1);
        else if (grid && event.key === Qt.Key_Right)
            move(1);
        else if (grid && event.key === Qt.Key_Left)
            move(-1);
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
            selectable[current]?.run();
        else if (event.key === Qt.Key_Escape)
            Panels.close();
        else
            return;
        event.accepted = true;
    }

    // Tuile d'icône : icône d'appli, icône Lucide ou emoji
    component Glyph: Rectangle {
        id: glyph

        required property var entry
        property bool selected: false
        property real size: 36

        implicitWidth: size
        implicitHeight: size
        radius: size * 0.3
        color: selected ? Theme.alpha(Theme.accent, 0.22) : Theme.soft2
        border.width: 1
        border.color: selected ? Theme.accentLine : Theme.line

        IconImage {
            anchors.centerIn: parent
            visible: glyph.entry.kind === "app"
            implicitSize: glyph.size * 0.7
            source: glyph.entry.appIcon ?? ""
            asynchronous: true
        }

        Icon {
            anchors.centerIn: parent
            visible: glyph.entry.icon !== undefined
            name: glyph.entry.icon ?? ""
            size: glyph.size * 0.5
            color: glyph.selected ? Theme.accentText : Theme.fg2
        }

        Text {
            anchors.centerIn: parent
            visible: glyph.entry.kind === "emoji"
            text: glyph.entry.glyph ?? ""
            font.pixelSize: glyph.size * 0.56
        }
    }

    // Grille d'une colonne : l'ordre des lignes dépend de `fromBottom`
    GridLayout {
        id: column

        width: parent.width
        columns: 1
        rowSpacing: 12
        columnSpacing: 0

        // Champ de recherche en pilule
        Rectangle {
            Layout.row: root.fromBottom ? 4 : 0
            Layout.fillWidth: true
            implicitHeight: 52
            radius: height / 2
            color: Theme.soft
            border.width: 1
            border.color: input.activeFocus ? Theme.accentLine : Theme.line

            RowLayout {
                anchors {
                    fill: parent
                    leftMargin: 10
                    rightMargin: 12
                }
                spacing: 12

                Rectangle {
                    implicitWidth: 34
                    implicitHeight: 34
                    radius: 17
                    color: Theme.accentSoft

                    Icon {
                        anchors.centerIn: parent
                        name: root.mode === "calc" ? "calculator" : root.mode === "emoji" ? "smile" : root.mode === "commands" ? "terminal" : "search"
                        size: 17
                        color: Theme.accentText
                    }
                }

                TextInput {
                    id: input

                    Layout.fillWidth: true
                    focus: true
                    clip: true
                    color: Theme.fg
                    selectionColor: Theme.accentSoft
                    selectedTextColor: Theme.fg
                    font.family: Theme.fontUi
                    font.pixelSize: 17
                    font.weight: Font.DemiBold

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: input.text === ""
                        text: "Rechercher… ou tape > pour les commandes"
                        color: Theme.muted
                        font.pixelSize: 17
                        font.weight: Font.Medium
                    }
                }

                Rectangle {
                    visible: root.modeLabels[root.mode] !== undefined
                    implicitWidth: modeText.implicitWidth + 20
                    implicitHeight: 26
                    radius: 13
                    color: Theme.accentSoft
                    border.width: 1
                    border.color: Theme.accentLine

                    StyledText {
                        id: modeText

                        anchors.centerIn: parent
                        text: root.modeLabels[root.mode] ?? ""
                        color: Theme.accentText
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.Bold
                    }
                }
            }
        }

        // Requête vide : préfixes cliquables
        RowLayout {
            Layout.row: root.fromBottom ? 3 : 1
            Layout.fillWidth: true
            visible: root.mode === "grid"
            spacing: 8

            Repeater {
                model: [
                    { prefix: ">", label: "Commandes" },
                    { prefix: "=", label: "Calcul" },
                    { prefix: ":", label: "Emoji" },
                    { prefix: "?", label: "Web" }
                ]

                delegate: MouseArea {
                    id: chip

                    required property var modelData

                    implicitWidth: chipRow.implicitWidth + 20
                    implicitHeight: 30
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        input.text = modelData.prefix;
                        input.forceActiveFocus();
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: height / 2
                        color: chip.containsMouse ? Theme.hover : "transparent"
                        border.width: 1
                        border.color: Theme.line
                    }

                    RowLayout {
                        id: chipRow

                        anchors.centerIn: parent
                        spacing: 7

                        Keycap {
                            text: chip.modelData.prefix
                        }

                        StyledText {
                            text: chip.modelData.label
                            color: Theme.fg2
                            font.pixelSize: Theme.fontSizeSmall + 1
                        }
                    }
                }
            }

            Item {
                Layout.fillWidth: true
            }

            StyledText {
                text: `${root.selectable.length} applications`
                color: Theme.muted
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
            }
        }

        // Requête vide : grille d'applications
        GridView {
            id: grid

            Layout.row: root.fromBottom ? 0 : 2
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, cellHeight * 3)
            visible: root.mode === "grid"
            cellWidth: width / root.columns
            cellHeight: 100
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.mode === "grid" ? root.results : []
            currentIndex: root.mode === "grid" ? root.current : -1
            highlightMoveDuration: Theme.durFast
            highlightFollowsCurrentItem: true
            highlight: Rectangle {
                radius: 16
                color: Theme.accentSoft
                border.width: 1
                border.color: Theme.accentLine
            }

            delegate: MouseArea {
                id: tile

                required property var modelData
                required property int index

                width: grid.cellWidth
                height: grid.cellHeight
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: modelData.run()
                onContainsMouseChanged: {
                    if (containsMouse)
                        root.current = index;
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    width: parent.width - 12
                    spacing: 8

                    IconImage {
                        Layout.alignment: Qt.AlignHCenter
                        implicitSize: 42
                        source: tile.modelData.appIcon
                        asynchronous: true
                    }

                    StyledText {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: tile.modelData.title
                        color: tile.index === root.current ? Theme.fg : Theme.fg2
                        font.pixelSize: Theme.fontSizeSmall + 1
                        elide: Text.ElideRight
                    }
                }
            }
        }

        // Résultats
        ListView {
            id: list

            Layout.row: root.fromBottom ? 1 : 3
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, 440)
            visible: root.mode !== "grid" && root.results.length > 0
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.mode !== "grid" ? root.results : []
            currentIndex: root.listIndex[root.current] ?? -1
            // Un nouveau modèle remet l'index de la vue à 0 (l'en-tête de section) sans
            // réévaluer la liaison, dont la valeur n'a pas changé : on la réapplique
            onModelChanged: Qt.callLater(() => currentIndex = Qt.binding(() => root.listIndex[root.current] ?? -1))
            highlightMoveDuration: Theme.durFast
            highlightResizeDuration: 0
            highlightFollowsCurrentItem: true
            highlight: Rectangle {
                radius: 14
                color: Theme.accentSoft
                border.width: 1
                border.color: Theme.accentLine
            }

            delegate: Loader {
                id: entry

                required property var modelData
                required property int index

                width: ListView.view.width
                sourceComponent: modelData.kind === "header" ? header : row

                Component {
                    id: header

                    RowLayout {
                        StyledText {
                            Layout.topMargin: entry.index === 0 ? 2 : 10
                            Layout.bottomMargin: 4
                            Layout.leftMargin: 12
                            text: entry.modelData.title.toUpperCase()
                            color: Theme.sub
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.ExtraBold
                            font.letterSpacing: 0.8
                        }

                        StyledText {
                            Layout.topMargin: entry.index === 0 ? 2 : 10
                            Layout.bottomMargin: 4
                            text: entry.modelData.count
                            color: Theme.muted
                            font.family: Theme.fontMono
                            font.pixelSize: Theme.fontSizeSmall
                        }
                    }
                }

                Component {
                    id: row

                    MouseArea {
                        id: item

                        readonly property bool selected: entry.index === list.currentIndex

                        implicitHeight: 56
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: entry.modelData.run()
                        onContainsMouseChanged: {
                            if (containsMouse)
                                root.current = root.listIndex.indexOf(entry.index);
                        }

                        RowLayout {
                            anchors {
                                fill: parent
                                leftMargin: 10
                                rightMargin: 12
                            }
                            spacing: 12

                            Glyph {
                                entry: entry.modelData
                                selected: item.selected
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                StyledText {
                                    Layout.fillWidth: true
                                    text: entry.modelData.title
                                    font.pixelSize: entry.modelData.kind === "calc" ? Theme.fontSizeLarge + 5 : Theme.fontSize + 1
                                    font.family: entry.modelData.kind === "calc" ? Theme.fontMono : Theme.fontUi
                                    font.weight: Font.Bold
                                    elide: Text.ElideRight
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    visible: text !== ""
                                    text: entry.modelData.subtitle
                                    color: Theme.muted
                                    font.pixelSize: Theme.fontSizeSmall + 0.5
                                    font.weight: Font.Medium
                                    elide: Text.ElideRight
                                }
                            }

                            StyledText {
                                visible: !item.selected && text !== ""
                                text: root.kindLabel(entry.modelData.kind)
                                color: Theme.muted
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: Font.Medium
                            }

                            Keycap {
                                visible: item.selected
                                text: "↵"
                            }
                        }
                    }
                }
            }
        }

        StyledText {
            Layout.row: root.fromBottom ? 2 : 4
            Layout.fillWidth: true
            Layout.topMargin: 6
            Layout.bottomMargin: 6
            visible: root.mode !== "grid" && root.selectable.length === 0
            horizontalAlignment: Text.AlignHCenter
            text: root.mode === "calc" ? "Expression incomplète" : "Aucun résultat"
            color: Theme.muted
            font.weight: Font.Medium
        }
    }
}

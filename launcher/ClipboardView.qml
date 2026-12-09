pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.components
import qs.services
import qs.theme

// Historique du presse-papier (Super + V) : filtre, Entrée copie, Suppr retire l'entrée.
FocusScope {
    id: root

    readonly property var filtered: {
        const words = Search.norm(input.text).split(/\s+/).filter(w => w !== "");
        return Clipboard.entries.filter(e => {
            const t = Search.norm(Clipboard.label(e));
            return words.every(w => t.includes(w));
        });
    }
    property int current: 0

    function move(delta: int): void {
        if (filtered.length > 0)
            current = Math.max(0, Math.min(filtered.length - 1, current + delta));
    }

    function pick(line: string): void {
        Panels.close();
        Clipboard.copy(line);
    }

    implicitHeight: column.implicitHeight
    focus: true
    Component.onCompleted: {
        Clipboard.refresh();
        input.forceActiveFocus();
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Down)
            move(1);
        else if (event.key === Qt.Key_Up)
            move(-1);
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (filtered[current])
                pick(filtered[current]);
        } else if (event.key === Qt.Key_Delete) {
            if (filtered[current]) {
                Clipboard.remove(filtered[current]);
                current = Math.min(current, filtered.length - 2);
            }
        } else if (event.key === Qt.Key_Escape)
            Panels.close();
        else
            return;
        event.accepted = true;
    }

    ColumnLayout {
        id: column

        width: parent.width
        spacing: 12

        PageHeader {
            title: "Presse-papier"
            onBack: Panels.show("launcher", null)

            StyledText {
                text: `${Clipboard.entries.length} éléments`
                color: Theme.muted
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
            }

            TextButton {
                visible: Clipboard.entries.length > 0
                icon: "trash-2"
                text: "Tout effacer"
                danger: true
                onClicked: Clipboard.wipe()
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 46
            radius: height / 2
            color: Theme.soft
            border.width: 1
            border.color: input.activeFocus ? Theme.accentLine : Theme.line

            RowLayout {
                anchors {
                    fill: parent
                    leftMargin: 16
                    rightMargin: 16
                }
                spacing: 12

                Icon {
                    name: "search"
                    color: Theme.muted
                }

                TextInput {
                    id: input

                    Layout.fillWidth: true
                    focus: true
                    clip: true
                    color: Theme.fg
                    selectionColor: Theme.accentSoft
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontSize + 2
                    onTextChanged: root.current = 0

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: input.text === ""
                        text: "Filtrer l'historique…"
                        color: Theme.muted
                        font.pixelSize: Theme.fontSize + 2
                        font.weight: Font.Medium
                    }
                }
            }
        }

        ListView {
            id: list

            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, 440)
            visible: root.filtered.length > 0
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.filtered
            currentIndex: root.current
            highlightMoveDuration: Theme.durFast
            highlightFollowsCurrentItem: true
            highlight: Rectangle {
                radius: 14
                color: Theme.accentSoft
                border.width: 1
                border.color: Theme.accentLine
            }

            delegate: MouseArea {
                id: row

                required property string modelData
                required property int index
                readonly property bool selected: index === list.currentIndex
                readonly property bool image: Clipboard.isImage(modelData)

                width: ListView.view.width
                implicitHeight: image ? 68 : 50
                hoverEnabled: true
                Component.onCompleted: {
                    if (image)
                        Clipboard.requestThumb(modelData);
                }
                cursorShape: Qt.PointingHandCursor
                onClicked: root.pick(modelData)
                onContainsMouseChanged: {
                    if (containsMouse)
                        root.current = index;
                }

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: 10
                        rightMargin: 10
                    }
                    spacing: 12

                    // Miniature des images, sinon icône
                    ClippingRectangle {
                        id: thumbBox

                        readonly property string thumb: row.image ? Clipboard.thumbOf(row.modelData) : ""

                        implicitWidth: row.image ? 84 : 32
                        implicitHeight: row.image ? 52 : 32
                        radius: 10
                        color: row.selected ? Theme.alpha(Theme.accent, 0.22) : Theme.soft2
                        border.width: 1
                        border.color: row.selected ? Theme.accentLine : Theme.line

                        Image {
                            anchors.fill: parent
                            visible: thumbBox.thumb !== ""
                            source: thumbBox.thumb
                            sourceSize: Qt.size(168, 104)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }

                        Icon {
                            anchors.centerIn: parent
                            visible: thumbBox.thumb === ""
                            name: row.image ? "image" : "clipboard"
                            color: row.selected ? Theme.accentText : Theme.fg2
                        }
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: Clipboard.label(row.modelData).replace(/\s+/g, " ")
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }

                    Keycap {
                        visible: row.selected
                        text: "↵"
                    }

                    IconButton {
                        visible: row.containsMouse
                        size: 24
                        iconSize: 14
                        icon: "x"
                        onClicked: Clipboard.remove(row.modelData)
                    }
                }
            }
        }

        StyledText {
            Layout.fillWidth: true
            Layout.topMargin: 8
            Layout.bottomMargin: 8
            visible: root.filtered.length === 0
            horizontalAlignment: Text.AlignHCenter
            text: Clipboard.entries.length === 0 ? "Historique vide" : "Aucun résultat"
            color: Theme.muted
            font.weight: Font.Medium
        }
    }
}

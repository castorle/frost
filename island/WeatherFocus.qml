pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services
import qs.theme

// Focus météo : conditions actuelles, puis 7 jours (barres min / max à l'échelle de la
// semaine) ou 7 prochaines heures.
ColumnLayout {
    id: root

    readonly property bool days: Island.weatherMode === "days"
    readonly property real span: Math.max(1, Weather.weekMax - Weather.weekMin)

    spacing: 12

    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        Icon {
            Layout.alignment: Qt.AlignTop
            name: Weather.icon
            size: 28
            color: Theme.accentText
        }

        StyledText {
            text: `${Weather.temp}°`
            font.pixelSize: 20
            font.weight: Font.Bold
        }

        StyledText {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignBaseline
            Layout.leftMargin: -4
            text: `ressenti ${Weather.feels}°`
            color: Theme.fg2
            font.pixelSize: Theme.fontSizeSmall
        }

        // Bascule Heures / 7 jours
        Row {
            Layout.alignment: Qt.AlignTop
            spacing: 2

            Repeater {
                model: [{ id: "hours", label: "Heures" }, { id: "days", label: "7 jours" }]

                delegate: MouseArea {
                    id: toggle

                    required property var modelData
                    readonly property bool on: Island.weatherMode === modelData.id

                    implicitWidth: label.implicitWidth + 16
                    implicitHeight: 22
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Island.weatherMode = modelData.id

                    Rectangle {
                        anchors.fill: parent
                        radius: height / 2
                        color: toggle.on ? Theme.soft2 : toggle.containsMouse ? Theme.soft : "transparent"
                    }

                    StyledText {
                        id: label

                        anchors.centerIn: parent
                        text: toggle.modelData.label
                        color: toggle.on ? Theme.fg : Theme.muted
                        font.pixelSize: Theme.fontSizeSmall
                    }
                }
            }
        }
    }

    StyledText {
        Layout.fillWidth: true
        Layout.topMargin: -8
        text: [Weather.condition, `${Weather.wind} ${Weather.windUnit} ${Weather.windCardinal}`, `${Weather.humidity} %`, Weather.sunset ? `coucher ${Weather.sunset}` : ""].filter(s => s !== "").join(" · ")
        color: Theme.muted
        font.pixelSize: Theme.fontSizeSmall
        elide: Text.ElideRight
    }

    // 7 colonnes : jours ou heures
    RowLayout {
        id: columns

        Layout.fillWidth: true
        spacing: 0

        // Changement de mode : fondu
        Connections {
            target: Island

            function onWeatherModeChanged(): void {
                fade.restart();
            }
        }

        NumberAnimation {
            id: fade

            target: columns
            property: "opacity"
            from: 0
            to: 1
            duration: Theme.durIslandContent
            easing.type: Easing.OutCubic
        }

        Repeater {
            model: root.days ? Weather.days : Weather.hours

            delegate: Item {
                id: col

                required property var modelData
                required property int index

                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: colContent.implicitHeight

                ColumnLayout {
                    id: colContent

                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 4

                    StyledText {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.days ? col.modelData.day : col.modelData.time
                        color: root.days && col.index === 0 ? Theme.fg : Theme.muted
                        font.pixelSize: Theme.fontSizeSmall
                    }

                    Icon {
                        Layout.alignment: Qt.AlignHCenter
                        name: col.modelData.icon
                        size: 16
                        color: Theme.fg2
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignHCenter
                        text: `${root.days ? col.modelData.max : col.modelData.temp}°`
                        color: root.days ? Theme.fg2 : Theme.fg
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeSmall
                    }

                    // Barre min → max, à l'échelle de la semaine
                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        visible: root.days
                        implicitWidth: 5
                        implicitHeight: 42
                        radius: 2.5
                        color: Theme.soft2

                        Rectangle {
                            width: parent.width
                            y: parent.height * (Weather.weekMax - col.modelData.max) / root.span
                            height: Math.max(width, parent.height * (col.modelData.max - col.modelData.min) / root.span)
                            radius: 2.5
                            color: Theme.accent
                        }
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignHCenter
                        visible: root.days
                        text: `${col.modelData.min ?? 0}°`
                        color: Theme.muted
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeSmall
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignHCenter
                        text: `${col.modelData.rain} %`
                        color: col.modelData.rain >= 50 ? Theme.accentText : Theme.muted
                        font.pixelSize: Theme.fontSizeSmall - 1
                    }
                }
            }
        }
    }
}

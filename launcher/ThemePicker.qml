pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services
import qs.theme

// Sélecteur de thème (SPEC §9) : Auto (matugen) + 4 accents, segment Sombre / Clair.
FocusScope {
    id: root

    implicitHeight: column.implicitHeight
    focus: true
    Keys.onEscapePressed: Panels.close()

    ColumnLayout {
        id: column

        width: parent.width
        spacing: 6

        PageHeader {
            title: "Thème"
            onBack: Panels.show("launcher", null)
        }

        Repeater {
            model: [
                { id: "auto", name: "Auto", description: "Couleurs depuis le fond d'écran (matugen)", color: (Theme.generated ?? Theme.accents.mint).accent },
                { id: "mint", name: Theme.accents.mint.name, description: "", color: Theme.accents.mint.accent },
                { id: "lavender", name: Theme.accents.lavender.name, description: "", color: Theme.accents.lavender.accent },
                { id: "ocean", name: Theme.accents.ocean.name, description: "", color: Theme.accents.ocean.accent },
                { id: "peach", name: Theme.accents.peach.name, description: "", color: Theme.accents.peach.accent }
            ]

            delegate: MouseArea {
                id: option

                required property var modelData
                readonly property bool selected: Appearance.theme === modelData.id

                Layout.fillWidth: true
                implicitHeight: 48
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Appearance.setTheme(modelData.id)

                Rectangle {
                    anchors.fill: parent
                    radius: 12
                    color: option.selected ? Theme.accentSoft : option.containsMouse ? Theme.hover : "transparent"
                    border.width: option.selected ? 1 : 0
                    border.color: Theme.accentLine
                }

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: 12
                        rightMargin: 12
                    }
                    spacing: 12

                    Rectangle {
                        implicitWidth: 18
                        implicitHeight: 18
                        radius: 9
                        color: option.modelData.color
                        border.width: 1
                        border.color: Theme.line
                    }

                    StyledText {
                        text: option.modelData.name
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: option.modelData.description
                        color: Theme.muted
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }

                    Icon {
                        visible: option.selected
                        name: "check"
                        color: Theme.accentText
                    }
                }
            }
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 8
            Layout.bottomMargin: 4
            spacing: 6

            TextButton {
                icon: "moon"
                text: "Sombre"
                primary: Appearance.dark
                onClicked: Appearance.setDark(true)
            }

            TextButton {
                icon: "sun"
                text: "Clair"
                primary: !Appearance.dark
                onClicked: Appearance.setDark(false)
            }
        }
    }
}

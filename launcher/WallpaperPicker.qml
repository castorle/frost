pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.components
import qs.services
import qs.theme

// Sélecteur de fonds (SPEC §9) : vignettes du dossier Wallpapers, fond courant
// entouré d'accent, couleurs matugen, fond aléatoire à la résolution de l'écran.
FocusScope {
    id: root

    implicitHeight: column.implicitHeight
    focus: true
    Keys.onEscapePressed: Panels.close()
    Component.onCompleted: Wallpaper.refresh()

    ColumnLayout {
        id: column

        width: parent.width
        spacing: 10

        PageHeader {
            title: "Fonds d'écran"
            onBack: Panels.show("launcher", null)

            StyledText {
                text: "Couleurs depuis le fond (matugen)"
                color: Theme.fg2
                font.pixelSize: Theme.fontSizeSmall + 1
            }

            Switch {
                checked: Appearance.theme === "auto"
                onToggled: Appearance.setTheme(checked ? "mint" : "auto")
            }

            TextButton {
                icon: Wallpaper.downloading ? "loader-circle" : "shuffle"
                text: `Aléatoire · ${Wallpaper.resolution.replace("x", "×")}`
                enabled: !Wallpaper.downloading
                onClicked: Wallpaper.random()
            }
        }

        GridView {
            id: grid

            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, 470)
            visible: Wallpaper.files.length > 0
            cellWidth: width / 4
            cellHeight: Math.round(cellWidth * 9 / 16)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: Wallpaper.files

            delegate: MouseArea {
                id: thumb

                required property string modelData
                readonly property bool current: modelData === Wallpaper.current

                width: grid.cellWidth
                height: grid.cellHeight
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Wallpaper.set(modelData)

                Rectangle {
                    anchors {
                        fill: parent
                        margins: 4
                    }
                    radius: 12
                    color: thumb.current ? Theme.accent : thumb.containsMouse ? Theme.fg2 : "transparent"

                    ClippingRectangle {
                        anchors {
                            fill: parent
                            margins: thumb.current ? 3 : thumb.containsMouse ? 1 : 0
                        }
                        radius: 10
                        color: Theme.soft2

                        Image {
                            anchors.fill: parent
                            source: `file://${thumb.modelData}`
                            sourceSize: Qt.size(360, 202)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                    }
                }
            }
        }

        StyledText {
            Layout.fillWidth: true
            Layout.margins: 20
            visible: Wallpaper.files.length === 0
            horizontalAlignment: Text.AlignHCenter
            text: `Aucun fond dans ${Wallpaper.dir}`
            color: Theme.muted
        }
    }
}

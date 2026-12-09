pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.components
import qs.services
import qs.theme

// Dashboard de l'îlot : heure (sur deux lignes) à gauche, média et météo à droite.
// Chaque tuile ouvre sa vue détaillée.
Item {
    id: root

    readonly property real leftWidth: Math.round((width - Theme.gap) * 1.15 / 2.15)
    readonly property real rightWidth: width - Theme.gap - leftWidth
    readonly property real rowHeight: 56
    readonly property var nextEvent: Events.upcoming(clock.date, 1)[0] ?? null

    implicitHeight: 2 * rowHeight + Theme.gap

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    // Heure, date, prochain événement
    IslandTile {
        width: root.leftWidth
        height: root.implicitHeight
        target: "clock"

        ColumnLayout {
            anchors.centerIn: parent
            width: parent.width
            spacing: 2

            StyledText {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: TimeFormat.time(clock.date, false)
                font.family: Theme.fontMono
                font.pixelSize: 30
                font.weight: Font.Bold
            }

            StyledText {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: Qt.locale("fr_FR").toString(clock.date, "dddd d MMMM")
                color: Theme.fg2
                elide: Text.ElideRight
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                Layout.maximumWidth: parent.width
                Layout.topMargin: 4
                visible: root.nextEvent !== null
                spacing: 5

                Icon {
                    name: "calendar"
                    size: 12
                    color: Theme.muted
                }

                StyledText {
                    Layout.fillWidth: true
                    text: root.nextEvent ? `${root.nextEvent.title} ${Events.when(root.nextEvent, clock.date)}` : ""
                    color: Theme.muted
                    font.pixelSize: Theme.fontSizeSmall
                    elide: Text.ElideRight
                }
            }
        }
    }

    // Média : mini pochette, titre, progression
    IslandTile {
        x: root.leftWidth + Theme.gap
        width: root.rightWidth
        height: root.rowHeight
        target: "media"

        RowLayout {
            anchors.fill: parent
            spacing: 8

            Artwork {
                size: 34
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                StyledText {
                    Layout.fillWidth: true
                    text: Media.title || "Rien en lecture"
                    color: Media.title ? Theme.fg : Theme.muted
                    elide: Text.ElideRight
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 3
                    radius: 1.5
                    color: Theme.soft2
                    visible: Media.length > 0

                    Rectangle {
                        width: parent.width * Math.min(1, (Media.player?.position ?? 0) / Math.max(1, Media.length))
                        height: parent.height
                        radius: 1.5
                        color: Theme.accent
                    }
                }
            }
        }
    }

    // Météo : icône et température, min / max, résumé
    IslandTile {
        x: root.leftWidth + Theme.gap
        y: root.rowHeight + Theme.gap
        width: root.rightWidth
        height: root.rowHeight
        target: Weather.available ? "weather" : ""

        ColumnLayout {
            anchors.fill: parent
            spacing: 2

            RowLayout {
                spacing: 6

                Icon {
                    name: Weather.available ? Weather.icon : "cloud"
                    size: 16
                    color: Theme.accentText
                }

                StyledText {
                    text: Weather.available ? `${Weather.temp}°` : "Météo"
                    font.pixelSize: Theme.fontSizeLarge
                    font.weight: Font.Bold
                }

                StyledText {
                    visible: Weather.available
                    text: `${Weather.todayMax}° / ${Weather.todayMin}°`
                    color: Theme.muted
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeSmall
                }
            }

            StyledText {
                Layout.fillWidth: true
                text: Weather.available ? Weather.outlook : Weather.enabled ? "En attente du réseau" : "Ville à choisir dans les paramètres"
                color: Theme.fg2
                font.pixelSize: Theme.fontSizeSmall
                elide: Text.ElideRight
            }
        }
    }
}

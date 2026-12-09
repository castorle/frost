pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.components
import qs.config
import qs.services
import qs.theme

// Pilule centrale de la barre (ISLAND_SPEC) : média, heure, météo. Clic : ouvre ou
// referme l'îlot (jamais directement une vue détaillée). Molette sur le média : volume
// du lecteur. Îlot ouvert : léger contour d'accent.
MouseArea {
    id: root

    required property ShellScreen screen
    readonly property bool open: Panels.isOpen("island", screen)
    readonly property bool showMedia: Config.state.showMedia && Media.available && Media.title !== ""
    readonly property bool showWeather: Config.state.showWeather && Weather.available
    // Molette : crans de 120 (souris) ou petits pas cumulés (pavé tactile)
    property real wheelAccum: 0

    implicitWidth: row.implicitWidth + 16
    implicitHeight: Theme.barButtonHeight
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: Island.pillClicked(screen)
    onWheel: wheel => {
        if (!root.showMedia || !media.contains(mapToItem(media, wheel.x, wheel.y)))
            return;
        root.wheelAccum += wheel.angleDelta.y;
        const steps = Math.trunc(root.wheelAccum / 120);
        if (steps !== 0) {
            root.wheelAccum -= steps * 120;
            Island.volumeStep(steps, root.screen);
        }
    }

    // Même rendu que les autres boutons de la barre (components/BarButton.qml) :
    // transparent au repos, pastille au survol, plus marquée quand l'îlot est ouvert
    Rectangle {
        anchors.fill: parent
        radius: Theme.barButtonRadius
        color: root.pressed ? Theme.soft2 : root.open ? Theme.hover : root.containsMouse ? Theme.soft : "transparent"
        border.width: root.open || root.containsMouse ? 1 : 0
        border.color: root.open ? Theme.alpha(Theme.glassEdge, 0.35) : Theme.line

        Behavior on color {
            ColorAnimation {
                duration: Theme.durFast
                easing.type: Theme.easing
            }
        }
    }

    SystemClock {
        id: clock

        precision: TimeFormat.seconds ? SystemClock.Seconds : SystemClock.Minutes
    }

    RowLayout {
        id: row

        anchors.centerIn: parent
        spacing: 14

        // Média : égaliseur en lecture (niveaux cava, sinon animé), sinon note
        RowLayout {
            id: media

            visible: root.showMedia
            spacing: 6

            Item {
                implicitWidth: 16
                implicitHeight: 16

                Icon {
                    anchors.centerIn: parent
                    visible: !Media.playing
                    name: Media.fromBrowser ? "video" : "music"
                    size: 15
                    color: Theme.accentText
                }

                Row {
                    anchors.centerIn: parent
                    visible: Media.playing
                    spacing: 2

                    Repeater {
                        // Graves, médiums, aigus (bandes de cava) ; hauteur maximale de l'animation
                        model: [{ from: 0, to: 6, peak: 0.55 }, { from: 6, to: 14, peak: 1 }, { from: 14, to: 24, peak: 0.75 }]

                        delegate: Rectangle {
                            id: eqBar

                            required property var modelData
                            required property int index
                            property real fake: 4

                            anchors.bottom: parent.bottom
                            width: 3
                            radius: 1.5
                            height: Cava.ok ? 4 + 10 * Math.min(1, Cava.level(modelData.from, modelData.to) * 1.4) : fake
                            color: Theme.accent

                            Behavior on height {
                                enabled: Cava.ok
                                NumberAnimation {
                                    duration: 70
                                }
                            }

                            SequentialAnimation on fake {
                                running: Media.playing && !Cava.ok
                                loops: Animation.Infinite

                                PauseAnimation {
                                    duration: eqBar.index * 110
                                }
                                NumberAnimation {
                                    to: 14 * eqBar.modelData.peak
                                    duration: 320
                                    easing.type: Easing.OutCubic
                                }
                                NumberAnimation {
                                    to: 4
                                    duration: 380
                                    easing.type: Easing.InOutCubic
                                }
                            }
                        }
                    }
                }
            }

            StyledText {
                Layout.maximumWidth: 220
                text: Media.title
                color: Theme.fg2
                elide: Text.ElideRight
            }
        }

        // Heure seule : la date est dans l'îlot
        StyledText {
            text: TimeFormat.time(clock.date, TimeFormat.seconds)
            font.family: Theme.fontMono
            font.weight: Font.Bold
        }

        // Météo
        RowLayout {
            visible: root.showWeather
            spacing: 5

            Icon {
                name: Weather.icon
                size: 15
                color: Theme.accentText
            }

            StyledText {
                text: `${Weather.temp}°`
                color: Theme.fg2
            }
        }
    }
}

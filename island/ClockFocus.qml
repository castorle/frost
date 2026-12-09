pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.components
import qs.config
import qs.services
import qs.theme

// Focus heure : calendrier à gauche, heure avec secondes, date et deux prochains
// événements à droite.
// Calendrier : six semaines (les jours des mois voisins en retrait, pour une hauteur
// fixe), jour actuel surligné, point sous les jours qui ont un événement. Flèches,
// molette ou ←/→ : mois précédent ou suivant ; pastille du milieu ou Origine : retour à
// aujourd'hui. Clic sur un jour : ses événements à droite (second clic : retour aux
// prochains). Chaque ouverture de l'îlot repart du mois en cours.
RowLayout {
    id: root

    readonly property var locale: Qt.locale("fr_FR")
    // Colonnes de largeur fixe (1,25 : 1), quel que soit leur contenu
    readonly property int calendarWidth: Math.round((width - spacing) * 1.25 / 2.25)
    readonly property string todayKey: Events.dayKey(clock.date)
    // Mois affiché, compté en mois depuis l'an 0 : suit le mois en cours au changement de mois
    readonly property int current: clock.date.getFullYear() * 12 + clock.date.getMonth()
    property int offset: 0
    readonly property int shown: current + offset
    readonly property int year: Math.floor(shown / 12)
    readonly property int monthIndex: shown - year * 12

    // 42 cases : { date, day, key, dir } ; dir -1 / 1 pour les mois voisins
    readonly property var cells: {
        const lead = (new Date(year, monthIndex, 1).getDay() - Config.state.weekStart + 7) % 7;
        return Array.from({ length: 42 }, (_, i) => {
            const d = new Date(year, monthIndex, 1 - lead + i);
            return { date: d, day: d.getDate(), key: Events.dayKey(d), dir: d.getMonth() === monthIndex ? 0 : i < lead ? -1 : 1 };
        });
    }
    readonly property var busy: {
        const last = cells[41].date;
        return Events.busyDays(cells[0].date, new Date(last.getFullYear(), last.getMonth(), last.getDate() + 1));
    }

    // Jour choisi (Date) ou null : ses événements remplacent les prochains
    property var selectedDay: null
    readonly property string selectedKey: selectedDay ? Events.dayKey(selectedDay) : ""
    readonly property var dayEvents: selectedDay ? Events.ofDay(selectedDay) : []
    readonly property var next: Events.upcoming(clock.date, 2)
    // Trois événements tiennent ; au-delà, deux et « + n autres »
    readonly property var listed: selectedDay ? dayEvents.slice(0, dayEvents.length > 3 ? 2 : 3) : next
    readonly property bool away: offset !== 0 || selectedDay !== null

    function step(n: int): void {
        offset += n;
    }

    function goToday(): void {
        offset = 0;
        selectedDay = null;
    }

    function pick(cell: var): void {
        if (cell.key === selectedKey) {
            selectedDay = null;
            return;
        }
        offset += cell.dir;
        selectedDay = cell.date;
    }

    function capitalize(s: string): string {
        return s.charAt(0).toUpperCase() + s.slice(1);
    }

    spacing: 12
    focus: true
    Keys.onLeftPressed: step(-1)
    Keys.onRightPressed: step(1)
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Home) {
            goToday();
            event.accepted = true;
        }
    }

    SystemClock {
        id: clock

        precision: SystemClock.Seconds
    }

    // La vue reste chargée îlot fermé : elle repart d'aujourd'hui à la réouverture
    Connections {
        target: Island

        function onOpenChanged(): void {
            if (Island.open)
                root.goToday();
        }
    }

    // Calendrier. Un layout dans un layout s'étire par défaut (fillWidth) : la place libre
    // se partagerait alors selon le texte de droite
    ColumnLayout {
        Layout.fillWidth: false
        Layout.minimumWidth: root.calendarWidth
        Layout.preferredWidth: root.calendarWidth
        Layout.maximumWidth: root.calendarWidth
        Layout.alignment: Qt.AlignTop
        spacing: 6

        // Molette : crans de 120 (souris) ou petits pas cumulés (pavé tactile) ; vers le bas, mois suivant
        WheelHandler {
            property real accum: 0

            target: null
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                accum += event.angleDelta.y;
                const steps = Math.trunc(accum / 120);
                if (steps !== 0) {
                    accum -= steps * 120;
                    root.step(-steps);
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 0

            StyledText {
                Layout.fillWidth: true
                text: root.capitalize(root.locale.toString(new Date(root.year, root.monthIndex, 1), "MMMM yyyy"))
                font.weight: Font.Bold
                elide: Text.ElideRight
            }

            IconButton {
                icon: "chevron-left"
                size: 22
                iconSize: 14
                onClicked: root.step(-1)
            }

            IconButton {
                icon: "circle-dot"
                size: 22
                iconSize: 12
                enabled: root.away
                opacity: root.away ? 1 : 0.35
                onClicked: root.goToday()
            }

            IconButton {
                icon: "chevron-right"
                size: 22
                iconSize: 14
                onClicked: root.step(1)
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 7
            rowSpacing: 2
            columnSpacing: 2

            Repeater {
                model: {
                    const days = ["D", "L", "M", "M", "J", "V", "S"];
                    return days.slice(Config.state.weekStart).concat(days.slice(0, Config.state.weekStart));
                }

                delegate: StyledText {
                    required property string modelData

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    color: Theme.sub
                    font.pixelSize: Theme.fontSizeSmall
                }
            }

            Repeater {
                model: root.cells

                delegate: MouseArea {
                    id: cell

                    required property var modelData
                    readonly property bool today: modelData.key === root.todayKey
                    readonly property bool selected: modelData.key === root.selectedKey
                    readonly property bool inMonth: modelData.dir === 0

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: 22
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.pick(modelData)

                    Rectangle {
                        anchors.fill: parent
                        radius: 6
                        color: cell.today ? Theme.accentSoft : cell.pressed ? Theme.soft2 : cell.selected ? Theme.soft2 : cell.containsMouse ? Theme.hover : "transparent"
                        border.width: cell.selected ? 1 : 0
                        border.color: Theme.accentLine
                    }

                    StyledText {
                        anchors.centerIn: parent
                        text: cell.modelData.day
                        color: cell.today ? Theme.accentText : cell.inMonth ? Theme.fg2 : Theme.sub
                        opacity: cell.inMonth ? 1 : 0.5
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: cell.today ? Font.Bold : Font.Normal
                    }

                    // Au moins un événement ce jour-là
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 2
                        width: 3
                        height: 3
                        radius: 1.5
                        visible: root.busy[cell.modelData.key] === true
                        color: Theme.accentText
                        opacity: cell.inMonth ? 1 : 0.5
                    }
                }
            }
        }
    }

    // Heure, date, événements : le reste de la largeur, textes coupés au besoin
    ColumnLayout {
        Layout.fillWidth: false
        Layout.minimumWidth: root.width - root.spacing - root.calendarWidth
        Layout.preferredWidth: Layout.minimumWidth
        Layout.maximumWidth: Layout.minimumWidth
        Layout.alignment: Qt.AlignTop
        spacing: 4

        RowLayout {
            spacing: 0

            StyledText {
                text: Qt.formatTime(clock.date, TimeFormat.h24 ? "HH:mm" : "h:mm")
                font.family: Theme.fontMono
                font.pixelSize: 24
                font.weight: Font.Bold
            }

            StyledText {
                Layout.alignment: Qt.AlignBaseline
                text: Qt.formatTime(clock.date, TimeFormat.h24 ? ":ss" : ":ss AP")
                color: Theme.muted
                font.family: Theme.fontMono
            }
        }

        StyledText {
            Layout.fillWidth: true
            Layout.bottomMargin: 6
            text: root.locale.toString(clock.date, "dddd d MMMM")
            color: Theme.muted
            font.pixelSize: Theme.fontSizeSmall
            elide: Text.ElideRight
        }

        // Jour choisi dans le calendrier
        StyledText {
            Layout.fillWidth: true
            visible: root.selectedDay !== null
            text: root.selectedDay ? root.capitalize(root.locale.toString(root.selectedDay, root.selectedDay.getFullYear() === clock.date.getFullYear() ? "dddd d MMMM" : "dddd d MMMM yyyy")) : ""
            color: Theme.accentText
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.Bold
            elide: Text.ElideRight
        }

        Repeater {
            model: root.listed

            delegate: IslandTile {
                id: ev

                required property var modelData

                Layout.fillWidth: true
                implicitHeight: 30
                padding: 8

                RowLayout {
                    anchors.fill: parent
                    spacing: 6

                    StyledText {
                        text: Events.shortWhen(ev.modelData, root.selectedDay ?? clock.date)
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeSmall
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: ev.modelData.title
                        color: Theme.fg2
                        font.pixelSize: Theme.fontSizeSmall
                        elide: Text.ElideRight
                    }
                }
            }
        }

        StyledText {
            Layout.fillWidth: true
            visible: root.selectedDay !== null && root.dayEvents.length > root.listed.length
            text: `+ ${root.dayEvents.length - root.listed.length} autres`
            color: Theme.muted
            font.pixelSize: Theme.fontSizeSmall
            elide: Text.ElideRight
        }

        StyledText {
            Layout.fillWidth: true
            visible: root.listed.length === 0
            text: root.selectedDay ? "Aucun événement" : "Aucun événement à venir"
            color: Theme.muted
            font.pixelSize: Theme.fontSizeSmall
            elide: Text.ElideRight
        }
    }
}

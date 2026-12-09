pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.components
import qs.config
import qs.services
import qs.theme

// Paramètres → Temps d'écran : temps au premier plan par jour (24 barres par heure) ou
// par semaine (7 barres), empilé par catégorie, et applis les plus utilisées.
// Les données viennent de services/ScreenTime.qml (fichiers locaux, sans titre de fenêtre).
ColumnLayout {
    id: root

    readonly property var st: ScreenTime
    // "day" ou "week" ; offset : 0 = aujourd'hui / cette semaine, -1 = la veille…
    property string mode: "day"
    property int offset: 0
    // Catégorie mise en avant par la légende ("" : toutes)
    property string focusCat: ""
    property bool showAll: false
    // Appli dont on corrige la catégorie
    property string editing: ""

    onModeChanged: {
        offset = 0;
        focusCat = "";
    }
    onOffsetChanged: focusCat = ""

    spacing: 22

    Component.onCompleted: {
        ScreenTime.sync();
        ScreenTime.loadHistory();
    }

    // ── Période affichée ────────────────────────────────────────────────────

    readonly property var todayDate: {
        const [y, m, d] = st.today.split("-").map(Number);
        return new Date(y, m - 1, d);
    }

    function shift(base: var, days: int): var {
        return new Date(base.getFullYear(), base.getMonth(), base.getDate() + days);
    }

    function key(d: var): string {
        return st.dateKey(d.getTime());
    }

    // Lundi de la semaine en cours
    readonly property var weekStart: shift(todayDate, -((todayDate.getDay() + 6) % 7))
    readonly property var periodStart: mode === "day" ? shift(todayDate, offset) : shift(weekStart, offset * 7)
    readonly property var periodDays: mode === "day" ? [key(periodStart)] : [0, 1, 2, 3, 4, 5, 6].map(i => key(shift(periodStart, i)))
    readonly property bool canBack: key(periodStart) > st.oldest
    readonly property bool canForward: offset < 0

    function capitalize(t: string): string {
        return t.charAt(0).toUpperCase() + t.slice(1);
    }

    readonly property string periodLabel: {
        const fr = Qt.locale("fr_FR");
        if (mode === "day")
            return offset === 0 ? "Aujourd'hui" : offset === -1 ? "Hier" : capitalize(periodStart.toLocaleDateString(fr, periodStart.getFullYear() === todayDate.getFullYear() ? "dddd d MMMM" : "dddd d MMMM yyyy"));
        return offset === 0 ? "Cette semaine" : `Semaine du ${periodStart.toLocaleDateString(fr, periodStart.getFullYear() === todayDate.getFullYear() ? "d MMMM" : "d MMMM yyyy")}`;
    }

    // ── Données ─────────────────────────────────────────────────────────────

    readonly property var catOrder: st.categories.map(c => c.id)

    // Secondes par appli sur des jours donnés
    function appsOf(keys: var): var {
        const out = {};
        for (const k of keys) {
            const d = st.day(k);
            for (const app in d)
                out[app] = (out[app] ?? 0) + d[app].total;
        }
        return out;
    }

    function sum(obj: var): real {
        let t = 0;
        for (const k in obj)
            t += obj[k];
        return t;
    }

    // Tout est recalculé à chaque changement des compteurs (st.revision)
    readonly property var stats: {
        void st.revision;
        void st.overrides;
        const apps = appsOf(periodDays);
        const cat = {};
        const byCat = {};
        for (const app in apps) {
            cat[app] = st.categoryOf(app);
            byCat[cat[app]] = (byCat[cat[app]] ?? 0) + apps[app];
        }
        // Barres : une par heure (jour) ou par jour (semaine), segments par catégorie
        const bars = [];
        if (mode === "day") {
            const d = st.day(periodDays[0]);
            for (let h = 0; h < 24; h++) {
                const segs = {};
                for (const app in d)
                    segs[cat[app]] = (segs[cat[app]] ?? 0) + d[app].hours[h];
                bars.push(segs);
            }
        } else {
            for (const k of periodDays) {
                const d = st.day(k);
                const segs = {};
                for (const app in d) {
                    const c = cat[app] ?? st.categoryOf(app);
                    segs[c] = (segs[c] ?? 0) + d[app].total;
                }
                bars.push(segs);
            }
        }
        const list = Object.keys(apps).filter(a => apps[a] >= 30).map(a => ({ app: a, seconds: apps[a], cat: cat[a] })).sort((a, b) => b.seconds - a.seconds);
        return {
            total: sum(apps),
            byCat,
            bars: bars.map(segs => ({ segs, total: sum(segs) })),
            apps: list
        };
    }

    readonly property real total: stats.total

    // Jour : moyenne des 7 jours précédents qui ont des données. Semaine : moyenne par
    // jour écoulé.
    readonly property string comparison: {
        void st.revision;
        if (total <= 0)
            return "";
        if (mode === "week") {
            const elapsed = offset === 0 ? (todayDate.getDay() + 6) % 7 + 1 : 7;
            return `Moyenne : ${duration(total / elapsed)} par jour`;
        }
        const prev = [1, 2, 3, 4, 5, 6, 7].map(i => sum(appsOf([key(shift(periodStart, -i))]))).filter(t => t > 0);
        if (prev.length === 0)
            return "";
        const avg = prev.reduce((a, b) => a + b, 0) / prev.length;
        const pct = Math.round((total - avg) / avg * 100);
        if (Math.abs(pct) < 3)
            return "Comme ta moyenne sur 7 jours";
        return `${Math.abs(pct)} % de ${pct > 0 ? "plus" : "moins"} que ta moyenne sur 7 jours`;
    }

    readonly property real weekAverage: mode === "week" && total > 0 ? total / (offset === 0 ? (todayDate.getDay() + 6) % 7 + 1 : 7) : 0

    readonly property var shownApps: stats.apps.filter(a => focusCat === "" || a.cat === focusCat)

    function duration(sec: real): string {
        const min = Math.round(sec / 60);
        if (sec > 0 && min < 1)
            return "moins d'1 min";
        const h = Math.floor(min / 60), m = min % 60;
        return h > 0 ? (m > 0 ? `${h} h ${m} min` : `${h} h`) : `${m} min`;
    }

    // Couleurs : teintes dérivées de l'accent, comme les workspaces spéciaux
    readonly property var hueShift: ({ productivity: 0, web: 0.11, social: -0.11, entertainment: 0.22, creation: -0.22, games: 0.33 })

    function catColor(id: string): color {
        const s = hueShift[id];
        if (s === undefined)
            return Theme.sub;
        const a = Theme.accent;
        return Qt.hsla((Math.max(0, a.hslHue) + s + 1) % 1, Math.max(0.5, a.hslSaturation), a.hslLightness, 1);
    }

    // ── En-tête de page (à droite du titre) ─────────────────────────────────

    readonly property Component headerActions: Component {
        RowLayout {
            spacing: 4

            Segmented {
                Layout.preferredWidth: 170
                Layout.rightMargin: 6
                model: [{ id: "day", label: "Jour" }, { id: "week", label: "Semaine" }]
                current: root.mode
                onSelected: id => root.mode = id
            }

            IconButton {
                icon: "chevron-left"
                enabled: root.canBack
                opacity: enabled ? 1 : 0.35
                onClicked: root.offset--
            }

            IconButton {
                icon: "chevron-right"
                enabled: root.canForward
                opacity: enabled ? 1 : 0.35
                onClicked: root.offset++
            }
        }
    }

    // ── Bandeau : suivi en pause ────────────────────────────────────────────

    Rectangle {
        Layout.fillWidth: true
        visible: !root.st.enabled
        implicitHeight: pauseRow.implicitHeight + 20
        radius: Theme.tileRadius + 2
        color: Theme.accentSoft
        border.width: 1
        border.color: Theme.accentLine

        RowLayout {
            id: pauseRow

            anchors {
                left: parent.left
                right: parent.right
                verticalCenter: parent.verticalCenter
                leftMargin: 14
                rightMargin: 10
            }
            spacing: 10

            Icon {
                name: "pause"
                size: 16
                color: Theme.accentText
            }

            StyledText {
                Layout.fillWidth: true
                text: "Suivi en pause · l'historique existant reste consultable"
                color: Theme.accentText
                wrapMode: Text.Wrap
            }

            TextButton {
                text: "Reprendre"
                onClicked: Config.state.screenTime = true
            }
        }
    }

    // ── Carte principale ────────────────────────────────────────────────────

    Rectangle {
        // Titre lu par la recherche des Paramètres
        property string title: "Temps d'écran aujourd'hui"

        Layout.fillWidth: true
        implicitHeight: main.implicitHeight + 32
        radius: Theme.tileRadius + 2
        color: Theme.soft
        border.width: 1
        border.color: Theme.line

        ColumnLayout {
            id: main

            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: 16
            }
            spacing: 4

            StyledText {
                text: root.periodLabel.toUpperCase()
                color: Theme.sub
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.ExtraBold
                font.letterSpacing: 0.8
            }

            StyledText {
                text: root.duration(root.total)
                font.pixelSize: Theme.fontSizeLarge * 2
                font.weight: Font.ExtraBold
            }

            StyledText {
                Layout.fillWidth: true
                visible: text !== ""
                text: root.total > 0 ? root.comparison : root.st.files.length === 0 && root.sum(root.appsOf([root.st.today])) === 0 ? "Pas encore de données. Le temps d'écran se remplit au fil de la journée." : "Aucun temps d'écran sur cette période"
                color: Theme.muted
                font.weight: Font.Medium
                wrapMode: Text.Wrap
            }

            // Histogramme
            Item {
                id: chart

                readonly property bool day: root.mode === "day"
                readonly property var bars: root.stats.bars
                // Jour : échelle fixe d'une heure. Semaine : arrondie à l'heure au-dessus.
                readonly property real scaleMax: day ? 3600 : Math.max(3600, Math.ceil(Math.max(root.weekAverage, ...bars.map(b => b.total)) / 3600) * 3600)
                readonly property real plotHeight: 132
                readonly property real gutter: 40
                readonly property real slot: (width - gutter) / Math.max(1, bars.length)
                property int hovered: -1

                Layout.fillWidth: true
                Layout.topMargin: 14
                implicitHeight: plotHeight + 24

                function yOf(sec: real): real {
                    return plotHeight - plotHeight * Math.min(1, sec / scaleMax);
                }

                // Graduations : 30 et 60 min (jour), moitié et maximum (semaine)
                Repeater {
                    model: [chart.scaleMax / 2, chart.scaleMax]

                    delegate: Item {
                        id: grid

                        required property real modelData

                        width: chart.width
                        y: chart.yOf(modelData)

                        Rectangle {
                            x: 0
                            width: chart.width - chart.gutter
                            height: 1
                            color: Theme.line
                        }

                        StyledText {
                            x: chart.width - chart.gutter + 8
                            anchors.verticalCenter: parent.top
                            text: chart.day ? `${Math.round(grid.modelData / 60)} min` : `${Math.round(grid.modelData / 3600 * 10) / 10} h`.replace(".", ",")
                            color: Theme.muted
                            font.pixelSize: Theme.fontSizeSmall - 1
                        }
                    }
                }

                Rectangle {
                    y: chart.plotHeight
                    width: chart.width - chart.gutter
                    height: 1
                    color: Theme.soft2
                }

                Repeater {
                    model: chart.bars

                    delegate: Item {
                        id: bar

                        required property var modelData
                        required property int index
                        // Segments empilés de bas en haut, dans l'ordre des catégories
                        readonly property var stack: {
                            const out = [];
                            let acc = 0;
                            for (const c of root.catOrder) {
                                const s = modelData.segs[c] ?? 0;
                                if (s <= 0)
                                    continue;
                                out.push({ cat: c, from: acc, to: acc + s });
                                acc += s;
                            }
                            return out;
                        }

                        x: index * chart.slot
                        width: chart.slot
                        height: chart.plotHeight

                        Repeater {
                            model: bar.stack

                            delegate: Rectangle {
                                required property var modelData
                                required property int index

                                readonly property bool topSegment: index === bar.stack.length - 1

                                x: bar.width * 0.18
                                width: bar.width * 0.64
                                y: chart.yOf(modelData.to)
                                height: Math.max(1, chart.yOf(modelData.from) - chart.yOf(modelData.to))
                                radius: topSegment ? Math.min(3, width / 3) : 0
                                color: root.catColor(modelData.cat)
                                opacity: root.focusCat === "" || root.focusCat === modelData.cat ? (chart.hovered === -1 || chart.hovered === bar.index ? 1 : 0.6) : 0.18

                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: Theme.durFast
                                    }
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            onContainsMouseChanged: {
                                if (containsMouse)
                                    chart.hovered = bar.index;
                                else if (chart.hovered === bar.index)
                                    chart.hovered = -1;
                            }
                        }

                        // Axe : 0 h · 6 h · 12 h · 18 h, ou L M M J V S D
                        StyledText {
                            anchors.horizontalCenter: chart.day ? parent.left : parent.horizontalCenter
                            anchors.horizontalCenterOffset: chart.day ? bar.width * 0.18 + 2 : 0
                            y: chart.plotHeight + 6
                            visible: !chart.day || bar.index % 6 === 0
                            text: chart.day ? `${bar.index} h` : ["L", "M", "M", "J", "V", "S", "D"][bar.index]
                            color: Theme.muted
                            font.pixelSize: Theme.fontSizeSmall - 1
                            font.weight: !chart.day && root.offset === 0 && bar.index === (root.todayDate.getDay() + 6) % 7 ? Font.ExtraBold : Font.DemiBold
                        }
                    }
                }

                // Moyenne de la semaine : ligne pointillée
                Row {
                    visible: !chart.day && root.weekAverage > 0
                    y: chart.yOf(root.weekAverage)
                    spacing: 4

                    Repeater {
                        model: Math.max(0, Math.floor((chart.width - chart.gutter) / 8))

                        delegate: Rectangle {
                            width: 4
                            height: 1.5
                            color: Theme.fg2
                            opacity: 0.7
                        }
                    }
                }

                StyledText {
                    visible: !chart.day && root.weekAverage > 0
                    x: chart.width - chart.gutter + 8
                    y: chart.yOf(root.weekAverage) - height / 2
                    text: "moy."
                    color: Theme.fg2
                    font.pixelSize: Theme.fontSizeSmall - 1
                }

                // Infobulle
                Rectangle {
                    readonly property var bar: chart.hovered >= 0 ? chart.bars[chart.hovered] : null

                    visible: bar !== null
                    z: 10
                    width: tip.implicitWidth + 16
                    height: tip.implicitHeight + 10
                    radius: 8
                    color: Theme.card
                    border.width: 1
                    border.color: Theme.line
                    x: Math.max(0, Math.min(chart.width - width, (chart.hovered + 0.5) * chart.slot - width / 2))
                    y: Math.max(-8, (bar ? chart.yOf(bar.total) : 0) - height - 6)

                    StyledText {
                        id: tip

                        anchors.centerIn: parent
                        font.pixelSize: Theme.fontSizeSmall
                        text: {
                            const b = parent.bar;
                            if (!b)
                                return "";
                            const when = chart.day ? `${chart.hovered} h – ${chart.hovered + 1} h` : root.capitalize(root.shift(root.periodStart, chart.hovered).toLocaleDateString(Qt.locale("fr_FR"), "dddd d"));
                            const v = root.focusCat !== "" ? (b.segs[root.focusCat] ?? 0) : b.total;
                            return `${when} · ${v > 0 ? root.duration(v) : "rien"}`;
                        }
                    }
                }
            }

            // Légende : une puce par catégorie présente
            Flow {
                // Titre lu par la recherche des Paramètres
                property string title: "Catégories"

                Layout.fillWidth: true
                Layout.topMargin: 10
                visible: root.total > 0
                spacing: 6

                Repeater {
                    model: root.catOrder.filter(c => (root.stats.byCat[c] ?? 0) > 0)

                    delegate: MouseArea {
                        id: chip

                        required property string modelData
                        readonly property bool active: root.focusCat === modelData

                        implicitWidth: chipRow.implicitWidth + 20
                        implicitHeight: 26
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        opacity: root.focusCat === "" || active ? 1 : 0.55
                        onClicked: {
                            root.focusCat = active ? "" : modelData;
                            root.showAll = false;
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: height / 2
                            color: chip.active ? Theme.alpha(root.catColor(chip.modelData), 0.2) : chip.containsMouse ? Theme.hover : Theme.soft2
                            border.width: chip.active ? 1 : 0
                            border.color: Theme.alpha(root.catColor(chip.modelData), 0.6)
                        }

                        RowLayout {
                            id: chipRow

                            anchors.centerIn: parent
                            spacing: 6

                            Rectangle {
                                implicitWidth: 8
                                implicitHeight: 8
                                radius: 4
                                color: root.catColor(chip.modelData)
                            }

                            StyledText {
                                text: `${root.st.categoryLabel(chip.modelData)} · ${root.duration(root.stats.byCat[chip.modelData] ?? 0)}`
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: Font.Bold
                            }
                        }
                    }
                }
            }
        }
    }

    // ── Applis les plus utilisées ───────────────────────────────────────────

    SettingsCard {
        visible: root.shownApps.length > 0
        title: "Applis les plus utilisées"
        description: root.focusCat !== "" ? `${root.st.categoryLabel(root.focusCat)} seulement · clique sur une appli pour changer sa catégorie` : "Clique sur une appli pour changer sa catégorie"

        Repeater {
            model: root.showAll ? root.shownApps : root.shownApps.slice(0, 8)

            delegate: ColumnLayout {
                id: appRow

                required property var modelData
                readonly property bool editing: root.editing === modelData.app

                Layout.fillWidth: true
                spacing: 4

                MouseArea {
                    Layout.fillWidth: true
                    implicitHeight: 46
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.editing = appRow.editing ? "" : appRow.modelData.app

                    RowLayout {
                        anchors.fill: parent
                        spacing: 12

                        IconImage {
                            implicitSize: 24
                            source: root.st.appIcon(appRow.modelData.app)
                        }

                        ColumnLayout {
                            Layout.preferredWidth: 190
                            Layout.maximumWidth: 190
                            spacing: 0

                            StyledText {
                                Layout.fillWidth: true
                                text: {
                                    void root.st.revision;
                                    return root.st.appName(appRow.modelData.app);
                                }
                                elide: Text.ElideRight
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: root.st.categoryLabel(appRow.modelData.cat) + (root.st.overrides[appRow.modelData.app] ? " (choisie)" : "")
                                color: Theme.muted
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                            }
                        }

                        // Barre proportionnelle à l'appli la plus utilisée
                        Item {
                            Layout.fillWidth: true
                            implicitHeight: 6

                            Rectangle {
                                anchors.fill: parent
                                radius: 3
                                color: Theme.soft2
                            }

                            Rectangle {
                                width: Math.max(4, parent.width * appRow.modelData.seconds / (root.shownApps[0]?.seconds || 1))
                                height: parent.height
                                radius: 3
                                color: root.catColor(appRow.modelData.cat)
                            }
                        }

                        StyledText {
                            Layout.preferredWidth: 86
                            horizontalAlignment: Text.AlignRight
                            text: root.duration(appRow.modelData.seconds)
                            font.weight: Font.Bold
                        }
                    }
                }

                // Correction de la catégorie
                Flow {
                    Layout.fillWidth: true
                    Layout.leftMargin: 36
                    Layout.bottomMargin: 8
                    visible: appRow.editing
                    spacing: 6

                    TextButton {
                        text: "Automatique"
                        primary: !root.st.overrides[appRow.modelData.app]
                        onClicked: {
                            root.st.setCategory(appRow.modelData.app, "");
                            root.editing = "";
                        }
                    }

                    Repeater {
                        model: root.st.categories

                        delegate: TextButton {
                            required property var modelData

                            text: modelData.label
                            primary: root.st.overrides[appRow.modelData.app] === modelData.id
                            onClicked: {
                                root.st.setCategory(appRow.modelData.app, modelData.id);
                                root.editing = "";
                            }
                        }
                    }
                }
            }
        }

        SettingRow {
            visible: root.shownApps.length > 8
            title: root.showAll ? `${root.shownApps.length} applis` : `${root.shownApps.length - 8} autre${root.shownApps.length - 8 > 1 ? "s" : ""}`

            TextButton {
                text: root.showAll ? "Réduire" : "Tout afficher"
                onClicked: root.showAll = !root.showAll
            }
        }
    }

    // ── Réglages ────────────────────────────────────────────────────────────

    SettingsCard {
        title: "Réglages"

        SettingRow {
            title: "Suivre le temps d'écran"
            description: "Tout reste sur cette machine, sans titre de fenêtre"

            Switch {
                checked: root.st.enabled
                onToggled: Config.state.screenTime = !Config.state.screenTime
            }
        }

        SettingRow {
            id: wipeRow

            property bool confirming: false

            title: "Effacer l'historique"
            description: wipeRow.confirming ? "Tout le temps d'écran enregistré sur cette machine sera supprimé" : root.st.files.length > 0 ? `${root.st.files.length} jour${root.st.files.length > 1 ? "s" : ""} gardé${root.st.files.length > 1 ? "s" : ""} (90 jours au plus)` : "Gardé 90 jours au plus"

            TextButton {
                visible: wipeRow.confirming
                text: "Annuler"
                onClicked: wipeRow.confirming = false
            }

            // Deux clics : rien n'est effacé par erreur
            TextButton {
                danger: true
                icon: "trash-2"
                text: wipeRow.confirming ? "Confirmer" : "Effacer"
                onClicked: {
                    if (wipeRow.confirming) {
                        root.st.clear();
                        root.offset = 0;
                    }
                    wipeRow.confirming = !wipeRow.confirming;
                }
            }
        }
    }
}

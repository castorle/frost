pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.components
import qs.services
import qs.theme

// Page principale : tuiles, réglages, notifications.
ColumnLayout {
    id: root

    signal openPage(string name)

    // Heure, pour la durée de connexion du VPN
    property real now: Date.now()

    spacing: 12

    Timer {
        running: Vpn.active
        interval: 1000
        repeat: true
        triggeredOnStart: true
        onTriggered: root.now = Date.now()
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 4
        spacing: 8

        StyledText {
            Layout.fillWidth: true
            text: "Réglages rapides"
            color: Theme.sub
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.ExtraBold
            font.letterSpacing: 0.8
        }

        TextButton {
            icon: "settings"
            text: "Paramètres"
            implicitHeight: 26
            onClicked: Panels.show("settings", null)
        }
    }

    // Portable : batterie et temps restant estimé
    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 4
        visible: Battery.available
        spacing: 8

        Icon {
            name: Battery.icon
            size: 18
            color: Battery.charging ? Theme.accentText : Theme.fg2
        }

        StyledText {
            text: `${Battery.percent} %`
            font.family: Theme.fontMono
            font.weight: Font.Bold
        }

        StyledText {
            Layout.fillWidth: true
            text: Battery.estimate
            color: Theme.muted
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.Medium
            elide: Text.ElideRight
        }
    }

    GridLayout {
        // Tuile seule sur sa ligne (nombre impair avant un bandeau ou en fin de grille) :
        // élargie, lue par Tile.qml
        readonly property var spanned: {
            const out = [];
            let run = [];
            const flush = () => {
                if (run.length % 2 === 1)
                    out.push(run[run.length - 1]);
                run = [];
            };
            for (let i = 0; i < visibleChildren.length; i++) {
                const c = visibleChildren[i];
                if (c.wide === true)
                    flush();
                else if (c.wide === false)
                    run.push(c);
            }
            flush();
            return out;
        }

        Layout.fillWidth: true
        columns: 2
        columnSpacing: Theme.gap
        rowSpacing: Theme.gap

        Tile {
            visible: Network.available && Network.wifi !== null
            icon: Network.wifiEnabled ? (Network.active ? Network.icon : "wifi") : "wifi-off"
            title: "Wi-Fi"
            subtitle: !Network.wifiEnabled ? "Désactivé" : Network.active ? Network.active.name : "Non connecté"
            active: Network.wifiEnabled
            hasPage: true
            onClicked: Network.toggleWifi()
            onPageRequested: root.openPage("wifi")
        }

        Tile {
            visible: Bluetooth.available
            icon: Bluetooth.connectedCount > 0 ? "bluetooth-connected" : Bluetooth.enabled ? "bluetooth" : "bluetooth-off"
            title: "Bluetooth"
            subtitle: !Bluetooth.enabled ? "Désactivé" : Bluetooth.connectedCount > 0 ? `${Bluetooth.connectedCount} connecté${Bluetooth.connectedCount > 1 ? "s" : ""}` : "Aucun"
            active: Bluetooth.enabled
            hasPage: true
            onClicked: Bluetooth.toggle()
            onPageRequested: root.openPage("bluetooth")
        }

        // NordVPN (services/Vpn.qml) : bandeau sous Wi-Fi et Bluetooth, lieu à droite
        // (celui de la connexion, sinon le dernier, où mène le clic)
        Tile {
            readonly property bool usable: Vpn.ready && Vpn.loggedIn
            readonly property string place: Vpn.state === "connecting" ? Vpn.target : Vpn.last

            visible: Vpn.installed
            wide: true
            icon: Vpn.icon
            title: "VPN"
            subtitle: {
                if (Vpn.daemon === "down")
                    return "Service arrêté";
                if (!Vpn.ready)
                    return "Accès refusé";
                if (!Vpn.loggedIn)
                    return "Compte à connecter";
                if (Vpn.connected)
                    return [Vpn.protocolName, Vpn.since > 0 ? Vpn.duration((root.now - Vpn.since) / 1000) : ""].filter(s => s !== "").join(" · ") || "Connecté";
                return ({
                        connecting: "Connexion…",
                        paused: Vpn.pauseUntil > root.now ? `En pause · reprise dans ${Vpn.duration((Vpn.pauseUntil - root.now) / 1000)}` : "En pause",
                        disconnected: Vpn.offline ? "Hors ligne" : Vpn.blocking ? "Internet bloqué" : "Désactivé"
                    })[Vpn.state] ?? "";
            }
            emoji: !usable ? "" : Vpn.connected ? Vpn.flag(Vpn.country) : Vpn.flag(Vpn.locationCountry(place))
            detail: !usable ? "" : Vpn.connected ? Vpn.currentLabel : Vpn.label(place)
            detailMuted: !Vpn.up
            active: Vpn.up
            hasPage: true
            onClicked: usable ? Vpn.toggle() : root.openPage("vpn")
            onPageRequested: root.openPage("vpn")
        }

        Tile {
            visible: Modes.list.length > 1
            icon: Modes.current?.icon ?? "monitor"
            title: Modes.current?.name ?? "Mode"
            subtitle: Modes.label
            active: !Modes.isDefault
            hasPage: true
            onClicked: Modes.next()
            onPageRequested: root.openPage("modes")
        }

        Tile {
            icon: "moon"
            title: "Veilleuse"
            subtitle: NightLight.auto ? `Auto · ${NightLight.enabled ? `${NightLight.temperature} K` : "jour"}` : NightLight.enabled ? `${NightLight.temperature} K` : "Désactivée"
            active: NightLight.enabled
            onClicked: NightLight.toggle()
        }

        Tile {
            icon: Notifs.dnd ? "bell-off" : "bell"
            title: "Ne pas déranger"
            subtitle: Notifs.dnd ? (Notifs.dndReason || "Activé") : "Désactivé"
            active: Notifs.dnd
            onClicked: Notifs.toggleDnd()
        }

        Tile {
            icon: "coffee"
            title: "Caféine"
            subtitle: Idle.caffeine ? "Veille suspendue" : "Désactivée"
            active: Idle.caffeine
            onClicked: Idle.toggleCaffeine()
        }

        Tile {
            visible: Audio.micAvailable
            icon: Audio.micMuted ? "mic-off" : "mic"
            title: "Micro"
            subtitle: Audio.micMuted ? "Coupé" : "Actif"
            active: !Audio.micMuted
            onClicked: Audio.toggleMic()
        }

        Tile {
            visible: Keyboard.available
            icon: "keyboard"
            title: "Clavier"
            subtitle: Keyboard.layoutName
            onClicked: Keyboard.toggle()
        }

        Tile {
            icon: "scan"
            title: "Capture"
            subtitle: "Zone · Super+Maj+S"
            hasPage: true
            onClicked: Capture.region()
            onPageRequested: root.openPage("capture")
        }

        Tile {
            icon: Recorder.recording ? "circle-dot" : "video"
            title: "Enregistrer"
            subtitle: Recorder.recording ? Recorder.clock : Recorder.target === "region" ? "Sélection" : "Écran entier"
            active: Recorder.recording
            hasPage: true
            onClicked: Recorder.toggle()
            onPageRequested: root.openPage("record")
        }
    }

    // Réglages
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2

        VolumeRow {
            hasPage: true
            onPageRequested: root.openPage("audio")
        }

        // Luminosité (portable)
        RowLayout {
            Layout.fillWidth: true
            visible: Brightness.available
            spacing: 6

            Item {
                implicitWidth: 28
                implicitHeight: 28

                Icon {
                    anchors.centerIn: parent
                    name: "sun"
                }
            }

            Slider {
                Layout.fillWidth: true
                value: Brightness.value
                onMoved: v => Brightness.set(v, false)
            }

            StyledText {
                Layout.preferredWidth: 40
                horizontalAlignment: Text.AlignRight
                text: `${Math.round(Brightness.value * 100)} %`
                color: Theme.fg2
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeSmall
            }

            Item {
                implicitWidth: 28
            }
        }

        // Température de la veilleuse, seulement quand elle est active
        RowLayout {
            Layout.fillWidth: true
            visible: NightLight.enabled
            spacing: 6

            Item {
                implicitWidth: 28
                implicitHeight: 28

                Icon {
                    anchors.centerIn: parent
                    name: "moon"
                }
            }

            Slider {
                Layout.fillWidth: true
                value: (NightLight.temperature - 2500) / 3500
                onMoved: v => NightLight.setTemperature(2500 + v * 3500)
            }

            StyledText {
                Layout.preferredWidth: 52
                horizontalAlignment: Text.AlignRight
                text: `${NightLight.temperature} K`
                color: Theme.fg2
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeSmall
            }

            Item {
                implicitWidth: 28
            }
        }

        StyledText {
            Layout.fillWidth: true
            Layout.leftMargin: 34
            visible: Audio.ready
            text: `Sortie : ${Audio.outputName}`
            color: Theme.muted
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.Medium
            elide: Text.ElideRight
        }
    }

    // Mini lecteur
    Rectangle {
        Layout.fillWidth: true
        visible: Media.available
        implicitHeight: 72
        radius: Theme.tileRadius
        color: Theme.soft

        RowLayout {
            anchors {
                fill: parent
                margins: 10
            }
            spacing: 10

            // Coins arrondis aussi sur l'image (clip: true ne coupe qu'au rectangle)
            ClippingRectangle {
                Layout.preferredWidth: 52
                Layout.preferredHeight: 52
                radius: 10
                color: Theme.soft2

                Image {
                    anchors.fill: parent
                    source: Media.art
                    sourceSize: Qt.size(104, 104)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }

                Icon {
                    anchors.centerIn: parent
                    visible: Media.art === ""
                    name: "music"
                    color: Theme.muted
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                StyledText {
                    Layout.fillWidth: true
                    text: Media.title || "Rien en lecture"
                    font.weight: Font.Bold
                    elide: Text.ElideRight
                }

                StyledText {
                    Layout.fillWidth: true
                    text: [Media.artist, Media.source].filter(s => s !== "").join(" · ")
                    color: Theme.muted
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                }
            }

            MediaControls {}
        }
    }

    // Notifications
    SectionTitle {
        text: "Notifications"

        TextButton {
            visible: Notifs.count > 0
            text: "Tout effacer"
            implicitHeight: 24
            onClicked: Notifs.clearAll()
        }
    }

    Repeater {
        model: ScriptModel {
            values: Notifs.history
        }

        delegate: NotificationCard {
            required property var modelData

            Layout.fillWidth: true
            notif: modelData
        }
    }

    StyledText {
        Layout.fillWidth: true
        Layout.topMargin: 6
        Layout.bottomMargin: 6
        visible: Notifs.count === 0
        horizontalAlignment: Text.AlignHCenter
        text: "Aucune notification"
        color: Theme.muted
        font.weight: Font.Medium
    }
}

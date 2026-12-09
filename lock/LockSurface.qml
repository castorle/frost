pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import Quickshell.Widgets
import qs.components
import qs.config
import qs.services
import qs.theme

// Contenu d'un écran verrouillé : fond flouté + voile, horloge, date, avatar (~/.face),
// champ mot de passe (secousse en cas d'échec), statut, média, météo, notifications.
Item {
    id: root

    required property var context

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    Image {
        id: wallpaper

        anchors.fill: parent
        source: Wallpaper.current !== "" ? `file://${Wallpaper.current}` : ""
        sourceSize: Qt.size(root.width / 2, root.height / 2)
        fillMode: Image.PreserveAspectCrop
        visible: false
    }

    MultiEffect {
        anchors.fill: parent
        source: wallpaper
        blurEnabled: true
        blur: 1
        blurMax: 48
        autoPaddingEnabled: false
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.dark ? Qt.rgba(0.04, 0.08, 0.07, 0.55) : Qt.rgba(0.95, 0.97, 0.96, 0.45)
    }

    ColumnLayout {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -40
        spacing: 0

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            text: TimeFormat.time(clock.date, false)
            font.pixelSize: 132
            font.weight: Font.ExtraBold
            font.letterSpacing: -2
        }

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: -6
            text: Qt.locale("fr_FR").toString(clock.date, "dddd d MMMM")
            color: Theme.fg2
            font.pixelSize: 22
            font.weight: Font.Bold
        }

        Avatar {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 44
        }

        // Champ mot de passe en pilule, 300 × 46
        Item {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 22
            implicitWidth: 300
            implicitHeight: 46

            Rectangle {
                id: pill

                width: parent.width
                height: parent.height
                radius: height / 2
                color: Theme.alpha(Theme.card, 0.85)
                border.width: 1
                border.color: input.activeFocus ? Theme.accentLine : Theme.line

                SequentialAnimation {
                    id: shake

                    loops: 1

                    NumberAnimation {
                        target: pill
                        property: "x"
                        to: -14
                        duration: 50
                    }
                    NumberAnimation {
                        target: pill
                        property: "x"
                        to: 12
                        duration: 70
                    }
                    NumberAnimation {
                        target: pill
                        property: "x"
                        to: -8
                        duration: 60
                    }
                    NumberAnimation {
                        target: pill
                        property: "x"
                        to: 5
                        duration: 50
                    }
                    NumberAnimation {
                        target: pill
                        property: "x"
                        to: 0
                        duration: 40
                    }
                }

                Connections {
                    target: root.context

                    function onFailuresChanged(): void {
                        shake.restart();
                    }
                }

                TextInput {
                    id: input

                    anchors {
                        left: parent.left
                        right: submit.left
                        leftMargin: 20
                        rightMargin: 8
                        verticalCenter: parent.verticalCenter
                    }
                    focus: true
                    clip: true
                    echoMode: TextInput.Password
                    passwordCharacter: "•"
                    color: Theme.fg
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontSizeLarge
                    enabled: !root.context.busy
                    text: root.context.currentText
                    onTextChanged: root.context.currentText = text
                    onAccepted: root.context.tryUnlock()
                    Component.onCompleted: forceActiveFocus()

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: input.text === ""
                        text: root.context.busy ? "Vérification…" : "Mot de passe"
                        color: Theme.muted
                        font.pixelSize: Theme.fontSizeLarge
                        font.weight: Font.Medium
                    }
                }

                MouseArea {
                    id: submit

                    anchors {
                        right: parent.right
                        rightMargin: 6
                        verticalCenter: parent.verticalCenter
                    }
                    width: 34
                    height: 34
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.context.tryUnlock()

                    Rectangle {
                        anchors.fill: parent
                        radius: 17
                        color: Theme.accent
                    }

                    Icon {
                        anchors.centerIn: parent
                        name: root.context.busy ? "loader-circle" : "arrow-right"
                        color: Theme.textOnAccent
                    }
                }
            }
        }

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 10
            text: root.context.error
            color: Theme.danger
            opacity: text !== "" ? 1 : 0
        }
    }

    // En haut à droite : disposition clavier, Wi-Fi, batterie
    RowLayout {
        anchors {
            top: parent.top
            right: parent.right
            margins: 24
        }
        spacing: 14

        StyledText {
            visible: Keyboard.available
            text: Keyboard.layout
            color: Theme.fg2
        }

        Icon {
            visible: Network.available
            name: Network.icon
            color: Theme.fg2
        }

        RowLayout {
            visible: Config.hasBattery
            spacing: 4

            Icon {
                name: UPower.displayDevice.state === UPowerDeviceState.Charging ? "battery-charging" : "battery"
                color: Theme.fg2
            }

            StyledText {
                text: `${Math.round(UPower.displayDevice.percentage * 100)} %`
                color: Theme.fg2
                font.family: Theme.fontMono
            }
        }
    }

    // En bas à gauche : mini lecteur (pochette, titre, progression, commandes).
    // Paramètres → Veille : complet, sans pochette ou masqué
    readonly property string mediaMode: Config.state.lockMedia
    readonly property string notifMode: Config.state.lockNotifs

    Timer {
        running: Media.playing
        repeat: true
        interval: 1000
        onTriggered: Media.player?.positionChanged()
    }

    Rectangle {
        anchors {
            left: parent.left
            bottom: parent.bottom
            margins: 24
        }
        visible: Media.available && root.mediaMode !== "off"
        width: 380
        height: 80
        radius: Theme.tileRadius
        color: Theme.alpha(Theme.card, 0.8)
        border.width: 1
        border.color: Theme.line

        RowLayout {
            anchors {
                fill: parent
                margins: 12
            }
            spacing: 12

            ClippingRectangle {
                implicitWidth: 56
                implicitHeight: 56
                radius: 10
                color: Theme.soft2

                Image {
                    anchors.fill: parent
                    visible: root.mediaMode === "full"
                    source: root.mediaMode === "full" ? Media.art : ""
                    sourceSize: Qt.size(112, 112)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }

                Icon {
                    anchors.centerIn: parent
                    visible: Media.art === "" || root.mediaMode !== "full"
                    name: "music"
                    color: Theme.muted
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3

                StyledText {
                    Layout.fillWidth: true
                    text: Media.title || "Rien en lecture"
                    font.weight: Font.Bold
                    elide: Text.ElideRight
                }

                StyledText {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: Media.artist
                    color: Theme.muted
                    font.pixelSize: Theme.fontSizeSmall
                    elide: Text.ElideRight
                }

                // Progression (lecteurs qui donnent une durée)
                Rectangle {
                    Layout.fillWidth: true
                    Layout.topMargin: 3
                    visible: (Media.player?.lengthSupported ?? false) && (Media.player?.length ?? 0) > 0 && Media.player.length < 86400
                    implicitHeight: 3
                    radius: 1.5
                    color: Theme.soft2

                    Rectangle {
                        width: parent.width * Math.min(1, (Media.player?.position ?? 0) / Math.max(1, Media.player?.length ?? 1))
                        height: parent.height
                        radius: 1.5
                        color: Theme.accent
                    }
                }
            }

            MediaControls {}
        }
    }

    // Notifications reçues depuis le verrouillage, regroupées par appli : nom et nombre
    // seulement (rien du contenu sur un écran verrouillé)
    property real lockedAt: Date.now()
    readonly property var away: {
        const groups = [];
        for (const n of Notifs.list) {
            if ((Notifs.times[n.id] ?? 0) < lockedAt)
                continue;
            const name = n.appName || "Notification";
            const g = groups.find(x => x.name === name);
            if (g)
                g.count++;
            else
                groups.push({ name, count: 1, icon: Notifs.iconOf(n) });
        }
        return groups.slice(0, 4);
    }

    Rectangle {
        anchors {
            right: parent.right
            bottom: parent.bottom
            rightMargin: 24
            bottomMargin: 72
        }
        visible: root.away.length > 0 && root.notifMode === "apps"
        width: 260
        height: awayColumn.implicitHeight + 24
        radius: Theme.tileRadius
        color: Theme.alpha(Theme.card, 0.8)
        border.width: 1
        border.color: Theme.line

        ColumnLayout {
            id: awayColumn

            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: 12
            }
            spacing: 8

            StyledText {
                text: "PENDANT TON ABSENCE"
                color: Theme.sub
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.ExtraBold
                font.letterSpacing: 0.8
            }

            Repeater {
                model: root.away

                delegate: RowLayout {
                    required property var modelData

                    Layout.fillWidth: true
                    spacing: 10

                    Item {
                        implicitWidth: 20
                        implicitHeight: 20

                        IconImage {
                            anchors.fill: parent
                            visible: modelData.icon !== ""
                            source: modelData.icon
                        }

                        Icon {
                            anchors.centerIn: parent
                            visible: modelData.icon === ""
                            name: "bell"
                            color: Theme.fg2
                        }
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: modelData.name
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        implicitWidth: countLabel.implicitWidth + 14
                        implicitHeight: 20
                        radius: 10
                        color: Theme.accentSoft

                        StyledText {
                            id: countLabel

                            anchors.centerIn: parent
                            text: modelData.count
                            color: Theme.accentText
                            font.family: Theme.fontMono
                            font.weight: Font.Bold
                        }
                    }
                }
            }
        }
    }

    // En bas à droite : météo et notifications
    RowLayout {
        anchors {
            right: parent.right
            bottom: parent.bottom
            margins: 28
        }
        spacing: 18

        RowLayout {
            visible: Weather.available
            spacing: 6

            Icon {
                name: Weather.icon
                color: Theme.fg2
            }

            StyledText {
                text: `${Weather.temp}°`
                color: Theme.fg2
            }
        }

        RowLayout {
            visible: root.notifMode !== "off"
            spacing: 6

            Icon {
                name: Notifs.count > 0 ? "bell-dot" : "bell"
                color: Theme.fg2
            }

            StyledText {
                text: Notifs.count
                color: Theme.fg2
                font.family: Theme.fontMono
            }
        }
    }
}

import QtQuick
import QtQuick.Effects

// Écran de connexion SDDM de frost : fond d'écran flouté, horloge, carte de verre
// (avatar, mot de passe), session et alimentation en bas. Couleurs, fond, avatar, police
// et icônes copiés dans le thème par tools/install-system-themes.sh (le greeter tourne
// sous l'utilisateur sddm, sans accès au dossier personnel).
Rectangle {
    id: root

    readonly property color accent: config.accent
    readonly property color onAccent: config.onAccent
    readonly property color surface: config.surface
    readonly property color fg: config.text
    readonly property color muted: config.textMuted
    readonly property color danger: config.error
    readonly property string font: manrope.status === FontLoader.Ready ? manrope.name : "sans-serif"

    property string userName: userModel.lastUser
    property string realName: ""
    property string userIcon: ""
    property int sessionIndex: sessionModel.lastIndex
    property var sessionNames: []
    property string message: ""

    function login(): void {
        message = "";
        sddm.login(userName, password.text, sessionIndex);
    }

    width: 1920
    height: 1080
    color: surface

    FontLoader {
        id: manrope

        source: "Manrope.ttf"
    }

    // Utilisateur et sessions (modèles de SDDM)
    Repeater {
        model: userModel

        delegate: Item {
            Component.onCompleted: {
                // Sans dernier utilisateur connu (premier démarrage, aperçu) : le premier compte
                if (root.userName === "" && index === 0)
                    root.userName = model.name;
                if (model.name === root.userName) {
                    root.realName = model.realName;
                    root.userIcon = model.icon;
                }
            }
        }
    }

    Repeater {
        model: sessionModel

        delegate: Item {
            Component.onCompleted: {
                const n = root.sessionNames.slice();
                n[index] = model.name;
                root.sessionNames = n;
            }
        }
    }

    Connections {
        target: sddm

        function onLoginFailed(): void {
            root.message = "Mot de passe incorrect";
            password.text = "";
            shake.restart();
        }
    }

    // Fond d'écran flouté et voilé
    Image {
        id: wallpaper

        anchors.fill: parent
        source: "background.jpg"
        fillMode: Image.PreserveAspectCrop
        visible: false
    }

    MultiEffect {
        anchors.fill: parent
        source: wallpaper
        blurEnabled: true
        blur: 1
        blurMax: 64
        saturation: 0.1
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.28)
    }

    // Horloge
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.16
        spacing: 4

        Text {
            id: clock

            anchors.horizontalCenter: parent.horizontalCenter
            color: root.fg
            font.family: root.font
            font.pixelSize: 112
            font.weight: Font.Bold
        }

        Text {
            id: date

            anchors.horizontalCenter: parent.horizontalCenter
            color: root.muted
            font.family: root.font
            font.pixelSize: 22
            font.weight: Font.Medium
        }

        Timer {
            running: true
            repeat: true
            interval: 1000
            triggeredOnStart: true
            onTriggered: {
                const now = new Date();
                clock.text = Qt.formatTime(now, "HH:mm");
                const d = Qt.locale("fr_FR").toString(now, "dddd d MMMM");
                date.text = d.charAt(0).toUpperCase() + d.slice(1);
            }
        }
    }

    // Carte de verre
    Rectangle {
        id: card

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.horizontalCenterOffset: 0
        y: parent.height * 0.44
        width: 380
        height: content.implicitHeight + 56
        radius: 28
        color: Qt.rgba(root.surface.r, root.surface.g, root.surface.b, 0.5)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.1)
        opacity: 0
        scale: 0.96

        Component.onCompleted: {
            opacity = 1;
            scale = 1;
        }

        Behavior on opacity {
            NumberAnimation {
                duration: 400
                easing.type: Easing.OutCubic
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: 400
                easing.type: Easing.OutCubic
            }
        }

        SequentialAnimation {
            id: shake

            NumberAnimation {
                target: card
                property: "anchors.horizontalCenterOffset"
                to: -10
                duration: 60
            }
            NumberAnimation {
                target: card
                property: "anchors.horizontalCenterOffset"
                to: 10
                duration: 80
            }
            NumberAnimation {
                target: card
                property: "anchors.horizontalCenterOffset"
                to: -6
                duration: 70
            }
            NumberAnimation {
                target: card
                property: "anchors.horizontalCenterOffset"
                to: 0
                duration: 60
            }
        }

        Column {
            id: content

            anchors.horizontalCenter: parent.horizontalCenter
            y: 28
            width: parent.width - 56
            spacing: 14

            // Avatar rond : celui de frost (~/.face copié), sinon celui de SDDM, sinon l'initiale
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 96
                height: 96

                Image {
                    id: avatar

                    anchors.fill: parent
                    source: "avatar.png"
                    fillMode: Image.PreserveAspectCrop
                    sourceSize: Qt.size(192, 192)
                    visible: false
                    onStatusChanged: {
                        if (status === Image.Error && root.userIcon !== "" && source.toString() !== root.userIcon)
                            source = root.userIcon;
                    }
                }

                Rectangle {
                    id: avatarMask

                    anchors.fill: parent
                    radius: width / 2
                    visible: false
                    layer.enabled: true
                }

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.25)
                    visible: avatar.status !== Image.Ready

                    Text {
                        anchors.centerIn: parent
                        text: (root.realName || root.userName).charAt(0).toUpperCase()
                        color: root.fg
                        font.family: root.font
                        font.pixelSize: 40
                        font.weight: Font.Bold
                    }
                }

                MultiEffect {
                    anchors.fill: parent
                    source: avatar
                    visible: avatar.status === Image.Ready
                    maskEnabled: true
                    maskSource: avatarMask
                }

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: "transparent"
                    border.width: 2
                    border.color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.6)
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.realName || root.userName
                color: root.fg
                font.family: root.font
                font.pixelSize: 20
                font.weight: Font.DemiBold
            }

            // Mot de passe en pilule, flèche d'accent pour valider
            Rectangle {
                width: parent.width
                height: 48
                radius: height / 2
                color: Qt.rgba(1, 1, 1, 0.06)
                border.width: 1
                border.color: password.activeFocus ? root.accent : Qt.rgba(1, 1, 1, 0.12)

                TextInput {
                    id: password

                    anchors {
                        left: parent.left
                        right: submit.left
                        verticalCenter: parent.verticalCenter
                        leftMargin: 20
                        rightMargin: 10
                    }
                    focus: true
                    echoMode: TextInput.Password
                    passwordCharacter: "•"
                    color: root.fg
                    selectionColor: root.accent
                    font.family: root.font
                    font.pixelSize: 16
                    clip: true
                    Keys.onReturnPressed: root.login()
                    Keys.onEnterPressed: root.login()

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: password.text === ""
                        text: "Mot de passe"
                        color: root.muted
                        font.family: root.font
                        font.pixelSize: 16
                    }
                }

                Rectangle {
                    id: submit

                    anchors {
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                        rightMargin: 6
                    }
                    width: 36
                    height: 36
                    radius: 18
                    color: submitArea.containsMouse ? Qt.lighter(root.accent, 1.08) : root.accent

                    Image {
                        anchors.centerIn: parent
                        source: "icons/arrow-right.svg"
                        sourceSize: Qt.size(18, 18)
                    }

                    MouseArea {
                        id: submitArea

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.login()
                    }
                }
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: root.message !== "" ? root.message : keyboard.capsLock ? "Verr. Maj activé" : " "
                color: root.message !== "" ? root.danger : root.muted
                font.family: root.font
                font.pixelSize: 13
                font.weight: Font.Medium
            }
        }
    }

    // Session (clic : suivante) à gauche, alimentation à droite
    component GlassButton: Rectangle {
        id: button

        property string icon
        signal clicked

        width: 44
        height: 44
        radius: 22
        color: area.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.07)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.1)

        Image {
            anchors.centerIn: parent
            source: `icons/${button.icon}.svg`
            sourceSize: Qt.size(18, 18)
        }

        MouseArea {
            id: area

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: button.clicked()
        }
    }

    Rectangle {
        anchors {
            left: parent.left
            bottom: parent.bottom
            margins: 32
        }
        visible: root.sessionNames.length > 0
        width: sessionLabel.implicitWidth + 40
        height: 44
        radius: 22
        color: sessionArea.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.07)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.1)

        Text {
            id: sessionLabel

            anchors.centerIn: parent
            text: root.sessionNames[root.sessionIndex] ?? ""
            color: root.fg
            font.family: root.font
            font.pixelSize: 14
            font.weight: Font.DemiBold
        }

        MouseArea {
            id: sessionArea

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.sessionIndex = (root.sessionIndex + 1) % Math.max(1, root.sessionNames.length)
        }
    }

    Row {
        anchors {
            right: parent.right
            bottom: parent.bottom
            margins: 32
        }
        spacing: 10

        GlassButton {
            visible: sddm.canSuspend
            icon: "moon"
            onClicked: sddm.suspend()
        }

        GlassButton {
            visible: sddm.canReboot
            icon: "rotate-ccw"
            onClicked: sddm.reboot()
        }

        GlassButton {
            visible: sddm.canPowerOff
            icon: "power"
            onClicked: sddm.powerOff()
        }
    }
}

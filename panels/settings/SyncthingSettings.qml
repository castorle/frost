pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import qs.components
import qs.config
import qs.services
import qs.theme

// Paramètres → Connexions → Fichiers synchronisés : seule interface de Syncthing dans frost
// (services/Syncthing.qml). Le démon fait la synchro ; la page l'affiche et le pilote :
// état, cette machine, appareils et invitations, dossiers, réseau, automatismes de frost,
// notifications. L'interface web reste là pour les réglages avancés.
Section {
    id: root

    required property var settings
    // Dossier ou appareil déplié (identifiant), un seul à la fois
    property string openFolder: ""
    property string openDevice: ""
    property bool qrShown: false

    // Installation ou démarrage faits entre-temps ; dossier choisi pendant que la page
    // était fermée (sélecteur de services/Picker.qml)
    Component.onCompleted: {
        Syncthing.probe();
        takeFolder();
    }

    // Nouveau dossier choisi : formulaire rempli (tous les appareils cochés au départ) et
    // ramené à l'écran
    function takeFolder(): void {
        const dir = Picker.take("syncthing-folder");
        if (dir === "")
            return;
        addFolder.path = dir;
        addFolder.chosen = Syncthing.deviceIds.slice();
        folderName.text = dir.slice(dir.lastIndexOf("/") + 1);
        Qt.callLater(() => root.settings.openResult({
                section: "syncthing",
                row: "Ajouter un dossier"
            }));
    }

    Connections {
        target: root.settings

        function onOpenChanged(): void {
            root.qrShown = false;
        }
    }

    Connections {
        target: Picker

        function onPicked(): void {
            root.takeFolder();
        }
    }

    SyncthingSetup {}

    // ── État ─────────────────────────────────────────────────────────────────

    SettingsCard {
        title: "État"
        visible: Syncthing.ready

        ColumnLayout {
            Layout.fillWidth: true
            visible: Syncthing.ready
            spacing: 0

            SettingRow {
                title: Syncthing.devices.length > 0 ? "Synchro active" : "Synchro de fichiers"
                description: Syncthing.summary

                Switch {
                    visible: Syncthing.devices.length > 0
                    checked: !Syncthing.allPaused
                    onToggled: Syncthing.allPaused ? Syncthing.resumeAll(null) : Syncthing.pauseAll(null)
                }
            }

            ProgressBar {
                Layout.fillWidth: true
                Layout.rightMargin: 4
                Layout.bottomMargin: 10
                visible: Syncthing.syncing && Syncthing.needBytes > 0
                value: Syncthing.progress
            }
        }
    }

    // ── Cette machine ────────────────────────────────────────────────────────

    SettingsCard {
        title: "Cette machine"
        visible: Syncthing.ready

        SettingRow {
            visible: Syncthing.ready
            title: "Syncthing"
            description: `${Syncthing.version !== "" ? `Version ${Syncthing.version.replace(/^v/, "")} · ` : ""}en marche`

            TextButton {
                icon: "power"
                text: "Arrêter"
                onClicked: Syncthing.stop()
            }
        }

        SettingRow {
            visible: Syncthing.ready
            title: "Démarrer à l'ouverture de session"
            description: "Syncthing tourne en arrière-plan dès la connexion"

            Switch {
                checked: Syncthing.autostart
                onToggled: Syncthing.setAutostart(!Syncthing.autostart)
            }
        }

        SettingRow {
            visible: Syncthing.ready
            title: "Identifiant de cette machine"
            description: `${Syncthing.shortID}-… · à ajouter sur l'autre machine`

            IconButton {
                visible: qrProbe.found
                icon: "qr-code"
                onClicked: {
                    qr.running = true;
                    root.qrShown = true;
                }
            }

            TextButton {
                icon: "copy"
                text: "Copier"
                onClicked: Syncthing.copyId()
            }
        }

        SettingRow {
            visible: Syncthing.ready
            title: "Nom de cette machine"
            description: "Celui que voient les autres appareils"

            InputField {
                id: myName

                Layout.preferredWidth: 200
                text: Syncthing.myName
                placeholder: "Fixe, Portable…"
                onAccepted: renameMe.clicked(null)
            }

            TextButton {
                id: renameMe

                visible: myName.text.trim() !== "" && myName.text.trim() !== Syncthing.myName
                text: "Renommer"
                onClicked: Syncthing.setDeviceName(Syncthing.myID, myName.text.trim())
            }
        }

        SettingRow {
            visible: Syncthing.ready && Syncthing.exposed
            title: "L'interface de Syncthing est accessible depuis le réseau"
            description: "Elle n'écoute pas seulement sur cette machine (127.0.0.1) : à changer dans l'interface web, Actions → Configuration → Interface graphique"

            Icon {
                name: "triangle-alert"
                size: 18
                color: Theme.danger
            }
        }
    }

    // ── Appareils ────────────────────────────────────────────────────────────

    SettingsCard {
        title: "Appareils"
        visible: Syncthing.ready

        // Invitations reçues : appareils
        Repeater {
            model: Syncthing.pendingDeviceIds

            delegate: SettingRow {
                id: invite

                required property string modelData
                readonly property var p: Syncthing.pendingDevices.find(x => x.id === modelData) ?? null

                title: `${invite.p?.name || "Un appareil"} veut se connecter`
                description: `${modelData.slice(0, 7)}…${invite.p && invite.p.address !== "" ? ` · ${invite.p.address}` : ""}`

                TextButton {
                    text: "Ignorer"
                    onClicked: Syncthing.ignoreDevice(invite.modelData)
                }

                TextButton {
                    primary: true
                    text: "Accepter"
                    onClicked: Syncthing.acceptDevice(invite.modelData, invite.p?.name ?? "")
                }
            }
        }

        // Invitations reçues : dossiers
        Repeater {
            model: Syncthing.pendingFolderKeys

            delegate: SyncthingInvite {
                required property string modelData

                inviteKey: modelData
            }
        }

        Repeater {
            model: Syncthing.deviceIds

            delegate: SyncthingDevice {
                required property string modelData

                deviceId: modelData
                expanded: root.openDevice === modelData
                onClicked: root.openDevice = expanded ? "" : modelData
            }
        }

        // Ajout par identifiant, vérifié par Syncthing avant l'envoi
        ColumnLayout {
            id: addDevice

            property bool adding: false
            property bool checking: false
            property string error: ""

            function reset(): void {
                adding = false;
                error = "";
                newId.text = "";
                newName.text = "";
            }

            function submit(): void {
                if (newId.text.trim() === "" || checking)
                    return;
                checking = true;
                error = "";
                Syncthing.checkDeviceId(newId.text, (id, err) => {
                    addDevice.checking = false;
                    if (id === "" || err !== "") {
                        addDevice.error = err !== "" ? err : "Identifiant invalide";
                        return;
                    }
                    Syncthing.addDevice(id, newName.text.trim(), ok => {
                        if (ok)
                            addDevice.reset();
                    });
                });
            }

            Layout.fillWidth: true
            visible: Syncthing.ready
            spacing: 6

            SettingRow {
                title: "Ajouter un appareil"
                description: Syncthing.deviceIds.length === 0 ? "Colle l'identifiant de l'autre machine : sur elle, Paramètres → Fichiers synchronisés → Copier" : "Par son identifiant"

                TextButton {
                    visible: !addDevice.adding
                    icon: "plus"
                    text: "Ajouter…"
                    onClicked: {
                        addDevice.adding = true;
                        newId.focusInput();
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.bottomMargin: 10
                visible: addDevice.adding
                spacing: 6

                InputField {
                    id: newId

                    Layout.fillWidth: true
                    placeholder: "Identifiant : ABCDEF1-GHIJKL2-…"
                    onAccepted: addDevice.submit()
                }

                InputField {
                    id: newName

                    Layout.fillWidth: true
                    placeholder: "Nom (facultatif) : Portable, Fixe…"
                    onAccepted: addDevice.submit()
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    StyledText {
                        Layout.fillWidth: true
                        text: addDevice.error
                        color: Theme.danger
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.Medium
                        wrapMode: Text.Wrap
                    }

                    TextButton {
                        text: "Annuler"
                        onClicked: addDevice.reset()
                    }

                    TextButton {
                        primary: true
                        text: addDevice.checking ? "…" : "Ajouter"
                        enabled: newId.text.trim() !== "" && !addDevice.checking
                        onClicked: addDevice.submit()
                    }
                }
            }
        }
    }

    // ── Dossiers ─────────────────────────────────────────────────────────────

    SettingsCard {
        title: "Dossiers synchronisés"
        visible: Syncthing.ready

        Repeater {
            model: Syncthing.folderIds

            delegate: SyncthingFolder {
                required property string modelData

                folderId: modelData
                expanded: root.openFolder === modelData
                onClicked: root.openFolder = expanded ? "" : modelData
            }
        }

        // Nouveau dossier : sélecteur, nom, appareils (tous cochés au départ)
        ColumnLayout {
            id: addFolder

            property string path: ""
            property var chosen: []

            function reset(): void {
                path = "";
                chosen = [];
            }

            Layout.fillWidth: true
            visible: Syncthing.ready
            spacing: 6

            SettingRow {
                title: "Ajouter un dossier"
                description: addFolder.path !== "" ? Syncthing.tilde(addFolder.path) : Syncthing.folderIds.length === 0 ? "Choisis un dossier de cette machine, puis les appareils avec qui le partager" : "Choisis un dossier de cette machine"

                TextButton {
                    icon: "folder-plus"
                    text: Picker.running ? "…" : addFolder.path !== "" ? "Changer…" : "Choisir…"
                    enabled: !Picker.running
                    onClicked: Picker.folder("syncthing-folder", addFolder.path !== "" ? addFolder.path : Syncthing.home, "Dossier à synchroniser")
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.bottomMargin: 10
                visible: addFolder.path !== ""
                spacing: 8

                InputField {
                    id: folderName

                    Layout.fillWidth: true
                    placeholder: "Nom du dossier"
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: 4

                    Repeater {
                        model: Syncthing.deviceIds

                        delegate: TextButton {
                            id: pick

                            required property string modelData
                            readonly property bool selected: addFolder.chosen.indexOf(modelData) !== -1

                            icon: pick.selected ? "check" : "plus"
                            primary: pick.selected
                            text: Syncthing.deviceName(modelData)
                            onClicked: addFolder.chosen = pick.selected ? addFolder.chosen.filter(d => d !== pick.modelData) : addFolder.chosen.concat([pick.modelData])
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Hint {
                        text: Syncthing.deviceIds.length === 0 ? "Pas encore d'autre appareil : le dossier sera partagé plus tard." : "Anciennes versions gardées un an dans .stversions."
                    }

                    TextButton {
                        text: "Annuler"
                        onClicked: addFolder.reset()
                    }

                    TextButton {
                        primary: true
                        text: "Ajouter"
                        enabled: folderName.text.trim() !== ""
                        onClicked: Syncthing.addFolder(addFolder.path, folderName.text.trim(), addFolder.chosen, ok => {
                            if (ok)
                                addFolder.reset();
                        })
                    }
                }
            }

        }
    }

    // ── Réseau ───────────────────────────────────────────────────────────────

    SettingsCard {
        title: "Réseau"
        visible: Syncthing.ready

        SettingRow {
            visible: Syncthing.ready
            title: "Limite de débit"
            description: "Envoi et réception"

            Segmented {
                model: [
                    { id: 0, label: "Aucune" },
                    { id: 1024, label: "1 Mo/s" },
                    { id: 5120, label: "5 Mo/s" },
                    { id: 20480, label: "20 Mo/s" }
                ]
                current: Syncthing.options.maxSendKbps === Syncthing.options.maxRecvKbps ? Syncthing.options.maxSendKbps : -1
                onSelected: id => Syncthing.setOptions({
                        maxSendKbps: id,
                        maxRecvKbps: id
                    })
            }
        }

        SettingRow {
            visible: Syncthing.ready
            title: "Utiliser les relais"
            description: "Nécessaire si les deux machines ne peuvent pas se joindre directement"

            Switch {
                checked: Syncthing.options.relaysEnabled ?? true
                onToggled: Syncthing.setOption("relaysEnabled", !(Syncthing.options.relaysEnabled ?? true))
            }
        }

        SettingRow {
            visible: Syncthing.ready
            title: "Découverte sur le réseau local"
            description: "Trouve les autres machines du même réseau sans passer par Internet"

            Switch {
                checked: Syncthing.options.localAnnounceEnabled ?? true
                onToggled: Syncthing.setOption("localAnnounceEnabled", !(Syncthing.options.localAnnounceEnabled ?? true))
            }
        }
    }

    // ── Automatismes (frost) ───────────────────────────────────────────────

    SettingsCard {
        title: "Automatismes"
        visible: Syncthing.installed
        description: "Faits par frost, pas par Syncthing. Une pause mise à la main avant reste en place."

        SettingRow {
            visible: Syncthing.installed
            title: "Pause en mode jeu"
            description: Config.state.gameModeAuto ? "Pendant une partie, reprise à la fermeture du jeu" : "Sans effet : le mode jeu automatique est coupé (Notifications)"

            Switch {
                checked: Config.state.syncthingPauseGame
                onToggled: Config.state.syncthingPauseGame = !Config.state.syncthingPauseGame
            }
        }

        SettingRow {
            visible: Syncthing.installed && Config.hasBattery
            title: "Pause sur batterie"
            description: "Reprise une fois sur secteur"

            Segmented {
                model: [
                    { id: "never", label: "Jamais" },
                    { id: "low", label: "Sous 20 %" },
                    { id: "always", label: "Toujours sur batterie" }
                ]
                current: Config.state.syncthingPauseBattery
                onSelected: id => Config.state.syncthingPauseBattery = id
            }
        }
    }

    SettingsCard {
        title: "Notifications"
        visible: Syncthing.installed
        description: "Une synchro normale reste silencieuse."

        Repeater {
            model: [
                { key: "syncthingNotifyInvites", title: "Invitations", description: "Un appareil veut se connecter ou partage un dossier" },
                { key: "syncthingNotifyErrors", title: "Erreurs", description: "Une seule fois par dossier, jusqu'à ce que l'erreur disparaisse" },
                { key: "syncthingNotifyConflicts", title: "Conflits", description: "Un fichier modifié sur deux machines à la fois" }
            ]

            delegate: SettingRow {
                id: notifyRow

                required property var modelData

                visible: Syncthing.installed
                title: modelData.title
                description: modelData.description

                Switch {
                    checked: Config.state[notifyRow.modelData.key]
                    onToggled: Config.state[notifyRow.modelData.key] = !Config.state[notifyRow.modelData.key]
                }
            }
        }
    }

    SettingsCard {
        visible: Syncthing.installed && Syncthing.daemon !== "stopped"

        SettingRow {
            visible: Syncthing.installed && Syncthing.daemon !== "stopped"
            title: "Interface web"
            description: "Réglages avancés de Syncthing, dans le navigateur"

            TextButton {
                icon: "globe"
                text: "Ouvrir l'interface web"
                onClicked: Syncthing.openWebUi()
            }
        }
    }

    // ── QR code de l'identifiant (qrencode, facultatif) ──────────────────────

    Process {
        id: qrProbe

        property bool found: false

        running: true
        command: ["sh", "-c", "command -v qrencode"]
        stdout: StdioCollector {
            onStreamFinished: qrProbe.found = text.trim() !== ""
        }
    }

    Process {
        id: qr

        property string svg: ""

        command: ["qrencode", "-t", "SVG", "-m", "1", "-o", "-", Syncthing.myID]
        stdout: StdioCollector {
            onStreamFinished: qr.svg = text
        }
    }

    // Petite fenêtre au-dessus des Paramètres ; un clic à côté la ferme
    MouseArea {
        parent: root.settings.contentItem
        anchors.fill: parent
        z: 100
        visible: root.qrShown
        onClicked: root.qrShown = false

        Rectangle {
            anchors.centerIn: parent
            width: 300
            height: qrColumn.implicitHeight + 36
            radius: Theme.tileRadius + 4
            color: Theme.card
            border.width: 1
            border.color: Theme.line

            MouseArea {
                anchors.fill: parent
            }

            ColumnLayout {
                id: qrColumn

                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: 18
                }
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true

                    StyledText {
                        Layout.fillWidth: true
                        text: "Identifiant de cette machine"
                        font.weight: Font.Bold
                    }

                    IconButton {
                        icon: "x"
                        onClicked: root.qrShown = false
                    }
                }

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: 232
                    implicitHeight: 232
                    radius: 10
                    color: "white"

                    Image {
                        anchors.centerIn: parent
                        width: 216
                        height: 216
                        source: qr.svg !== "" ? `data:image/svg+xml;charset=utf-8,${encodeURIComponent(qr.svg)}` : ""
                        sourceSize: Qt.size(216, 216)
                        fillMode: Image.PreserveAspectFit
                        smooth: false
                    }
                }

                StyledText {
                    Layout.fillWidth: true
                    text: Syncthing.myID
                    horizontalAlignment: Text.AlignHCenter
                    color: Theme.muted
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeSmall
                    wrapMode: Text.WrapAnywhere
                }

                Hint {
                    horizontalAlignment: Text.AlignHCenter
                    text: "À scanner avec l'appli Syncthing d'un téléphone, ou à copier sur l'autre machine."
                }
            }
        }
    }
}

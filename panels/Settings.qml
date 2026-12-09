pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.components
import qs.config
import qs.launcher
import qs.panels.controlcenter
import qs.panels.settings
import qs.services
import qs.theme

// Paramètres : fenêtre de verre centrée. À gauche, recherche (Ctrl + F, ou taper
// directement) et sections rangées par thème ; à droite, réglages en cartes.
// Les sections système réutilisent les pages du centre de contrôle ; les réglages
// s'appliquent en direct et sont enregistrés dans state.json.
PanelWindow {
    id: root

    readonly property var s: Config.state
    readonly property bool open: Panels.open === "settings"
    readonly property int fullWidth: Math.min(1000, (screen?.width ?? 1920) - 80)
    readonly property int fullHeight: Math.min(820, (screen?.height ?? 1080) - 80)
    readonly property int shadowPad: 32
    // Dernière section ouverte (Component.onCompleted), sinon Thème et fond d'écran
    property string section: ""
    property bool ready: false
    property real reveal: ready && open ? 1 : 0

    // Recherche dans tous les réglages
    readonly property string query: search.text
    property int selected: 0

    // Sections, dans l'ordre de la navigation. `items` : titres des réglages, pour la
    // recherche (le réglage trouvé est mis en évidence s'il porte ce titre).
    // `keys` : clés de state.json remises par « Réinitialiser ».
    readonly property var sections: [
        { id: "wifi", group: "Connexions", label: "Wi-Fi", icon: "wifi", description: "Réseaux sans fil", keys: [], visible: Network.available && Network.wifi !== null, items: ["Réseaux Wi-Fi", "Mot de passe", "Oublier un réseau", "Internet"] },
        { id: "bluetooth", group: "Connexions", label: "Bluetooth", icon: "bluetooth", description: "Appareils appairés et appairage", keys: [], visible: Bluetooth.available, items: ["Appareils Bluetooth", "Appairer", "Casque", "Manette"] },
        { id: "vpn", group: "Connexions", label: "VPN", icon: "shield", description: "NordVPN : connexion, kill switch, protection et compte", keys: [], visible: true, items: ["VPN", "NordVPN", "Connexion automatique", "Lieu au démarrage", "Protocole", "Post-quantique", "Kill switch", "Protection en temps réel", "Découverte du réseau local", "Compte Nord", "Abonnement", "Se déconnecter du compte", "Icône NordVPN", "Notifications de NordVPN", "Statistiques pour Nord"] },
        { id: "syncthing", group: "Connexions", label: "Fichiers synchronisés", icon: "folder-sync", description: "Dossiers partagés entre mes machines (Syncthing)", keys: [], visible: true, items: ["Syncthing", "Synchro de fichiers", "Synchro active", "Dossiers synchronisés", "Appareils", "Identifiant de cette machine", "Nom de cette machine", "Ajouter un appareil", "Ajouter un dossier", "Versions des fichiers", "Fichiers ignorés", "Conflits", "Démarrer à l'ouverture de session", "Limite de débit", "Utiliser les relais", "Découverte sur le réseau local", "Pause en mode jeu", "Pause sur batterie", "Notifications", "Interface web", "Mettre en pause"] },

        { id: "audio", group: "Appareils", label: "Son", icon: "volume-2", description: "Sorties, entrées, volume par appli et sons d'interface", keys: [], visible: true, items: ["Sortie audio", "Entrée audio", "Micro", "Volume par application", "Sons d'interface", "Volume"] },
        { id: "display", group: "Appareils", label: "Écran", icon: "monitor", description: "Luminosité, veilleuse, résolution, fréquence et échelle", keys: [], visible: true, items: ["Luminosité", "Veilleuse", "Veilleuse automatique", "Température", "Assombrir la nuit", "Transition", "Résolution", "Fréquence", "Échelle", "Fréquence variable (VRR)"] },
        { id: "keyboard", group: "Appareils", label: "Clavier", icon: "keyboard", description: "Dispositions, touches spéciales et raccourcis", keys: [], visible: true, items: ["Dispositions", "AZERTY", "QWERTY", "Verr. Maj", "Touche Compose", "Raccourcis clavier"] },
        { id: "mouse", group: "Appareils", label: "Souris et pavé tactile", icon: "mouse", description: "Pointeur, défilement, pavé tactile et coins actifs", keys: [], visible: true, items: ["Vitesse du pointeur", "Accélération", "Défilement naturel", "Pavé tactile", "Taper pour cliquer", "Désactiver pendant la frappe", "Vitesse de défilement", "Coins actifs"] },
        { id: "machine", group: "Appareils", label: "Machine et synchro", icon: "laptop", description: "PC fixe ou portable, batterie, réglages partagés, réinitialisation", keys: [], visible: true, items: ["Type de machine", "Profil appliqué", "Partager les réglages", "Limite de charge", "Batterie", "Tout réinitialiser"] },

        { id: "appearance", group: "Personnalisation", label: "Thème et fond d'écran", icon: "palette", description: "Couleurs, mode sombre, fond d'écran, curseur et texte", keys: ["cursorTheme", "cursorSize", "fontScale"], visible: true, items: ["Thème", "Couleur d'accent", "Mode", "Sombre", "Clair", "Fond d'écran", "Fonds aléatoires", "Wallhaven", "Thème du curseur", "Taille du curseur", "Taille du texte", "Police"] },
        { id: "effects", group: "Personnalisation", label: "Verre et animations", icon: "sparkles", description: "Transparence, reflets, formes et transitions", keys: ["barOpacity", "panelOpacity", "appTransparency", "glassSheen", "glassEdge", "shadows", "blobSurface", "frameBottomCorners", "panelRadius", "animations", "animSpeed"], visible: true, items: ["Opacité de la barre", "Opacité des panneaux", "Transparence des applis", "Reflet", "Liseré lumineux", "Ombres", "Ombre de la surface", "Surface d'un seul tenant", "Coins du bas de l'écran", "Arrondi des panneaux", "Animations", "Durée des transitions", "Flou"] },
        { id: "bar", group: "Personnalisation", label: "Barre", icon: "sliders-horizontal", description: "Hauteur, workspaces et éléments affichés", keys: ["barHeight", "workspaceCount", "launcherIcon", "showMedia", "showWeather", "showKeyboard", "showTray", "showSyncthing"], visible: true, items: ["Hauteur de la barre", "Workspaces affichés", "Icône du lanceur", "Média en cours de lecture", "Météo dans la barre", "Disposition clavier", "Zone de notification", "Alertes de synchro de fichiers"] },
        { id: "windows", group: "Personnalisation", label: "Fenêtres", icon: "app-window", description: "Focus, disposition, arrondi, espacements et flou (Hyprland)", keys: ["windowRounding", "gapsIn", "gapsOut", "borderSize", "blurSize", "blurPasses"], visible: true, items: ["Focus", "Disposition", "Nouvelles fenêtres flottantes", "Arrondi des fenêtres", "Espacement entre fenêtres", "Marge autour des fenêtres", "Épaisseur de bordure", "Taille du flou", "Passes de flou"] },

        { id: "notifications", group: "Bureau", label: "Notifications", icon: "bell", description: "Ne pas déranger, popups, règles par appli et mode jeu", keys: [], visible: true, items: ["Ne pas déranger", "Historique des notifications", "Position", "Durée", "Par appli", "Mode jeu automatique"] },
        { id: "modes", group: "Bureau", label: Modes.label, icon: "zap", description: "Modes du shell (Ne pas déranger, veille, WiVRn…)", keys: [], visible: Modes.list.length > 1, items: ["Modes", "Profil d'énergie", "WiVRn"] },
        { id: "idle", group: "Bureau", label: "Veille et verrouillage", icon: "moon", description: "Délais automatiques et écran de verrouillage", keys: [], visible: true, items: ["Caféine", "Verrouiller après", "Éteindre l'écran après", "Mettre en veille après", "Écran de verrouillage", "Lecteur", "Notifications sur l'écran verrouillé"] },
        { id: "apps", group: "Bureau", label: "Applis", icon: "layers", description: "Applis par défaut, recherche web et démarrage", keys: [], visible: true, items: ["Terminal", "Navigateur", "Fichiers", "Éditeur de code", "Recherche web", "Moteur de recherche", "Au démarrage"] },

        { id: "datetime", group: "Outils", label: "Date, heure et météo", icon: "clock", description: "Horloge, calendrier et ville de la météo", keys: [], visible: true, items: ["Format 24 h", "Secondes", "Premier jour de la semaine", "Ville", "Unités"] },
        { id: "calendars", group: "Outils", label: "Emplois du temps", icon: "calendar", description: "Agendas iCal affichés dans l'îlot", keys: [], visible: true, items: ["Emplois du temps", "Agendas", "Ajouter un emploi du temps", "Synchronisation", "iCal"] },
        { id: "capture", group: "Outils", label: "Capture", icon: "scan", description: "Captures d'écran et enregistrements", keys: [], visible: true, items: ["Capture d'écran", "Enregistrement d'écran", "Format", "Copier dans le presse-papier", "Dossier des captures", "Images par seconde", "Qualité", "Afficher le curseur", "Dossier des enregistrements"] },
        { id: "clipboard", group: "Outils", label: "Presse-papier", icon: "clipboard", description: "Historique des copies (Super + V)", keys: [], visible: true, items: ["Historique", "Éléments gardés", "Vider l'historique"] },

        { id: "screentime", group: "Système", label: "Temps d'écran", icon: "hourglass", description: "Temps passé par appli, par jour et par semaine", keys: [], visible: true, items: ["Temps d'écran aujourd'hui", "Applis les plus utilisées", "Catégories", "Suivre le temps d'écran", "Effacer l'historique"] },
        { id: "about", group: "Système", label: "À propos", icon: "info", description: "Matériel, système et version du rice", keys: [], visible: true, items: ["Processeur", "Carte graphique", "Mémoire", "Stockage", "Écran", "Batterie", "Version du rice", "Copier les informations"] }
    ]
    // Anciens identifiants (IPC, liens) → sections actuelles
    readonly property var aliases: ({ animations: "effects" })
    // Navigation : titres de groupe intercalés
    readonly property var navItems: sections.filter(x => x.visible).reduce((acc, x, i, all) => i === 0 || all[i - 1].group !== x.group ? acc.concat([{ header: x.group }, x]) : acc.concat([x]), [])
    readonly property var current: sections.find(x => x.id === section && x.visible) ?? sections.find(x => x.visible)

    readonly property var results: {
        const words = fold(query).split(/\s+/).filter(w => w !== "");
        if (words.length === 0)
            return [];
        const match = t => {
            const f = fold(t);
            return words.every(w => f.includes(w));
        };
        const out = [];
        for (const sec of sections.filter(x => x.visible)) {
            if (match(`${sec.label} ${sec.description}`))
                out.push({ section: sec.id, icon: sec.icon, title: sec.label, subtitle: sec.description, row: "" });
            for (const it of sec.items)
                if (match(`${it} ${sec.label}`) && !match(sec.label) || match(it))
                    out.push({ section: sec.id, icon: sec.icon, title: it, subtitle: `${sec.group} › ${sec.label}`, row: it });
        }
        // Titre qui commence par la recherche, puis titre qui la contient, puis le reste
        const rank = r => {
            const t = fold(r.title);
            return t.startsWith(words[0]) ? 0 : match(r.title) ? 1 : 2;
        };
        return out.map((r, i) => ({ r, i, k: rank(r) })).sort((a, b) => a.k - b.k || a.i - b.i).map(x => x.r).slice(0, 40);
    }

    function fold(t: string): string {
        return (t ?? "").normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase().trim();
    }

    function go(id: string): void {
        section = aliases[id] ?? id;
        content.contentY = 0;
    }

    function openResult(r: var): void {
        if (!r)
            return;
        search.text = "";
        go(r.section);
        if (r.row !== "") {
            pendingRow = r.row;
            revealDelay.restart();
        }
    }

    // Réglage portant ce titre dans la page affichée (visible), sinon null
    function findRow(item: var, title: string): var {
        if (!item || item.visible === false)
            return null;
        if (typeof item.title === "string" && fold(item.title) === title)
            return item;
        for (let i = 0; i < item.children.length; i++) {
            const r = findRow(item.children[i], title);
            if (r)
                return r;
        }
        return null;
    }

    property string pendingRow: ""

    Timer {
        id: revealDelay

        interval: 60
        onTriggered: {
            const row = root.findRow(loader.item, root.fold(root.pendingRow));
            root.pendingRow = "";
            if (!row)
                return;
            const p = row.mapToItem(loader, 0, 0);
            content.contentY = Math.max(0, Math.min(p.y - 80, content.contentHeight - content.height));
            flash.x = p.x - 8;
            flash.y = p.y - 4;
            flash.width = row.width + 12;
            flash.height = row.height + 8;
            flashAnim.restart();
        }
    }

    onSectionChanged: {
        Panels.lastSettingsSection = section;
        resetConfirm = false;
    }
    onQueryChanged: selected = 0

    property bool resetConfirm: false

    Behavior on reveal {
        NumberAnimation {
            duration: Theme.durNormal
            easing.type: Theme.easing
        }
    }

    screen: Panels.screen
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: fullWidth + 2 * shadowPad
    implicitHeight: fullHeight + 2 * shadowPad
    color: "transparent"

    WlrLayershell.namespace: "frost-settings"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    mask: Region {
        item: card.visible ? card : null
    }
    BackgroundEffect.blurRegion: Region {
        item: card.visible ? card : null
        radius: card.radius
    }

    function takeSection(): void {
        if (open && Panels.settingsSection !== "") {
            go(Panels.settingsSection);
            Panels.settingsSection = "";
        }
    }

    onOpenChanged: takeSection()

    Connections {
        target: Panels

        function onSettingsSectionChanged(): void {
            root.takeSection();
        }
    }
    Component.onCompleted: {
        section = Panels.lastSettingsSection || "appearance";
        ready = true;
        takeSection();
    }

    HyprlandFocusGrab {
        active: root.open
        windows: [root]
        onCleared: Panels.close()
    }

    GlassSurface {
        id: card

        x: (root.width - width) / 2
        y: (root.height - height) / 2
        width: root.fullWidth * (0.95 + 0.05 * root.reveal)
        height: root.fullHeight * (0.92 + 0.08 * root.reveal)
        radius: Theme.launcherRadius
        clip: true
        visible: root.open || root.reveal > 0.01

        layer.enabled: Theme.shadows
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Qt.rgba(0, 0, 0, Theme.dark ? 0.55 : 0.22)
            shadowBlur: 1
            shadowVerticalOffset: 10
            blurMax: 40
        }

        FocusScope {
            id: scope

            x: (card.width - root.fullWidth) / 2
            y: (card.height - root.fullHeight) / 2
            width: root.fullWidth
            height: root.fullHeight
            opacity: root.reveal
            focus: true

            Keys.onEscapePressed: {
                if (root.query !== "")
                    search.text = "";
                else
                    Panels.close();
            }
            Keys.onPressed: event => {
                const ctrl = event.modifiers & Qt.ControlModifier;
                if (ctrl && event.key === Qt.Key_F) {
                    search.focusInput();
                    event.accepted = true;
                } else if (root.query !== "" && (event.key === Qt.Key_Down || event.key === Qt.Key_Up)) {
                    root.selected = Math.max(0, Math.min(root.results.length - 1, root.selected + (event.key === Qt.Key_Down ? 1 : -1)));
                    event.accepted = true;
                } else if (root.query === "" && ctrl && (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab || event.key === Qt.Key_PageDown || event.key === Qt.Key_PageUp)) {
                    // Section suivante / précédente
                    const list = root.sections.filter(x => x.visible);
                    const back = event.key === Qt.Key_Backtab || event.key === Qt.Key_PageUp || (event.modifiers & Qt.ShiftModifier);
                    const i = list.findIndex(x => x.id === root.current.id);
                    root.go(list[(i + (back ? list.length - 1 : 1)) % list.length].id);
                    event.accepted = true;
                } else if (!(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) && event.text.length === 1 && /\S/.test(event.text)) {
                    // Taper n'importe où lance la recherche
                    search.focusInput();
                    search.text += event.text;
                    event.accepted = true;
                }
            }

            RowLayout {
                anchors.fill: parent
                spacing: 0

                // ── Navigation ──────────────────────────────────────────────
                Rectangle {
                    Layout.preferredWidth: 248
                    Layout.fillHeight: true
                    color: Theme.soft

                    ColumnLayout {
                        anchors {
                            fill: parent
                            margins: 14
                            bottomMargin: 10
                        }
                        spacing: 10

                        RowLayout {
                            Layout.leftMargin: 4
                            Layout.topMargin: 2
                            spacing: 10

                            Rectangle {
                                implicitWidth: 32
                                implicitHeight: 32
                                radius: 11
                                color: Theme.accentSoft
                                border.width: 1
                                border.color: Theme.accentLine

                                Icon {
                                    anchors.centerIn: parent
                                    name: "settings"
                                    size: 16
                                    color: Theme.accentText
                                }
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: "Paramètres"
                                font.pixelSize: Theme.fontSizeLarge + 1
                                font.weight: Font.ExtraBold
                            }
                        }

                        // Recherche
                        Item {
                            Layout.fillWidth: true
                            implicitHeight: 36

                            InputField {
                                id: search

                                anchors.fill: parent
                                placeholder: "      Rechercher un réglage"
                                onAccepted: root.openResult(root.results[root.selected])
                            }

                            Icon {
                                anchors {
                                    left: parent.left
                                    leftMargin: 12
                                    verticalCenter: parent.verticalCenter
                                }
                                visible: search.text === ""
                                name: "search"
                                size: 14
                                color: Theme.muted
                            }

                            IconButton {
                                anchors {
                                    right: parent.right
                                    rightMargin: 4
                                    verticalCenter: parent.verticalCenter
                                }
                                visible: search.text !== ""
                                size: 26
                                icon: "x"
                                onClicked: search.text = ""
                            }

                            StyledText {
                                anchors {
                                    right: parent.right
                                    rightMargin: 10
                                    verticalCenter: parent.verticalCenter
                                }
                                visible: search.text === ""
                                text: "Ctrl F"
                                color: Theme.muted
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.fontSizeSmall - 1
                            }
                        }

                        // Sections (défilent sur petit écran)
                        Flickable {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            contentHeight: navColumn.implicitHeight
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            ColumnLayout {
                                id: navColumn

                                width: parent.width
                                spacing: 1

                                Repeater {
                                    model: root.navItems

                                    delegate: Loader {
                                        id: navEntry

                                        required property var modelData

                                        Layout.fillWidth: true
                                        sourceComponent: modelData.header ? navHeader : navButton

                                        Component {
                                            id: navHeader

                                            StyledText {
                                                topPadding: 8
                                                bottomPadding: 2
                                                leftPadding: 10
                                                text: navEntry.modelData.header.toUpperCase()
                                                color: Theme.sub
                                                font.pixelSize: Theme.fontSizeSmall - 1
                                                font.weight: Font.ExtraBold
                                                font.letterSpacing: 0.9
                                            }
                                        }

                                        Component {
                                            id: navButton

                                            MouseArea {
                                                id: navItem

                                                readonly property var modelData: navEntry.modelData
                                                readonly property bool selected: root.query === "" && root.current.id === modelData.id

                                                implicitHeight: 28
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    search.text = "";
                                                    root.go(modelData.id);
                                                }

                                                Rectangle {
                                                    anchors.fill: parent
                                                    radius: 10
                                                    color: navItem.selected ? Theme.accentSoft : navItem.containsMouse ? Theme.hover : "transparent"

                                                    Behavior on color {
                                                        ColorAnimation {
                                                            duration: Theme.durFast
                                                        }
                                                    }
                                                }

                                                // Repère de la section active
                                                Rectangle {
                                                    anchors {
                                                        left: parent.left
                                                        verticalCenter: parent.verticalCenter
                                                    }
                                                    visible: navItem.selected
                                                    width: 3
                                                    height: 14
                                                    radius: 2
                                                    color: Theme.accent
                                                }

                                                RowLayout {
                                                    anchors {
                                                        fill: parent
                                                        leftMargin: 12
                                                        rightMargin: 10
                                                    }
                                                    spacing: 10

                                                    Icon {
                                                        name: navItem.modelData.icon
                                                        size: 15
                                                        color: navItem.selected ? Theme.accentText : Theme.fg2
                                                    }

                                                    StyledText {
                                                        Layout.fillWidth: true
                                                        text: navItem.modelData.label
                                                        color: navItem.selected ? Theme.fg : Theme.fg2
                                                        font.weight: navItem.selected ? Font.Bold : Font.Medium
                                                        elide: Text.ElideRight
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        anchors {
                            right: parent.right
                            top: parent.top
                            bottom: parent.bottom
                        }
                        width: 1
                        color: Theme.line
                    }
                }

                // ── Réglages de la section (ou résultats de recherche) ──────
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.topMargin: 18
                    Layout.leftMargin: 26
                    Layout.rightMargin: 14
                    spacing: 16

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.rightMargin: 4
                        spacing: 12

                        Rectangle {
                            implicitWidth: 40
                            implicitHeight: 40
                            radius: 13
                            color: Theme.soft2

                            Icon {
                                anchors.centerIn: parent
                                name: root.query !== "" ? "search" : root.current.icon
                                size: 19
                                color: Theme.fg
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            StyledText {
                                Layout.fillWidth: true
                                text: root.query !== "" ? "Recherche" : root.current.label
                                font.pixelSize: Theme.fontSizeLarge + 5
                                font.weight: Font.ExtraBold
                                elide: Text.ElideRight
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: root.query !== "" ? (root.results.length === 0 ? "Aucun réglage trouvé" : `${root.results.length} résultat${root.results.length > 1 ? "s" : ""} · Entrée pour ouvrir, ↑ ↓ pour choisir`) : root.current.description
                                color: Theme.muted
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                            }
                        }

                        // Actions propres à la page (Temps d'écran : période et navigation)
                        Loader {
                            active: root.query === "" && (loader.item?.headerActions ?? null) !== null
                            visible: active
                            sourceComponent: loader.item?.headerActions ?? null
                        }

                        // Deux clics : rien n'est remis à zéro par erreur
                        TextButton {
                            visible: root.query === "" && root.current.keys.length > 0 && root.resetConfirm
                            text: "Annuler"
                            onClicked: root.resetConfirm = false
                        }

                        TextButton {
                            visible: root.query === "" && root.current.keys.length > 0
                            icon: "rotate-ccw"
                            danger: root.resetConfirm
                            text: root.resetConfirm ? "Confirmer" : "Réinitialiser"
                            onClicked: {
                                if (root.resetConfirm)
                                    Design.reset(root.current.keys);
                                root.resetConfirm = !root.resetConfirm;
                            }
                        }

                        IconButton {
                            icon: "x"
                            onClicked: Panels.close()
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Flickable {
                            id: content

                            anchors.fill: parent
                            visible: root.query === ""
                            contentHeight: loader.height + 24
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            Loader {
                                id: loader

                                width: content.width - 12
                                height: item?.implicitHeight ?? 0
                                sourceComponent: ({
                                        wifi: wifi,
                                        bluetooth: bluetooth,
                                        vpn: vpn,
                                        syncthing: syncthing,
                                        audio: audio,
                                        display: display,
                                        keyboard: keyboard,
                                        mouse: mouse,
                                        appearance: appearance,
                                        effects: effects,
                                        bar: bar,
                                        windows: windows,
                                        notifications: notifications,
                                        modes: modes,
                                        idle: idle,
                                        apps: apps,
                                        datetime: datetime,
                                        calendars: calendars,
                                        capture: capture,
                                        clipboard: clipboard,
                                        machine: machine,
                                        screentime: screentime,
                                        about: about
                                    })[root.current.id]
                            }

                            // Réglage trouvé par la recherche : brève mise en évidence
                            Rectangle {
                                id: flash

                                opacity: 0
                                radius: 10
                                color: Theme.accentSoft
                                border.width: 1
                                border.color: Theme.accentLine

                                SequentialAnimation {
                                    id: flashAnim

                                    NumberAnimation {
                                        target: flash
                                        property: "opacity"
                                        to: 1
                                        duration: 180
                                    }
                                    PauseAnimation {
                                        duration: 700
                                    }
                                    NumberAnimation {
                                        target: flash
                                        property: "opacity"
                                        to: 0
                                        duration: 600
                                    }
                                }
                            }
                        }

                        // Résultats de recherche
                        Flickable {
                            anchors.fill: parent
                            visible: root.query !== ""
                            contentHeight: resultsColumn.implicitHeight
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            ColumnLayout {
                                id: resultsColumn

                                width: parent.width - 12
                                spacing: 2

                                Repeater {
                                    model: root.results

                                    delegate: ListRow {
                                        required property var modelData
                                        required property int index

                                        Layout.fillWidth: true
                                        icon: modelData.icon
                                        title: modelData.title
                                        subtitle: modelData.subtitle
                                        highlighted: index === root.selected
                                        onClicked: root.openResult(modelData)

                                        Icon {
                                            name: "chevron-right"
                                            size: 14
                                            color: Theme.muted
                                        }
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.topMargin: 40
                                    visible: root.results.length === 0
                                    spacing: 6

                                    Icon {
                                        Layout.alignment: Qt.AlignHCenter
                                        name: "search"
                                        size: 28
                                        color: Theme.muted
                                    }

                                    StyledText {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: `Rien ne correspond à « ${root.query.trim()} »`
                                        color: Theme.muted
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ══ Connexions ══════════════════════════════════════════════════════════

    Component {
        id: wifi

        WifiPage {
            embedded: true
        }
    }

    Component {
        id: bluetooth

        BluetoothPage {
            embedded: true
        }
    }

    Component {
        id: vpn

        VpnSettings {
            settings: root
        }
    }

    Component {
        id: syncthing

        SyncthingSettings {
            settings: root
        }
    }

    // ══ Appareils ═══════════════════════════════════════════════════════════

    Component {
        id: audio

        AudioSettings {
            settings: root
        }
    }

    Component {
        id: display

        DisplaySettings {
            settings: root
        }
    }

    Component {
        id: keyboard

        KeyboardSettings {
            settings: root
        }
    }

    Component {
        id: mouse

        MouseSettings {
            settings: root
        }
    }

    // ══ Personnalisation ════════════════════════════════════════════════════

    Component {
        id: appearance

        AppearanceSettings {
            settings: root
        }
    }

    Component {
        id: effects

        EffectsSettings {
            settings: root
        }
    }

    Component {
        id: bar

        BarSettings {
            settings: root
        }
    }

    Component {
        id: windows

        WindowsSettings {
            settings: root
        }
    }

    // ══ Bureau ══════════════════════════════════════════════════════════════

    Component {
        id: notifications

        NotificationsSettings {
            settings: root
        }
    }

    Component {
        id: modes

        ModesPage {
            embedded: true
        }
    }

    Component {
        id: idle

        IdleSettings {
            settings: root
        }
    }

    Component {
        id: apps

        AppsSettings {
            settings: root
        }
    }

    // ══ Outils ══════════════════════════════════════════════════════════════

    Component {
        id: datetime

        DateTimeSettings {
            settings: root
        }
    }

    // Emplois du temps iCal (services/Events.qml) : ajout, affichage, suppression
    Component {
        id: calendars

        CalendarsSettings {
            settings: root
        }
    }

    Component {
        id: capture

        CaptureSettings {
            settings: root
        }
    }

    Component {
        id: clipboard

        ClipboardSettings {
            settings: root
        }
    }


    Component {
        id: machine

        MachineSettings {
            settings: root
        }
    }

    // ══ Système ═══════════════════════════════════════════════════════════════

    Component {
        id: screentime

        ScreenTimePage {}
    }

    Component {
        id: about

        AboutPage {}
    }
}

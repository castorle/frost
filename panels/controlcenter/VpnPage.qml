pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.components
import qs.services
import qs.theme

// Sous-page VPN (NordVPN) : état de la connexion, lieux rapides (le plus rapide, favoris,
// récents), serveurs spéciaux, puis tous les pays avec recherche et villes à déplier.
ColumnLayout {
    id: root

    // Intégrée à la fenêtre Paramètres : pas de retour ni de titre
    property bool embedded: false
    // Pays dont les villes sont affichées
    property string expanded: ""
    property bool pausing: false
    property real now: Date.now()
    readonly property bool usable: Vpn.ready && Vpn.loggedIn
    readonly property string query: fold(search.text)
    readonly property var shownCountries: query === "" ? Vpn.countries : Vpn.countries.filter(c => fold(`${Vpn.countryName(c)} ${Vpn.plain(c)}`).includes(query))
    // Lieux rapides : favoris, puis récents qui n'en sont pas
    readonly property var quick: Vpn.favorites.concat(Vpn.recent.filter(r => r !== "" && !Vpn.isFavorite(r)).slice(0, 3))

    signal back

    spacing: Theme.gap

    function fold(t: string): string {
        return (t ?? "").normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase().trim();
    }

    // Lieu en cours (même pays, et même ville s'il en précise une)
    function isCurrent(loc: string): bool {
        if (!Vpn.connected || loc === "" || loc.startsWith("#"))
            return false;
        const parts = loc.split("/");
        const same = (a, b) => fold(a).replace(/[^a-z0-9]/g, "") === fold(b).replace(/[^a-z0-9]/g, "");
        return same(parts[0], Vpn.country) && (parts.length < 2 || same(parts[1], Vpn.city));
    }

    onUsableChanged: {
        if (usable)
            Vpn.loadCountries();
    }
    Component.onCompleted: {
        Vpn.viewers++;
        Vpn.probe();
        if (usable)
            Vpn.loadCountries();
    }
    Component.onDestruction: Vpn.viewers--

    // Durée de connexion et compte à rebours de la pause
    Timer {
        running: Vpn.active
        interval: 1000
        repeat: true
        triggeredOnStart: true
        onTriggered: root.now = Date.now()
    }

    PageHeader {
        compact: root.embedded
        title: "VPN"
        onBack: root.back()

        IconButton {
            icon: "settings"
            onClicked: Panels.showSettings("vpn")
        }

        Switch {
            visible: root.usable
            checked: Vpn.up
            onToggled: Vpn.toggle()
        }
    }

    VpnSetup {}

    // ── État ──
    Rectangle {
        Layout.fillWidth: true
        visible: root.usable
        implicitHeight: stateBody.implicitHeight + 24
        radius: Theme.tileRadius + 2
        color: Vpn.connected ? Theme.accentSoft : Vpn.blocking ? Theme.alpha(Theme.danger, 0.12) : Theme.soft
        border.width: 1
        border.color: Vpn.connected ? Theme.accentLine : Vpn.blocking ? Theme.alpha(Theme.danger, 0.4) : Theme.line

        ColumnLayout {
            id: stateBody

            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: 12
            }
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Item {
                    implicitWidth: 34
                    implicitHeight: 34

                    StyledText {
                        anchors.centerIn: parent
                        visible: text !== ""
                        text: Vpn.connected ? Vpn.flag(Vpn.country) : Vpn.state === "connecting" ? Vpn.flag(Vpn.locationCountry(Vpn.target)) : ""
                        font.pixelSize: 28
                    }

                    Icon {
                        anchors.centerIn: parent
                        visible: !Vpn.connected && !(Vpn.state === "connecting" && Vpn.flag(Vpn.locationCountry(Vpn.target)) !== "")
                        name: Vpn.state === "connecting" ? "loader-circle" : Vpn.icon
                        size: 24
                        color: Vpn.blocking ? Theme.danger : Theme.fg2
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    StyledText {
                        Layout.fillWidth: true
                        text: ({
                                connected: Vpn.currentLabel || "Connecté",
                                connecting: "Connexion…",
                                paused: "En pause",
                                disconnected: Vpn.offline ? "Hors ligne" : Vpn.blocking ? "Internet bloqué" : "Non protégé"
                            })[Vpn.state] ?? ""
                        color: Vpn.connected ? Theme.accentText : Vpn.blocking ? Theme.danger : Theme.fg
                        font.pixelSize: Theme.fontSizeLarge
                        font.weight: Font.Bold
                        elide: Text.ElideRight
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: {
                            if (Vpn.connected)
                                return [Vpn.server, Vpn.protocolName].filter(s => s !== "").join(" · ");
                            if (Vpn.state === "connecting")
                                return Vpn.currentLabel;
                            if (Vpn.state === "paused")
                                return Vpn.pauseUntil > 0 ? `Reprise dans ${Vpn.duration((Vpn.pauseUntil - root.now) / 1000)}` : "Reprise automatique";
                            return Vpn.blocking ? "Kill switch actif : connecte-toi pour retrouver Internet" : "Ton trafic ne passe pas par le VPN";
                        }
                        color: Theme.muted
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }
                }
            }

            // Adresse, durée, données échangées
            RowLayout {
                Layout.fillWidth: true
                visible: Vpn.connected
                spacing: 14

                Repeater {
                    model: [
                        { label: "IP", value: Vpn.demo ? "masquée" : Vpn.ip },
                        { label: "Durée", value: Vpn.since > 0 ? Vpn.duration((root.now - Vpn.since) / 1000) : "—" },
                        { label: "Reçu", value: Vpn.human(Vpn.received) },
                        { label: "Envoyé", value: Vpn.human(Vpn.sent) }
                    ]

                    delegate: ColumnLayout {
                        required property var modelData

                        spacing: 0

                        StyledText {
                            text: modelData.label
                            color: Theme.muted
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Medium
                        }

                        StyledText {
                            text: modelData.value
                            color: Theme.fg2
                            font.family: Theme.fontMono
                            font.pixelSize: Theme.fontSizeSmall
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                TextButton {
                    visible: !Vpn.active
                    primary: true
                    icon: "shield-check"
                    text: Vpn.last === "" ? "Se connecter" : `Se connecter · ${Vpn.label(Vpn.last)}`
                    Layout.maximumWidth: 300
                    onClicked: Vpn.connectTo(Vpn.last)
                }

                TextButton {
                    visible: Vpn.state === "paused"
                    primary: true
                    icon: "play"
                    text: "Reprendre"
                    onClicked: Vpn.connectTo(Vpn.last)
                }

                TextButton {
                    visible: Vpn.active
                    icon: "shield-off"
                    text: Vpn.state === "connecting" ? "Annuler" : "Se déconnecter"
                    onClicked: Vpn.disconnect()
                }

                TextButton {
                    visible: Vpn.connected
                    icon: "pause"
                    text: "Pause"
                    onClicked: root.pausing = !root.pausing
                }
            }

            Segmented {
                Layout.fillWidth: true
                visible: root.pausing && Vpn.connected
                model: [
                    { id: "5m", label: "5 min" },
                    { id: "15m", label: "15 min" },
                    { id: "30m", label: "30 min" },
                    { id: "1h", label: "1 h" }
                ]
                current: ""
                onSelected: id => {
                    root.pausing = false;
                    Vpn.pause(id);
                }
            }

            StyledText {
                Layout.fillWidth: true
                visible: Vpn.error !== ""
                text: Vpn.error
                color: Theme.danger
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
                wrapMode: Text.Wrap
            }
        }
    }

    // ── Lieux rapides ──
    SectionTitle {
        visible: root.usable
        text: "Lieux"
    }

    ListRow {
        visible: root.usable
        icon: "zap"
        title: "Le plus rapide"
        subtitle: "Serveur recommandé par Nord"
        onClicked: Vpn.connectTo("")
    }

    Repeater {
        model: root.usable ? root.quick : []

        delegate: VpnLocationRow {
            required property string modelData

            loc: modelData
            current: root.isCurrent(modelData)
        }
    }

    // ── Serveurs spéciaux ──
    SectionTitle {
        visible: root.usable && Vpn.specialGroups.length > 0
        text: "Serveurs spéciaux"
    }

    Repeater {
        model: root.usable ? Vpn.specialGroups : []

        delegate: VpnLocationRow {
            required property string modelData

            loc: `#${modelData}`
            subtitle: ({
                    Double_VPN: "Le trafic passe par deux serveurs",
                    Onion_Over_VPN: "Réseau Tor derrière le VPN",
                    Dedicated_IP: "Ton adresse IP réservée",
                    Dedicated_Server: "Ton serveur réservé",
                    Obfuscated_Servers: "VPN masqué, pour les réseaux qui le bloquent"
                })[modelData] ?? ""
        }
    }

    // ── Tous les pays ──
    SectionTitle {
        visible: root.usable
        text: Vpn.countries.length > 0 ? `Pays · ${Vpn.countries.length}` : "Pays"
    }

    InputField {
        id: search

        Layout.fillWidth: true
        visible: root.usable
        placeholder: "Rechercher un pays"
    }

    StyledText {
        Layout.fillWidth: true
        Layout.margins: 12
        visible: root.usable && (Vpn.countries.length === 0 || root.shownCountries.length === 0)
        horizontalAlignment: Text.AlignHCenter
        text: Vpn.countries.length === 0 ? "Chargement des pays…" : `Aucun pays ne correspond à « ${search.text.trim()} »`
        color: Theme.muted
    }

    Repeater {
        model: root.usable ? root.shownCountries : []

        delegate: ColumnLayout {
            id: country

            required property string modelData
            readonly property bool open: root.expanded === modelData
            readonly property var cities: Vpn.cities[modelData] ?? null

            Layout.fillWidth: true
            spacing: 2

            VpnLocationRow {
                loc: country.modelData
                current: root.isCurrent(country.modelData)
                expandable: true
                expanded: country.open
                onToggleExpand: {
                    root.expanded = country.open ? "" : country.modelData;
                    if (root.expanded !== "")
                        Vpn.loadCities(country.modelData);
                }
            }

            StyledText {
                Layout.leftMargin: 40
                visible: country.open && (country.cities === null || country.cities.length === 0)
                text: country.cities === null ? "Chargement…" : "Aucune ville"
                color: Theme.muted
                font.pixelSize: Theme.fontSizeSmall
            }

            Repeater {
                model: country.open && country.cities !== null ? country.cities : []

                delegate: VpnLocationRow {
                    id: cityRow

                    required property string modelData

                    Layout.leftMargin: 24
                    loc: `${country.modelData}/${modelData}`
                    current: root.isCurrent(cityRow.loc)
                    city: true
                }
            }
        }
    }
}

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking

// Réseau via NetworkManager (module natif Quickshell.Networking).
Singleton {
    id: root

    readonly property bool available: Networking.backend !== NetworkBackendType.None
    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wired: Networking.devices.values.find(d => d.type === DeviceType.Wired) ?? null
    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property var active: wifi?.networks.values.find(n => n.connected) ?? null
    readonly property bool wiredConnected: wired?.connected ?? false
    readonly property bool connected: active !== null || wiredConnected
    readonly property real strength: active?.signalStrength ?? 0
    readonly property string name: active?.name ?? (wiredConnected ? "Ethernet" : "")
    readonly property string icon: {
        if (active === null && wiredConnected)
            return "ethernet-port";
        if (!wifiEnabled || active === null)
            return "wifi-off";
        return strength < 0.25 ? "wifi-zero" : strength < 0.5 ? "wifi-low" : strength < 0.75 ? "wifi-high" : "wifi";
    }
    // Réseaux visibles : connecté d'abord, puis par signal décroissant
    readonly property var networks: (wifi?.networks.values ?? []).filter(n => n.name !== "").sort((a, b) => (b.connected - a.connected) || (b.signalStrength - a.signalStrength))

    // Vrai tant que la page Wi-Fi est ouverte : le scan ne tourne qu'à ce moment
    property bool scanning: false
    property var pending: null

    // Mot de passe du réseau connecté, lu à la demande puis oublié (changement de réseau, fermeture de page)
    property string password: ""
    readonly property bool passwordShown: password !== ""
    readonly property bool passwordLoading: pskReader.running
    onActiveChanged: hidePassword()

    // NetworkManager le donne sans root à l'utilisateur de la session locale (polkit)
    function revealPassword(): void {
        if (!wifi || !active || pskReader.running)
            return;
        pskReader.command = ["sh", "-c", 'c=$(nmcli -e no -g GENERAL.CONNECTION device show "$1") && [ -n "$c" ] && nmcli -e no -s -g 802-11-wireless-security.psk connection show id "$c"', "sh", wifi.name];
        pskReader.running = true;
    }

    function hidePassword(): void {
        password = "";
    }

    function copyPassword(): void {
        if (password === "")
            return;
        pskCopier.environment = { FROST_SECRET: password };
        pskCopier.running = true;
        Feedback.toast("Mot de passe copié", "copy");
    }

    function toggleWifi(): void {
        Networking.wifiEnabled = !Networking.wifiEnabled;
    }

    function rescan(): void {
        if (!wifi)
            return;
        wifi.scannerEnabled = false;
        wifi.scannerEnabled = true;
    }

    function isSecure(network: var): bool {
        return network.security !== WifiSecurityType.Open && network.security !== WifiSecurityType.Owe;
    }

    function signalIcon(s: real): string {
        return s < 0.25 ? "wifi-zero" : s < 0.5 ? "wifi-low" : s < 0.75 ? "wifi-high" : "wifi";
    }

    function connectTo(network: var, psk: string): void {
        pending = network;
        if (psk !== "")
            network.connectWithPsk(psk);
        else
            network.connect();
    }

    function forget(network: var): void {
        network.forget();
    }

    // Copie du mot de passe hors de l'historique du presse-papier : marqueur respecté par
    // les surveillances de cliphist (hypr/hyprland.lua, services/Clipboard.qml), retiré
    // après la copie. Le mot de passe passe par l'environnement (lisible par
    // l'utilisateur seul), pas par la ligne de commande (visible de tous dans ps).
    Process {
        id: pskCopier

        command: ["sh", "-c", 'm="$XDG_RUNTIME_DIR/frost-clip-secret"; touch "$m"; printf "%s" "$FROST_SECRET" | wl-copy; sleep 2; rm -f "$m"']
    }

    Process {
        id: pskReader

        stdout: StdioCollector {
            onStreamFinished: {
                const psk = text.replace(/\n$/, "");
                if (psk === "")
                    Feedback.toast("Mot de passe introuvable pour ce réseau", "lock");
                root.password = psk;
            }
        }
    }

    Binding {
        when: root.wifi !== null
        target: root.wifi
        property: "scannerEnabled"
        value: root.scanning
    }

    Connections {
        target: root.pending

        function onConnectedChanged(): void {
            if (target.connected) {
                Feedback.toast(`Connecté à ${target.name}`, "wifi");
                root.pending = null;
            }
        }

        function onConnectionFailed(reason: var): void {
            const msg = reason === ConnectionFailReason.NoSecrets ? "mot de passe requis ou incorrect" : "échec de la connexion";
            Feedback.toast(`${target.name} : ${msg}`, "wifi-off");
            root.pending = null;
        }
    }
}

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import qs.config

// Batterie (portable) via UPower.
Singleton {
    id: root

    readonly property var device: UPower.displayDevice
    readonly property bool available: Config.hasBattery && (device?.isPresent ?? false)
    readonly property int percent: Math.round((device?.percentage ?? 0) * 100)
    readonly property bool charging: device?.state === UPowerDeviceState.Charging || device?.state === UPowerDeviceState.FullyCharged
    readonly property string icon: charging ? "battery-charging" : percent <= 15 ? "battery-low" : percent <= 60 ? "battery-medium" : "battery-full"
    // « 2 h 15 restantes », « 45 min avant la charge complète »
    readonly property string estimate: {
        const s = charging ? device?.timeToFull ?? 0 : device?.timeToEmpty ?? 0;
        if (s <= 0)
            return charging && percent >= 99 ? "Chargée" : "";
        const h = Math.floor(s / 3600), m = Math.round((s % 3600) / 60);
        const d = h > 0 ? `${h} h ${String(m).padStart(2, "0")}` : `${m} min`;
        return charging ? `${d} avant la charge complète` : `${d} restantes`;
    }

    // Limite de charge (Paramètres → Machine et synchro), rendue modifiable sans sudo par
    // tools/install-battery-limit.sh (règle udev). Le micrologiciel l'oublie parfois au
    // redémarrage : réappliquée au lancement du shell. Deux sortes :
    // - « threshold » : charge_control_end_threshold du noyau, seuil réglable (60, 80, 90 %) ;
    // - « conservation » : mode conservation des Lenovo IdeaPad (ideapad_acpi), marche ou
    //   arrêt, la charge s'arrête vers 80 % (60 % sur certains modèles). `limit` vaut alors
    //   80 (mode actif) ou 100.
    property string limitFile: ""
    property string limitKind: ""
    property bool limitWritable: false
    property int limit: 100
    readonly property bool limitSupported: limitFile !== ""
    readonly property bool limitIsConservation: limitKind === "conservation"
    // Choix proposés dans les Paramètres
    readonly property var limitChoices: limitIsConservation ? [{ id: 80, label: "Conservation" }, { id: 100, label: "Aucune" }] : [{ id: 60, label: "60 %" }, { id: 80, label: "80 %" }, { id: 90, label: "90 %" }, { id: 100, label: "Aucune" }]
    // « La charge s'arrête à 80 % », « Mode conservation : la charge s'arrête vers 80 % »
    readonly property string limitLabel: limit >= 100 ? "Charge complète" : limitIsConservation ? "Mode conservation : la charge s'arrête vers 80 %" : `La charge s'arrête à ${limit} %`

    function setLimit(value: int): void {
        userSet = true;
        Config.state.batteryLimit = value;
    }

    // Appliquée quand elle change, et quand state.json est lu (au démarrage). Sans
    // limite choisie (100), celle réglée par un autre outil n'est pas écrasée au lancement.
    function sync(): void {
        const wanted = Config.state.batteryLimit;
        // Mode conservation : tout seuil sous 100 % l'active
        const target = limitIsConservation ? (wanted < 100 ? 80 : 100) : wanted;
        if (limitWritable && target !== limit && !writer.running && (wanted !== 100 || userSet))
            writer.write(target);
    }

    property bool userSet: false

    Connections {
        target: Config.state

        function onBatteryLimitChanged(): void {
            root.sync();
        }
    }

    function probe(): void {
        if (!prober.running)
            prober.running = true;
    }

    // Règle udev installée une fois, dans un terminal (sudo demande le mot de passe)
    readonly property bool authorizing: authorizer.running

    function authorize(): void {
        if (!authorizer.running)
            authorizer.running = true;
    }

    Process {
        id: authorizer

        command: ["kitty", "--title", "frost : limite de charge", "sh", "-c", 'sh "$1"; echo; printf "Entrée pour fermer… "; read _', "sh", Quickshell.shellPath("tools/install-battery-limit.sh")]
        onExited: root.probe()
    }

    Component.onCompleted: probe()

    Process {
        id: prober

        // Sortie : « sorte<TAB>fichier<TAB>inscriptible<TAB>valeur », seuil du noyau d'abord
        command: ["sh", "-c", `for f in /sys/class/power_supply/BAT*/charge_control_end_threshold; do [ -f "$f" ] || continue; [ -w "$f" ] && w=1 || w=0; printf 'threshold\\t%s\\t%s\\t%s\\n' "$f" "$w" "$(cat "$f")"; exit 0; done
for f in /sys/bus/platform/drivers/ideapad_acpi/*/conservation_mode; do [ -f "$f" ] || continue; [ -w "$f" ] && w=1 || w=0; printf 'conservation\\t%s\\t%s\\t%s\\n' "$f" "$w" "$(cat "$f")"; exit 0; done`]
        stdout: StdioCollector {
            onStreamFinished: {
                const [kind, file, w, value] = text.trim().split("\t");
                root.limitKind = kind ?? "";
                root.limitFile = file ?? "";
                root.limitWritable = w === "1";
                root.limit = kind === "conservation" ? (value === "1" ? 80 : 100) : parseInt(value) || 100;
                root.sync();
            }
        }
    }

    Process {
        id: writer

        function write(value: int): void {
            const v = root.limitIsConservation ? (value < 100 ? "1" : "0") : String(value);
            command = ["sh", "-c", 'printf "%s" "$1" > "$2"', "sh", v, root.limitFile];
            running = true;
        }

        onExited: code => {
            if (code !== 0)
                Feedback.toast("Limite de charge refusée par le micrologiciel", "battery");
            root.probe();
        }
    }
}

pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import "vpn-countries.js" as Countries

// VPN NordVPN : pilote la commande officielle `nordvpn` (paquet AUR nordvpn-bin, démon
// nordvpnd), qui garde la main sur le tunnel, le kill switch et le DNS. frost n'en est
// que l'interface : tuile et page du centre de contrôle, icône de la barre, Paramètres → VPN.
//
// Pas de scrutation permanente : l'état est relu quand une interface du tunnel apparaît ou
// disparaît (`ip monitor link` : nordlynx, nordtun, qtun), après chaque action, et toutes
// les 5 s seulement pendant qu'une page VPN est ouverte. Sans la commande, tout est masqué.
Singleton {
    id: root

    // ── Disponibilité ────────────────────────────────────────────────────────
    // "probing" (pas encore vérifié), "absent" (commande introuvable), "down" (démon
    // injoignable : service arrêté), "denied" (session sans le groupe nordvpn), "ok"
    property string daemon: "probing"
    readonly property bool installed: daemon !== "absent" && daemon !== "probing"
    readonly property bool ready: daemon === "ok"
    // Le compte est dans le groupe nordvpn, mais pas encore cette session (reconnexion)
    property bool groupPending: false

    // ── Compte ───────────────────────────────────────────────────────────────
    // "unknown" (pas encore lu, ou hors ligne), "in", "out"
    property string account: "unknown"
    readonly property bool loggedIn: account !== "out"
    property string email: ""
    // « Actif jusqu'au 2 janvier 2027 », « Inactif »
    property string subscription: ""
    // Options payantes du compte : sans elles, leurs serveurs ne sont pas proposés
    property bool dedicatedIp: false
    property bool dedicatedServer: false
    // Navigateur ouvert pour la connexion au compte, en attente du retour
    property bool loginWaiting: false

    // ── Connexion ────────────────────────────────────────────────────────────
    // "disconnected", "connecting", "connected", "paused"
    property string state: "disconnected"
    readonly property bool connected: state === "connected"
    // VPN demandé (connecté ou en cours) : tuile allumée, clic = couper. En pause, le
    // trafic n'est plus protégé : la tuile s'éteint et le clic reprend la connexion.
    readonly property bool up: state === "connected" || state === "connecting"
    readonly property bool active: state !== "disconnected"
    property var status: ({})
    readonly property string country: status["Country"] ?? ""
    readonly property string city: status["City"] ?? ""
    readonly property string server: status["Server"] ?? ""
    readonly property string ip: status["IP"] ?? ""
    readonly property string protocolName: status["Protocol"] ?? ""
    // Début de la connexion (ms), fin de la pause (ms)
    property real since: 0
    property real pauseUntil: 0
    property real received: 0
    property real sent: 0
    // Lieu demandé pendant la connexion (affiché tant que Nord n'a pas répondu)
    property string target: ""
    property string error: ""
    // Nord ne voit plus Internet (réseau coupé) : l'état n'est plus relu
    property bool offline: false
    // Connexions demandées et terminées : seule la dernière demande compte
    property int connectSeq: 0
    property int connectEnd: 0
    readonly property bool connectPending: connectSeq !== connectEnd
    // Connexion réussie : annoncée avec le lieu réel, une fois l'état relu
    property bool announce: false

    // ── Réglages de Nord (`nordvpn settings`) ────────────────────────────────
    property var settings: ({})
    readonly property bool settingsLoaded: Object.keys(settings).length > 0
    readonly property string protocol: settings["Protocol"] ?? ""
    readonly property bool killSwitch: on("Kill Switch")
    readonly property bool protection: on("Real-time protection")
    readonly property bool autoConnect: on("Auto-connect")
    readonly property bool lanDiscovery: on("LAN Discovery")
    readonly property bool postQuantum: on("Post-quantum VPN")
    readonly property bool nordNotify: on("Notify")
    readonly property bool nordTray: on("Tray")
    readonly property bool analytics: on("User Consent")
    readonly property bool consentAsked: (settings["User Consent"] ?? "undefined") !== "undefined"
    // Kill switch actif et VPN coupé : plus d'Internet du tout
    readonly property bool blocking: ready && killSwitch && state === "disconnected"

    // ── Lieux ────────────────────────────────────────────────────────────────
    // Noms de Nord (« United_States »), triés par nom français ; villes par pays, lues à la demande
    property var countries: []
    property var cities: ({})
    property var groups: []
    // Lieux enregistrés : « France », « France/Paris », « #Double_VPN »
    readonly property var favorites: Config.state.vpnFavorites ?? []
    readonly property var recent: Config.state.vpnRecent ?? []
    readonly property string last: recent.length > 0 ? recent[0] : ""

    // Pages ouvertes (centre de contrôle, Paramètres) : relecture régulière tant qu'il y en a
    property int viewers: 0
    readonly property bool demo: !!Quickshell.env("FROST_DEMO")

    // Libellés des groupes de serveurs de Nord
    readonly property var groupNames: ({
            "Double_VPN": "Double VPN",
            "Onion_Over_VPN": "Onion over VPN",
            "Dedicated_IP": "IP dédiée",
            "Dedicated_Server": "Serveur dédié",
            "Obfuscated_Servers": "Serveurs obfusqués",
            "Standard_VPN_Servers": "Serveurs standard",
            "Europe": "Europe",
            "The_Americas": "Amériques",
            "Asia_Pacific": "Asie-Pacifique",
            "Africa_The_Middle_East_And_India": "Afrique, Moyen-Orient et Inde"
        })
    // Groupes de serveurs proposés (Nord ne liste que ceux du protocole choisi)
    readonly property var specialGroups: groups.filter(g => ["Double_VPN", "Onion_Over_VPN", "Obfuscated_Servers"].indexOf(g) !== -1 || g === "Dedicated_IP" && dedicatedIp || g === "Dedicated_Server" && dedicatedServer)

    readonly property var protocols: [
        { id: "nordlynx", label: "NordLynx", name: "NordLynx" },
        { id: "openvpn_udp", label: "OpenVPN UDP", name: "OpenVPN (UDP)" },
        { id: "openvpn_tcp", label: "OpenVPN TCP", name: "OpenVPN (TCP)" },
        { id: "nordwhisper", label: "NordWhisper", name: "NordWhisper" }
    ]
    readonly property string protocolId: protocols.find(p => p.name === protocol)?.id ?? ""

    // Icône de l'état (barre, tuile)
    readonly property string icon: blocking ? "shield-alert" : state === "connected" ? "shield-check" : state === "disconnected" ? "shield-off" : "shield"

    // ── Noms ─────────────────────────────────────────────────────────────────

    function on(key: string): bool {
        return (settings[key] ?? "") === "enabled";
    }

    function info(name: string): var {
        return Countries.countries[(name ?? "").toLowerCase().replace(/[^a-z0-9]/g, "")] ?? null;
    }

    function plain(name: string): string {
        return (name ?? "").replace(/_/g, " ");
    }

    // « United_States » ou « United States » → « États-Unis »
    function countryName(name: string): string {
        return info(name)?.[1] ?? plain(name);
    }

    // Drapeau (emoji) d'après le code ISO du pays
    function flag(name: string): string {
        const code = info(name)?.[0] ?? "";
        if (!/^[A-Z]{2}$/.test(code))
            return "";
        return String.fromCodePoint(0x1F1E6 + code.charCodeAt(0) - 65, 0x1F1E6 + code.charCodeAt(1) - 65);
    }

    function label(loc: string): string {
        if (loc === "")
            return "Le plus rapide";
        if (loc.startsWith("#")) {
            const parts = loc.slice(1).split("/");
            const g = groupNames[parts[0]] ?? plain(parts[0]);
            return parts.length > 1 ? `${g} · ${countryName(parts[1])}` : g;
        }
        const parts = loc.split("/");
        return parts.length > 1 ? `${plain(parts[1])}, ${countryName(parts[0])}` : countryName(parts[0]);
    }

    function locationIcon(loc: string): string {
        return loc === "" ? "zap" : loc.startsWith("#") ? "layers" : "map-pin";
    }

    // Pays du lieu (pour son drapeau), "" pour le plus rapide ou un groupe seul
    function locationCountry(loc: string): string {
        if (loc === "")
            return "";
        if (loc.startsWith("#")) {
            const parts = loc.slice(1).split("/");
            return parts.length > 1 ? parts[1] : "";
        }
        return loc.split("/")[0];
    }

    // Arguments de `nordvpn connect`
    function argsOf(loc: string): var {
        if (loc === "")
            return [];
        if (loc.startsWith("#")) {
            const parts = loc.slice(1).split("/");
            return parts.length > 1 ? ["--group", parts[0], parts[1]] : [parts[0]];
        }
        return loc.split("/");
    }

    // Lieu connecté, lu dans l'état de Nord (pays et ville)
    readonly property string currentLabel: {
        if (country === "")
            return target !== "" || state === "connecting" ? label(target) : "";
        return city !== "" ? `${city}, ${countryName(country)}` : countryName(country);
    }

    // « 1.23 MiB » → octets
    function bytes(text: string): real {
        const m = /([\d.]+)\s*([KMGTPE]?)i?B/.exec(text ?? "");
        if (!m)
            return 0;
        return parseFloat(m[1]) * Math.pow(1024, " KMGTPE".indexOf(m[2] === "" ? " " : m[2]));
    }

    function human(n: real): string {
        const units = ["o", "Ko", "Mo", "Go", "To"];
        let i = 0;
        while (n >= 1024 && i < units.length - 1) {
            n /= 1024;
            i++;
        }
        return `${i === 0 ? Math.round(n) : n.toFixed(n < 10 ? 1 : 0).replace(".", ",")} ${units[i]}`;
    }

    // « 1 hour 5 minutes 3 seconds » (durafmt) → secondes
    function seconds(text: string): int {
        const unit = { year: 31536000, week: 604800, day: 86400, hour: 3600, minute: 60, second: 1 };
        const re = /(\d+)\s+(year|week|day|hour|minute|second)s?\b/g;
        let total = 0, m;
        while ((m = re.exec(text ?? "")) !== null)
            total += parseInt(m[1]) * unit[m[2]];
        return total;
    }

    // Durée lisible : « 42 s », « 12 min », « 2 h 05 »
    function duration(secs: real): string {
        secs = Math.max(0, Math.floor(secs));
        if (secs < 60)
            return `${secs} s`;
        if (secs < 3600)
            return `${Math.floor(secs / 60)} min`;
        const m = Math.floor(secs / 60) % 60;
        return `${Math.floor(secs / 3600)} h ${m < 10 ? "0" : ""}${m}`;
    }

    // Messages de la commande (en anglais) → français
    function translate(out: string, code: int): string {
        const t = out ?? "";
        const table = [
            [/not logged in/i, "Compte NordVPN non connecté"],
            [/offline|internet connection/i, "Pas de connexion Internet"],
            [/post-quantum VPN is not compatible with OpenVPN|disable the post-quantum/i, "Le post-quantique demande NordLynx"],
            [/post-quantum VPN and Meshnet/i, "Post-quantique et Meshnet ne vont pas ensemble"],
            [/not available at the moment|does not support your connection settings/i, "Serveur indisponible avec ces réglages"],
            [/does not exist/i, "Lieu introuvable"],
            [/subscription|account has expired/i, "Abonnement NordVPN expiré"],
            [/connection limit|too many/i, "Trop d'appareils connectés au compte"],
            [/reach System Daemon|nordvpnd\.sock/i, "Service NordVPN injoignable"],
            [/couldn't connect you|can't connect/i, "Connexion au VPN impossible"],
            [/log in again|continue in the browser/i, "Reconnecte ton compte NordVPN"]
        ];
        for (const row of table)
            if (row[0].test(t))
                return row[1];
        // Délai dépassé (timeout), sans autre explication
        if (code === 124 || code === 137)
            return "NordVPN ne répond pas";
        const first = t.split("\n").map(l => l.trim()).filter(l => l !== "")[0] ?? "";
        return first !== "" ? first : "Échec de la commande NordVPN";
    }

    // ── Lecture de l'état ────────────────────────────────────────────────────

    // Démon joignable ? (mis à jour à chaque réponse)
    function classify(code: int, out: string): bool {
        // Sans démon, pas de tunnel
        if (code === 127) {
            daemon = "absent";
            state = "disconnected";
            return false;
        }
        if (/couldn't access .*nordvpnd\.sock|permission denied/i.test(out)) {
            daemon = "denied";
            state = "disconnected";
            groupCheck.running = true;
            return false;
        }
        if (/reach System Daemon|couldn't find .*nordvpnd\.sock/i.test(out)) {
            daemon = "down";
            state = "disconnected";
            return false;
        }
        if (daemon !== "ok") {
            daemon = "ok";
            // Le démon vient d'être joignable : réglages et compte
            loadSettings();
            loadAccount();
        }
        return true;
    }

    function fields(out: string): var {
        const f = {};
        for (const l of out.split("\n")) {
            const i = l.indexOf(":");
            if (i > 0)
                f[l.slice(0, i).trim()] = l.slice(i + 1).trim();
        }
        return f;
    }

    property bool refreshAgain: false

    function refresh(): void {
        if (statusCall.busy) {
            refreshAgain = true;
            return;
        }
        statusCall.request(["status"], (code, out) => {
            root.offline = /check your internet connection/i.test(out);
            if (root.classify(code, out) && code === 0)
                root.applyStatus(root.fields(out));
            if (root.refreshAgain) {
                root.refreshAgain = false;
                root.refresh();
            }
        });
    }

    property string previous: "disconnected"
    // Jusqu'à cette heure, une coupure vient d'une action demandée (pas de notification)
    property real quietUntil: 0

    function applyStatus(f: var): void {
        const s = (f["Status"] ?? "Disconnected").toLowerCase();
        const next = s === "connected" || s === "connecting" || s === "paused" ? s : "disconnected";
        status = f;
        received = bytes((f["Transfer"] ?? "").split(",")[0]);
        sent = bytes((f["Transfer"] ?? "").split(",")[1] ?? "");
        if (next === "connected") {
            // Durée relue à chaque fois, recalée seulement si elle a dérivé
            const start = Date.now() - seconds(f["Uptime"] ?? "") * 1000;
            if (state !== "connected" || Math.abs(start - since) > 3000)
                since = start;
            if (announce) {
                announce = false;
                Feedback.toast(`VPN : ${currentLabel}`, "shield-check");
            }
        }
        if (next === "paused") {
            const m = /(?:(\d+):)?(\d+):(\d+)/.exec(f["Pause time left"] ?? "");
            pauseUntil = m ? Date.now() + ((parseInt(m[1] ?? "0") * 60 + parseInt(m[2])) * 60 + parseInt(m[3])) * 1000 : 0;
        }
        // Coupure que personne n'a demandée : prévenir si Nord ne le fait pas déjà
        if (previous === "connected" && next === "disconnected" && Date.now() > quietUntil && !nordNotify)
            Quickshell.execDetached(["notify-send", "-a", "frost", "-i", "network-vpn", "VPN coupé", killSwitch ? "Le kill switch bloque Internet jusqu'à la reconnexion." : "Le trafic ne passe plus par NordVPN."]);
        previous = next;
        // Pendant la connexion lancée par frost, l'état « en cours » reste affiché
        if (!(connectPending && next === "disconnected"))
            state = next;
        if (next !== "connecting")
            settle.stop();
        else if (!settle.running)
            settle.start();
    }

    function loadSettings(): void {
        infoCall.request(["settings"], (code, out) => {
            if (code === 0 && /Protocol:/.test(out))
                root.settings = root.fields(out);
        });
    }

    function loadAccount(): void {
        infoCall.request(["account"], (code, out) => {
            if (/not logged in/i.test(out)) {
                root.account = "out";
                root.email = "";
                root.subscription = "";
                return;
            }
            if (code !== 0)
                return;
            const f = root.fields(out);
            root.account = "in";
            root.email = f["Email address"] ?? "";
            root.dedicatedIp = /^active/i.test(f["Dedicated IP"] ?? "");
            root.dedicatedServer = /^active/i.test(f["Dedicated Server"] ?? "");
            const sub = f["Subscription"] ?? "";
            const m = /until (\w+) (\d+), (\d+)/.exec(sub);
            const months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
            if (m && months.indexOf(m[1]) !== -1)
                root.subscription = `Actif jusqu'au ${new Date(parseInt(m[3]), months.indexOf(m[1]), parseInt(m[2])).toLocaleDateString(Qt.locale("fr_FR"), "d MMMM yyyy")}`;
            else
                root.subscription = /inactive/i.test(sub) ? "Inactif" : sub;
            if (root.loginWaiting) {
                root.loginWaiting = false;
                Feedback.toast("Compte NordVPN connecté", "shield-check");
            }
        });
    }

    // Liste d'une commande (`countries`, `groups`, `cities X`) : un nom par ligne quand la
    // sortie n'est pas un terminal
    function names(out: string): var {
        return out.split(/\s+/).filter(n => /^[A-Za-z0-9_-]+$/.test(n));
    }

    function loadCountries(): void {
        if (!ready || countries.length > 0)
            return;
        infoCall.request(["countries"], (code, out) => {
            if (code === 0)
                root.countries = root.names(out).sort((a, b) => root.countryName(a).localeCompare(root.countryName(b)));
        });
        infoCall.request(["groups"], (code, out) => {
            if (code === 0)
                root.groups = root.names(out);
        });
    }

    function loadCities(country: string): void {
        if (!ready || cities[country] !== undefined)
            return;
        infoCall.request(["cities", country], (code, out) => {
            const c = Object.assign({}, root.cities);
            c[country] = code === 0 ? root.names(out) : [];
            root.cities = c;
        });
    }

    // Vérification complète : à l'ouverture d'une page (installation faite entre-temps…)
    function probe(): void {
        refresh();
        if (ready) {
            loadSettings();
            if (account !== "in")
                loadAccount();
        }
    }

    // ── Actions ──────────────────────────────────────────────────────────────

    function fail(code: int, out: string): void {
        error = translate(out, code);
        Feedback.toast(error, "shield-alert");
        // Session de Nord expirée : la connexion relance une connexion au compte
        if (/not logged in|log in again|continue in the browser/i.test(out))
            account = "out";
    }

    // Lieu sûr à passer à `nordvpn connect` (rien qui ressemble à une option)
    function validLocation(loc: string): bool {
        return !loc.split("/").some(p => p.replace(/^#/, "").startsWith("-"));
    }

    function remember(loc: string): void {
        Config.state.vpnRecent = [loc].concat(recent.filter(r => r !== loc)).slice(0, 4);
    }

    function isFavorite(loc: string): bool {
        return favorites.indexOf(loc) !== -1;
    }

    function toggleFavorite(loc: string): void {
        Config.state.vpnFavorites = isFavorite(loc) ? favorites.filter(f => f !== loc) : favorites.concat([loc]);
    }

    function connectTo(loc: string): void {
        if (!ready) {
            Panels.showSettings("vpn");
            return;
        }
        if (!validLocation(loc))
            return;
        // Une connexion déjà demandée est remplacée par celle-ci
        actionCall.cancelConnect();
        quietUntil = Date.now() + 90000;
        error = "";
        target = loc;
        state = "connecting";
        remember(loc);
        connectSeq++;
        const id = connectSeq;
        actionCall.request(["connect"].concat(argsOf(loc)), (code, out) => {
            if (id !== root.connectSeq)
                return;
            root.connectEnd = id;
            root.target = "";
            if (code !== 0)
                root.fail(code, out);
            else
                root.announce = true;
            root.refresh();
        }, 60);
    }

    function disconnect(): void {
        if (!ready)
            return;
        actionCall.cancelConnect();
        connectSeq++;
        connectEnd = connectSeq;
        quietUntil = Date.now() + 15000;
        error = "";
        state = "disconnected";
        previous = "disconnected";
        target = "";
        stopCall.request(["disconnect"], (code, out) => {
            if (code !== 0 && !/not connected/i.test(out))
                root.fail(code, out);
            root.refresh();
        });
    }

    // Clic sur la tuile : couper, ou reprendre le dernier lieu (après une pause aussi)
    function toggle(): void {
        if (up)
            disconnect();
        else
            connectTo(last);
    }

    // Pause : 5m, 15m, 30m, 1h, 24h (Nord reconnecte tout seul à la fin)
    function pause(d: string): void {
        if (!connected)
            return;
        quietUntil = Date.now() + 15000;
        error = "";
        actionCall.request(["pause", d], (code, out) => {
            if (code !== 0)
                root.fail(code, out);
            root.refresh();
        });
    }

    // Réglage de Nord : affiché tout de suite, rétabli si Nord refuse
    function setOption(key: string, args: var, shown: var): void {
        const before = settings;
        if (shown !== undefined) {
            const s = Object.assign({}, settings);
            for (const k in shown)
                s[k] = shown[k];
            settings = s;
        }
        actionCall.request(["set", key].concat(args), (code, out) => {
            if (code !== 0 && !/already set/i.test(out)) {
                root.settings = before;
                root.fail(code, out);
            } else {
                root.error = "";
                if (root.active && (key === "protocol" || key === "post-quantum"))
                    Feedback.toast("Appliqué à la prochaine connexion", "shield");
                // Pays, villes et groupes dépendent du protocole : relus
                if (key === "protocol") {
                    root.countries = [];
                    root.groups = [];
                    root.cities = {};
                    if (root.viewers > 0)
                        root.loadCountries();
                }
            }
            root.loadSettings();
        });
    }

    function setBool(key: string, field: string, on: bool): void {
        const shown = {};
        shown[field] = on ? "enabled" : "disabled";
        setOption(key, [on ? "on" : "off"], shown);
    }

    function setProtocol(id: string): void {
        const p = protocols.find(x => x.id === id);
        if (!p)
            return;
        setOption("protocol", [id], { "Protocol": p.name });
    }

    function setAutoConnect(on: bool, loc: string): void {
        Config.state.vpnAutoLocation = loc;
        setOption("autoconnect", on ? ["on"].concat(argsOf(loc)) : ["off"], { "Auto-connect": on ? "enabled" : "disabled" });
    }

    // Connexion au compte : navigateur, puis retour par le lien nordvpn:// (géré par
    // tools/nordvpn-link.sh, déclaré à cette occasion), ou lien collé à la main
    function login(shareStats: bool): void {
        if (!ready || loginWaiting)
            return;
        error = "";
        Quickshell.execDetached(["sh", Quickshell.shellPath("tools/install-nordvpn-link.sh")]);
        // Sans consentement enregistré, `nordvpn login` le demanderait dans un terminal
        actionCall.request(["set", "analytics", shareStats ? "on" : "off"], () => {});
        actionCall.request(["login"], (code, out) => {
            const m = /(https:\/\/\S+)/.exec(out);
            if (/already logged in/i.test(out)) {
                root.loadAccount();
                return;
            }
            if (code !== 0 || !m) {
                root.fail(code, out);
                return;
            }
            root.loginWaiting = true;
            loginPoll.count = 0;
            loginPoll.start();
            Qt.openUrlExternally(m[1]);
        }, 30);
    }

    // Le lien du bouton « Continue » de la page de Nord, si le navigateur ne revient pas
    function loginWithLink(url: string): void {
        url = (url ?? "").trim();
        if (!/^nordvpn:\/\//i.test(url)) {
            Feedback.toast("Lien attendu : nordvpn://…", "shield-alert");
            return;
        }
        actionCall.request(["login", "--callback", url], (code, out) => {
            if (code !== 0)
                root.fail(code, out);
            root.loadAccount();
        });
    }

    function cancelLogin(): void {
        loginWaiting = false;
        loginPoll.stop();
    }

    function logout(): void {
        quietUntil = Date.now() + 15000;
        actionCall.request(["logout"], (code, out) => {
            if (code !== 0)
                root.fail(code, out);
            root.loadAccount();
            root.refresh();
        });
    }

    // Installation (paru, mot de passe) dans le terminal ; démarrage du service par polkit
    function install(): void {
        Quickshell.execDetached(["kitty", "--title", "Installation de NordVPN", "sh", "-c", `sh "$1"; echo; printf 'Terminé. Entrée pour fermer… '; read _`, "sh", Quickshell.shellPath("tools/install-nordvpn.sh")]);
    }

    function startService(): void {
        serviceStart.running = true;
    }

    // ── Processus ────────────────────────────────────────────────────────────

    // Une commande `nordvpn` à la fois par file. `timeout -s INT` : à l'échéance (ou à
    // l'annulation), Nord reçoit le même signal que Ctrl + C et abandonne proprement.
    component NordCall: Process {
        id: call

        property var queue: []
        property var job: null
        property int code: -1
        property bool ended: false
        property bool outDone: false
        property bool errDone: false
        readonly property bool busy: job !== null || queue.length > 0

        function request(args: var, cb: var, limit: int): void {
            queue = queue.concat([{ args: args, cb: cb, limit: limit > 0 ? limit : 15 }]);
            pump();
        }

        function pump(): void {
            if (running || job !== null || queue.length === 0)
                return;
            job = queue[0];
            queue = queue.slice(1);
            code = -1;
            ended = false;
            outDone = false;
            errDone = false;
            command = ["timeout", "-s", "INT", "-k", "5", String(job.limit), "nordvpn"].concat(job.args);
            running = true;
        }

        function finish(): void {
            if (!ended || !outDone || !errDone || job === null)
                return;
            const j = job;
            job = null;
            const text = `${out.text}\n${err.text}`.trim();
            if (typeof j.cb === "function")
                j.cb(code, text);
            pump();
        }

        stdout: StdioCollector {
            id: out

            onStreamFinished: {
                call.outDone = true;
                call.finish();
            }
        }
        stderr: StdioCollector {
            id: err

            onStreamFinished: {
                call.errDone = true;
                call.finish();
            }
        }
        onExited: exitCode => {
            call.code = exitCode;
            call.ended = true;
            call.finish();
        }
    }

    // État (rapide, sans réseau)
    NordCall {
        id: statusCall
    }

    // Réglages, compte (réseau), listes de lieux
    NordCall {
        id: infoCall
    }

    // Connexion, réglages, compte : dans l'ordre demandé
    NordCall {
        id: actionCall

        // Connexion en attente : retirée de la file ; en cours : annulée (SIGINT, comme
        // Ctrl + C, transmis par timeout)
        function cancelConnect(): void {
            queue = queue.filter(j => j.args[0] !== "connect");
            if (running && job !== null && job.args[0] === "connect")
                signal(2);
        }
    }

    // Déconnexion : sans attendre une connexion en cours
    NordCall {
        id: stopCall
    }

    // Interfaces du tunnel : nordlynx (NordLynx), nordtun (OpenVPN), qtun (NordWhisper).
    // setpriv : arrêté avec le shell, même tué net (Ctrl + Super + R), sans rester orphelin
    Process {
        running: root.installed
        command: ["setpriv", "--pdeathsig", "KILL", "--", "ip", "-o", "monitor", "link"]
        stdout: SplitParser {
            onRead: line => {
                if (/\b(nordlynx|nordtun|qtun)\b/.test(line))
                    linkChanged.restart();
            }
        }
    }

    // Une interface change : relecture aussitôt, puis une fois le tunnel établi
    Timer {
        id: linkChanged

        interval: 400
        onTriggered: {
            root.refresh();
            linkLater.restart();
        }
    }

    Timer {
        id: linkLater

        interval: 3000
        onTriggered: root.refresh()
    }

    // Connexion en cours (lancée ailleurs, reconnexion automatique) : suivie jusqu'au bout
    Timer {
        id: settle

        interval: 1500
        repeat: true
        onTriggered: root.refresh()
    }

    // Page ouverte : données échangées et durée à jour
    Timer {
        running: root.viewers > 0 && root.ready && root.active
        interval: 5000
        repeat: true
        onTriggered: root.refresh()
    }

    // Retour du navigateur : le lien nordvpn:// prévient le shell (ipc vpn refresh) ;
    // sinon le compte est relu toutes les 5 s pendant 5 minutes
    Timer {
        id: loginPoll

        property int count: 0

        interval: 5000
        repeat: true
        onTriggered: {
            if (!root.loginWaiting || ++count > 60) {
                root.loginWaiting = false;
                stop();
                return;
            }
            root.loadAccount();
        }
    }

    // Après le démarrage du shell, pour ne pas le ralentir
    Timer {
        running: true
        interval: 4000
        onTriggered: root.refresh()
    }

    // Accès refusé : groupe déjà ajouté au compte (il faut se reconnecter) ou pas
    Process {
        id: groupCheck

        command: ["sh", "-c", "id -nG \"$(id -un)\" | tr ' ' '\\n' | grep -qx nordvpn"]
        onExited: exitCode => root.groupPending = exitCode === 0
    }

    // Service système : systemctl passe par polkit (fenêtre de mot de passe de frost)
    Process {
        id: serviceStart

        command: ["systemctl", "enable", "--now", "nordvpnd.socket", "nordvpnd.service"]
        onExited: exitCode => {
            if (exitCode !== 0)
                Feedback.toast("Service NordVPN non démarré", "shield-alert");
            root.daemon = "probing";
            root.refresh();
        }
    }
}

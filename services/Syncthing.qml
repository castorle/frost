pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import qs.config

// Fichiers synchronisés (Syncthing) : le démon de l'utilisateur (syncthing.service) garde
// la main sur la synchro ; frost l'affiche et le pilote par son API REST locale, dont
// l'adresse et la clé sont lues dans son config.xml. Interface : Paramètres → Fichiers
// synchronisés. La barre ne montre une icône que si quelque chose demande une action
// (needsAttention : erreur, conflit, invitation).
//
// Pas de scrutation : un passage complet à la connexion, puis la longue attente de
// /rest/events (60 s), relancée à chaque réponse. Les événements portent l'état
// (FolderSummary : celui d'un dossier, progression comprise ; ConfigSaved : la config
// entière) : au plus une requête par événement. Démon arrêté ou redémarré : la longue
// attente est coupée, nouvel essai à 2 s, 5 s, 15 s puis toutes les 60 s, et tout de
// suite quand systemd démarre l'unité (journal de l'unité : quelques lignes par démarrage).
//
// La clé d'API ne sort jamais de ce fichier : gardée dans un objet que les autres
// fichiers ne voient pas (secret), jamais écrite ni journalisée. /rest/config et
// l'événement ConfigSaved la contiennent (gui.apiKey) : leurs données ne sont jamais
// journalisées telles quelles.
//
// Aussi ici : notifications (invitations, erreurs, nouveaux conflits), pause automatique
// pendant une partie ou sur batterie, et « Garder ce fichier » pour un conflit.
Singleton {
    id: root

    // ── Disponibilité ────────────────────────────────────────────────────────
    // "probing" (vérification en cours), "absent" (commande introuvable), "stopped"
    // (syncthing.service arrêté), "nokey" (clé d'API illisible ou refusée), "ok"
    property string daemon: "probing"
    readonly property bool installed: daemon !== "absent" && daemon !== "probing"
    readonly property bool ready: daemon === "ok"
    // syncthing.service lancé à l'ouverture de session (systemctl --user is-enabled)
    property bool autostart: false
    property bool unitActive: false
    property string version: ""
    // Interface web joignable depuis le réseau (gui.address hors 127.0.0.1, localhost, ::1)
    property bool exposed: false
    property string webUrl: "http://127.0.0.1:8384"

    // ── Cette machine ────────────────────────────────────────────────────────
    property string myID: ""
    readonly property string shortID: myID.slice(0, 7)
    property string myName: ""

    // ── Modèle (republié d'un bloc après chaque lot d'événements) ────────────
    // Dossiers : { id, label, path (absolu), type, state (champ state de Syncthing : idle,
    // scanning, sync-waiting, sync-preparing, syncing, error…, ou "paused"), paused,
    // syncing, completion (0 à 1, tout le dossier), progress (0 à 1, depuis le début de la
    // synchro en cours), needBytes, needFiles, error (message en français, "" sans erreur),
    // errors ([{ path, error }] : fichiers en échec), conflicts (chemins absolus des
    // *.sync-conflict-*), lastSync (ms, 0 inconnu), devices (autres appareils), versioning
    // ("", "trashcan", "staggered"…), keepsVersions (anciennes versions gardées dans un
    // dossier : .stversions) }
    property var folders: []
    // Autres appareils : { id, name, connected, paused, type ("direct", "relais", "" hors
    // ligne), local (même réseau), address, completion (0 à 1 : sa part reçue de nos
    // dossiers partagés), lastSeen (ms, 0 jamais vu) }
    property var devices: []
    // Invitations reçues. Appareils : { id, name, address, time } ; dossiers : { id, label,
    // device, deviceName, time }
    property var pendingDevices: []
    property var pendingFolders: []
    // Réglages réseau : relaysEnabled, localAnnounceEnabled, globalAnnounceEnabled,
    // maxSendKbps, maxRecvKbps
    property var options: ({})
    // Identifiants dans l'ordre affiché, republiés seulement quand la liste change : les
    // lignes de la page des Paramètres (dépliées, champs en cours de saisie) ne sont pas
    // recréées à chaque événement. Invitations de dossier : « dossier|appareil ».
    property var folderIds: []
    property var deviceIds: []
    property var pendingDeviceIds: []
    property var pendingFolderKeys: []

    // ── Agrégats ─────────────────────────────────────────────────────────────
    readonly property bool syncing: folders.some(f => f.syncing)
    // Synchro en cours, tous dossiers : part reçue depuis son début, pondérée par les octets
    property real progress: 1
    property real needBytes: 0
    property int needFiles: 0
    readonly property int errorCount: folders.filter(f => f.error !== "" || f.errors.length > 0).length
    readonly property bool hasErrors: errorCount > 0
    readonly property int conflictCount: folders.reduce((n, f) => n + f.conflicts.length, 0)
    readonly property int pendingCount: pendingDevices.length + pendingFolders.length
    readonly property bool allPaused: devices.length > 0 && devices.every(d => d.paused)
    readonly property int connectedCount: devices.filter(d => d.connected).length
    // Seul agrégat lu par la barre
    readonly property bool needsAttention: ready && (hasErrors || conflictCount > 0 || pendingCount > 0)
    // Ce qui demande une action, une ligne par sujet (infobulle de l'icône de la barre)
    readonly property string attention: {
        const lines = [];
        for (const f of folders) {
            if (f.error !== "")
                lines.push(`Erreur dans ${f.label} : ${lowerFirst(f.error)}`);
            else if (f.errors.length > 0)
                lines.push(`${plural(f.errors.length, "fichier")} non synchronisé${f.errors.length > 1 ? "s" : ""} dans ${f.label}`);
        }
        for (const p of pendingDevices)
            lines.push(`${p.name || "Un appareil"} veut se connecter`);
        for (const p of pendingFolders)
            lines.push(`${p.deviceName} partage ${p.label || p.id}`);
        for (const f of folders)
            if (f.conflicts.length > 0)
                lines.push(`${plural(f.conflicts.length, "conflit")} dans ${f.label}`);
        return lines.length > 4 ? lines.slice(0, 3).concat([`et ${lines.length - 3} autres`]).join("\n") : lines.join("\n");
    }
    // Ligne d'état de la page des Paramètres
    readonly property string summary: {
        if (!ready)
            return "";
        if (allPaused)
            return autoPaused ? (gamePause ? "En pause pendant la partie" : batteryPause ? "En pause sur batterie" : "En pause") : "En pause";
        if (hasErrors)
            return plural(errorCount, "erreur");
        if (syncing)
            return `${Math.round(progress * 100)} % · ${size(needBytes)} restants${needFiles > 0 ? ` · ${plural(needFiles, "fichier")}` : ""}`;
        if (devices.length === 0)
            return "Aucun autre appareil";
        if (connectedCount === 0)
            return devices.length === 1 ? `${devices[0].name} hors ligne` : "Appareils hors ligne";
        return "À jour";
    }

    // Événements suivis. FolderPaused et FolderResumed : un dossier mis en pause n'émet ni
    // StateChanged ni FolderSummary. Un filtre a sa propre numérotation, remise à zéro à
    // chaque démarrage du démon.
    readonly property string mask: ["StateChanged", "FolderSummary", "FolderCompletion", "FolderErrors", "FolderPaused", "FolderResumed", "DeviceConnected", "DeviceDisconnected", "DevicePaused", "DeviceResumed", "PendingDevicesChanged", "PendingFoldersChanged", "ConfigSaved", "ItemFinished"].join(",")

    // ── État interne ─────────────────────────────────────────────────────────
    // Chaque connexion a son numéro : les réponses d'une connexion précédente sont ignorées
    property int session: 0
    property int lastEvent: 0
    // Lectures du passage complet en attente ; modèle publié une fois toutes reçues
    property int waiting: 0
    property bool loaded: false
    property var pollXhr: null
    property int retries: 0
    property bool hasCommand: false
    property bool probeAgain: false
    // config.xml trouvé à la dernière vérification
    property string configPath: ""
    property string home: Quickshell.env("HOME")

    // Par identifiant, modifiés sur place (sans signal) puis republiés par rebuild()
    property var cfgFolders: ({})
    property var cfgDevices: ({})
    property var summaries: ({})
    property var stateErrors: ({})
    property var itemErrors: ({})
    property var conflictFiles: ({})
    property var lastSyncs: ({})
    // Octets à recevoir au début de la synchro en cours, par dossier (progression)
    property var needStart: ({})
    property var links: ({})
    // Appareil → dossier → { globalBytes, needBytes } (FolderCompletion)
    property var remote: ({})
    property var seen: ({})
    property var pendingDev: ({})
    property var pendingFol: ({})
    // Recherche des conflits : dernière faite, prochaine prévue (ms), par dossier
    property var conflictAt: ({})
    property var conflictDue: ({})

    QtObject {
        id: secret

        property string key: ""
        property string base: ""
    }

    // ── Outils ───────────────────────────────────────────────────────────────

    function request(method: string, path: string, body: var, cb: var): var {
        const x = new XMLHttpRequest();
        const hasBody = body !== null && body !== undefined;
        x.open(method, secret.base + path);
        x.setRequestHeader("X-API-Key", secret.key);
        if (hasBody)
            x.setRequestHeader("Content-Type", "application/json");
        x.onreadystatechange = () => {
            if (x.readyState === XMLHttpRequest.DONE && typeof cb === "function")
                cb(x.status, x.responseText);
        };
        x.send(hasBody ? JSON.stringify(body) : undefined);
        return x;
    }

    function parse(text: string): var {
        try {
            return JSON.parse(text);
        } catch (e) {
            return null;
        }
    }

    // Horodatage de Syncthing (nanosecondes) → ms ; 0 pour « jamais » (an 1 ou 1970)
    function time(text: var): real {
        const t = Date.parse(String(text ?? "").replace(/(\.\d{3})\d+/, "$1"));
        return isNaN(t) || t < 86400000 ? 0 : t;
    }

    function expand(path: string): string {
        return path === "~" ? home : path.startsWith("~/") ? home + path.slice(1) : path;
    }

    // Adresse d'écoute de l'interface → hôte, port ; null si illisible (socket unix…)
    function hostOf(address: string): var {
        const m = /^(?:\[([^\]]*)\]|([^:]*)):(\d+)$/.exec((address ?? "").trim());
        return m ? { host: m[1] ?? m[2], port: m[3] } : null;
    }

    function isLocal(host: string): bool {
        return ["127.0.0.1", "localhost", "::1"].indexOf(host) !== -1;
    }

    // Message d'erreur de Syncthing (en anglais) → français
    function translate(text: string): string {
        const t = text ?? "";
        const table = [
            [/folder marker missing|folder path missing|no such file or directory/i, "Dossier introuvable"],
            [/permission denied/i, "Accès refusé"],
            [/insufficient space|not enough space|no space left|minimum free/i, "Espace disque insuffisant"],
            [/read-only file system/i, "Disque en lecture seule"],
            [/device ID invalid|invalid device/i, "Identifiant d'appareil invalide"],
            [/folder is paused/i, "Dossier en pause"],
            [/no such folder|folder .*not found|unknown folder/i, "Dossier inconnu de Syncthing"]
        ];
        for (const row of table)
            if (row[0].test(t))
                return row[1];
        const first = t.split("\n").map(l => l.trim()).filter(l => l !== "")[0] ?? "";
        return first !== "" ? first : "Erreur de Syncthing";
    }

    // Corps d'une réponse d'erreur : { "error": "…" } ou texte brut
    function messageOf(text: string): string {
        const d = parse(text);
        return d && typeof d.error === "string" ? d.error : text ?? "";
    }

    // Dossier des anciennes versions d'un dossier (.stversions, ou celui réglé dans
    // l'interface web) ; "" sans versions ou gérées par un programme externe
    function versionsDirOf(path: string, v: var): string {
        if (["simple", "staggered", "trashcan"].indexOf(v.type ?? "") === -1)
            return "";
        const d = expand(v.fsPath ?? "");
        return d === "" ? `${path}/.stversions` : d.startsWith("/") ? d : `${path}/${d}`;
    }

    function changed(): void {
        Qt.callLater(root.rebuild);
    }

    // ── Mise en forme (page des Paramètres, barre, notifications) ────────────

    function plural(n: int, word: string): string {
        return `${n} ${word}${n > 1 ? "s" : ""}`;
    }

    function lowerFirst(text: string): string {
        return text.charAt(0).toLowerCase() + text.slice(1);
    }

    // 1536 → « 1,5 ko » ; 125829120 → « 120 Mo »
    function size(bytes: real): string {
        const units = ["o", "ko", "Mo", "Go", "To"];
        let v = Math.max(0, bytes), i = 0;
        while (v >= 1024 && i < units.length - 1) {
            v /= 1024;
            i++;
        }
        return `${i > 0 && v < 10 ? v.toFixed(1).replace(".", ",") : Math.round(v)} ${units[i]}`;
    }

    // « à l'instant », « il y a 5 min », « il y a 2 h », « hier », « il y a 3 jours »
    function ago(t: real): string {
        const s = Math.max(0, (Date.now() - t) / 1000);
        if (s < 60)
            return "à l'instant";
        if (s < 3600)
            return `il y a ${Math.floor(s / 60)} min`;
        if (s < 86400)
            return `il y a ${Math.floor(s / 3600)} h`;
        const d = Math.floor(s / 86400);
        return d === 1 ? "hier" : `il y a ${d} jours`;
    }

    function tilde(path: string): string {
        return path === home ? "~" : path.startsWith(home + "/") ? "~" + path.slice(home.length) : path;
    }

    // État d'un dossier en une ligne
    function folderStatus(f: var): string {
        if (f.paused)
            return "En pause";
        if (f.error !== "")
            return f.error;
        if (f.syncing)
            return f.needBytes > 0 ? `${size(f.needBytes)} restants${f.needFiles > 0 ? ` · ${plural(f.needFiles, "fichier")}` : ""}` : "Synchro…";
        if (f.needFiles > 0)
            return `${size(f.needBytes)} à recevoir · en attente d'un appareil`;
        const labels = {
            scanning: "Analyse…",
            "scan-waiting": "Analyse en attente",
            "sync-waiting": "En attente",
            "sync-preparing": "Préparation…",
            cleaning: "Nettoyage…",
            "clean-waiting": "Nettoyage en attente",
            unknown: "…"
        };
        if (labels[f.state] !== undefined)
            return labels[f.state];
        return f.devices.length === 0 ? "Partagé avec aucun appareil" : "À jour";
    }

    // Sous-titre d'un appareil : « Direct · réseau local », « Par relais », « Vu il y a 2 h »
    function deviceStatus(d: var): string {
        if (d.paused)
            return "En pause";
        if (!d.connected)
            return d.lastSeen > 0 ? `Vu ${ago(d.lastSeen)}` : "Jamais connecté";
        return `${d.type === "relais" ? "Par relais" : "Direct"}${d.local ? " · réseau local" : ""}${d.completion < 1 ? ` · ${Math.floor(d.completion * 100)} % reçus` : ""}`;
    }

    function deviceName(id: string): string {
        return id === myID ? (myName || "Cette machine") : (cfgDevices[id]?.name || id.slice(0, 7));
    }

    function setDaemon(d: string): void {
        if (d === daemon)
            return;
        daemon = d;
        // Une ligne par changement d'état ; rien sans Syncthing installé
        if (d === "ok")
            console.info(`frost: fichiers synchronisés, Syncthing ${version} (${Object.keys(cfgFolders).length} dossier(s), ${Math.max(0, Object.keys(cfgDevices).length - 1)} autre(s) appareil(s))`);
        else if (d === "nokey")
            console.info("frost: fichiers synchronisés, clé d'API de Syncthing illisible ou refusée");
        else if (d === "stopped")
            console.info("frost: fichiers synchronisés, Syncthing arrêté");
    }

    // ── Disponibilité et connexion ───────────────────────────────────────────

    // Commande, unité systemd et chemin du config.xml (`syncthing paths` : seul à connaître
    // l'ancien emplacement ~/.config/syncthing, prioritaire s'il existe encore)
    function probe(): void {
        if (prober.running) {
            probeAgain = true;
            return;
        }
        prober.running = true;
    }

    function probed(text: string): void {
        const f = {};
        for (const l of text.split("\n")) {
            const i = l.indexOf(" ");
            if (i > 0)
                f[l.slice(0, i)] = l.slice(i + 1).trim();
            else if (l.trim() !== "")
                f[l.trim()] = "";
        }
        if (f.absent !== undefined) {
            hasCommand = false;
            disconnect();
            clear();
            setDaemon("absent");
            return;
        }
        hasCommand = true;
        unitActive = ["active", "activating", "reloading"].indexOf(f.active ?? "") !== -1;
        autostart = f.enabled === "enabled";
        // Déjà connecté : seulement l'état de l'unité (une coupure est vue par la longue attente)
        if (ready)
            return;
        configPath = f.config ?? "";
        if (configPath === "") {
            fail("nokey");
            return;
        }
        if (configFile.path === configPath)
            configFile.reload();
        else
            configFile.path = configPath;
    }

    function readConfig(xml: string): void {
        const gui = /<gui\b([^>]*)>([\s\S]*?)<\/gui>/.exec(xml);
        const key = gui ? /<apikey>([^<]*)<\/apikey>/.exec(gui[2]) : null;
        const address = gui ? /<address>([^<]*)<\/address>/.exec(gui[2]) : null;
        const h = address ? hostOf(address[1]) : null;
        if (!key || key[1].trim() === "" || !h) {
            fail("nokey");
            return;
        }
        // Écoute sur toutes les interfaces : jointe par la boucle locale. Interface en HTTPS
        // (certificat autosigné) : refusée par Qt, nouvel essai sans fin.
        const target = h.host === "" || h.host === "0.0.0.0" || h.host === "::" ? "127.0.0.1" : h.host.indexOf(":") !== -1 ? `[${h.host}]` : h.host;
        secret.base = `${/\btls="true"/.test(gui[1]) ? "https" : "http"}://${target}:${h.port}`;
        secret.key = key[1].trim();
        exposed = !isLocal(h.host);
        webUrl = secret.base;
        connect();
    }

    function connect(): void {
        disconnect();
        const s = session;
        // Dernier événement émis : la longue attente partira de là, rien n'est rejoué. Crée
        // aussi l'abonnement filtré s'il n'existe pas encore.
        request("GET", `/rest/events?since=0&limit=1&timeout=0&events=${mask}`, null, (code, text) => {
            if (s !== root.session)
                return;
            if (code !== 200) {
                root.fail(code === 401 || code === 403 ? "nokey" : "probing");
                return;
            }
            const ev = root.parse(text);
            root.lastEvent = Array.isArray(ev) && ev.length > 0 ? ev[ev.length - 1].id : 0;
            root.clear();
            root.get("/rest/system/status", d => {
                root.myID = d.myID ?? "";
                if (typeof d.tilde === "string" && d.tilde !== "")
                    root.home = d.tilde;
                root.loadAll();
            });
        });
    }

    // Connexion en cours abandonnée : ses réponses seront ignorées
    function disconnect(): void {
        session++;
        loaded = false;
        waiting = 0;
        pollWatchdog.stop();
        if (pollXhr !== null) {
            const x = pollXhr;
            pollXhr = null;
            x.abort();
        }
    }

    // Essai manqué : nouvel essai plus tard (2 s, 5 s, 15 s, puis toutes les 60 s)
    function fail(activeState: string): void {
        disconnect();
        setDaemon(unitActive ? activeState : "stopped");
        retryTimer.interval = [2000, 5000, 15000, 60000][Math.min(retries, 3)];
        retries++;
        retryTimer.restart();
    }

    // Connexion établie coupée (démon arrêté ou redémarré) : vérification tout de suite
    function lost(): void {
        disconnect();
        retries = 0;
        setDaemon("probing");
        probe();
    }

    function clear(): void {
        cfgFolders = {};
        cfgDevices = {};
        summaries = {};
        stateErrors = {};
        itemErrors = {};
        lastSyncs = {};
        needStart = {};
        links = {};
        remote = {};
        seen = {};
        pendingDev = {};
        pendingFol = {};
        conflictDue = {};
        if (daemon === "absent" || !hasCommand) {
            conflictFiles = {};
            conflictAt = {};
            rebuild();
        }
    }

    // ── Passage complet ──────────────────────────────────────────────────────

    // Lecture comptée : le modèle est publié quand la dernière est arrivée. Une coupure
    // (status 0) ou une clé refusée interrompt la connexion.
    function get(path: string, cb: var): void {
        const s = session;
        waiting++;
        request("GET", path, null, (code, text) => {
            if (s !== root.session)
                return;
            if (code === 0 || code === 401 || code === 403) {
                if (root.loaded)
                    root.lost();
                else
                    root.fail(code === 0 ? "probing" : "nokey");
                return;
            }
            const data = code === 200 ? root.parse(text) : null;
            if (data !== null)
                cb(data);
            root.waiting--;
            if (root.loaded)
                root.changed();
            else if (root.waiting === 0)
                root.finishLoad();
        });
    }

    function loadAll(): void {
        get("/rest/system/version", d => root.version = d.version ?? "");
        get("/rest/config", d => root.applyConfig(d));
        get("/rest/system/connections", d => root.applyConnections(d));
        get("/rest/stats/device", d => {
            for (const id in d)
                root.seen[id] = root.time(d[id].lastSeen);
        });
        get("/rest/stats/folder", d => {
            for (const id in d)
                root.lastSyncs[id] = root.time(d[id].lastFile?.at);
        });
        get("/rest/cluster/pending/devices", d => {
            for (const id in d)
                root.pendingDev[id] = { id: id, name: d[id].name ?? "", address: d[id].address ?? "", time: root.time(d[id].time) };
        });
        get("/rest/cluster/pending/folders", d => {
            for (const fid in d) {
                const by = d[fid].offeredBy ?? {};
                for (const dev in by)
                    root.pendingFol[`${fid}|${dev}`] = { id: fid, label: by[dev].label ?? "", device: dev, time: root.time(by[dev].time) };
            }
        });
    }

    function finishLoad(): void {
        loaded = true;
        retries = 0;
        rebuild();
        setDaemon("ok");
        for (const id in cfgFolders)
            scheduleConflicts(id);
        poll();
    }

    // État d'un dossier (connexion, dossier ajouté ou repris) et avancement des autres
    // appareils sur ce dossier
    function loadFolder(id: string): void {
        const q = encodeURIComponent(id);
        get(`/rest/db/status?folder=${q}`, d => {
            root.summaries[id] = d;
            root.trackNeed(id, d);
            if ((d.pullErrors ?? 0) > 0)
                root.get(`/rest/folder/errors?folder=${q}`, e => root.itemErrors[id] = root.fileErrors(e.errors));
            else
                delete root.itemErrors[id];
        });
        for (const dev of cfgFolders[id]?.devices ?? []) {
            if (dev === myID)
                continue;
            get(`/rest/db/completion?device=${encodeURIComponent(dev)}&folder=${q}`, c => root.setRemote(dev, id, c));
        }
    }

    function applyConfig(c: var): void {
        const before = cfgFolders;
        const fs = {};
        for (const f of c.folders ?? []) {
            fs[f.id] = {
                id: f.id,
                label: f.label || f.id,
                path: expand(f.path ?? ""),
                type: f.type ?? "sendreceive",
                paused: f.paused === true,
                devices: (f.devices ?? []).map(x => x.deviceID),
                // Partages tels quels (mot de passe de chiffrement), pour les modifier
                shares: f.devices ?? [],
                versioning: f.versioning?.type ?? "",
                versionsDir: versionsDirOf(expand(f.path ?? ""), f.versioning ?? {})
            };
        }
        const ds = {};
        for (const d of c.devices ?? [])
            ds[d.deviceID] = { id: d.deviceID, name: d.name ?? "", paused: d.paused === true, ignoredFolders: d.ignoredFolders ?? [] };
        cfgFolders = fs;
        cfgDevices = ds;
        const o = c.options ?? {};
        options = {
            relaysEnabled: o.relaysEnabled !== false,
            localAnnounceEnabled: o.localAnnounceEnabled !== false,
            globalAnnounceEnabled: o.globalAnnounceEnabled !== false,
            maxSendKbps: o.maxSendKbps ?? 0,
            maxRecvKbps: o.maxRecvKbps ?? 0
        };
        const h = hostOf(c.gui?.address ?? "");
        if (h)
            exposed = !isLocal(h.host);
        // Dossiers apparus (ajout, invitation acceptée) : lus une fois ; retirés : oubliés
        for (const id in fs) {
            if (before[id])
                continue;
            loadFolder(id);
            if (loaded)
                scheduleConflicts(id);
        }
        for (const id in before) {
            if (fs[id])
                continue;
            for (const m of [summaries, stateErrors, itemErrors, conflictFiles, lastSyncs, needStart, conflictDue])
                delete m[id];
        }
    }

    function applyConnections(d: var): void {
        const out = {};
        const conns = d.connections ?? {};
        for (const id in conns) {
            const c = conns[id];
            // Plusieurs connexions par appareil : la principale décide du type
            const p = c.primary ?? c;
            const on = c.connected === true;
            out[id] = {
                connected: on,
                type: on ? (/relay/.test(p.type ?? c.type ?? "") ? "relais" : "direct") : "",
                address: on ? p.address ?? c.address ?? "" : "",
                local: on && (p.isLocal ?? c.isLocal) === true
            };
        }
        links = out;
    }

    function setRemote(dev: string, folder: string, c: var): void {
        if (!remote[dev])
            remote[dev] = {};
        remote[dev][folder] = { globalBytes: c.globalBytes ?? 0, needBytes: c.needBytes ?? 0 };
    }

    function fileErrors(list: var): var {
        return (list ?? []).map(x => ({ path: x.path ?? "", error: x.error ?? "" }));
    }

    function trackNeed(id: string, s: var): void {
        if ((s.needTotalItems ?? 0) === 0)
            delete needStart[id];
        else
            needStart[id] = Math.max(needStart[id] ?? 0, s.needBytes ?? 0);
    }

    // ── Événements ───────────────────────────────────────────────────────────

    function poll(): void {
        const s = session;
        pollWatchdog.restart();
        pollXhr = request("GET", `/rest/events?since=${lastEvent}&timeout=60&events=${mask}`, null, (code, text) => {
            if (s !== root.session)
                return;
            root.pollXhr = null;
            const ev = code === 200 ? root.parse(text) : null;
            if (!Array.isArray(ev)) {
                root.lost();
                return;
            }
            for (const e of ev) {
                if (e.id <= root.lastEvent)
                    continue;
                root.lastEvent = e.id;
                root.handle(e);
            }
            if (ev.length > 0)
                root.changed();
            root.poll();
        });
    }

    // Jamais les données d'un événement dans le journal (ConfigSaved contient la clé)
    function handle(e: var): void {
        const d = e.data ?? {};
        console.debug(`frost: syncthing #${e.id} ${e.type} ${d.folder ?? d.id ?? d.device ?? ""}`);
        switch (e.type) {
        case "StateChanged":
            {
                if (!summaries[d.folder])
                    summaries[d.folder] = {};
                summaries[d.folder].state = d.to ?? "";
                if (d.to === "error")
                    stateErrors[d.folder] = d.error ?? "";
                else
                    delete stateErrors[d.folder];
                break;
            }
        case "FolderSummary":
            {
                const s = d.summary ?? {};
                summaries[d.folder] = s;
                trackNeed(d.folder, s);
                if ((s.pullErrors ?? 0) === 0)
                    delete itemErrors[d.folder];
                scheduleConflicts(d.folder);
                break;
            }
        case "FolderCompletion":
            setRemote(d.device, d.folder, d);
            break;
        case "FolderErrors":
            itemErrors[d.folder] = fileErrors(d.errors);
            break;
        case "FolderPaused":
        case "FolderResumed":
            {
                const paused = e.type === "FolderPaused";
                if (cfgFolders[d.id])
                    cfgFolders[d.id].paused = paused;
                // Un dossier repris n'a pas encore de résumé : relu une fois
                if (!paused)
                    loadFolder(d.id);
                break;
            }
        // Affiché tout de suite, puis connexions relues une fois : un appareil en ouvre
        // plusieurs (un événement chacune), seule la principale dit si elle passe par un relais
        case "DeviceConnected":
            if (!links[d.id]?.connected)
                links[d.id] = { connected: true, type: /relay/.test(d.type ?? "") ? "relais" : "direct", address: d.addr ?? "", local: false };
            linksLater.restart();
            break;
        case "DeviceDisconnected":
            seen[d.id] = time(e.time) || Date.now();
            links[d.id] = { connected: false, type: "", address: "", local: false };
            linksLater.restart();
            break;
        case "DevicePaused":
        case "DeviceResumed":
            if (cfgDevices[d.device])
                cfgDevices[d.device].paused = e.type === "DevicePaused";
            break;
        case "PendingDevicesChanged":
            for (const a of d.added ?? [])
                pendingDev[a.deviceID] = { id: a.deviceID, name: a.name ?? "", address: a.address ?? "", time: time(e.time) };
            for (const r of d.removed ?? [])
                delete pendingDev[r.deviceID];
            break;
        case "PendingFoldersChanged":
            for (const a of d.added ?? [])
                pendingFol[`${a.folderID}|${a.deviceID}`] = { id: a.folderID, label: a.folderLabel ?? "", device: a.deviceID, time: time(e.time) };
            for (const r of d.removed ?? []) {
                // Sans appareil : retiré pour tous
                for (const k of Object.keys(pendingFol))
                    if (pendingFol[k].id === r.folderID && (!r.deviceID || pendingFol[k].device === r.deviceID))
                        delete pendingFol[k];
            }
            break;
        case "ConfigSaved":
            applyConfig(d);
            break;
        case "ItemFinished":
            lastSyncs[d.folder] = time(e.time) || Date.now();
            if (/\.sync-conflict-/.test(d.item ?? ""))
                scheduleConflicts(d.folder);
            break;
        }
    }

    // ── Publication du modèle ────────────────────────────────────────────────

    function rebuild(): void {
        const connected = {};
        for (const id in links)
            if (links[id].connected)
                connected[id] = true;
        const list = [];
        let need = 0, start = 0, totalNeed = 0, totalFiles = 0;
        for (const id in cfgFolders) {
            const c = cfgFolders[id];
            const s = summaries[id] ?? {};
            const state = c.paused ? "paused" : s.state || "unknown";
            const global = s.globalBytes ?? 0;
            const needB = c.paused ? 0 : s.needBytes ?? 0;
            const items = c.paused ? 0 : s.needTotalItems ?? 0;
            const st = c.paused ? 0 : needStart[id] ?? 0;
            const others = c.devices.filter(d => d !== root.myID);
            // Entre deux passes, Syncthing repasse un instant par idle : encore « en cours »
            // tant qu'il manque des fichiers et qu'un appareil du dossier est là pour les donner
            const syncing = ["sync-waiting", "sync-preparing", "syncing"].indexOf(state) !== -1 || items > 0 && state !== "error" && others.some(d => connected[d]);
            list.push({
                id: id,
                label: c.label,
                path: c.path,
                type: c.type,
                state: state,
                paused: c.paused,
                syncing: syncing,
                completion: global > 0 ? Math.max(0, Math.min(1, (global - needB) / global)) : 1,
                progress: st > 0 ? Math.max(0, Math.min(1, 1 - needB / st)) : 1,
                needBytes: needB,
                needFiles: c.paused ? 0 : s.needFiles ?? 0,
                error: state === "error" ? translate(stateErrors[id] || s.error || "") : "",
                errors: itemErrors[id] ?? [],
                conflicts: conflictFiles[id] ?? [],
                lastSync: lastSyncs[id] ?? 0,
                devices: others,
                versioning: c.versioning,
                keepsVersions: c.versionsDir !== ""
            });
            totalNeed += needB;
            totalFiles += c.paused ? 0 : s.needFiles ?? 0;
            if (st > 0) {
                need += needB;
                start += st;
            }
        }
        list.sort((a, b) => a.label.localeCompare(b.label));

        const devs = [];
        for (const id in cfgDevices) {
            if (id === myID)
                continue;
            const c = cfgDevices[id];
            const l = links[id] ?? {};
            // Sa part reçue des dossiers encore partagés avec lui
            let g = 0, n = 0;
            const r = remote[id] ?? {};
            for (const fid in r) {
                if (!cfgFolders[fid] || cfgFolders[fid].devices.indexOf(id) === -1)
                    continue;
                g += r[fid].globalBytes;
                n += r[fid].needBytes;
            }
            const on = l.connected === true;
            devs.push({
                id: id,
                name: c.name || id.slice(0, 7),
                connected: on,
                paused: c.paused,
                type: on ? l.type ?? "direct" : "",
                local: on && l.local === true,
                address: on ? l.address ?? "" : "",
                completion: g > 0 ? Math.max(0, Math.min(1, (g - n) / g)) : 1,
                lastSeen: seen[id] ?? 0
            });
        }
        devs.sort((a, b) => a.name.localeCompare(b.name));

        const pd = Object.keys(pendingDev).map(k => pendingDev[k]).sort((a, b) => b.time - a.time);
        const pf = Object.keys(pendingFol).map(k => {
            const p = pendingFol[k];
            return Object.assign({}, p, { deviceName: cfgDevices[p.device]?.name || p.device.slice(0, 7) });
        }).sort((a, b) => b.time - a.time);

        myName = cfgDevices[myID]?.name ?? "";
        folders = list;
        devices = devs;
        pendingDevices = pd;
        pendingFolders = pf;
        needBytes = totalNeed;
        needFiles = totalFiles;
        progress = start > 0 ? Math.max(0, Math.min(1, 1 - need / start)) : 1;
        keepIds("folderIds", list.map(f => f.id));
        keepIds("deviceIds", devs.map(d => d.id));
        keepIds("pendingDeviceIds", pd.map(p => p.id));
        keepIds("pendingFolderKeys", pf.map(p => `${p.id}|${p.device}`));
        watch();
    }

    function keepIds(name: string, ids: var): void {
        if (root[name].join("\n") !== ids.join("\n"))
            root[name] = ids;
    }

    // ── Conflits ─────────────────────────────────────────────────────────────
    // Fichiers *.sync-conflict-* : aucun événement ne les signale. Cherchés au démarrage
    // et après chaque FolderSummary, au plus une fois par minute et par dossier.

    function scheduleConflicts(id: string): void {
        if (!cfgFolders[id] || conflictDue[id] !== undefined)
            return;
        conflictDue[id] = Math.max(Date.now(), (conflictAt[id] ?? 0) + 60000);
        armConflicts();
    }

    function armConflicts(): void {
        if (finder.running)
            return;
        let next = -1;
        for (const id in conflictDue)
            if (next < 0 || conflictDue[id] < next)
                next = conflictDue[id];
        if (next < 0) {
            conflictTimer.stop();
            return;
        }
        conflictTimer.interval = Math.max(1, next - Date.now());
        conflictTimer.restart();
    }

    function findConflicts(): void {
        const now = Date.now();
        for (const id in conflictDue) {
            if (conflictDue[id] > now)
                continue;
            delete conflictDue[id];
            const f = cfgFolders[id];
            if (!f || f.path === "")
                continue;
            conflictAt[id] = now;
            finder.search(id, f.path);
            return;
        }
        armConflicts();
    }

    // ── Actions ──────────────────────────────────────────────────────────────
    // Après une écriture, rien n'est relu : ConfigSaved (ou DevicePaused…) apporte le
    // nouvel état. Refus : toast, et onDone(false, message) pour la page qui attend.
    // Paramètres facultatifs typés var : absents, ils valent undefined.

    function act(method: string, path: string, body: var, onDone: var): void {
        const done = typeof onDone === "function" ? onDone : () => {};
        if (!ready) {
            Feedback.toast("Syncthing n'est pas démarré", "triangle-alert");
            done(false, "");
            return;
        }
        request(method, path, body, (code, text) => {
            if (code >= 200 && code < 300) {
                done(true, text);
                return;
            }
            const msg = code === 0 ? "Syncthing ne répond pas" : root.translate(root.messageOf(text));
            Feedback.toast(msg, "triangle-alert");
            done(false, msg);
        });
    }

    function folderPath(id: string): string {
        return `/rest/config/folders/${encodeURIComponent(id)}`;
    }

    function devicePath(id: string): string {
        return `/rest/config/devices/${encodeURIComponent(id)}`;
    }

    function versioningFor(type: string): var {
        const params = type === "staggered" ? { maxAge: "31536000" } : type === "trashcan" ? { cleanoutDays: "0" } : {};
        return { type: type, params: params, cleanupIntervalS: 3600, fsPath: "", fsType: "basic" };
    }

    // Partages d'un dossier : cette machine toujours comprise, réglages existants gardés
    function sharesFor(folderId: string, deviceIds: var): var {
        const old = cfgFolders[folderId]?.shares ?? [];
        const ids = [myID].concat(deviceIds.filter(d => d !== root.myID));
        return ids.map(d => old.find(s => s.deviceID === d) ?? { deviceID: d });
    }

    // Pause et reprise de tous les appareils (Syncthing met aussi en pause celui-ci). Une
    // reprise demandée pendant une pause automatique l'emporte : rien ne sera repris ni
    // remis en pause avant la fin de la partie (ou le retour sur secteur).
    function pauseAll(onDone: var): void {
        act("POST", "/rest/system/pause", null, onDone);
    }

    function resumeAll(onDone: var): void {
        Config.state.syncthingAutoPaused = false;
        act("POST", "/rest/system/resume", null, onDone);
    }

    // Raccourci clavier (IPC) : pause ou reprise de tout, annoncée par un toast
    function toggle(): void {
        if (!ready) {
            Feedback.toast("Syncthing n'est pas démarré", "triangle-alert");
            return;
        }
        if (devices.length === 0) {
            Feedback.toast("Aucun appareil avec qui synchroniser", "folder-sync");
            return;
        }
        if (allPaused)
            resumeAll(ok => {
                if (ok)
                    Feedback.toast("Synchro de fichiers reprise", "play");
            });
        else
            pauseAll(ok => {
                if (ok)
                    Feedback.toast("Synchro de fichiers en pause", "pause");
            });
    }

    function setFolderPaused(id: string, paused: bool): void {
        act("PATCH", folderPath(id), { paused: paused });
    }

    function rescan(id: string): void {
        act("POST", `/rest/db/scan?folder=${encodeURIComponent(id)}`, null);
    }

    // Identifiant collé : cb(identifiant normalisé, "") ou cb("", message d'erreur)
    function checkDeviceId(id: string, cb: var): void {
        if (!ready) {
            cb("", "Syncthing n'est pas démarré");
            return;
        }
        request("GET", `/rest/svc/deviceid?id=${encodeURIComponent((id ?? "").trim())}`, null, (code, text) => {
            const d = root.parse(text);
            if (code === 200 && d && typeof d.id === "string")
                cb(d.id, d.id === root.myID ? "C'est l'identifiant de cette machine" : "");
            else
                cb("", root.translate(d?.error ?? ""));
        });
    }

    function addDevice(id: string, name: string, onDone: var): void {
        act("POST", "/rest/config/devices", { deviceID: id, name: name, addresses: ["dynamic"] }, onDone);
    }

    function acceptDevice(id: string, name: var): void {
        addDevice(id, name || pendingDev[id]?.name || "", null);
    }

    // Ignoré pour de bon (remoteIgnoredDevices) : sans point d'accès dédié, la config
    // entière est relue puis renvoyée, sans être gardée
    function ignoreDevice(id: string): void {
        const p = pendingDev[id] ?? { name: "", address: "" };
        act("GET", "/rest/config", null, (ok, text) => {
            const c = ok ? root.parse(text) : null;
            if (!c)
                return;
            c.remoteIgnoredDevices = (c.remoteIgnoredDevices ?? []).filter(r => r.deviceID !== id).concat([{ deviceID: id, name: p.name, address: p.address, time: new Date().toISOString() }]);
            root.act("PUT", "/rest/config", c, null);
        });
    }

    // Invitation de dossier acceptée : versions échelonnées par défaut. Dossier déjà là
    // (même identifiant) : seulement partagé avec l'appareil, car un POST remplacerait sa
    // config, chemin compris.
    function acceptFolder(folderId: string, deviceId: string, path: string, label: var): void {
        if (cfgFolders[folderId]) {
            setFolderDevices(folderId, cfgFolders[folderId].devices.concat([deviceId]));
            return;
        }
        const p = pendingFol[`${folderId}|${deviceId}`];
        act("POST", "/rest/config/folders", {
            id: folderId,
            label: label || p?.label || folderId,
            path: path,
            devices: [{ deviceID: myID }, { deviceID: deviceId }],
            versioning: versioningFor("staggered")
        }, null);
    }

    function ignoreFolder(folderId: string, deviceId: string): void {
        const d = cfgDevices[deviceId];
        if (!d)
            return;
        const p = pendingFol[`${folderId}|${deviceId}`];
        const list = d.ignoredFolders.filter(f => f.id !== folderId).concat([{ id: folderId, label: p?.label ?? "", time: new Date().toISOString() }]);
        act("PATCH", devicePath(deviceId), { ignoredFolders: list }, null);
    }

    // Nouveau dossier : identifiant tiré par Syncthing, versions échelonnées par défaut
    function addFolder(path: string, label: string, deviceIds: var, onDone: var): void {
        act("GET", "/rest/svc/random/string?length=10", null, (ok, text) => {
            const r = ok ? root.parse(text) : null;
            if (!r || typeof r.random !== "string") {
                if (typeof onDone === "function")
                    onDone(false, "");
                return;
            }
            root.act("POST", "/rest/config/folders", {
                id: r.random.toLowerCase(),
                label: label,
                path: path,
                devices: root.sharesFor("", deviceIds),
                versioning: root.versioningFor("staggered")
            }, onDone);
        });
    }

    // Ne plus synchroniser : la config du dossier seulement, jamais ses fichiers
    function removeFolder(id: string): void {
        act("DELETE", folderPath(id), null);
    }

    function setFolderDevices(id: string, deviceIds: var): void {
        act("PATCH", folderPath(id), { devices: sharesFor(id, deviceIds) });
    }

    function setFolderLabel(id: string, label: string): void {
        act("PATCH", folderPath(id), { label: label });
    }

    // type : "" (aucune), "trashcan" (corbeille), "staggered" (échelonnées)
    function setVersioning(id: string, type: string): void {
        act("PATCH", folderPath(id), { versioning: versioningFor(type) });
    }

    // Lignes du .stignore : cb(lignes) ; cb(null) si illisible
    function getIgnores(id: string, cb: var): void {
        act("GET", `/rest/db/ignores?folder=${encodeURIComponent(id)}`, null, (ok, text) => {
            const d = ok ? root.parse(text) : null;
            cb(d ? d.ignore ?? [] : null);
        });
    }

    function setIgnores(id: string, lines: var, onDone: var): void {
        act("POST", `/rest/db/ignores?folder=${encodeURIComponent(id)}`, { ignore: lines }, onDone);
    }

    function setDeviceName(id: string, name: string): void {
        act("PATCH", devicePath(id), { name: name });
    }

    function setDevicePaused(id: string, paused: bool): void {
        act("PATCH", devicePath(id), { paused: paused });
    }

    function removeDevice(id: string): void {
        act("DELETE", devicePath(id), null);
    }

    // Réglages réseau : relaysEnabled, localAnnounceEnabled, maxSendKbps, maxRecvKbps…
    function setOption(key: string, value: var): void {
        const o = {};
        o[key] = value;
        setOptions(o);
    }

    // Plusieurs d'un coup (une seule écriture, un seul ConfigSaved)
    function setOptions(values: var): void {
        act("PATCH", "/rest/config/options", values);
    }

    function openWebUi(): void {
        Quickshell.execDetached(["xdg-open", webUrl]);
    }

    // Dans le gestionnaire de fichiers choisi dans Paramètres → Applis
    function openFolder(path: string): void {
        const role = Prefs.roles.find(r => r.id === "files");
        Quickshell.execDetached(["sh", "-c", `${Prefs.commandOf(Prefs.appId(role), role.command)} "$1"`, "sh", path]);
    }

    function copyId(): void {
        Quickshell.execDetached(["wl-copy", "--", myID]);
        Feedback.toast("Identifiant copié", "copy");
    }

    // Unité systemd de l'utilisateur. Démarrage à l'ouverture de session coupé : Syncthing
    // continue de tourner jusqu'à la fin de la session.
    function start(): void {
        unit.run(["start"], "Syncthing n'a pas démarré");
    }

    function stop(): void {
        unit.run(["stop"], "Syncthing ne s'est pas arrêté");
    }

    function setAutostart(on: bool): void {
        autostart = on;
        unit.run(on ? ["enable", "--now"] : ["disable"], "Réglage de démarrage non appliqué");
    }

    // ── Conflits : garder une version ────────────────────────────────────────
    // « notes.sync-conflict-20261208-133523-QIZEINJ.md » : version de l'appareil QIZEINJ,
    // gardée à côté de « notes.md » le 8 décembre à 13:35:23.

    readonly property var conflictPattern: /\.sync-conflict-(\d{8})-(\d{6})-([A-Z0-9]{7})(?=[^\/]*$)/

    function originalOf(path: string): string {
        return path.replace(conflictPattern, "");
    }

    // « Version de Portable, 8 déc. à 13:35 »
    function conflictInfo(path: string): string {
        const m = conflictPattern.exec(path);
        if (!m)
            return "";
        const by = Object.keys(cfgDevices).find(id => id.startsWith(m[3]));
        const when = new Date(+m[1].slice(0, 4), +m[1].slice(4, 6) - 1, +m[1].slice(6, 8), +m[2].slice(0, 2), +m[2].slice(2, 4));
        return `Version de ${by ? deviceName(by) : m[3]}, ${Qt.formatDateTime(when, "d MMM 'à' HH:mm")}`;
    }

    // Conflit connu de ce dossier (chemin donné par la recherche, jamais un autre fichier)
    function conflictOk(folderId: string, path: string): bool {
        return (conflictFiles[folderId] ?? []).indexOf(path) !== -1 && conflictPattern.test(path);
    }

    // Conflit réglé : retiré de la liste tout de suite, puis dossier rescanné (la recherche
    // suivante n'attend pas sa minute)
    function settled(folderId: string, path: string): void {
        conflictFiles[folderId] = (conflictFiles[folderId] ?? []).filter(p => p !== path);
        if (conflictKnown[folderId])
            conflictKnown[folderId] = conflictKnown[folderId].filter(p => p !== path);
        changed();
        const f = cfgFolders[folderId];
        const dir = f ? path.slice(f.path.length + 1, path.lastIndexOf("/") + 1).replace(/\/$/, "") : "";
        act("POST", `/rest/db/scan?folder=${encodeURIComponent(folderId)}${dir !== "" ? `&sub=${encodeURIComponent(dir)}` : ""}`, null);
    }

    // « Garder ce fichier » : le conflit remplace l'original. L'original part dans les
    // anciennes versions, nommé comme Syncthing le fait (notes~20261208-140000.md), si le
    // dossier en garde ; sinon il est supprimé (la page demande confirmation).
    function keepConflict(folderId: string, path: string, onDone: var): void {
        const f = cfgFolders[folderId];
        if (!f || !conflictOk(folderId, path))
            return;
        const original = originalOf(path);
        let dest = "";
        if (f.versionsDir !== "") {
            const rel = original.slice(f.path.length + 1);
            const name = rel.slice(rel.lastIndexOf("/") + 1);
            const dot = name.lastIndexOf(".");
            const ext = dot >= 0 ? name.slice(dot) : "";
            dest = `${f.versionsDir}/${rel.slice(0, rel.length - name.length)}${name.slice(0, name.length - ext.length)}~${Qt.formatDateTime(new Date(), "yyyyMMdd-HHmmss")}${ext}`;
        }
        const script = ['[ -f "$1" ] || exit 3', '[ -d "$2" ] && exit 5', 'if [ -e "$2" ]; then', '  if [ -n "$3" ]; then mkdir -p -- "${3%/*}" && mv -f -- "$2" "$3" || exit 4', '  else rm -f -- "$2" || exit 4; fi', 'fi', 'mv -f -- "$1" "$2"'].join("\n");
        runJob(["sh", "-c", script, "sh", path, original, dest], code => {
            if (code === 0)
                root.settled(folderId, path);
            else
                Feedback.toast(code === 3 ? "Ce conflit n'existe plus" : code === 4 ? "L'original n'a pas pu être mis de côté" : "Le fichier n'a pas pu être remplacé", "triangle-alert");
            if (typeof onDone === "function")
                onDone(code === 0);
        });
    }

    // « Supprimer ce conflit » : l'original reste tel quel
    function deleteConflict(folderId: string, path: string): void {
        if (!conflictOk(folderId, path))
            return;
        runJob(["rm", "-f", "--", path], code => {
            if (code === 0)
                root.settled(folderId, path);
            else
                Feedback.toast("Le conflit n'a pas pu être supprimé", "triangle-alert");
        });
    }

    // ── Automatismes ─────────────────────────────────────────────────────────
    // Pause pendant une partie (mode jeu) et sur batterie, reprise après. frost ne reprend
    // que ce qu'il a mis en pause : une pause faite à la main avant est gardée. Retenu dans
    // state.json, pour reprendre aussi après un redémarrage du shell pendant la partie.

    readonly property bool gamePause: Config.state.syncthingPauseGame && GameMode.session
    readonly property bool batteryPause: Config.hasBattery && UPower.onBattery && (Config.state.syncthingPauseBattery === "always" || Config.state.syncthingPauseBattery === "low" && Battery.percent < 20)
    readonly property bool pauseWanted: gamePause || batteryPause
    readonly property bool autoPaused: Config.state.syncthingAutoPaused

    onPauseWantedChanged: automate()
    onReadyChanged: automate()

    function automate(): void {
        if (!ready)
            return;
        if (pauseWanted && !autoPaused && !allPaused && devices.length > 0) {
            Config.state.syncthingAutoPaused = true;
            act("POST", "/rest/system/pause", null);
        } else if (!pauseWanted && autoPaused) {
            Config.state.syncthingAutoPaused = false;
            act("POST", "/rest/system/resume", null);
        }
    }

    // ── Notifications ────────────────────────────────────────────────────────
    // Invitations, erreurs et nouveaux conflits ; chaque sorte se coupe dans les Paramètres.
    // Ce qui existe déjà au premier passage après le lancement du shell n'est pas annoncé
    // (l'icône de la barre le montre). Une erreur n'est annoncée qu'une fois par dossier,
    // jusqu'à ce qu'elle disparaisse. Clic ou « Ouvrir » : Paramètres → Fichiers synchronisés.

    property bool watched: false
    // Sujets déjà annoncés : « dev|<id> », « fol|<dossier>|<appareil> », « err|<dossier> »
    property var announced: ({})
    // Conflits déjà vus, par dossier (absent : pas encore cherché depuis le lancement)
    property var conflictKnown: ({})

    function watch(): void {
        if (!loaded)
            return;
        const quiet = !watched;
        watched = true;
        const now = {};
        const tell = (key, enabled, title, body) => {
            now[key] = true;
            if (!quiet && enabled && !root.announced[key])
                root.notify(title, body);
        };
        for (const p of pendingDevices)
            tell(`dev|${p.id}`, Config.state.syncthingNotifyInvites, `${p.name || "Un appareil"} veut se connecter`, `Identifiant ${p.id.slice(0, 7)}… : à accepter ou ignorer dans les Paramètres.`);
        for (const p of pendingFolders)
            tell(`fol|${p.id}|${p.device}`, Config.state.syncthingNotifyInvites, `${p.deviceName} partage « ${p.label || p.id} »`, "À accepter ou ignorer dans les Paramètres.");
        for (const f of folders) {
            if (f.error !== "")
                tell(`err|${f.id}`, Config.state.syncthingNotifyErrors, `Erreur dans « ${f.label} »`, f.error);
            else if (f.errors.length > 0)
                tell(`err|${f.id}`, Config.state.syncthingNotifyErrors, `Erreur dans « ${f.label} »`, `${plural(f.errors.length, "fichier")} non synchronisé${f.errors.length > 1 ? "s" : ""}.`);
        }
        announced = now;
    }

    // Résultat d'une recherche de conflits : annoncé s'il y a des fichiers nouveaux
    function announceConflicts(folderId: string, found: var): void {
        const before = conflictKnown[folderId];
        conflictKnown[folderId] = found;
        if (before === undefined || !Config.state.syncthingNotifyConflicts)
            return;
        if (found.some(p => before.indexOf(p) === -1))
            notify(`${plural(found.length, "conflit")} dans « ${cfgFolders[folderId].label} »`, "Deux versions d'un même fichier : choisis laquelle garder dans les Paramètres.");
    }

    function notify(title: string, body: string): void {
        runJob(["notify-send", "-a", "frost", "-i", "folder-sync", "-A", "default=Ouvrir", "-A", "open=Ouvrir", title, body], (code, out) => {
            if (out.trim() !== "")
                Panels.showSettings("syncthing");
        });
    }

    // ── Processus et minuteries ──────────────────────────────────────────────

    // Commande ponctuelle : cb(code de sortie, sortie) une fois finie, puis détruite
    function runJob(cmd: var, cb: var): void {
        const job = jobComponent.createObject(root, {
            command: cmd,
            cb: cb
        });
        job.running = true;
    }

    Component {
        id: jobComponent

        Process {
            id: job

            property var cb: null
            property string out: ""
            property bool outDone: false
            property int code: -1

            function finish(): void {
                if (!outDone || code < 0)
                    return;
                if (typeof cb === "function")
                    cb(code, out);
                destroy();
            }

            stdout: StdioCollector {
                onStreamFinished: {
                    job.out = text;
                    job.outDone = true;
                    job.finish();
                }
            }
            onExited: exitCode => {
                job.code = exitCode;
                job.finish();
            }
        }
    }

    Process {
        id: prober

        command: ["sh", "-c", ['command -v syncthing >/dev/null 2>&1 || { echo absent; exit 0; }', 'echo "active $(systemctl --user is-active syncthing.service 2>/dev/null)"', 'echo "enabled $(systemctl --user is-enabled syncthing.service 2>/dev/null)"', 'p=$1; [ -r "$p" ] || p=$(syncthing paths 2>/dev/null | sed -n "/^Configuration file:/{n;s/^[[:space:]]*//p;q}")', 'for f in "${XDG_CONFIG_HOME:-$HOME/.config}/syncthing/config.xml" "${XDG_STATE_HOME:-$HOME/.local/state}/syncthing/config.xml"; do [ -n "$p" ] || { [ -r "$f" ] && p=$f; }; done', 'echo "config $p"'].join("\n"), "sh", root.configPath]
        stdout: StdioCollector {
            onStreamFinished: root.probed(text)
        }
        onExited: {
            if (root.probeAgain) {
                root.probeAgain = false;
                root.probe();
            }
        }
    }

    FileView {
        id: configFile

        printErrors: false
        onLoaded: root.readConfig(text())
        onLoadFailed: root.fail("nokey")
    }

    Timer {
        id: retryTimer

        onTriggered: root.probe()
    }

    // Longue attente sans réponse au-delà de son délai (60 s) : connexion perdue
    Timer {
        id: pollWatchdog

        interval: 90000
        onTriggered: {
            if (root.loaded)
                root.lost();
        }
    }

    Timer {
        id: linksLater

        interval: 500
        onTriggered: {
            if (root.loaded)
                root.get("/rest/system/connections", d => root.applyConnections(d));
        }
    }

    Timer {
        id: conflictTimer

        onTriggered: root.findConflicts()
    }

    // 200 conflits au plus par dossier ; les anciennes versions (.stversions) ne comptent pas
    Process {
        id: finder

        property string folder: ""
        property var found: []
        property bool outDone: false
        property bool ended: false

        function search(id: string, path: string): void {
            folder = id;
            found = [];
            outDone = false;
            ended = false;
            command = ["sh", "-c", 'find "$1" -name .stversions -prune -o -name "*.sync-conflict-*" -print 2>/dev/null | head -n 200', "sh", path];
            running = true;
        }

        function finish(): void {
            if (!outDone || !ended)
                return;
            if (root.cfgFolders[folder]) {
                root.announceConflicts(folder, found);
                root.conflictFiles[folder] = found;
            }
            root.changed();
            root.armConflicts();
        }

        stdout: StdioCollector {
            onStreamFinished: {
                finder.found = text.split("\n").filter(l => l !== "");
                finder.outDone = true;
                finder.finish();
            }
        }
        onExited: {
            finder.ended = true;
            finder.finish();
        }
    }

    // systemctl --user : une commande à la fois, puis vérification
    Process {
        id: unit

        property string failure: ""

        function run(args: var, message: string): void {
            if (running)
                return;
            failure = message;
            command = ["systemctl", "--user"].concat(args).concat(["syncthing.service"]);
            running = true;
        }

        onExited: exitCode => {
            if (exitCode !== 0)
                Feedback.toast(unit.failure, "triangle-alert");
            root.retries = 0;
            root.probe();
        }
    }

    // L'unité démarre ou s'arrête (terminal, autre programme) : vérifié tout de suite.
    // Seuls les messages de systemd sur l'unité (USER_UNIT), pas le journal de Syncthing.
    // setpriv : arrêté avec le shell, même tué net
    Process {
        running: root.hasCommand
        command: ["setpriv", "--pdeathsig", "KILL", "--", "journalctl", "--user", "-f", "-n", "0", "-o", "cat", "USER_UNIT=syncthing.service"]
        stdout: SplitParser {
            onRead: unitChanged.restart()
        }
    }

    Timer {
        id: unitChanged

        interval: 1000
        onTriggered: {
            root.retries = 0;
            root.probe();
        }
    }

    // Après le démarrage du shell, pour ne pas le ralentir
    Timer {
        running: true
        interval: 3000
        onTriggered: root.probe()
    }
}

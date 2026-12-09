pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Paroles du morceau en cours (lrclib.net, sans compte ni clé), pour le focus média de
// l'îlot. Cherchées seulement pour de la musique (artiste et titre, 1 à 15 min, pas un
// épisode de podcast Spotify), demandées quand l'îlot est ouvert, gardées en mémoire et
// sur disque (~/.cache/frost/lyrics/, échecs compris).
Singleton {
    id: root

    // Mis à vrai par l'îlot ouvert
    property bool wanted: false
    readonly property bool eligible: Media.artist !== "" && Media.title !== "" && Media.length >= 60 && Media.length <= 900 && !Media.trackId.includes("/episode/")
    readonly property string pendingKey: eligible ? `${Media.artist}|${Media.title}|${Math.round(Media.length)}` : ""
    // Clé du morceau, après le debounce : les métadonnées MPRIS arrivent en plusieurs morceaux
    property string key: ""
    // "idle" | "loading" | "synced" | "plain" | "none" | "error"
    property string status: "idle"
    // [{ time (s), text }] triées
    property var lines: []
    property string plain: ""
    readonly property bool hasLyrics: status === "synced" || status === "plain"

    readonly property string dir: `${Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache"}/frost/lyrics`
    // Qt interdit l'en-tête User-Agent dans XMLHttpRequest : lrclib lit Lrclib-Client à la place
    readonly property string client: "frost-rice (github.com/castorle/frost)"
    property var memory: ({})
    property string loadedKey: ""

    // Ligne en cours pour une position (s) : la dernière déjà commencée
    function indexAt(position: real): int {
        let i = -1;
        for (let k = 0; k < lines.length && lines[k].time <= position + 0.25; k++)
            i = k;
        return i;
    }

    function parse(lrc: string): var {
        const out = [];
        // Une ligne peut porter plusieurs horodatages [mm:ss.xx] (refrains)
        const stamp = /\[(\d+):(\d+(?:\.\d+)?)\]/g;
        for (const raw of lrc.split("\n")) {
            const text = raw.replace(/\[[^\]]*\]/g, "").trim();
            stamp.lastIndex = 0;
            let m;
            while ((m = stamp.exec(raw)) !== null)
                out.push({ time: parseInt(m[1]) * 60 + parseFloat(m[2]), text });
        }
        return out.sort((a, b) => a.time - b.time);
    }

    // Nom de fichier : début lisible (ASCII) + empreinte de la clé. Toujours sous la limite
    // de 255 octets, même pour un titre japonais ou coréen (3 octets par caractère), et
    // deux morceaux aux noms proches ne se confondent pas.
    function fileFor(k: string): string {
        const clean = s => s.normalize("NFD").toLowerCase().replace(/[^a-z0-9]+/g, "_").replace(/^_|_$/g, "").slice(0, 40);
        const parts = k.split("|");
        return `${dir}/${clean(parts[0])}-${clean(parts[1])}-${Qt.md5(k).slice(0, 12)}.json`;
    }

    // Entrée de cache : { status: "synced" | "plain" | "none", synced, plain }
    // Mémoire : 50 morceaux au plus (les plus récents), le disque garde le reste
    function show(k: string, entry: var): void {
        const m = Object.assign({}, memory);
        delete m[k];
        m[k] = entry;
        const keys = Object.keys(m);
        for (const old of keys.slice(0, Math.max(0, keys.length - 50)))
            delete m[old];
        memory = m;
        if (k !== key)
            return;
        lines = entry.status === "synced" ? parse(entry.synced) : [];
        plain = entry.status === "plain" ? entry.plain : "";
        status = entry.status === "synced" && lines.length === 0 ? "none" : entry.status;
    }

    function save(k: string, entry: var): void {
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$(dirname "$1")" && printf "%s" "$2" > "$1"', "sh", fileFor(k), JSON.stringify(entry)]);
    }

    function load(): void {
        const k = key;
        if (k === "") {
            status = "none";
            lines = [];
            plain = "";
            return;
        }
        if (k === loadedKey && status !== "error")
            return;
        loadedKey = k;
        if (memory[k]) {
            show(k, memory[k]);
            return;
        }
        status = "loading";
        lines = [];
        plain = "";
        disk.forKey = k;
        if (disk.path === fileFor(k))
            disk.reload();
        else
            disk.path = fileFor(k);
    }

    function request(url: string, onDone: var): void {
        const xhr = new XMLHttpRequest();
        xhr.open("GET", url);
        xhr.setRequestHeader("Lrclib-Client", client);
        xhr.onreadystatechange = () => {
            if (xhr.readyState === XMLHttpRequest.DONE)
                onDone(xhr.status, xhr.responseText);
        };
        xhr.send();
    }

    function entryFrom(r: var): var {
        if (!r || r.instrumental)
            return { status: "none" };
        if (r.syncedLyrics)
            return { status: "synced", synced: r.syncedLyrics };
        if (r.plainLyrics)
            return { status: "plain", plain: r.plainLyrics };
        return { status: "none" };
    }

    function fetchOnline(k: string): void {
        const parts = k.split("|");
        const length = parseInt(parts[2]);
        const q = `artist_name=${encodeURIComponent(parts[0])}&track_name=${encodeURIComponent(parts[1])}`;
        const album = Media.album !== "" ? `&album_name=${encodeURIComponent(Media.album)}` : "";
        const done = entry => {
            save(k, entry);
            show(k, entry);
        };
        // Réseau absent ou serveur en panne : pas mis en cache, nouvel essai plus tard
        const failed = () => {
            if (k === key)
                status = "error";
        };
        // Recherche exacte (album et durée), puis recherche approchée
        request(`https://lrclib.net/api/get?${q}${album}&duration=${length}`, (code, body) => {
            if (code === 200) {
                try {
                    const r = JSON.parse(body);
                    const e = entryFrom(r);
                    if (e.status !== "none" || r.instrumental) {
                        done(e);
                        return;
                    }
                } catch (err) {}
            } else if (code === 0 || code >= 500) {
                failed();
                return;
            }
            request(`https://lrclib.net/api/search?${q}`, (code2, body2) => {
                if (code2 !== 200) {
                    failed();
                    return;
                }
                try {
                    // Durée proche (±5 s), paroles synchronisées en priorité
                    const results = JSON.parse(body2).filter(r => Math.abs((r.duration ?? 0) - length) <= 5 && !r.instrumental);
                    done(entryFrom(results.find(r => r.syncedLyrics) ?? results.find(r => r.plainLyrics)));
                } catch (err) {
                    done({ status: "none" });
                }
            });
        });
    }

    // Cache disque : fichiers de plus de 180 jours retirés, une fois par session (un morceau
    // réécouté plus tard est simplement redemandé à lrclib)
    Component.onCompleted: Quickshell.execDetached(["sh", "-c", '[ -d "$1" ] && find "$1" -maxdepth 1 -type f -name "*.json" -mtime +180 -delete', "sh", dir])

    FileView {
        id: disk

        property string forKey: ""

        printErrors: false
        onLoaded: {
            const k = forKey;
            try {
                root.show(k, JSON.parse(text()));
            } catch (err) {
                root.fetchOnline(k);
            }
        }
        onLoadFailed: root.fetchOnline(forKey)
    }

    Timer {
        id: debounce

        interval: 300
        onTriggered: root.key = root.pendingKey
    }

    // lrclib surchargé ou hors ligne : nouvel essai tant que l'îlot est ouvert
    Timer {
        running: root.wanted && root.status === "error"
        interval: 60000
        onTriggered: root.load()
    }

    onPendingKeyChanged: debounce.restart()
    onKeyChanged: {
        status = "idle";
        lines = [];
        plain = "";
        if (wanted)
            load();
    }
    onWantedChanged: {
        if (wanted)
            load();
    }
}

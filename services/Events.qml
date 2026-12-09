pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Événements de l'îlot (dashboard, focus heure et son calendrier), lus dans
// ~/.config/frost/events.json et relus à chaque modification :
//   [{ "title": "TD stats", "start": "2026-11-13T16:00", "end": "2026-11-13T18:00" }, …]
// « end » est facultatif (1 h par défaut). Fichier absent : aucun événement.
//
// Emplois du temps iCal (Paramètres → Emplois du temps) : liste dans
// ~/.config/frost/calendars.json ([{ name, url, enabled }], hors du dépôt).
// tools/sync-calendar.py les télécharge tous dans events.json, chaque événement
// portant l'identifiant de son agenda (« calendar », calId : jamais l'URL, qui contient
// souvent un jeton) ; ceux d'un agenda désactivé ou retiré sont masqués ici tout de
// suite, sans attendre la synchro. Synchro toutes les heures
// (frost-calendar.timer, installé au premier ajout) et à chaque changement.
Singleton {
    id: root

    readonly property string dir: `${Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"}/frost`
    readonly property string path: `${dir}/events.json`
    readonly property string stateDir: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/frost`

    // [{ name, url, enabled }] dans l'ordre d'ajout
    property var calendars: []
    // Dernière synchro : { synced: "…", calendars: { <calId>: { ok, count, error } } }
    property var status: ({})
    readonly property bool syncing: syncer.running
    property bool pending: false

    // Tous les événements du fichier, puis ceux à afficher. [{ title, start: Date, end: Date, location, calendar }]
    property var allEvents: []
    readonly property var events: {
        // URL : ancien format d'events.json, avant la synchro suivante.
        // Pas de flatMap : le moteur JavaScript de Qt ne le connaît pas (tools/check-qml.py)
        const shown = new Set();
        for (const c of calendars) {
            if (c.enabled) {
                shown.add(calId(c.url));
                shown.add(c.url);
            }
        }
        return allEvents.filter(e => e.calendar === "" || shown.has(e.calendar));
    }

    // Les n prochains événements pas encore terminés à `now`
    function upcoming(now: date, n: int): var {
        const t = now.getTime();
        return events.filter(e => e.end.getTime() > t).slice(0, n);
    }

    // Événements qui touchent le jour `day` (de minuit à minuit)
    function ofDay(day: date): var {
        const from = new Date(day.getFullYear(), day.getMonth(), day.getDate()).getTime();
        const to = new Date(day.getFullYear(), day.getMonth(), day.getDate() + 1).getTime();
        return events.filter(e => e.start.getTime() < to && (e.end.getTime() > from || e.start.getTime() >= from));
    }

    // Jours qui ont au moins un événement entre `from` et `to` : { dayKey: true }.
    // La fin est exclue : un événement qui finit à minuit ne marque pas le lendemain.
    function busyDays(from: date, to: date): var {
        const busy = {};
        const a = from.getTime();
        const b = to.getTime();
        for (const e of events) {
            const s = e.start.getTime();
            const last = Math.max(s, e.end.getTime() - 1);
            if (s >= b || last < a)
                continue;
            const first = new Date(Math.max(s, a));
            let d = new Date(first.getFullYear(), first.getMonth(), first.getDate());
            while (d.getTime() <= last && d.getTime() < b) {
                busy[dayKey(d)] = true;
                d = new Date(d.getFullYear(), d.getMonth(), d.getDate() + 1);
            }
        }
        return busy;
    }

    // Clé d'un jour en heure locale : « 2026-11-27 »
    function dayKey(d: date): string {
        return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
    }

    // « à 16h » aujourd'hui, « demain à 9h30 », sinon « lun. à 9h30 »
    function when(e: var, now: date): string {
        const s = e.start;
        const h = s.getMinutes() === 0 ? `${s.getHours()}h` : `${s.getHours()}h${String(s.getMinutes()).padStart(2, "0")}`;
        const day = new Date(now.getFullYear(), now.getMonth(), now.getDate());
        const diff = Math.round((new Date(s.getFullYear(), s.getMonth(), s.getDate()) - day) / 86400000);
        if (diff <= 0)
            return s.getTime() <= now.getTime() ? "en cours" : `à ${h}`;
        if (diff === 1)
            return `demain à ${h}`;
        return `${Qt.locale("fr_FR").toString(s, "ddd")} à ${h}`;
    }

    // Étiquette courte : « 16:00 » aujourd'hui, « Lun 9:30 » ensuite
    function shortWhen(e: var, now: date): string {
        const s = e.start;
        const time = TimeFormat.time(s, false);
        if (s.toDateString() === now.toDateString())
            return time;
        const d = Qt.locale("fr_FR").toString(s, "ddd").replace(".", "");
        return `${d.charAt(0).toUpperCase()}${d.slice(1)} ${time}`;
    }

    // ── Emplois du temps ────────────────────────────────────────────────────

    // Identifiant d'un agenda dans events.json : même calcul que calendar_id() de
    // tools/sync-calendar.py (12 premiers caractères du MD5 de l'URL)
    function calId(url: string): string {
        return Qt.md5(url).slice(0, 12);
    }

    // État de la dernière synchro d'un agenda ({ ok, count, error }), ou null
    function statusOf(url: string): var {
        return status.calendars?.[calId(url)] ?? status.calendars?.[url] ?? null;
    }

    // webcal:// → https://, espaces retirés ; "" si ce n'est pas un lien
    function normalizeUrl(url: string): string {
        const u = url.trim().replace(/^webcals?:\/\//i, "https://");
        return /^https?:\/\/\S+$/i.test(u) ? u : "";
    }

    function has(url: string): bool {
        return calendars.some(c => c.url === normalizeUrl(url));
    }

    // Événements à venir d'un agenda (affiché ou non)
    function upcomingCount(url: string): int {
        const t = Date.now();
        const id = calId(url);
        return allEvents.filter(e => (e.calendar === id || e.calendar === url) && e.end.getTime() > t).length;
    }

    function add(name: string, url: string): bool {
        const u = normalizeUrl(url);
        if (u === "" || has(u))
            return false;
        const n = name.trim() || (calendars.length === 0 ? "Emploi du temps" : `Emploi du temps ${calendars.length + 1}`);
        save(calendars.concat([{ name: n, url: u, enabled: true }]));
        sync();
        return true;
    }

    function remove(url: string): void {
        save(calendars.filter(c => c.url !== url));
        sync();
    }

    // Afficher ou masquer : immédiat, les événements sont déjà téléchargés
    function setEnabled(url: string, on: bool): void {
        save(calendars.map(c => c.url === url ? Object.assign({}, c, { enabled: on }) : c));
    }

    function rename(url: string, name: string): void {
        if (name.trim() !== "")
            save(calendars.map(c => c.url === url ? Object.assign({}, c, { name: name.trim() }) : c));
    }

    function save(list: var): void {
        calendars = list;
        sourcesFile.setText(JSON.stringify(list, null, 1) + "\n");
    }

    function sync(): void {
        if (syncer.running)
            pending = true;
        else
            syncer.running = true;
    }

    FileView {
        id: eventsFile

        // Échecs de lecture d'affilée : le fichier lu en pleine écriture (synchro en
        // cours) est relu un peu plus tard, en gardant les événements déjà affichés
        property int retries: 0

        path: root.path
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.allEvents = []
        onLoaded: {
            try {
                const raw = JSON.parse(text());
                root.allEvents = (Array.isArray(raw) ? raw : []).map(e => {
                    const start = new Date(e.start);
                    const end = e.end ? new Date(e.end) : new Date(start.getTime() + 3600000);
                    return { title: String(e.title ?? ""), start, end, location: String(e.location ?? ""), calendar: String(e.calendar ?? "") };
                }).filter(e => e.title !== "" && !isNaN(e.start.getTime())).sort((a, b) => a.start - b.start);
                retries = 0;
            } catch (err) {
                if (retries < 3) {
                    retries++;
                    rereadEvents.restart();
                    return;
                }
                retries = 0;
                console.warn("frost: events.json illisible :", err);
                root.allEvents = [];
            }
        }
    }

    Timer {
        id: rereadEvents

        interval: 400
        onTriggered: eventsFile.reload()
    }

    FileView {
        id: sourcesFile

        path: `${root.dir}/calendars.json`
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.calendars = []
        onLoaded: {
            try {
                const raw = JSON.parse(text());
                root.calendars = (Array.isArray(raw) ? raw : []).filter(c => c && typeof c.url === "string" && c.url !== "").map(c => ({
                            name: String(c.name || "Emploi du temps"),
                            url: c.url,
                            enabled: c.enabled !== false
                        }));
            } catch (err) {
                console.warn("frost: calendars.json illisible :", err);
            }
        }
    }

    FileView {
        path: `${root.stateDir}/calendar-sync.json`
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                root.status = JSON.parse(text());
            } catch (err) {
                root.status = {};
            }
        }
    }

    // Installe le timer horaire s'il manque, puis synchronise
    Process {
        id: syncer

        command: ["sh", "-c", '[ -f "$1" ] || sh "$2" >/dev/null 2>&1; exec python3 -I "$3"', "sh", `${Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"}/systemd/user/frost-calendar.timer`, Quickshell.shellPath("tools/install-calendar.sh"), Quickshell.shellPath("tools/sync-calendar.py")]
        onExited: {
            if (root.pending) {
                root.pending = false;
                running = true;
            }
        }
    }
}

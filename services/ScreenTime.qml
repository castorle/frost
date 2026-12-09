pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.config

// Temps d'écran : temps passé au premier plan par appli (classe de la fenêtre active),
// compté seulement si la session est déverrouillée, l'utilisateur présent (entrée
// clavier ou souris depuis moins de 2 min, ou vidéo plein écran, ou lecteur de l'appli
// active qui joue), une fenêtre active et le suivi activé.
//
// Un fichier par jour dans ~/.local/state/frost/screentime/AAAA-MM-JJ.json, avec le
// total et les secondes par heure de chaque appli. Jamais de titre de fenêtre, jamais
// dans le dépôt ni dans la synchro. Historique gardé 90 jours.
Singleton {
    id: root

    readonly property string dir: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/frost/screentime`
    readonly property int keepDays: 90
    readonly property int idleTimeout: 120

    readonly property bool enabled: Config.state.screenTime
    readonly property string activeClass: GameMode.activeClass

    // Lecteur qui joue dans l'appli active (vidéo dans Zen, musique dans Spotify ouvert)
    readonly property bool mediaInActive: {
        if (!Media.playing || activeClass === "")
            return false;
        const c = activeClass.toLowerCase();
        const p = Media.player;
        const entry = (p?.desktopEntry ?? "").toLowerCase();
        const ident = (p?.identity ?? "").toLowerCase();
        const desk = (DesktopEntries.heuristicLookup(activeClass)?.id ?? "").toLowerCase();
        return entry !== "" && (entry === c || entry === desk) || ident === c || ident !== "" && c.includes(ident.split(" ")[0]);
    }
    // Présent : entrées récentes, ou contenu regardé dans l'appli active
    readonly property bool watching: Idle.fullscreen || mediaInActive
    readonly property bool present: !idleMonitor.isIdle || watching
    readonly property bool counting: ready && enabled && !Session.locked && present && activeClass !== ""

    // Jours chargés : { "AAAA-MM-JJ": { "<classe>": { total, hours: [24] } } } (secondes)
    property var days: ({})
    // Jours présents sur le disque (triés), plus ancien jour consultable
    property var files: []
    property bool ready: false
    property bool historyLoaded: false
    // Incrémenté à chaque changement des compteurs (bindings de la page)
    property int revision: 0
    property string today: dateKey(Date.now())
    readonly property string oldest: [...files, today].sort()[0]

    // Segment en cours
    property string segApp: ""
    property real segStart: 0
    // Morceaux comptés récemment, pour retirer les 2 min d'inactivité : [{ app, start, end }]
    property var recent: []
    property var dirty: ({})

    function dateKey(t: real): string {
        const d = new Date(t);
        return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
    }

    function day(key: string): var {
        return days[key] ?? {};
    }

    // Ajoute (sign = 1) ou retire (-1) l'intervalle [start, end[ à une appli, découpé
    // aux changements d'heure (et donc de jour)
    function add(app: string, start: real, end: real, sign: int): void {
        let t = start;
        while (t < end) {
            const d = new Date(t);
            const next = new Date(d.getFullYear(), d.getMonth(), d.getDate(), d.getHours() + 1).getTime();
            const stop = Math.min(end, next);
            const key = dateKey(t);
            const h = d.getHours();
            const sec = (stop - t) / 1000;
            if (!days[key])
                days[key] = {};
            const a = days[key][app] ?? (days[key][app] = { total: 0, hours: new Array(24).fill(0) });
            const before = a.hours[h];
            a.hours[h] = Math.max(0, before + sign * sec);
            a.total = Math.max(0, a.total + a.hours[h] - before);
            dirty[key] = true;
            t = stop;
        }
    }

    // Ferme le segment en cours à `now` et en ouvre un nouveau si on compte toujours
    function sync(): void {
        const now = Date.now();
        today = dateKey(now);
        if (segApp !== "" && now > segStart) {
            add(segApp, segStart, now, 1);
            recent = recent.filter(r => r.end > now - (idleTimeout + 30) * 1000).concat([{ app: segApp, start: segStart, end: now }]);
            console.debug(`frost: temps d'écran ${segApp} +${Math.round((now - segStart) / 1000)} s`);
            revision++;
            if (!writeTimer.running)
                writeTimer.start();
        }
        segApp = counting ? activeClass : "";
        segStart = now;
        // Arrêt pour une autre raison que l'inactivité : rien à retirer ensuite
        if (!counting && !idleMonitor.isIdle)
            recent = [];
        if (!counting)
            flush();
    }

    // Passage en inactivité : l'utilisateur est parti au début du délai, pas à la fin
    function retract(): void {
        const now = Date.now();
        const from = now - idleTimeout * 1000;
        let removed = 0;
        for (const r of recent) {
            const s = Math.max(r.start, from), e = Math.min(r.end, now);
            if (e > s) {
                add(r.app, s, e, -1);
                removed += e - s;
            }
        }
        recent = [];
        if (removed > 0) {
            console.debug(`frost: temps d'écran, inactivité : −${Math.round(removed / 1000)} s`);
            revision++;
            flush();
        }
    }

    onCountingChanged: sync()
    onActiveClassChanged: sync()

    Connections {
        target: idleMonitor

        function onIsIdleChanged(): void {
            if (idleMonitor.isIdle && !root.watching) {
                root.sync();
                root.retract();
            }
        }
    }

    IdleMonitor {
        id: idleMonitor

        enabled: root.enabled && !Session.locked
        timeout: root.idleTimeout
        // Seules les entrées comptent : la caféine et les modes Studio / VR posent un
        // inhibiteur qui ferait compter le temps passé loin du PC
        respectInhibitors: false
    }

    // Garde les compteurs à jour pendant le comptage
    Timer {
        interval: 60000
        repeat: true
        running: root.counting
        onTriggered: root.sync()
    }

    // Changement de jour sans activité (page ouverte à minuit)
    Timer {
        interval: 60000
        repeat: true
        running: root.ready
        onTriggered: root.today = root.dateKey(Date.now())
    }

    // ── Disque ──────────────────────────────────────────────────────────────

    // Au plus une écriture par minute (plus à l'arrêt du suivi)
    Timer {
        id: writeTimer

        interval: 60000
        onTriggered: root.flush()
    }

    function serialize(key: string): string {
        const apps = {};
        const d = day(key);
        for (const app in d) {
            const hours = d[app].hours.map(s => Math.round(s));
            const total = hours.reduce((a, b) => a + b, 0);
            if (total > 0)
                apps[app] = { total, hours };
        }
        return JSON.stringify({ v: 1, date: key, apps });
    }

    function flush(): void {
        writeTimer.stop();
        if (!ready)
            return;
        const keys = Object.keys(dirty);
        dirty = {};
        for (const key of keys) {
            Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && t="$1/.$2.$$.tmp" && printf "%s" "$3" > "$t" && mv -f "$t" "$1/$2.json"', "sh", dir, key, serialize(key)]);
            if (!files.includes(key))
                files = files.concat([key]).sort();
        }
    }

    // Ajoute un fichier lu aux compteurs (ceux déjà en mémoire, comptés avant la
    // lecture, s'y ajoutent)
    function merge(key: string, text: string): void {
        let data;
        try {
            data = JSON.parse(text);
        } catch (e) {
            console.warn(`frost: temps d'écran, ${key}.json illisible`);
            return;
        }
        const apps = data?.apps ?? {};
        if (!days[key])
            days[key] = {};
        for (const app in apps) {
            const hours = apps[app]?.hours;
            if (!Array.isArray(hours) || hours.length !== 24)
                continue;
            const a = days[key][app] ?? (days[key][app] = { total: 0, hours: new Array(24).fill(0) });
            for (let h = 0; h < 24; h++)
                a.hours[h] += Number(hours[h]) || 0;
            a.total = a.hours.reduce((x, y) => x + y, 0);
        }
    }

    // Démarrage : purge des fichiers de plus de 90 jours, lecture du jour
    Process {
        id: startup

        running: true
        command: ["sh", "-c", 'mkdir -p "$1" && chmod 700 "$1" && cd "$1" && for f in ????-??-??.json; do [ -e "$f" ] && echo "${f%.json}"; done; echo "@@today"; cat "$2.json" 2>/dev/null; exit 0', "sh", root.dir, root.today]
        stdout: StdioCollector {
            onStreamFinished: {
                const [list, content] = text.split("@@today\n");
                const cutoff = root.dateKey(Date.now() - root.keepDays * 86400000);
                const names = (list ?? "").split("\n").filter(n => /^\d{4}-\d{2}-\d{2}$/.test(n));
                const old = names.filter(n => n < cutoff);
                if (old.length > 0)
                    Quickshell.execDetached(["sh", "-c", 'cd "$1" && shift && for f; do rm -f -- "$f.json"; done', "sh", root.dir, ...old]);
                root.files = names.filter(n => n >= cutoff).sort();
                if ((content ?? "").trim() !== "")
                    root.merge(root.today, content);
                root.ready = true;
                root.revision++;
                root.sync();
            }
        }
    }

    // Historique complet, lu à l'ouverture de la page (les jours déjà en mémoire
    // restent ceux de la mémoire)
    function loadHistory(): void {
        if (!ready || history.running)
            return;
        const missing = files.filter(f => !days[f]);
        if (missing.length === 0) {
            historyLoaded = true;
            return;
        }
        history.command = ["sh", "-c", 'cd "$1" && shift && for f; do echo "@@$f"; cat "$f.json" 2>/dev/null; echo; done', "sh", dir, ...missing];
        history.running = true;
    }

    Process {
        id: history

        stdout: StdioCollector {
            onStreamFinished: {
                for (const part of text.split(/^@@/m)) {
                    const nl = part.indexOf("\n");
                    const key = part.slice(0, nl).trim();
                    if (/^\d{4}-\d{2}-\d{2}$/.test(key) && !root.days[key])
                        root.merge(key, part.slice(nl + 1));
                }
                root.historyLoaded = true;
                root.revision++;
            }
        }
    }

    // Efface tout l'historique (le suivi continue à partir de maintenant)
    function clear(): void {
        writeTimer.stop();
        days = {};
        dirty = {};
        recent = [];
        files = [];
        segStart = Date.now();
        revision++;
        Quickshell.execDetached(["sh", "-c", 'rm -f -- "$1"/????-??-??.json "$1"/.*.tmp', "sh", dir]);
        Feedback.toast("Historique du temps d'écran effacé", "trash-2");
    }

    Component.onDestruction: {
        if (segApp !== "" && ready)
            add(segApp, segStart, Date.now(), 1);
        flush();
    }

    // ── Applis et catégories ────────────────────────────────────────────────

    readonly property var categories: [
        { id: "productivity", label: "Productivité" },
        { id: "web", label: "Web" },
        { id: "social", label: "Social" },
        { id: "entertainment", label: "Divertissement" },
        { id: "creation", label: "Création" },
        { id: "games", label: "Jeux" },
        { id: "other", label: "Autres" }
    ]
    readonly property var overrides: Config.state.screenTimeCategories ?? ({})

    function categoryLabel(id: string): string {
        return categories.find(c => c.id === id)?.label ?? "Autres";
    }

    // Catégorie déduite des Categories du .desktop, sauf correction manuelle
    function categoryOf(app: string): string {
        const o = overrides[app];
        if (o && categories.some(c => c.id === o))
            return o;
        if (/^steam_app_\d+$/.test(app) || GameMode.gamePattern.test(app))
            return "games";
        const cats = DesktopEntries.heuristicLookup(app)?.categories ?? [];
        const has = (...l) => l.some(c => cats.includes(c));
        if (has("Game"))
            return "games";
        if (has("WebBrowser"))
            return "web";
        if (has("Chat", "InstantMessaging", "Email"))
            return "social";
        if (has("Development", "IDE", "Office", "Education", "TextEditor", "TerminalEmulator", "Science"))
            return "productivity";
        if (has("Graphics", "AudioVideoEditing", "3DGraphics", "Photography"))
            return "creation";
        if (has("Player"))
            return "entertainment";
        if (has("Audio") && !has("Music"))
            return "creation";
        if (has("Video", "Music", "AudioVideo", "Audio"))
            return "entertainment";
        if (has("Network"))
            return "social";
        return "other";
    }

    function setCategory(app: string, cat: string): void {
        const o = Object.assign({}, overrides);
        if (cat === "")
            delete o[app];
        else
            o[app] = cat;
        Config.state.screenTimeCategories = o;
    }

    // Noms des jeux Steam (appmanifest_<id>.acf), en cache
    property var steamNames: ({})
    property var steamPending: []

    function appName(app: string): string {
        const steam = app.match(/^steam_app_(\d+)$/);
        if (steam) {
            if (steamNames[steam[1]] === undefined && !steamPending.includes(steam[1])) {
                steamPending = steamPending.concat([steam[1]]);
                steamLookup.restart();
            }
            return steamNames[steam[1]] || `Jeu Steam ${steam[1]}`;
        }
        return DesktopEntries.heuristicLookup(app)?.name || app;
    }

    function appIcon(app: string): string {
        if (/^steam_app_\d+$/.test(app))
            return Quickshell.iconPath(app, true) || Quickshell.iconPath("steam", "applications-games");
        return Quickshell.iconPath(DesktopEntries.heuristicLookup(app)?.icon ?? app, "application-x-executable");
    }

    Timer {
        id: steamLookup

        interval: 100
        onTriggered: {
            if (steamProc.running || root.steamPending.length === 0)
                return;
            steamProc.ids = root.steamPending;
            root.steamPending = [];
            steamProc.command = ["sh", "-c", `for vdf in "$HOME/.local/share/Steam/steamapps/libraryfolders.vdf" "$HOME/.var/app/com.valvesoftware.Steam/.local/share/Steam/steamapps/libraryfolders.vdf"; do
  [ -r "$vdf" ] && sed -n 's/^[[:space:]]*"path"[[:space:]]*"\\(.*\\)"[[:space:]]*$/\\1/p' "$vdf"
done | sort -u > "\${TMPDIR:-/tmp}/frost-steamlibs.$$"
for id; do
  while IFS= read -r lib; do
    f="$lib/steamapps/appmanifest_$id.acf"
    if [ -r "$f" ]; then
      n=$(sed -n 's/^[[:space:]]*"name"[[:space:]]*"\\(.*\\)"[[:space:]]*$/\\1/p' "$f" | head -n1)
      [ -n "$n" ] && printf '%s\\t%s\\n' "$id" "$n" && break
    fi
  done < "\${TMPDIR:-/tmp}/frost-steamlibs.$$"
done
rm -f "\${TMPDIR:-/tmp}/frost-steamlibs.$$"
exit 0`, "sh", ...steamProc.ids];
            steamProc.running = true;
        }
    }

    Process {
        id: steamProc

        property var ids: []

        stdout: StdioCollector {
            onStreamFinished: {
                const names = Object.assign({}, root.steamNames);
                for (const id of steamProc.ids)
                    names[id] = "";
                for (const line of text.split("\n")) {
                    const [id, ...rest] = line.split("\t");
                    if (id && rest.length > 0)
                        names[id] = rest.join("\t");
                }
                root.steamNames = names;
                root.revision++;
                if (root.steamPending.length > 0)
                    steamLookup.restart();
            }
        }
    }
}

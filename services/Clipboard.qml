pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Historique du presse-papier (cliphist), affiché dans le launcher (Super + V).
// Entrées : « id\taperçu », la plus récente d'abord.
Singleton {
    id: root

    property var entries: []

    // Historique activé et taille (Paramètres → Presse-papier). Les surveillances wl-paste
    // sont lancées par hypr/hyprland.lua au démarrage (mêmes commandes) ; relancées ici
    // quand le réglage change.
    readonly property bool history: Config.state.clipHistory
    readonly property int maxItems: Config.state.clipMax
    readonly property string watchers: `${history}:${maxItems}`
    property string appliedWatchers: ""

    onWatchersChanged: restartWatchers.restart()

    // Historique affiché (lanceur, Super + V) : marqueur lu par les surveillances, qui ne
    // préviennent le shell (un processus qs par copie) que dans ce cas
    readonly property string viewMarker: `${Quickshell.env("XDG_RUNTIME_DIR")}/frost-clip-view`
    readonly property bool viewOpen: Panels.open === "clipboard"

    onViewOpenChanged: Quickshell.execDetached(viewOpen ? ["touch", viewMarker] : ["rm", "-f", viewMarker])

    // Démarré avec le shell (shell.qml) : les surveillances en cours suivent l'état actuel,
    // sauf si elles viennent d'une version précédente (sans les marqueurs des secrets et de
    // l'historique affiché) : relancées une fois, sans attendre la prochaine session.
    // 5 s après le démarrage, une fois lancées celles de hypr/hyprland.lua.
    Component.onCompleted: {
        appliedWatchers = watchers;
        Quickshell.execDetached(["rm", "-f", viewMarker]);
        // Aperçus d'un shell précédent : plus suivis par celui-ci
        if (Quickshell.env("XDG_RUNTIME_DIR"))
            Quickshell.execDetached(["rm", "-rf", thumbDir]);
    }

    Timer {
        running: Config.ready && root.history
        interval: 5000
        onTriggered: watcherCheck.running = true
    }

    Process {
        id: watcherCheck

        // « [w] » : le motif ne se trouve pas lui-même dans la ligne de commande de sh
        command: ["sh", "-c", "pgrep -f 'frost-clip-vie[w]' >/dev/null"]
        onExited: code => {
            if (code !== 0 && Config.ready) {
                root.appliedWatchers = "stale";
                restartWatchers.restart();
            }
        }
    }

    Timer {
        id: restartWatchers

        interval: 300
        onTriggered: {
            if (!Config.ready)
                return;
            if (root.appliedWatchers !== "" && root.appliedWatchers !== root.watchers)
                Quickshell.execDetached(["sh", "-c", `pkill -f '^wl-paste --type (text|image) --watch'
[ "$1" = true ] || exit 0
for t in text image; do
    setsid -f wl-paste --type "$t" --watch sh -c "[ -e $XDG_RUNTIME_DIR/frost-clip-secret ] && exit 0; wl-paste --list-types | grep -qxE '(application/)?x-kde-passwordManagerHint' && exit 0; cliphist -max-items $2 store && [ -e $XDG_RUNTIME_DIR/frost-clip-view ] && exec qs -c frost ipc call cliphistService update; exit 0" >/dev/null 2>&1
done`, "sh", String(root.history), String(root.maxItems)]);
            root.appliedWatchers = root.watchers;
        }
    }

    function refresh(): void {
        if (!lister.running)
            lister.running = true;
    }

    // Aperçus des images : décodés à la demande des lignes affichées, une à la fois, et
    // réduits (400 px au plus, affichés en 84 × 52) dans $XDG_RUNTIME_DIR/frost-clip, en
    // mémoire. Retirés avec leur entrée (suppression, historique vidé, entrée sortie de
    // l'historique) et au démarrage du shell.
    readonly property string thumbDir: `${Quickshell.env("XDG_RUNTIME_DIR")}/frost-clip`
    // { id cliphist: "file://…" }
    property var thumbs: ({})
    property var pending: []

    function idOf(line: string): string {
        return line.split("\t")[0];
    }

    function thumbOf(line: string): string {
        return thumbs[idOf(line)] ?? "";
    }

    function requestThumb(line: string): void {
        const id = idOf(line);
        if (thumbs[id] || pending.some(l => idOf(l) === id))
            return;
        pending = pending.concat([line]);
        if (!decoder.running)
            nextThumb();
    }

    function nextThumb(): void {
        if (pending.length === 0)
            return;
        const line = pending[0];
        // Toujours en PNG (première image d'un GIF) ; si magick échoue, l'image d'origine
        // (Qt reconnaît son format au contenu). Pas de « .raw » : format d'ImageMagick
        decoder.target = `${thumbDir}/${idOf(line)}.png`;
        decoder.command = ["sh", "-c", `mkdir -p "$(dirname "$1")" && printf "%s" "$2" | cliphist decode > "$1.src" || { rm -f "$1.src"; exit 1; }
magick "$1.src[0]" -thumbnail '400x400>' "png:$1" 2>/dev/null && rm -f "$1.src" || mv -f "$1.src" "$1"`, "sh", decoder.target, line];
        decoder.running = true;
    }

    // Aperçus des entrées `ids` retirés (mémoire et fichiers)
    function dropThumbs(ids: var): void {
        const files = ids.filter(id => thumbs[id]).map(id => thumbs[id].replace(/^file:\/\//, ""));
        if (files.length === 0)
            return;
        const t = Object.assign({}, thumbs);
        for (const id of ids)
            delete t[id];
        thumbs = t;
        Quickshell.execDetached(["rm", "-f", "--", ...files]);
    }

    function isImage(line: string): bool {
        return /\[\[ binary data .* (png|jpe?g|webp|gif|bmp) /.test(line);
    }

    // « [[ binary data 123 KiB png 1920x1080 ]] » → « Image PNG · 1920×1080 »
    function label(line: string): string {
        const text = line.slice(line.indexOf("\t") + 1);
        const m = /\[\[ binary data .* (\w+) (\d+x\d+) \]\]/.exec(text);
        return m ? `Image ${m[1].toUpperCase()} · ${m[2].replace("x", "×")}` : text;
    }

    function copy(line: string): void {
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | cliphist decode | wl-copy", "sh", line]);
        Feedback.toast("Copié dans le presse-papier", "clipboard");
    }

    function remove(line: string): void {
        entries = entries.filter(e => e !== line);
        dropThumbs([idOf(line)]);
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | cliphist delete", "sh", line]);
    }

    function wipe(): void {
        entries = [];
        thumbs = {};
        pending = [];
        Quickshell.execDetached(["cliphist", "wipe"]);
        if (Quickshell.env("XDG_RUNTIME_DIR"))
            Quickshell.execDetached(["rm", "-rf", thumbDir]);
    }

    Process {
        id: lister

        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.entries = text.split("\n").filter(l => l !== "");
                // Entrées sorties de l'historique (taille maximale atteinte, suppression ailleurs)
                const ids = new Set(root.entries.map(l => root.idOf(l)));
                root.dropThumbs(Object.keys(root.thumbs).filter(id => !ids.has(id)));
            }
        }
    }

    Process {
        id: decoder

        property string target

        onExited: code => {
            const line = root.pending[0];
            root.pending = root.pending.slice(1);
            if (code === 0 && line !== undefined) {
                const t = Object.assign({}, root.thumbs);
                t[root.idOf(line)] = `file://${decoder.target}`;
                root.thumbs = t;
            }
            root.nextThumb();
        }
    }
}

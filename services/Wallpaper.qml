pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.config

// Fond d'écran (SPEC §9) : dessiné par le shell (overlays/Background.qml), fonds pris
// dans <Images>/Wallpapers (services/UserDirs.qml), fond aléatoire via Wallhaven.
Singleton {
    id: root

    readonly property string dir: UserDirs.ready ? `${UserDirs.pictures}/Wallpapers` : ""

    onDirChanged: refresh()
    property var files: []
    // Sans fond choisi : le premier du dossier
    property string fallback: ""
    readonly property string current: Config.state.wallpaper || fallback
    readonly property string resolution: {
        if (Config.screenRes !== "auto")
            return Config.screenRes;
        const m = Hyprland.focusedMonitor;
        return m ? `${m.width}x${m.height}` : "1920x1080";
    }
    readonly property bool downloading: wallhaven.running

    function refresh(): void {
        if (dir !== "")
            lister.running = true;
    }

    function set(path: string): void {
        Config.state.wallpaper = path;
        if (Config.state.theme === "auto")
            Appearance.applyColors();
    }

    // Wallhaven : tri aléatoire, résolution de l'écran courant, SFW uniquement
    function random(): void {
        if (dir === "" || wallhaven.running)
            return;
        Feedback.toast(`Recherche d'un fond ${resolution.replace("x", "×")}…`, "shuffle");
        // Garde les 30 fonds Wallhaven les plus récents (fichiers « wallhaven-… » seulement,
        // jamais le fond affiché) : renommer un fichier le garde pour toujours
        wallhaven.command = ["sh", "-c", `set -e
# Parmi les fonds les plus mis en favoris de l'année (8 premières pages, 24 par page), au
# moins à la taille de l'écran, en 16:9, pas déjà téléchargés ; sinon tous les favoris.
# Dossier gardé à part : dans pick(), $1 $2 $3 sont les arguments de la fonction.
dir=$3
current=$5
q=$(printf '%s' "$4" | jq -sRr @uri)
base="https://wallhaven.cc/api/v1/search?purity=100&categories=$2&atleast=$1&ratios=16x9&q=$q"
pick() {
    curl -sf --proto =https --max-time 15 "$base&$1" | jq -r '.data[].path' |
        grep -xE 'https://w\\.wallhaven\\.cc/full/[a-z0-9]+/wallhaven-[a-z0-9]+\\.(jpg|png)' | while read -r u; do
        [ -e "$dir/$(basename "$u")" ] || printf '%s\n' "$u"
    done | shuf -n 1
}
url=$(pick "sorting=toplist&topRange=1y&page=$(shuf -i 1-8 -n 1)")
[ -n "$url" ] || url=$(pick "sorting=favorites&page=$(shuf -i 1-20 -n 1)")
[ -n "$url" ] || exit 2
mkdir -p "$dir"
dest="$dir/$(basename "$url")"
curl -sf --proto =https --max-time 90 --max-filesize 50000000 -o "$dest.part" "$url" && mv -f "$dest.part" "$dest" || { rm -f "$dest.part"; exit 3; }
ls -t "$dir"/wallhaven-*.jpg "$dir"/wallhaven-*.png 2>/dev/null | tail -n +31 | while IFS= read -r f; do
    [ "$f" = "$current" ] || [ "$f" = "$dest" ] || rm -f -- "$f"
done
printf '%s' "$dest"`, "sh", resolution, Config.profile.wallhaven?.categories ?? "110", dir, Config.state.wallhavenTheme, Config.state.wallpaper];
        wallhaven.running = true;
    }

    Process {
        id: lister

        command: ["sh", "-c", "find \"$1\" -maxdepth 1 -type f \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \\) | sort", "sh", root.dir]
        stdout: StdioCollector {
            onStreamFinished: {
                root.files = text.split("\n").filter(l => l !== "");
                if (root.fallback === "")
                    root.fallback = root.files[0] ?? "";
            }
        }
    }

    Process {
        id: wallhaven

        stdout: StdioCollector {
            onStreamFinished: {
                const path = text.trim();
                if (path === "")
                    return;
                root.set(path);
                root.refresh();
                Feedback.toast("Nouveau fond appliqué", "image");
            }
        }
        onExited: code => {
            if (code !== 0)
                Feedback.toast("Wallhaven : aucun fond récupéré", "image");
        }
    }
}

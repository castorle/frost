pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Dossiers de l'utilisateur (Images, Vidéos…) lus dans ~/.config/user-dirs.dirs, comme le
// fait xdg-user-dir, mais sans lancer de processus. Fichier absent ou dossier non défini :
// dossier personnel (même repli que xdg-user-dir). Suit les changements du fichier.
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME")
    property var dirs: ({})
    property bool ready: false
    readonly property string pictures: dirs.PICTURES ?? home
    readonly property string videos: dirs.VIDEOS ?? home

    // « XDG_PICTURES_DIR="$HOME/Images" » → { PICTURES: "/home/…/Images" }
    function parse(text: string): var {
        const out = {};
        for (const line of text.split("\n")) {
            const m = /^\s*XDG_(\w+)_DIR\s*=\s*"(.*)"\s*$/.exec(line);
            if (!m)
                continue;
            const v = m[2].replace(/\\(.)/g, "$1");
            out[m[1]] = v.startsWith("$HOME") ? home + v.slice(5) : v.startsWith("/") ? v : `${home}/${v}`;
        }
        return out;
    }

    FileView {
        path: `${Quickshell.env("XDG_CONFIG_HOME") || root.home + "/.config"}/user-dirs.dirs`
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            root.dirs = root.parse(text());
            root.ready = true;
        }
        onLoadFailed: {
            root.dirs = {};
            root.ready = true;
        }
    }
}

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// Lecteurs MPRIS (SPEC §5.3, §7). Le lecteur suivi est celui qui joue, sinon le
// dernier à avoir joué, sinon le premier ; l'utilisateur peut en choisir un autre.
Singleton {
    id: root

    readonly property var players: Mpris.players.values
    property var chosen: null
    property var lastPlaying: null
    readonly property var player: {
        if (chosen && players.includes(chosen))
            return chosen;
        return players.find(p => p.isPlaying) ?? (lastPlaying && players.includes(lastPlaying) ? lastPlaying : null) ?? players[0] ?? null;
    }
    readonly property bool available: player !== null
    readonly property bool playing: player?.isPlaying ?? false
    readonly property string title: player?.trackTitle || ""
    readonly property string artist: player?.trackArtist || ""
    readonly property string art: player?.trackArtUrl || ""
    readonly property string source: player?.identity || ""
    readonly property string album: player?.trackAlbum || ""
    readonly property string summary: [title, artist].filter(s => s !== "").join(" · ")
    // Durée en secondes, 0 si inconnue (les directs annoncent une durée absurde)
    readonly property real length: (player?.lengthSupported ?? false) && player.length > 0 && player.length < 86400 ? player.length : 0
    // mpris:trackid (Spotify : /com/spotify/track/… ou /com/spotify/episode/…)
    // (chemin D-Bus, converti en « QVariant(QDBusObjectPath, QDBusObjectPath("…")) »)
    readonly property string trackId: {
        const raw = String(player?.metadata?.["mpris:trackid"] ?? "");
        return raw.match(/"([^"]*)"/)?.[1] ?? raw;
    }
    // Lecteur intégré à un navigateur (vidéos YouTube dans Zen…)
    readonly property bool fromBrowser: /zen|firefox|librewolf|floorp|chrom|brave|vivaldi/i.test(`${source} ${player?.desktopEntry ?? ""}`)

    function select(p: var): void {
        chosen = p;
    }

    function toggle(): void {
        if (player?.canTogglePlaying)
            player.togglePlaying();
    }

    function next(): void {
        if (player?.canGoNext)
            player.next();
    }

    function previous(): void {
        if (player?.canGoPrevious)
            player.previous();
    }

    function formatTime(seconds: real): string {
        if (!isFinite(seconds) || seconds < 0)
            return "0:00";
        const s = Math.floor(seconds);
        const h = Math.floor(s / 3600);
        const m = Math.floor((s % 3600) / 60);
        const sec = String(s % 60).padStart(2, "0");
        return h > 0 ? `${h}:${String(m).padStart(2, "0")}:${sec}` : `${m}:${sec}`;
    }

    Instantiator {
        model: Mpris.players

        delegate: Connections {
            required property var modelData

            target: modelData

            function onIsPlayingChanged(): void {
                if (modelData.isPlaying) {
                    root.lastPlaying = modelData;
                    root.chosen = null;
                }
            }
        }
    }
}

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// Audio PipeWire (SPEC §6) : sortie et entrée par défaut, périphériques, flux applicatifs.
Singleton {
    id: root

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource
    readonly property bool ready: sink?.audio !== null && sink?.audio !== undefined
    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? false
    readonly property bool micAvailable: source?.audio !== null && source?.audio !== undefined
    readonly property bool micMuted: source?.audio?.muted ?? false
    // Micro en cours d'utilisation : une appli est reliée à une vraie source (micro, source
    // virtuelle). cava lit le moniteur d'une sortie (AudioSink) : exclu. L'état du lien
    // n'est pas suivi sans PwObjectTracker (toujours « Unlinked ») : son existence suffit,
    // PipeWire le supprime quand l'appli lâche le micro.
    readonly property var micUsers: {
        const names = Pipewire.linkGroups.values.filter(g => g.source?.type === PwNodeType.AudioSource && g.target?.type === PwNodeType.AudioInStream).map(g => appName(g.target));
        return names.filter((n, i) => names.indexOf(n) === i);
    }
    readonly property bool micInUse: micUsers.length > 0
    readonly property string outputName: nodeName(sink)
    readonly property string icon: volumeIcon(volume, muted)

    // Périphériques réels et flux des applications, sans noms codés en dur
    readonly property var sinks: Pipewire.nodes.values.filter(n => n.type === PwNodeType.AudioSink)
    readonly property var sources: Pipewire.nodes.values.filter(n => n.type === PwNodeType.AudioSource)
    readonly property var streams: Pipewire.nodes.values.filter(n => n.type === PwNodeType.AudioOutStream)

    // Pas d'OSD pendant l'initialisation des nœuds au démarrage
    property bool osdArmed: false

    // La description est la plus complète (« Komplete Audio 6 MK2 Analog Stereo 1/2 ») ;
    // le surnom est plus parlant quand elle ne le contient pas (« Razer Kiyo ») et pour
    // une sortie HDMI, où il donne le nom de l'écran plutôt que celui du contrôleur
    function nodeName(node: PwNode): string {
        const desc = node?.description ?? "";
        const nick = node?.nickname ?? "";
        if (nick !== "" && (!desc.includes(nick) || /hdmi|displayport/i.test(desc)))
            return nick;
        return desc || nick || node?.name || "";
    }

    function appName(node: PwNode): string {
        const p = node?.properties ?? {};
        return p["application.name"] || p["media.name"] || nodeName(node);
    }

    function appIcon(node: PwNode): string {
        const p = node?.properties ?? {};
        const name = p["application.icon-name"] || DesktopEntries.heuristicLookup(appName(node))?.icon || p["application.process.binary"] || "";
        return Quickshell.iconPath(name, "audio-x-generic");
    }

    function volumeIcon(v: real, isMuted: bool): string {
        if (isMuted || v <= 0)
            return "volume-x";
        return v < 0.34 ? "volume" : v < 0.67 ? "volume-1" : "volume-2";
    }

    function deviceIcon(node: PwNode): string {
        const s = `${node?.name ?? ""} ${node?.description ?? ""}`.toLowerCase();
        if (node?.type === PwNodeType.AudioSource)
            return "mic";
        if (/hdmi|displayport/.test(s))
            return "monitor-speaker";
        if (/headphone|headset|casque|bluez/.test(s))
            return "headphones";
        return "speaker";
    }

    function setVolume(v: real): void {
        if (!sink?.audio)
            return;
        sink.audio.muted = false;
        sink.audio.volume = Math.max(0, Math.min(1.5, v));
    }

    function toggleMute(): void {
        if (sink?.audio)
            sink.audio.muted = !sink.audio.muted;
    }

    function toggleMic(): void {
        if (source?.audio)
            source.audio.muted = !source.audio.muted;
    }

    function setSink(node: PwNode): void {
        Pipewire.preferredDefaultAudioSink = node;
    }

    function setSource(node: PwNode): void {
        Pipewire.preferredDefaultAudioSource = node;
    }

    function showOsd(): void {
        if (osdArmed && Panels.open !== "control") {
            Feedback.osd(icon, muted ? 0 : volume);
            Sounds.play("volume");
        }
    }

    // Lie les nœuds par défaut pour que volume et sourdine soient disponibles
    PwObjectTracker {
        objects: [root.sink, root.source].filter(n => n)
    }

    Connections {
        target: root.sink?.audio ?? null

        function onVolumeChanged(): void {
            root.showOsd();
        }

        function onMutedChanged(): void {
            root.showOsd();
        }
    }

    Timer {
        running: true
        interval: 2000
        onTriggered: root.osdArmed = true
    }
}

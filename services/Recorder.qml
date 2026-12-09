pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.theme

// Enregistrement d'écran (SPEC §6) : gpu-screen-recorder (encodage GPU, VAAPI sur AMD),
// écran entier ou sélection, audio système et micro en option.
// Sortie : <Vidéos>/Enregistrements (services/UserDirs.qml). Dossier, images par seconde, qualité et
// curseur : Paramètres → Capture.
Singleton {
    id: root

    readonly property string defaultDir: UserDirs.ready ? `${UserDirs.videos}/Enregistrements` : ""
    readonly property string dir: Config.state.recordDir || defaultDir
    // "screen" | "region"
    property string target: "screen"
    property bool systemAudio: true
    property bool mic: false
    readonly property bool recording: rec.running
    property int elapsed: 0
    property string file: ""
    readonly property string clock: `${String(Math.floor(elapsed / 60)).padStart(2, "0")}:${String(elapsed % 60).padStart(2, "0")}`

    function toggle(): void {
        recording ? stop() : start();
    }

    function start(): void {
        if (rec.running || picker.running || settle.running)
            return;
        // Panneau ouvert : attendre qu'il se soit replié, sinon il est filmé
        const panelOpen = Panels.open !== "";
        Panels.close();
        if (target === "region")
            picker.running = true;
        else if (panelOpen)
            settle.restart();
        else
            launch("");
    }

    // `region` vide : écran ayant le focus
    function launch(region: string): void {
        const outDir = dir !== "" ? dir : `${Quickshell.env("HOME")}/Vidéos/Enregistrements`;
        file = `${outDir}/Enregistrement_${Qt.formatDateTime(new Date(), "yyyy-MM-dd_HH.mm.ss")}.mp4`;
        const audio = [systemAudio ? "default_output" : "", mic ? "default_input" : ""].filter(a => a !== "").join("|");
        // `exec` : le SIGINT d'arrêt atteint gpu-screen-recorder, qui finalise le fichier
        rec.command = ["sh", "-c", `set -e
mkdir -p "$(dirname "$1")"
if [ -n "$2" ]; then set -- "$1" -w region -region "$2"
else set -- "$1" -w "$(hyprctl monitors -j | jq -r '.[] | select(.focused) | .name')"; fi
out=$1; shift
set -- "$@" -c mp4 -f "$FPS" -q "$QUALITY" -cursor "$CURSOR"
if [ -n "$AUDIO" ]; then exec gpu-screen-recorder "$@" -a "$AUDIO" -ac aac -o "$out"; fi
exec gpu-screen-recorder "$@" -o "$out"`, "sh", file, region];
        rec.environment = { AUDIO: audio, FPS: String(Config.state.recordFps), QUALITY: Config.state.recordQuality, CURSOR: Config.state.recordCursor ? "yes" : "no" };
        elapsed = 0;
        rec.running = true;
    }

    function stop(): void {
        if (rec.running)
            rec.signal(2);
    }

    Timer {
        id: settle

        interval: Theme.durNormal + 120
        onTriggered: root.launch("")
    }

    Timer {
        running: root.recording
        repeat: true
        interval: 1000
        onTriggered: root.elapsed++
    }

    // Enregistrement laissé par un shell tué ou planté (gpu-screen-recorder dont le parent
    // n'est plus ce shell) : arrêté par SIGINT, qui finalise le fichier, au lieu de filmer
    // sans fin. 10 s après le démarrage, le temps qu'un arrêt demandé avant le
    // redémarrage (Ctrl + Super + R) se termine.
    Timer {
        running: true
        interval: 10000
        onTriggered: orphans.running = true
    }

    Process {
        id: orphans

        command: ["sh", "-c", `found=0
for p in $(pgrep -f '^gpu-screen-recorder .* -o .*/Enregistrement_[0-9._-]+\\.mp4$'); do
  [ "$(ps -o ppid= -p "$p" | tr -d ' ')" = "$1" ] && continue
  kill -INT "$p" && found=1
done
[ "$found" = 1 ] && echo stopped
exit 0`, "sh", String(Quickshell.processId)]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() === "stopped")
                    Feedback.toast("Enregistrement précédent arrêté et sauvegardé", "video");
            }
        }
    }

    Process {
        id: picker

        // Entrée standard vide, sinon slurp attend des rectangles prédéfinis (voir Capture)
        command: ["sh", "-c", "exec slurp \"$@\" </dev/null", "sh", "-f", "%wx%h+%x+%y", ...Theme.slurpArgs]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() !== "")
                    root.launch(text.trim());
            }
        }
    }

    Process {
        id: rec

        onExited: code => {
            if (root.elapsed > 0)
                Feedback.toast(`Enregistrement sauvegardé (${root.clock})`, "video");
            else if (code !== 0)
                Feedback.toast("Enregistrement annulé", "video");
        }
    }
}

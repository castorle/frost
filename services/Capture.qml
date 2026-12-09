pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.theme

// Captures d'écran (SPEC §6) : zone (slurp), fenêtre active ou écran entier, délai,
// éditeur satty en option. Copie dans le presse-papier + fichier dans
// <Images>/Captures (services/UserDirs.qml). Texte d'une zone (OCR, tesseract) vers le presse-papier.
// Dossier, format (PNG / JPG) et copie : Paramètres → Capture.
Singleton {
    id: root

    readonly property string defaultDir: UserDirs.ready ? `${UserDirs.pictures}/Captures` : ""
    readonly property string dir: Config.state.captureDir || defaultDir
    readonly property string format: Config.state.captureFormat === "jpg" ? "jpg" : "png"
    // "region" | "window" | "screen"
    property string mode: "region"
    property int delay: 0
    property bool editor: false
    readonly property bool busy: shot.running || reader.running

    function region(): void {
        take("region");
    }

    // Texte d'une zone, dans toutes les langues installées pour tesseract (osd exclu)
    function ocr(): void {
        if (busy)
            return;
        const settle = Panels.open !== "" ? (Theme.durNormal + 120) / 1000 : 0;
        Panels.close();
        // Sortie : rien si la sélection est annulée, sinon le nombre de caractères copiés
        reader.command = ["sh", "-c", `set -e
exec </dev/null
sleep "$1"
g=$(slurp $SLURP_ARGS)
langs=$(tesseract --list-langs 2>/dev/null | tail -n +2 | grep -vx osd | paste -sd+)
t=$(grim -g "$g" - | tesseract stdin stdout -l "\${langs:-eng}" 2>/dev/null | sed -e 's/[[:space:]]*$//' -e '/./,$!d')
[ -n "$t" ] && printf '%s' "$t" | wl-copy
printf '%s' "$t" | wc -m`, "sh", String(settle)];
        reader.environment = { SLURP_ARGS: Theme.slurpArgs.join(" ") };
        reader.running = true;
    }

    function take(kind: string): void {
        if (shot.running)
            return;
        // Laisse le temps au panneau ouvert de se replier avant la capture (durée des
        // animations réglable dans les paramètres)
        const settle = Panels.open !== "" ? (Theme.durNormal + 120) / 1000 : 0;
        Panels.close();
        const name = `Capture_${Qt.formatDateTime(new Date(), "yyyy-MM-dd_HH.mm.ss")}.${format}`;
        // Dossier résolu par le script si le service vient d'être créé (xdg-user-dir pas encore lu).
        // Entrée standard vide : sinon slurp attend des rectangles prédéfinis sur le
        // tube laissé ouvert par Process et n'affiche jamais la sélection.
        shot.command = ["sh", "-c", `set -e
exec </dev/null
dir=$5
settle=$6
type=$7
copy=$8
[ -n "$dir" ] || dir="$(xdg-user-dir PICTURES)/Captures"
set -- "$dir/$1" "$2" "$3" "$4"
mkdir -p "$dir"
sleep "$settle"
case "$2" in
  region) g=$(slurp -d $SLURP_ARGS) ;;
  window) g=$(hyprctl activewindow -j | jq -r '"\\(.at[0]),\\(.at[1]) \\(.size[0])x\\(.size[1])"') ;;
  *) g="" ;;
esac
[ "$3" -gt 0 ] && sleep "$3"
if [ -n "$g" ]; then grim -t "$type" -g "$g" "$1"; else grim -t "$type" -o "$(hyprctl monitors -j | jq -r '.[] | select(.focused) | .name')" "$1"; fi
[ "$copy" = 1 ] && wl-copy < "$1"
if [ "$4" = 1 ]; then satty --filename "$1" --output-filename "$1" --early-exit --copy-command wl-copy; fi
printf '%s' "$1"`, "sh", name, kind, String(delay), editor ? "1" : "0", dir, String(settle), format === "jpg" ? "jpeg" : "png", Config.state.captureCopy ? "1" : "0"];
        shot.environment = { SLURP_ARGS: Theme.slurpArgs.join(" ") };
        shot.running = true;
    }

    Process {
        id: shot

        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() !== "") {
                    Feedback.toast(Config.state.captureCopy ? "Capture copiée et enregistrée" : "Capture enregistrée", "scan");
                    Sounds.play("capture");
                }
            }
        }
    }

    Process {
        id: reader

        stdout: StdioCollector {
            onStreamFinished: {
                const count = parseInt(text.trim());
                if (count > 0)
                    Feedback.toast(`Texte copié (${count} caractères)`, "scan");
                else if (count === 0)
                    Feedback.toast("Aucun texte reconnu", "scan");
            }
        }
    }
}

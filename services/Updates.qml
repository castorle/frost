pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.theme

// Mises à jour du système : dépôts (checkupdates, base temporaire, sans root) et AUR
// (paru -Qua). Vérifié 2 min après le démarrage puis toutes les heures (pas en jeu), et
// après une mise à jour lancée depuis le panneau (paru dans kitty).
// Rice : nouveaux commits du dépôt git de frost (git fetch), appliqués par
// tools/update-frost.sh (avance rapide seulement, refusé s'il y a des modifs locales).
Singleton {
    id: root

    // [{ name, from, to, aur }]
    property var repo: []
    property var aur: []
    readonly property var all: repo.concat(aur)
    readonly property int count: all.length
    readonly property bool checking: repoCheck.running || aurCheck.running
    readonly property bool upgrading: upgrade.running
    // [{ hash, subject }] : commits du dépôt pas encore récupérés
    property var rice: []
    // "" (rien à signaler), "dirty" (modifs locales non commitées), "diverged" (commits locaux non poussés)
    property string riceBlocked: ""
    readonly property bool riceUpdating: ricePull.running
    readonly property int total: count + (rice.length > 0 ? 1 : 0)
    property date lastCheck: new Date(0)

    function check(): void {
        if (checking || upgrading)
            return;
        repoCheck.running = true;
        aurCheck.running = true;
        checkRice();
    }

    function checkRice(): void {
        if (!riceCheck.running && !ricePull.running)
            riceCheck.running = true;
    }

    function updateRice(): void {
        if (rice.length === 0 || riceBlocked !== "" || ricePull.running)
            return;
        ricePull.running = true;
    }

    // Le panneau se referme d'abord : en se fermant, il rend le clavier à la fenêtre
    // précédente, ce qui le reprenait à kitty (mot de passe tapé ailleurs)
    function startUpgrade(): void {
        if (upgrading || launch.running)
            return;
        const panelOpen = Panels.open !== "";
        Panels.close();
        if (panelOpen)
            launch.restart();
        else
            upgrade.running = true;
    }

    // « nom ancienne -> nouvelle » (checkupdates et paru -Qua)
    function parse(text: string, isAur: bool): var {
        return text.split("\n").map(l => l.trim().match(/^(\S+)\s+(\S+)\s+->\s+(\S+)/)).filter(m => m).map(m => ({ name: m[1], from: m[2], to: m[3], aur: isAur }));
    }

    Timer {
        running: !GameMode.active
        repeat: true
        interval: 3600000
        onTriggered: root.check()
    }

    Timer {
        id: launch

        interval: Theme.durNormal + 250
        onTriggered: upgrade.running = true
    }

    Timer {
        running: true
        interval: 120000
        onTriggered: root.check()
    }

    Process {
        id: repoCheck

        command: ["checkupdates"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.repo = root.parse(text, false);
                root.lastCheck = new Date();
            }
        }
    }

    Process {
        id: aurCheck

        command: ["sh", "-c", "command -v paru >/dev/null && paru -Qua 2>/dev/null; true"]
        stdout: StdioCollector {
            onStreamFinished: root.aur = root.parse(text, true)
        }
    }

    // Sortie : « AHEAD n », « DIRTY », puis « hash sujet » par commit à récupérer
    Process {
        id: riceCheck

        command: ["sh", "-c", `cd "$1" || exit 0
export GIT_TERMINAL_PROMPT=0 GIT_SSH_COMMAND="ssh -o BatchMode=yes -o ConnectTimeout=10"
git fetch -q 2>/dev/null
git rev-parse -q --verify '@{u}' >/dev/null || exit 0
echo "AHEAD $(git rev-list --count '@{u}..HEAD')"
[ -n "$(git status --porcelain --untracked-files=no -- . ':(exclude)config/shared.json')" ] && echo DIRTY
git log --format='%h %s' 'HEAD..@{u}'`, "sh", Quickshell.shellDir]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n").filter(l => l !== "");
                const ahead = lines.find(l => l.startsWith("AHEAD "));
                const commits = lines.filter(l => !l.startsWith("AHEAD ") && l !== "DIRTY").map(l => ({ hash: l.slice(0, l.indexOf(" ")), subject: l.slice(l.indexOf(" ") + 1) }));
                root.riceBlocked = lines.includes("DIRTY") ? "dirty" : ahead && ahead !== "AHEAD 0" && commits.length > 0 ? "diverged" : "";
                root.rice = commits;
            }
        }
    }

    // Le script prévient lui-même (notification) : Quickshell se recharge pendant la mise à jour
    Process {
        id: ricePull

        command: ["sh", Quickshell.shellPath("tools/update-frost.sh")]
        onExited: root.checkRice()
    }

    Process {
        id: upgrade

        command: ["kitty", "--title", "Mise à jour du système", "sh", "-c", "paru; echo; printf 'Terminé. Entrée pour fermer… '; read _"]
        onExited: root.check()
    }
}

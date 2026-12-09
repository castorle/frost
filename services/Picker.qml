pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Sélecteur de dossier (zenity) lancé depuis les Paramètres. La fenêtre de zenity prend le
// focus, ce qui ferme les Paramètres (focus grab) puis les décharge, page comprise : un
// processus lancé par la page serait tué avec elle. Le sélecteur vit donc ici ; une fois le
// dossier choisi (ou le choix annulé), les Paramètres rouvrent à la même page, qui lit le
// choix avec take().
Singleton {
    id: root

    // Demande en cours : qui l'a faite (clé libre), page des Paramètres à rouvrir
    property string key: ""
    property string section: ""
    // Choix en attente d'être lu
    property string chosenKey: ""
    property string chosen: ""
    readonly property bool running: proc.running

    // Choix arrivé (pour une page restée ouverte)
    signal picked

    function folder(key: string, start: string, title: string): void {
        if (proc.running)
            return;
        root.key = key;
        section = Panels.open === "settings" ? Panels.lastSettingsSection : "";
        chosenKey = "";
        chosen = "";
        proc.command = ["zenity", "--file-selection", "--directory", `--filename=${start.replace(/\/*$/, "/")}`, `--title=${title}`];
        proc.running = true;
    }

    // Dossier choisi pour cette clé, une seule fois ; "" sinon
    function take(key: string): string {
        if (chosenKey !== key)
            return "";
        const dir = chosen;
        chosenKey = "";
        chosen = "";
        return dir;
    }

    Process {
        id: proc

        stdout: StdioCollector {
            onStreamFinished: {
                const dir = text.trim();
                root.chosen = dir;
                root.chosenKey = dir !== "" ? root.key : "";
                if (root.section !== "")
                    Panels.showSettings(root.section);
                root.picked();
            }
        }
    }
}

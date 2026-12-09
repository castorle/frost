pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.components
import qs.config
import qs.launcher
import qs.panels.controlcenter
import qs.services
import qs.theme

// Paramètres → Appareils → Machine et synchro (sorti de panels/Settings.qml).
// `root.s` et `root.go()` gardent le sens qu'ils avaient dans la fenêtre : la page
// les reçoit de `settings` (la fenêtre Paramètres).
Section {
    id: root

    required property var settings
    readonly property var s: Config.state

    function go(id: string): void {
        settings.go(id);
    }

    SettingsCard {
        title: "Cette machine"

        SettingRow {
            title: "Type de machine"
            description: Config.machineDetected ? `Détecté : ${Config.machine === "portable" ? "batterie présente" : "pas de batterie"}` : "Réglé à la main"

            TextButton {
                visible: !Config.machineDetected
                icon: "rotate-ccw"
                text: "Détecter"
                onClicked: root.s.machine = ""
            }

            Segmented {
                Layout.preferredWidth: 220
                model: [{ id: "fixe", label: "Fixe" }, { id: "portable", label: "Portable" }]
                current: Config.machine
                onSelected: id => root.s.machine = id
            }
        }

        SettingRow {
            title: "Profil appliqué"
            description: [Config.hasBattery ? "batterie" : "sans batterie", Config.hasBrightness ? "luminosité réglable" : "luminosité de l'écran", Config.modes === "power-profiles" ? "profils d'énergie" : "modes de bureau", Config.vr ? "VR (WiVRn)" : "sans VR"].join(" · ")
        }

        SettingRow {
            visible: Config.modes === "power-profiles"
            title: "Profil d'énergie"
            description: Modes.current ? `${Modes.current.name} : ${Modes.current.description}` : ""

            TextButton {
                icon: "zap"
                text: "Changer…"
                onClicked: root.go("modes")
            }
        }
    }

    SettingsCard {
        visible: Battery.limitSupported
        title: "Batterie"

        SettingRow {
            title: "Limite de charge"
            description: !Battery.limitWritable ? "Autorisation à donner une fois (sudo)" : Battery.limit < 100 ? `${Battery.limitLabel} : la batterie vieillit moins vite` : "Charge complète"

            Segmented {
                visible: Battery.limitWritable
                Layout.preferredWidth: 260
                model: Battery.limitChoices
                current: Battery.limit
                onSelected: id => Battery.setLimit(id)
            }

            TextButton {
                visible: !Battery.limitWritable
                icon: "battery"
                text: Battery.authorizing ? "En cours…" : "Autoriser…"
                enabled: !Battery.authorizing
                onClicked: Battery.authorize()
            }
        }
    }

    SettingsCard {
        title: "Entre mes machines"
        description: Sync.enabled ? "Restent propres à chaque machine : écrans, veille, batterie, applis, souris et pavé tactile, dossiers, fond d'écran et ville de la météo (le fichier partagé est public sur GitHub)." : "À l'activation, cette machine prend les réglages déjà partagés s'il y en a, sinon elle partage les siens."

        SettingRow {
            title: "Partager les réglages"
            description: Sync.enabled ? `Design, barre, horloge, clavier, fenêtres, notifications, sons, captures${Sync.lastSync ? ` · synchronisé à ${Sync.lastSync}` : ""}` : "Via config/shared.json : commit + push ici, pull sur l'autre machine"

            Switch {
                checked: Sync.enabled
                onToggled: Sync.setEnabled(!Sync.enabled)
            }
        }

        SettingRow {
            visible: Sync.enabled && Sync.fileExists
            title: "Imposer cette machine"
            description: "Remplace les réglages partagés par ceux d'ici"

            TextButton {
                icon: "send"
                text: "Partager"
                onClicked: Sync.share()
            }
        }
    }

    SettingsCard {
        title: "Réinitialisation"

        SettingRow {
            id: resetAll

            property bool confirming: false

            title: "Tout réinitialiser"
            description: resetAll.confirming ? "Thème, verre, barre, fenêtres, animations, curseur et texte reviennent aux valeurs d'origine" : "Remet tout le design par défaut (les réglages système ne bougent pas)"

            TextButton {
                visible: resetAll.confirming
                text: "Annuler"
                onClicked: resetAll.confirming = false
            }

            // Deux clics : rien n'est remis à zéro par erreur
            TextButton {
                danger: true
                icon: "rotate-ccw"
                text: resetAll.confirming ? "Confirmer" : "Réinitialiser…"
                onClicked: {
                    if (resetAll.confirming)
                        Design.reset(null);
                    resetAll.confirming = !resetAll.confirming;
                }
            }
        }
    }
}

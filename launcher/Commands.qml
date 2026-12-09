pragma Singleton

import QtQuick
import Quickshell
import qs.services

// Commandes du launcher (SPEC §9) : affichées avec « > » ou quand le texte
// correspond à un mot-clé.
Singleton {
    readonly property var list: [
        {
            name: "Fond d'écran",
            icon: "image",
            keywords: ["fond", "écran", "wallpaper"],
            run: () => Panels.show("wallpapers", null)
        },
        {
            name: "Fond d'écran aléatoire",
            icon: "shuffle",
            keywords: ["aléatoire", "random", "wallhaven"],
            run: () => {
                Panels.close();
                Wallpaper.random();
            }
        },
        {
            name: "Thème",
            icon: "palette",
            keywords: ["thème", "couleur", "accent"],
            run: () => Panels.show("themes", null)
        },
        {
            name: Appearance.dark ? "Passer en mode clair" : "Passer en mode sombre",
            icon: Appearance.dark ? "sun" : "moon",
            keywords: ["sombre", "clair", "dark", "light"],
            run: () => {
                Panels.close();
                Appearance.toggleDark();
            }
        },
        {
            name: NightLight.enabled ? "Désactiver la veilleuse" : "Activer la veilleuse",
            icon: "moon",
            keywords: ["veilleuse", "nuit", "bluelight"],
            run: () => {
                Panels.close();
                NightLight.toggle();
            }
        },
        {
            name: Vpn.up ? "Couper le VPN" : Vpn.last !== "" ? `VPN : ${Vpn.label(Vpn.last)}` : "Activer le VPN",
            icon: Vpn.up ? "shield-off" : "shield-check",
            keywords: ["vpn", "nordvpn", "proxy", "ip"],
            run: () => {
                Panels.close();
                Vpn.toggle();
            }
        },
        {
            name: "Presse-papier",
            icon: "clipboard",
            keywords: ["presse-papier", "clipboard", "historique", "copier"],
            run: () => Panels.show("clipboard", null)
        },
        {
            name: "Paramètres",
            icon: "settings",
            keywords: ["paramètres", "réglages", "settings", "design", "personnaliser"],
            run: () => Panels.show("settings", null)
        },
        {
            name: "Mettre à jour le rice",
            icon: "sparkles",
            keywords: ["mettre à jour", "mise à jour", "update", "rice", "frost", "git"],
            run: () => {
                Panels.show("updates", null);
                Updates.checkRice();
            }
        },
        {
            name: "Raccourcis clavier",
            icon: "keyboard",
            keywords: ["raccourcis", "clavier", "aide", "keybinds"],
            run: () => Panels.show("keybinds", null)
        }
    ]
}

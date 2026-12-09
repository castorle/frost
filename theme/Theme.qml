pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Tokens visuels (SPEC §4). Les widgets ne codent aucune couleur ni taille en dur.
Singleton {
    id: root

    readonly property bool dark: Config.state.dark
    readonly property string themeName: Config.state.theme
    // Réglages de la fenêtre Paramètres
    readonly property var design: Config.state

    // Accents fixes : accent, texte d'accent sur fond sombre, texte d'accent sur fond clair
    readonly property var accents: ({
            mint: { name: "Menthe", accent: "#7FE3C0", textDark: "#9FF0D2", textLight: "#0F6B50" },
            lavender: { name: "Lavande", accent: "#B9A4F5", textDark: "#D2C4FF", textLight: "#5B3FB5" },
            ocean: { name: "Océan", accent: "#7CC4F2", textDark: "#A9DBFB", textLight: "#155F8E" },
            peach: { name: "Pêche", accent: "#F5B38A", textDark: "#FFD0B0", textLight: "#9A4A17" }
        })

    // Thème Auto : JSON produit par matugen ({ accent, textDark, textLight }), Menthe si absent
    property var generated: null
    readonly property var activeAccent: themeName === "auto" ? (generated ?? accents.mint) : (accents[themeName] ?? accents.mint)

    // Neutres
    readonly property color bg: dark ? "#0B1412" : "#E9EFEC"
    readonly property color fg: dark ? "#E8F3EF" : "#14211E"
    readonly property color fg2: dark ? "#CFE3DC" : "#2A3A36"
    readonly property color muted: dark ? "#9DB3AC" : "#4C5F59"
    readonly property color sub: dark ? "#8FA8A0" : "#56685F"
    // Verre dépoli : opacités réglables (par défaut plus translucides que la spec,
    // 0,82 / 0,86, pour laisser voir le flou), reflet et liseré (GlassSurface.qml)
    readonly property color bar: dark ? Qt.rgba(12 / 255, 20 / 255, 18 / 255, design.barOpacity) : Qt.rgba(246 / 255, 250 / 255, 248 / 255, design.barOpacity + 0.02)
    readonly property color panel: dark ? Qt.rgba(14 / 255, 23 / 255, 21 / 255, design.panelOpacity) : Qt.rgba(250 / 255, 252 / 255, 251 / 255, design.panelOpacity + 0.04)
    readonly property color glassSheen: dark ? Qt.rgba(1, 1, 1, 0.055 * design.glassSheen) : Qt.rgba(1, 1, 1, Math.min(0.9, 0.45 * design.glassSheen))
    readonly property color glassEdge: design.glassEdge ? (dark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.9)) : "transparent"
    readonly property bool shadows: design.shadows
    readonly property color card: dark ? Qt.rgba(16 / 255, 26 / 255, 24 / 255, 0.96) : Qt.rgba(252 / 255, 253 / 255, 253 / 255, 0.97)
    readonly property color line: dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.09)
    readonly property color hover: dark ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0, 0, 0, 0.06)
    readonly property color soft: dark ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(0, 0, 0, 0.04)
    readonly property color soft2: dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.10)
    readonly property color danger: dark ? "#FF6B7A" : "#C62F42"

    // Accent
    readonly property color accent: activeAccent.accent
    readonly property color accentText: dark ? activeAccent.textDark : activeAccent.textLight
    readonly property color accentSoft: alpha(accent, 0.16)
    readonly property color accentLine: alpha(accent, 0.42)
    readonly property color textOnAccent: "#0B1412"

    // Polices
    readonly property string fontUi: "Manrope"
    readonly property string fontMono: "JetBrainsMono Nerd Font"
    readonly property int fontSize: Math.round(13 * design.fontScale)
    readonly property int fontSizeSmall: Math.round(11 * design.fontScale)
    readonly property int fontSizeLarge: Math.round(15 * design.fontScale)

    // Dimensions
    readonly property int barHeight: design.barHeight
    readonly property int barButtonHeight: barHeight - 6
    readonly property int barButtonRadius: Math.min(8, Math.round(panelRadius / 2))
    readonly property int panelMarginRight: 6
    readonly property int panelMarginTop: barHeight + 6
    readonly property int panelRadius: design.panelRadius
    readonly property int panelPadding: 16
    readonly property int controlCenterWidth: 400
    readonly property int panelWidth: 340
    readonly property int tileHeight: 58
    readonly property int tileRadius: Math.max(4, panelRadius - 2)
    readonly property int gap: 8
    readonly property int launcherWidth: 600
    readonly property int launcherTop: 140
    readonly property int launcherRadius: panelRadius + 6
    // Îlot central : largeur fixe, seule la hauteur varie
    readonly property int islandWidth: 400
    readonly property int islandRadius: panelRadius + 6
    readonly property int islandPadding: 14
    // Hauteur de l'îlot : ~320 ms, léger dépassement ; contenu : ~260 ms
    readonly property int durIsland: design.animations ? Math.round(320 * design.animSpeed) : 0
    readonly property int durIslandContent: design.animations ? Math.round(260 * design.animSpeed) : 0
    readonly property int iconSize: 16
    readonly property real iconStroke: 2

    // Animations (150 à 200 ms, ease-out ; vitesse réglable, désactivables)
    readonly property int durFast: design.animations ? Math.round(150 * design.animSpeed) : 0
    readonly property int durNormal: design.animations ? Math.round(200 * design.animSpeed) : 0
    readonly property int easing: Easing.OutCubic

    function alpha(c: color, a: real): color {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    // « rrggbbaa » (sans #), pour slurp et Hyprland
    function hexa(c: color, a: real): string {
        const h = v => Math.round(Math.max(0, Math.min(1, v)) * 255).toString(16).padStart(2, "0");
        return h(c.r) + h(c.g) + h(c.b) + h(a);
    }

    // Couleurs de la sélection de zone (capture, enregistrement)
    readonly property var slurpArgs: ["-b", `#${hexa(bg, 0.45)}`, "-c", `#${hexa(accent, 1)}`, "-s", `#${hexa(accent, 0.14)}`, "-B", `#${hexa(accent, 0.3)}`, "-w", "2"]

    FileView {
        path: Quickshell.statePath("colors.json")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const c = JSON.parse(text());
                root.generated = c.accent && c.textDark && c.textLight ? c : null;
            } catch (e) {
                root.generated = null;
            }
        }
        onLoadFailed: root.generated = null
    }
}

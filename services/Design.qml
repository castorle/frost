pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.config
import qs.theme

// Réglages de design (fenêtre Paramètres) : valeurs par défaut, réinitialisation, et
// application des réglages de fenêtres Hyprland (arrondi, espacements, bordure, flou).
// Ceux-ci sont réappliqués au démarrage et après chaque rechargement de Hyprland
// (mode Éco, hyprctl reload), qui reprendrait sinon les valeurs de la config.
// Curseur : appliqué à Hyprland, à gsettings (GTK), à ~/.icons/default/index.theme
// (applis XWayland) et à l'environnement de Hyprland (applis lancées ensuite).
Singleton {
    id: root

    readonly property var defaults: ({
            barOpacity: 0.58,
            panelOpacity: 0.72,
            glassSheen: 1,
            glassEdge: true,
            shadows: true,
            blobSurface: true,
            frameBottomCorners: false,
            panelRadius: 16,
            fontScale: 1,
            barHeight: 34,
            workspaceCount: 6,
            showMedia: true,
            showWeather: true,
            showKeyboard: true,
            showTray: true,
            showSyncthing: true,
            launcherIcon: "archlinux",
            animations: true,
            animSpeed: 1,
            windowRounding: 14,
            gapsIn: 4,
            gapsOut: 5,
            borderSize: 1,
            blurSize: 10,
            blurPasses: 3,
            appTransparency: 0.08,
            cursorTheme: "macOS",
            cursorSize: 24
        })
    readonly property var launcherIcons: [
        { id: "archlinux", label: "Arch" },
        { id: "sparkles", label: "Étincelle" },
        { id: "search", label: "Loupe" }
    ]

    readonly property var s: Config.state
    // Bordure de la fenêtre active à la couleur d'accent, comme le reste du shell
    readonly property string hyprConfig: `hl.config({ decoration = { rounding = ${s.windowRounding}, blur = { enabled = ${effectsOff ? "false" : "true"}, size = ${s.blurSize}, passes = ${s.blurPasses} } }, general = { gaps_in = ${s.gapsIn}, gaps_out = ${s.gapsOut}, border_size = ${s.borderSize}, col = { active_border = "rgba(${Theme.hexa(Theme.accent, 0.8)})", inactive_border = "rgba(${Theme.hexa(Theme.line, Theme.dark ? 0.08 : 0.12)})" } } })`

    // Flou et animations d'Hyprland coupés en mode jeu (GameMode.qml) et dans un mode sans
    // effets (Éco : « "effects": false » dans config/modes.json).
    // Animations des fenêtres accordées à celles du shell, décrites dans
    // config/animations.json (source unique, aussi lue par hypr/hyprland.lua au démarrage) ;
    // même vitesse et même interrupteur que le shell. Vitesse Hyprland en dixièmes de seconde.
    readonly property bool effectsOff: GameMode.active || Modes.lowEffects
    property var animDefs: null
    readonly property string hyprAnimations: {
        const k = s.animSpeed;
        const lua = v => `"${String(v).replace(/\\/g, "\\\\").replace(/"/g, '\\"')}"`;
        const out = [`hl.config({ animations = { enabled = ${s.animations && !effectsOff ? "true" : "false"} } })`];
        for (const [name, pts] of Object.entries(animDefs?.curves ?? {}))
            out.push(`hl.curve(${lua(name)}, { type = "bezier", points = {${pts.map(p => `{${Number(p[0])}, ${Number(p[1])}}`).join(", ")}} })`);
        for (const a of animDefs?.animations ?? [])
            out.push(`hl.animation({ leaf = ${lua(a[0])}, enabled = true, speed = ${(Number(a[1]) * k / 100).toFixed(2)}, bezier = ${lua(a[2])}${a[3] ? `, style = ${lua(a[3])}` : ""} })`);
        return out.join("\n");
    }

    FileView {
        path: Quickshell.shellPath("config/animations.json")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                root.animDefs = JSON.parse(text());
            } catch (e) {
                console.warn("frost: animations.json illisible :", e);
            }
        }
    }

    // Transparence des applis : règle d'opacité des applis translucides par Hyprland
    // (motif frost_translucent_apps de hypr/rules.lua), remplacée à chaque réglage ;
    // kitty et Vesktop par tools/apply-app-opacity.sh
    readonly property real appTransparency: s.appTransparency
    readonly property string hyprGlass: `if _G.frostGlass then pcall(function() _G.frostGlass:set_enabled(false) end) end
_G.frostGlass = hl.window_rule({ match = { class = frost_translucent_apps }, opacity = "${(1 - appTransparency).toFixed(2)} ${Math.max(0.5, 1 - appTransparency - 0.06).toFixed(2)}" })`

    // Thèmes de curseur installés (sans les variantes « -Right » pour gauchers)
    property var cursorThemes: []
    readonly property string cursorConfig: `${s.cursorTheme} ${s.cursorSize}`

    function set(key: string, value: var): void {
        Config.state[key] = value;
    }

    function reset(keys: var): void {
        for (const k of keys ?? Object.keys(defaults))
            Config.state[k] = defaults[k];
    }

    onHyprConfigChanged: apply.restart()
    onHyprAnimationsChanged: apply.restart()
    onHyprGlassChanged: apply.restart()
    onCursorConfigChanged: applyCursor.restart()

    Timer {
        id: applyCursor

        interval: 150
        onTriggered: {
            if (!Config.ready || root.s.cursorTheme === "")
                return;
            // Le nom du thème va dans du Lua : échappé ici, jamais collé dans le code
            const lua = v => `"${String(v).replace(/\\/g, "\\\\").replace(/"/g, '\\"').replace(/\n/g, "\\n")}"`;
            Quickshell.execDetached(["hyprctl", "dispatch", `function() hl.env("XCURSOR_THEME", ${lua(root.s.cursorTheme)}); hl.env("XCURSOR_SIZE", "${Math.round(root.s.cursorSize)}") end`]);
            Quickshell.execDetached(["sh", "-c", `hyprctl setcursor "$1" "$2"
gsettings set org.gnome.desktop.interface cursor-theme "$1"
gsettings set org.gnome.desktop.interface cursor-size "$2"
mkdir -p "$HOME/.icons/default"
printf '[Icon Theme]\nInherits=%s\n' "$1" > "$HOME/.icons/default/index.theme"`, "sh", root.s.cursorTheme, String(root.s.cursorSize)]);
        }
    }

    Process {
        running: true
        command: ["sh", "-c", "for d in /usr/share/icons \"$HOME/.local/share/icons\" \"$HOME/.icons\"; do for c in \"$d\"/*/cursors; do [ -d \"$c\" ] && basename \"$(dirname \"$c\")\"; done; done | sort -u"]
        stdout: StdioCollector {
            onStreamFinished: root.cursorThemes = text.split("\n").filter(t => t !== "" && t !== "default" && !t.endsWith("-Right"))
        }
    }

    // Regroupe les changements pendant un glissement de slider
    Timer {
        id: apply

        interval: 120
        onTriggered: {
            if (Config.ready) {
                Quickshell.execDetached(["hyprctl", "dispatch", `function() ${root.hyprConfig}\n${root.hyprAnimations}\n${root.hyprGlass} end`]);
                Quickshell.execDetached(["sh", Quickshell.shellPath("tools/apply-app-opacity.sh"), String(root.appTransparency)]);
            }
        }
    }

    Connections {
        target: Config

        function onReadyChanged(): void {
            apply.restart();
            applyCursor.restart();
        }
    }

    Connections {
        target: Hyprland

        function onRawEvent(event: HyprlandEvent): void {
            if (event.name === "configreloaded")
                apply.restart();
        }
    }
}

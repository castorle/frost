-- frost : raccourcis clavier et souris.
--
-- Les actions du shell passent par des raccourcis globaux « frost:<action> », reçus
-- par les GlobalShortcut de services/Shortcuts.qml : aucun processus lancé, réaction
-- immédiate. Les descriptions « Catégorie: texte » (Général, Fenêtres, Workspaces,
-- Outils) alimentent la liste des raccourcis du lanceur : pas de liste tenue à la main.
--
-- AZERTY : chiffres, « . », « / », « - » et « = » sont liés par touche physique
-- (code:N, mêmes touches qu'en QWERTY), car leurs caractères demandent Maj.
-- Hyprland déclenche tous les raccourcis qui correspondent à une touche : un caractère
-- lié par son nom (« Apostrophe ») ne doit pas tomber, en AZERTY ou en QWERTY, sur une
-- touche déjà liée par son code.

local function shell(action)
    return hl.dsp.global("frost:" .. action)
end

local exec = hl.dsp.exec_cmd

--##! Général

-- Super seul : lanceur. Armé à l'appui, déclenché au relâchement. Hyprland ne déclenche
-- un relâchement que si Super est la dernière touche pressée (Super + T n'ouvre donc
-- rien), et l'armement expire au bout d'une demi-seconde (Super maintenu pour
-- déplacer une fenêtre à la souris).
local super_tap = { armed = false, gen = 0 }

local function super_down()
    super_tap.armed = true
    super_tap.gen = super_tap.gen + 1
    local gen = super_tap.gen
    hl.timer(function()
        if super_tap.gen == gen then super_tap.armed = false end
    end, { timeout = 500, type = "oneshot" })
end

local function super_up()
    if not super_tap.armed then return end
    super_tap.armed = false
    -- Envoyé depuis un relâchement, le raccourci global arrive au shell comme
    -- « relâché » : action dédiée qui réagit à l'appui comme au relâchement
    hl.dispatch(shell("launcherTap"))
end

hl.bind("SUPER + SUPER_L", super_down, { non_consuming = true, description = "Général: Lanceur (Super seul)" })
hl.bind("SUPER_L", super_up, { release = true, ignore_mods = true, non_consuming = true })
hl.bind("SUPER + R", shell("launcher"), { description = "Général: Lanceur" })
hl.bind("SUPER + A", shell("controlCenter"), { description = "Général: Centre de contrôle" })
hl.bind("SUPER + Escape", shell("session"), { description = "Général: Menu session" })
hl.bind("CTRL + ALT + Delete", shell("session"), { description = "Général: Menu session" })
-- Directement au shell (sans passer par logind et hypridle) : verrouillage immédiat.
-- Une seconde après, si le shell ne dit pas être verrouillé (figé, arrêté, raccourcis
-- coupés par un autre shell), hyprlock prend le relais, comme pour hypridle. Un
-- verrouillage déjà tenu par le shell refuse hyprlock (ext-session-lock) : jamais deux.
hl.bind("SUPER + L", function()
    hl.dispatch(shell("lock"))
    hl.timer(function()
        hl.exec_cmd("sh -c 'timeout 2 qs -c frost ipc call lock state 2>/dev/null | grep -qx -e locked -e locking || pidof hyprlock >/dev/null || exec hyprlock -c \"$0\"' '" .. (FROST .. "/hypr/hyprlock.conf"):gsub("'", "'\\''") .. "'")
    end, { timeout = 1000, type = "oneshot" })
end, { description = "Général: Verrouiller" })
hl.bind("SUPER + SHIFT + L", exec("systemctl suspend"), { locked = true, description = "Général: Mettre en veille" })
hl.bind("CTRL + SHIFT + ALT + SUPER + Delete", exec("systemctl poweroff"))
hl.bind("SUPER + F1", shell("keybinds"), { description = "Général: Raccourcis clavier" })
-- « ! » en AZERTY, « / » en QWERTY (pas aussi « SUPER + Slash » : en QWERTY, les deux
-- raccourcis partiraient ensemble, ouvrant puis refermant la liste)
hl.bind("SUPER + code:61", shell("keybinds"))
hl.bind("SUPER + I", shell("settings"), { description = "Général: Paramètres" })
-- SIGKILL : un arrêt propre de Quickshell 0.3.2 peut planter et relancer l'ancien shell.
-- Avant, en un appel (1 s au plus si le shell est figé) : enregistrement d'écran arrêté
-- (sinon gpu-screen-recorder, orphelin, filmerait sans fin) et temps d'écran écrit.
hl.bind("CTRL + SUPER + R", exec("timeout 1 qs -c frost ipc call shell prepareRestart; pkill -KILL -f '^(qs -c frost|/usr/bin/quickshell)$'; sleep 0.3; qs -c frost"), { description = "Général: Redémarrer le shell" })

-- Applis choisies dans Paramètres → Applis (FROST_APPS : hyprland.lua, puis le fichier
-- généré par le shell), lues à l'appui : un changement s'applique sans recharger.
-- Par défaut Thunar (GTK) plutôt que Dolphin : il suit les couleurs de frost.
local function app(role)
    return function() hl.exec_cmd(FROST_APPS[role]) end
end

hl.bind("SUPER + T", app("terminal"), { description = "Général: Terminal" })
hl.bind("SUPER + Return", app("terminal"))
hl.bind("CTRL + ALT + T", app("terminal"))
hl.bind("SUPER + E", app("files"), { description = "Général: Fichiers" })
hl.bind("SUPER + W", app("browser"), { description = "Général: Navigateur" })
hl.bind("SUPER + C", app("editor"), { description = "Général: Éditeur de code" })
hl.bind("CTRL + SUPER + V", exec("pavucontrol-qt"), { description = "Général: Mixeur de volume" })
-- Moniteur de KDE s'il est installé, sinon btop (installé et thémé par install.sh) dans
-- le terminal choisi ; testé à l'appui, sans lancer de processus
hl.bind("CTRL + SHIFT + Escape", function()
    local f = io.open("/usr/bin/plasma-systemmonitor")
    if f then
        f:close()
        hl.exec_cmd("plasma-systemmonitor --page-name Processes")
    else
        -- Même règle que services/Prefs.qml (commandOf) : kitty et foot sans « -e »
        local term = FROST_APPS.terminal
        local direct = term:match("^kitty%f[%W]") or term:match("^foot%f[%W]") or term:match("^footclient%f[%W]")
        hl.exec_cmd(term .. (direct and " btop" or " -e btop"))
    end
end, { description = "Général: Moniteur système" })

-- Alt + Maj : AZERTY <-> QWERTY, au relâchement, quel que soit l'ordre des touches.
-- Hyprland ne déclenche un raccourci au relâchement que si la touche relâchée est la
-- dernière pressée : Maj + Alt + Tab, ou Alt + Maj + une touche dans une appli, ne
-- changent donc pas le clavier. La bascule est armée quand la seconde touche est
-- pressée, et oubliée au bout d'une seconde.
local layout_chord = { armed = false, gen = 0 }

local function arm_layout_switch()
    layout_chord.armed = true
    layout_chord.gen = layout_chord.gen + 1
    local gen = layout_chord.gen
    hl.timer(function()
        if layout_chord.gen == gen then layout_chord.armed = false end
    end, { timeout = 1000, type = "oneshot" })
end

local function release_layout_switch()
    if not layout_chord.armed then return end
    layout_chord.armed = false
    hl.dispatch(exec("hyprctl switchxkblayout all next"))
end

hl.bind("ALT + SHIFT_L", arm_layout_switch, { non_consuming = true, description = "Général: AZERTY / QWERTY (Alt + Maj)" })
hl.bind("SHIFT + ALT_L", arm_layout_switch, { non_consuming = true })
hl.bind("SHIFT_L", release_layout_switch, { release = true, ignore_mods = true, non_consuming = true })
hl.bind("ALT_L", release_layout_switch, { release = true, ignore_mods = true, non_consuming = true })

--##! Fenêtres

hl.bind("SUPER + Q", hl.dsp.window.close(), { description = "Fenêtres: Fermer" })
hl.bind("SUPER + SHIFT + ALT + Q", exec("hyprctl kill"), { description = "Fenêtres: Forcer la fermeture (clic)" })
hl.bind("SUPER + F", hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }), { description = "Fenêtres: Plein écran" })
hl.bind("SUPER + ALT + F", hl.dsp.window.fullscreen_state({ internal = 0, client = 3, action = "toggle" }))
hl.bind("SUPER + SHIFT + Space", hl.dsp.window.float({ action = "toggle" }), { description = "Fenêtres: Flottant / tuilé" })
hl.bind("SUPER + ALT + Space", hl.dsp.window.float({ action = "toggle" }))
hl.bind("SUPER + P", hl.dsp.window.pin(), { description = "Fenêtres: Épingler sur tous les workspaces" })
hl.bind("SUPER + mouse:272", hl.dsp.window.drag(), { mouse = true, description = "Fenêtres: Déplacer" })
hl.bind("SUPER + mouse:274", hl.dsp.window.drag(), { mouse = true })
hl.bind("SUPER + mouse:273", hl.dsp.window.resize(), { mouse = true, description = "Fenêtres: Redimensionner" })
-- Séparation des tuiles. Pas « ; » et « ' » (raccourcis d'end-4) : en AZERTY, « ' » est
-- la touche 4, qui changeait aussi de workspace, et la touche QWERTY « ; » est M (musique)
hl.bind("SUPER + ALT + Left", hl.dsp.layout("splitratio -0.1"), { repeating = true, description = "Fenêtres: Déplacer la séparation des tuiles" })
hl.bind("SUPER + ALT + Right", hl.dsp.layout("splitratio +0.1"), { repeating = true, description = "Fenêtres: Déplacer la séparation des tuiles" })
-- Sélecteur visuel : le shell prend le clavier et valide au relâchement d'Alt
hl.bind("ALT + TAB", shell("switcherNext"), { repeating = true, description = "Fenêtres: Changer de fenêtre" })
hl.bind("SHIFT + ALT + TAB", shell("switcherPrev"), { repeating = true, description = "Fenêtres: Changer de fenêtre (arrière)" })

local arrows = { Left = "l", Right = "r", Up = "u", Down = "d" }
for key, dir in pairs(arrows) do
    hl.bind("SUPER + " .. key, hl.dsp.focus({ direction = dir }))
    hl.bind("SUPER + SHIFT + " .. key, hl.dsp.window.move({ direction = dir }))
end
hl.bind("SUPER + BracketLeft", hl.dsp.focus({ direction = "l" }))
hl.bind("SUPER + BracketRight", hl.dsp.focus({ direction = "r" }))

--##! Workspaces

-- Rangée du haut (AZERTY : & é " ' ( - è _ ç à) et pavé numérique
local numpad = { 87, 88, 89, 83, 84, 85, 79, 80, 81, 90 }
for i = 1, 10 do
    local top = "code:" .. (9 + i)
    local pad = "code:" .. numpad[i]
    local shown = i <= 6
    hl.bind("SUPER + " .. top, hl.dsp.focus({ workspace = i }), shown and { description = "Workspaces: Aller au workspace " .. i } or nil)
    hl.bind("SUPER + SHIFT + " .. top, hl.dsp.window.move({ workspace = i }), shown and { description = "Workspaces: Envoyer la fenêtre sur " .. i } or nil)
    hl.bind("SUPER + ALT + " .. top, hl.dsp.window.move({ workspace = i, follow = false }))
    hl.bind("SUPER + " .. pad, hl.dsp.focus({ workspace = i }))
    hl.bind("SUPER + ALT + " .. pad, hl.dsp.window.move({ workspace = i, follow = false }))
end

-- Voisins : molette, Page préc. / suiv., Ctrl + flèches
for key, ws in pairs({
    ["SUPER + mouse_down"] = "+1", ["SUPER + mouse_up"] = "-1",
    ["CTRL + SUPER + mouse_down"] = "r+1", ["CTRL + SUPER + mouse_up"] = "r-1",
    ["SUPER + Page_Down"] = "r+1", ["SUPER + Page_Up"] = "r-1",
    ["CTRL + SUPER + Right"] = "r+1", ["CTRL + SUPER + Left"] = "r-1",
    ["CTRL + SUPER + ALT + Right"] = "m+1", ["CTRL + SUPER + ALT + Left"] = "m-1",
    ["CTRL + SUPER + BracketRight"] = "+1", ["CTRL + SUPER + BracketLeft"] = "-1",
}) do
    hl.bind(key, hl.dsp.focus({ workspace = ws }))
end
for key, ws in pairs({
    ["SUPER + SHIFT + mouse_down"] = "r+1", ["SUPER + SHIFT + mouse_up"] = "r-1",
    ["SUPER + ALT + mouse_down"] = "r+1", ["SUPER + ALT + mouse_up"] = "r-1",
    ["SUPER + SHIFT + Page_Down"] = "r+1", ["SUPER + SHIFT + Page_Up"] = "r-1",
    ["SUPER + ALT + Page_Down"] = "r+1", ["SUPER + ALT + Page_Up"] = "r-1",
    ["CTRL + SUPER + SHIFT + Right"] = "r+1", ["CTRL + SUPER + SHIFT + Left"] = "r-1",
}) do
    hl.bind(key, hl.dsp.window.move({ workspace = ws }))
end

-- Workspaces spéciaux
hl.bind("SUPER + M", hl.dsp.workspace.toggle_special("music"), { description = "Workspaces: Musique" })
hl.bind("SUPER + D", hl.dsp.workspace.toggle_special("chat"), { description = "Workspaces: Discussion" })
hl.bind("SUPER + N", hl.dsp.workspace.toggle_special("notes"), { description = "Workspaces: Notes" })
hl.bind("SUPER + S", hl.dsp.workspace.toggle_special("special"), { description = "Workspaces: Brouillon" })
hl.bind("CTRL + SUPER + S", hl.dsp.workspace.toggle_special("special"))
hl.bind("SUPER + mouse:275", hl.dsp.workspace.toggle_special("special"))
hl.bind("SUPER + ALT + S", hl.dsp.window.move({ workspace = "special:special", follow = false }), { description = "Workspaces: Envoyer la fenêtre au brouillon" })

--##! Outils

hl.bind("SUPER + SHIFT + S", shell("captureRegion"), { description = "Outils: Capture de zone" })
hl.bind("SUPER + SHIFT + X", shell("captureText"), { description = "Outils: Copier le texte d'une zone (OCR)" })
hl.bind("Print", shell("captureScreen"), { description = "Outils: Capture de l'écran" })
hl.bind("CTRL + Print", shell("captureWindow"), { description = "Outils: Capture de la fenêtre active" })
hl.bind("SUPER + SHIFT + R", shell("recordToggle"), { description = "Outils: Démarrer / arrêter l'enregistrement" })
hl.bind("SUPER + V", shell("clipboard"), { description = "Outils: Historique du presse-papier" })
hl.bind("SUPER + Period", shell("emoji"), { description = "Outils: Emoji" })
hl.bind("SUPER + code:60", shell("emoji"))
hl.bind("SUPER + SHIFT + C", exec("hyprpicker -a"), { description = "Outils: Pipette (couleur copiée)" })
hl.bind("CTRL + SUPER + T", shell("wallpapers"), { description = "Outils: Fonds d'écran" })
hl.bind("CTRL + SUPER + ALT + T", shell("wallpaperRandom"), { description = "Outils: Fond d'écran aléatoire" })
hl.bind("CTRL + SUPER + SHIFT + D", shell("toggleDark"), { description = "Outils: Mode clair / sombre" })

-- Loupe : touches « = » et « - » de la rangée du haut (QWERTY), et pavé numérique
local function zoom(delta)
    return function()
        local z = hl.get_config("cursor:zoom_factor") + delta
        hl.config({ cursor = { zoom_factor = math.max(1.0, math.min(3.0, z)) } })
    end
end
hl.bind("SUPER + code:21", zoom(0.3), { repeating = true, description = "Outils: Zoom avant" })
hl.bind("SUPER + code:20", zoom(-0.3), { repeating = true, description = "Outils: Zoom arrière" })
hl.bind("SUPER + code:86", zoom(0.3), { repeating = true })
hl.bind("SUPER + code:82", zoom(-0.3), { repeating = true })

--##! Média, volume, luminosité (actifs même écran verrouillé)
-- L'OSD de frost réagit lui-même aux changements de volume.

local media = { locked = true }
local held = { locked = true, repeating = true }
local next_track = "playerctl next"
hl.bind("XF86AudioRaiseVolume", exec("wpctl set-volume @DEFAULT_AUDIO_SINK@ 2%+ -l 1.5"), held)
hl.bind("XF86AudioLowerVolume", exec("wpctl set-volume @DEFAULT_AUDIO_SINK@ 2%-"), held)
hl.bind("XF86AudioMute", exec("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), media)
hl.bind("XF86AudioMicMute", exec("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), media)
hl.bind("ALT + XF86AudioMute", exec("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), media)
hl.bind("SUPER + SHIFT + M", exec("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), media)
hl.bind("SUPER + ALT + M", exec("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), media)
hl.bind("XF86AudioPlay", exec("playerctl play-pause"), media)
hl.bind("XF86AudioPause", exec("playerctl play-pause"), media)
hl.bind("XF86AudioNext", exec(next_track), media)
hl.bind("XF86AudioPrev", exec("playerctl previous"), media)
hl.bind("SUPER + SHIFT + P", exec("playerctl play-pause"), media)
hl.bind("SUPER + SHIFT + N", exec(next_track), media)
hl.bind("SUPER + SHIFT + B", exec("playerctl previous"), media)
hl.bind("SUPER + SHIFT + ALT + mouse:276", exec(next_track))
hl.bind("SUPER + SHIFT + ALT + mouse:275", exec("playerctl previous"))
hl.bind("XF86MonBrightnessUp", shell("brightnessUp"), held)
hl.bind("XF86MonBrightnessDown", shell("brightnessDown"), held)

--##! Machines virtuelles : Super + Alt + F1 coupe / rétablit tous les raccourcis

hl.define_submap("virtual-machine", function()
    hl.bind("SUPER + ALT + F1", function()
        local current = hl.get_current_submap()
        if current == "virtual-machine" then
            hl.dispatch(exec("notify-send -a Hyprland 'Raccourcis rétablis'"))
            hl.dispatch(hl.dsp.submap("reset"))
        elseif current == "" then
            hl.dispatch(exec("notify-send -a Hyprland 'Raccourcis coupés' 'Super + Alt + F1 pour les rétablir'"))
            hl.dispatch(hl.dsp.submap("virtual-machine"))
        end
    end, { submap_universal = true })
end)

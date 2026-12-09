-- frost : règles de fenêtres, de workspaces et de couches.
-- Une seule règle par filtre : deux règles au même filtre ne s'additionnent pas
-- (seule l'une des deux est appliquée).

--##! Flou des fenêtres

-- Pas de flou par défaut : seules les applis thémées par frost sont en verre dépoli
-- (thèmes générés par matugen/config.toml). kitty, Vesktop et Zen ont un fond translucide
-- à eux ; les autres (Thunar : GTK 3 sans canal alpha sous Hyprland ; VSCodium, Obsidian,
-- Spotify : Electron / CEF) sont rendues légèrement translucides par Hyprland.
-- (les applis ne s'agrandissent pas seules non plus : un état restauré écraserait la tuile)
hl.window_rule({ match = { class = ".*" }, no_blur = true, suppress_event = "maximize" })
hl.window_rule({ match = { class = "^(kitty|thunar|[Tt]hunar|steam|vesktop|zen|codium|md\\.obsidian\\.Obsidian|obsidian|[Ss]potify)$" }, no_blur = false })
-- Motif global : services/Design.qml remplace cette règle selon « Transparence des applis »
frost_translucent_apps = "^(thunar|[Tt]hunar|steam|codium|md\\.obsidian\\.Obsidian|obsidian|[Ss]potify)$"
do
    local t = FROST_STATE.num("appTransparency", 0.08)
    _G.frostGlass = hl.window_rule({
        match = { class = frost_translucent_apps },
        opacity = string.format("%.2f %.2f", 1 - t, math.max(0.5, 1 - t - 0.06)),
    })
end

--##! Fenêtres flottantes

-- Toutes flottantes (Paramètres → Fenêtres) : règle à part (un autre filtre que « .* »
-- ci-dessus), remplacée en direct par services/Prefs.qml
if FROST_STATE.bool("floatDefault", false) then
    _G.frostFloat = hl.window_rule({ match = { class = "^.*$" }, float = true })
end

local function floating(match, extra)
    local rule = { match = match, float = true, center = true }
    for k, v in pairs(extra or {}) do rule[k] = v end
    hl.window_rule(rule)
end

local medium = { size = { "(monitor_w*0.45)", "(monitor_h*0.45)" } }
local large = { size = { "(monitor_w*0.60)", "(monitor_h*0.65)" } }

-- Sélecteurs de fichiers et boîtes de dialogue
floating({ title = "^(Open File|Select a File|Open Folder|Save As|Library|File Upload)(.*)$" })
floating({ title = "^(.*)(wants to save|wants to open)$" })
floating({ title = "^(Choose wallpaper)(.*)$" }, large)
floating({ class = "org.freedesktop.impl.portal.desktop.kde" }, large)
-- Réglages
floating({ class = "^(pavucontrol|org\\.pulseaudio\\.pavucontrol|com\\.saivert\\.pwvucontrol|nm-connection-editor|Zotero)$" }, medium)
floating({ class = "^(blueberry\\.py|guifetch)$" })
floating({ class = ".*plasmawindowed.*" })
floating({ class = "kcm_.*" })
floating({ class = ".*bluedevilwizard" })
-- Mise à jour du système lancée par frost (paru dans kitty)
floating({ title = "^(Mise à jour du système)$" }, { size = { "(monitor_w*0.5)", "(monitor_h*0.6)" } })
-- Éditeur de captures (satty)
floating({ class = "^(com\\.gabm\\.satty)$" })

-- Image dans l'image : petite, en bas à droite, sur tous les workspaces
hl.window_rule({
    match = { title = "^([Pp]icture[-\\s]?[Ii]n[-\\s]?[Pp]icture)(.*)$" },
    float = true,
    pin = true,
    keep_aspect_ratio = true,
    move = { "(monitor_w*0.73)", "(monitor_h*0.72)" },
    size = { "(monitor_w*0.25)", "(monitor_h*0.25)" },
})
-- Bandeau de partage d'écran : épinglé en bas au centre
hl.window_rule({
    match = { title = ".*is sharing (a window|your screen).*" },
    float = true,
    pin = true,
    move = { "(monitor_w*.5-window_w*.5)", "(monitor_h-window_h-12)" },
})

--##! Tuiles

-- Pas d'ombre sous les tuiles (rendu moins coûteux)
hl.window_rule({ match = { float = 0 }, no_shadow = true })

--##! Jeux : image envoyée sans attendre la synchro (moins de latence)

hl.window_rule({ match = { class = "^(steam_app).*" }, immediate = true })
hl.window_rule({ match = { title = ".*\\.exe" }, immediate = true })
hl.window_rule({ match = { title = ".*minecraft.*" }, immediate = true })

--##! Workspaces spéciaux : applis envoyées automatiquement

local function to_special(class_pattern, name)
    hl.window_rule({ match = { class = class_pattern }, workspace = "special:" .. name .. " silent" })
end

to_special("^([Ss]potify|feishin|tidal-hifi|com\\.github\\.th_ch\\.youtube_music)$", "music")
to_special("^(vesktop|discord|[Ww]eb[Cc]ord|org\\.telegram\\.desktop|[Ss]ignal)$", "chat")
to_special("^(obsidian|md\\.obsidian\\.Obsidian|[Nn]otion|notion-app)$", "notes")

hl.workspace_rule({ workspace = "special:special", gaps_out = 30 })

--##! Couches

-- Surfaces de frost :
-- - xray = false : elles floutent ce qui se trouve réellement derrière elles ;
-- - no_anim : frost anime ses surfaces lui-même. Pendant une animation de couche,
--   Hyprland floute tout le rectangle de la fenêtre (marges d'ombre comprises), et le
--   fondu d'apparition du fond d'écran peut rester bloqué à une opacité nulle s'il
--   démarre sous une fenêtre en plein écran (jeu).
hl.layer_rule({ match = { namespace = "^frost-" }, xray = false, no_anim = true })
-- Sélection de zone (slurp) et pipette : immédiates
hl.layer_rule({ match = { namespace = "^(selection|hyprpicker|noanim)$" }, no_anim = true })

-- frost : configuration Hyprland complète, sans dépendance aux dots d'end-4.
-- Chargée par ~/.config/hypr/hyprland.lua (une ligne, écrite par install.sh).
--
-- Priorité au temps de démarrage et à la latence :
-- - aucun processus lancé pendant la lecture de la config (elle bloque Hyprland) ;
-- - au démarrage, seulement ce qui sert : le shell d'abord, puis veille et presse-papier ;
-- - réglages de design lus dans state.json dès le départ : les fenêtres ont tout de
--   suite leur arrondi, leurs espacements et leurs animations, sans saut quand le
--   shell les réapplique (services/Design.qml).

local HOME = os.getenv("HOME")
FROST = HOME .. "/.config/quickshell/frost"
local HYPR = FROST .. "/hypr"
-- Fichiers écrits par le shell (Paramètres) : hyprland.lua (écrans, applis), hypridle.conf.
-- XDG_STATE_HOME vide vaut absent (spécification XDG ; « "" » est vrai en Lua)
local xdg_state = os.getenv("XDG_STATE_HOME")
local STATE = (xdg_state ~= nil and xdg_state ~= "" and xdg_state or HOME .. "/.local/state") .. "/frost"

local function exists(path)
    local f = io.open(path)
    if f then f:close() end
    return f ~= nil
end

-- Argument de shell entre apostrophes (valeurs lues dans state.json)
local function shq(s)
    return "'" .. (tostring(s):gsub("'", "'\\''")) .. "'"
end

--##! État du shell (config/state.json)

-- Petit décodeur JSON (sans processus, pendant la lecture de la config) : seules les
-- clés de premier niveau sont lues, jamais une clé du même nom dans un objet imbriqué
-- (monitors.<écran>.mode…). Fichier illisible : valeurs par défaut.
local function json_decode(s)
    local i = 1
    local value
    local function ws()
        i = s:find("[^ \t\r\n]", i) or #s + 1
    end
    local function fail()
        error("JSON invalide à la position " .. i, 0)
    end
    local esc = { b = "\b", f = "\f", n = "\n", r = "\r", t = "\t" }
    -- utf8.char n'existe pas dans LuaJIT : encodage à la main
    local function char(cp)
        if utf8 then return utf8.char(cp) end
        if cp < 0x80 then return string.char(cp) end
        if cp < 0x800 then return string.char(0xC0 + math.floor(cp / 0x40), 0x80 + cp % 0x40) end
        if cp < 0x10000 then
            return string.char(0xE0 + math.floor(cp / 0x1000), 0x80 + math.floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40)
        end
        return string.char(0xF0 + math.floor(cp / 0x40000), 0x80 + math.floor(cp / 0x1000) % 0x40, 0x80 + math.floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40)
    end
    local function str()
        local out = {}
        i = i + 1
        while true do
            local c = s:sub(i, i)
            if c == "" then fail() end
            if c == '"' then
                i = i + 1
                return table.concat(out)
            elseif c == "\\" then
                local e = s:sub(i + 1, i + 1)
                if e == "u" then
                    local cp = tonumber(s:sub(i + 2, i + 5), 16) or fail()
                    i = i + 6
                    -- Paire de substitution UTF-16 (emoji…)
                    if cp >= 0xD800 and cp <= 0xDBFF and s:sub(i, i + 1) == "\\u" then
                        local lo = tonumber(s:sub(i + 2, i + 5), 16)
                        if lo and lo >= 0xDC00 and lo <= 0xDFFF then
                            cp = 0x10000 + (cp - 0xD800) * 0x400 + (lo - 0xDC00)
                            i = i + 6
                        end
                    end
                    out[#out + 1] = char(cp)
                else
                    out[#out + 1] = esc[e] or e
                    i = i + 2
                end
            else
                local j = s:find('["\\]', i) or #s + 1
                out[#out + 1] = s:sub(i, j - 1)
                i = j
            end
        end
    end
    local function list(close, item)
        i = i + 1
        ws()
        if s:sub(i, i) == close then
            i = i + 1
            return
        end
        while true do
            item()
            ws()
            local c = s:sub(i, i)
            i = i + 1
            if c == close then return end
            if c ~= "," then fail() end
            ws()
        end
    end
    function value()
        ws()
        local c = s:sub(i, i)
        if c == "{" then
            local t = {}
            list("}", function()
                if s:sub(i, i) ~= '"' then fail() end
                local k = str()
                ws()
                if s:sub(i, i) ~= ":" then fail() end
                i = i + 1
                t[k] = value()
            end)
            return t
        elseif c == "[" then
            local t = {}
            list("]", function() t[#t + 1] = value() end)
            return t
        elseif c == '"' then
            return str()
        elseif s:sub(i, i + 3) == "true" then
            i = i + 4
            return true
        elseif s:sub(i, i + 4) == "false" then
            i = i + 5
            return false
        elseif s:sub(i, i + 3) == "null" then
            i = i + 4
            return nil
        end
        local n = s:match("^%-?%d+%.?%d*[eE]?[%+%-]?%d*", i)
        if not n or n == "" then fail() end
        i = i + #n
        return tonumber(n) or fail()
    end
    local v = value()
    ws()
    if i <= #s then fail() end
    return v
end

local state = {}
FROST_STATE_ERROR = nil
do
    local f = io.open(FROST .. "/config/state.json")
    if f then
        local ok, v = pcall(json_decode, f:read("*a"))
        f:close()
        if ok and type(v) == "table" then
            state = v
        else
            -- Pas de processus pendant la lecture : notification ensuite (notify_errors)
            FROST_STATE_ERROR = tostring(v)
        end
    end
end

local function read_json(path)
    local f = io.open(path)
    if not f then return nil end
    local ok, v = pcall(json_decode, f:read("*a"))
    f:close()
    return ok and v or nil
end

local function num(key, default)
    local v = state[key]
    return type(v) == "number" and v or default
end

local function bool(key, default)
    local v = state[key]
    if type(v) == "boolean" then return v end
    return default
end

local function str(key, default)
    local v = state[key]
    return type(v) == "string" and v or default
end

FROST_STATE = { num = num, bool = bool, str = str }

-- Mode courant sans effets (config/modes.json : « "effects": false », mode Éco) : flou
-- et animations coupés dès le démarrage, comme le fait ensuite services/Design.qml
FROST_LOW_FX = false
do
    local modes, current = read_json(FROST .. "/config/modes.json"), str("mode", "")
    if type(modes) == "table" and current ~= "" then
        for _, list in pairs(modes) do
            for _, m in ipairs(type(list) == "table" and list or {}) do
                if type(m) == "table" and m.id == current and m.effects == false then
                    FROST_LOW_FX = true
                end
            end
        end
    end
end

--##! Environnement

local cursor = str("cursorTheme", "macOS")
local cursorSize = tostring(math.floor(num("cursorSize", 24)))

hl.env("XCURSOR_THEME", cursor)
hl.env("XCURSOR_SIZE", cursorSize)
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("XDG_MENU_PREFIX", "plasma-")
hl.env("XDG_DATA_DIRS", HOME .. "/.local/share/flatpak/exports/share:/var/lib/flatpak/exports/share:/usr/local/share:/usr/share:" .. (os.getenv("XDG_DATA_DIRS") or ""))
-- Applis Qt aux couleurs de frost : qt6ct-kde (schéma « Frost » généré par matugen).
-- Le qt6ct d'origine laisse les applis KDE en clair, texte illisible : thème KDE sinon.
-- Test d'un fichier du paquet plutôt que pacman (pas de processus pendant la lecture).
hl.env("QT_QPA_PLATFORMTHEME", exists("/usr/share/licenses/qt6ct-kde/LICENSE") and "qt6ct" or "kde")
-- Qt Wayland signale chaque passage du focus clavier d'un champ de texte à l'autre entre
-- surfaces du shell (« Trying to disable … but … is focused ») : bruit sans effet, coupé.
-- De même, KConfig (qt6ct-kde) ne sait pas surveiller le schéma Frost.colors par son
-- chemin et le répète au lancement de chaque appli Qt.
hl.env("QT_LOGGING_RULES", "qt.qpa.wayland.textinput.warning=false;kf.config.core.warning=false")

--##! Écran, clavier, souris (Paramètres → Écran, Clavier et souris)

-- Par défaut ; les écrans réglés dans Paramètres suivent (fichier généré, plus bas)
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })

hl.config({
    input = {
        -- Dispositions de Paramètres → Clavier (AZERTY puis QWERTY par défaut),
        -- Alt + Maj pour passer à la suivante (keybinds.lua)
        kb_layout = str("kbLayout", "fr,us"),
        kb_variant = str("kbVariant", ","),
        kb_options = str("kbOptions", ""),
        numlock_by_default = true,
        repeat_delay = 250,
        repeat_rate = 35,
        -- Focus : suit la souris (1) ou au clic (0), Paramètres → Fenêtres
        follow_mouse = str("focusMode", "mouse") == "click" and 0 or 1,
        off_window_axis_events = 2,
        sensitivity = num("mouseSensitivity", 0),
        accel_profile = str("mouseAccel", "adaptive"),
        natural_scroll = bool("mouseNatural", false),
        touchpad = {
            natural_scroll = bool("touchpadNatural", true),
            disable_while_typing = bool("touchpadDwt", true),
            tap_to_click = bool("touchpadTap", true),
            clickfinger_behavior = true,
            scroll_factor = num("touchpadScroll", 0.7),
        },
    },
    gestures = {
        workspace_swipe_distance = 700,
        workspace_swipe_cancel_ratio = 0.2,
        workspace_swipe_min_speed_to_force = 5,
        workspace_swipe_direction_lock = true,
        workspace_swipe_direction_lock_threshold = 10,
        workspace_swipe_create_new = true,
    },
    binds = {
        scroll_event_delay = 0,
        hide_special_on_workspace_change = true,
    },
    cursor = {
        zoom_factor = 1,
        zoom_rigid = false,
        zoom_disable_aa = true,
        hotspot_padding = 1,
    },
    xwayland = {
        force_zero_scaling = true,
    },
})

-- Pavé tactile (portable)
hl.gesture({ fingers = 3, direction = "swipe", action = "move" })
hl.gesture({ fingers = 3, direction = "pinch", action = "fullscreen" })
hl.gesture({ fingers = 4, direction = "horizontal", action = "workspace" })

--##! Apparence (valeurs de state.json, réappliquées ensuite par services/Design.qml)

hl.config({
    general = {
        gaps_in = num("gapsIn", 4),
        gaps_out = num("gapsOut", 5),
        gaps_workspaces = 50,
        border_size = num("borderSize", 1),
        col = {
            active_border = "rgba(7fe3c0cc)",
            inactive_border = "rgba(ffffff14)",
        },
        resize_on_border = true,
        layout = str("layoutMode", "dwindle"),
        no_focus_fallback = true,
        -- Seulement pour la règle « immediate » (jeux) : pas de déchirure ailleurs
        allow_tearing = true,
        snap = {
            enabled = true,
            window_gap = 4,
            monitor_gap = 5,
            respect_gaps = true,
        },
    },
    decoration = {
        rounding = num("windowRounding", 14),
        rounding_power = 2.5,
        blur = {
            enabled = not FROST_LOW_FX,
            -- xray : les fenêtres floutent seulement le fond d'écran, calculé une fois
            -- (moins de travail GPU) ; les surfaces frost, elles, floutent ce qui est
            -- réellement derrière (règle de couche dans rules.lua)
            xray = true,
            special = false,
            new_optimizations = true,
            size = num("blurSize", 10),
            passes = num("blurPasses", 3),
            brightness = 1,
            noise = 0.05,
            contrast = 0.89,
            vibrancy = 0.5,
            vibrancy_darkness = 0.5,
            popups = false,
            input_methods = true,
            input_methods_ignorealpha = 0.8,
        },
        shadow = {
            enabled = true,
            range = 20,
            offset = { 0, 2 },
            render_power = 4,
            color = "rgba(00000020)",
        },
        dim_inactive = true,
        dim_strength = 0.05,
        dim_special = 0.2,
    },
    dwindle = {
        preserve_split = true,
        smart_split = false,
        smart_resizing = false,
    },
    misc = {
        -- Avant le premier fond : sombre du thème au lieu du gris d'Hyprland
        background_color = "rgb(101417)",
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        -- Fréquence variable : 0 coupée, 1 toujours, 2 plein écran seulement
        vrr = num("vrr", 0),
        mouse_move_enables_dpms = true,
        key_press_enables_dpms = true,
        animate_manual_resizes = false,
        animate_mouse_windowdragging = false,
        enable_swallow = false,
        on_focus_under_fullscreen = 2,
        allow_session_lock_restore = true,
        session_lock_xray = true,
        initial_workspace_tracking = false,
        focus_on_activate = true,
    },
    -- Jeux en plein écran : image envoyée directement à l'écran, sans composition
    -- (moins de latence et de travail GPU ; 2 = seulement pour les contenus de type jeu)
    render = {
        direct_scanout = 2,
    },
})

-- Animations : config/animations.json (source unique, aussi lue par services/Design.qml),
-- vitesse Hyprland en dixièmes de seconde, multipliée par « Vitesse des animations ».
-- Coupées, avec le flou, dans un mode sans effets (Éco).
local speed = num("animSpeed", 1)
hl.config({ animations = { enabled = bool("animations", true) and not FROST_LOW_FX } })
do
    local defs = read_json(FROST .. "/config/animations.json")
    if type(defs) == "table" then
        for name, pts in pairs(defs.curves or {}) do
            hl.curve(name, { type = "bezier", points = pts })
        end
        for _, a in ipairs(defs.animations or {}) do
            hl.animation({ leaf = a[1], enabled = true, speed = a[2] * speed / 100, bezier = a[3], style = a[4] })
        end
    end
end

--##! Démarrage

-- Applis des raccourcis (keybinds.lua) et lancées à l'ouverture de session ; remplacées
-- par le fichier généré (Paramètres → Applis)
FROST_APPS = { terminal = "kitty", browser = "zen-browser", files = "thunar", editor = "codium" }
FROST_AUTOSTART = {}

-- Erreurs de lecture (state.json, fichiers chargés plus bas) : signalées une fois la config
-- lue, jamais pendant (elle bloque Hyprland). Au démarrage, quelques secondes après le
-- shell : une notification envoyée avant lui ferait démarrer par D-Bus le serveur de
-- notifications de Plasma, qui prendrait sa place. Au rechargement, tout de suite, mais
-- seulement une fois la session démarrée (marqueur de hyprland.start, par instance de
-- Hyprland : l'état Lua ne survit pas à un rechargement)
local started_mark = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/frost-hyprland-" .. (os.getenv("HYPRLAND_INSTANCE_SIGNATURE") or "")
local config_errors = {}
if FROST_STATE_ERROR then
    config_errors[#config_errors + 1] = "state.json illisible, réglages par défaut : " .. FROST_STATE_ERROR
end

local function notify_errors(delay)
    for _, msg in ipairs(config_errors) do
        hl.exec_cmd("sh -c " .. shq("sleep " .. delay .. "; notify-send -a frost -i dialog-warning -u critical 'Config Hyprland' \"$0\"") .. " " .. shq(msg))
    end
end

hl.on("config.reloaded", function()
    if exists(started_mark) then notify_errors(0) end
end)

hl.on("hyprland.start", function()
    -- Le shell d'abord : barre et fond d'écran le plus tôt possible
    hl.exec_cmd("qs -c frost")
    local mark = io.open(started_mark, "w")
    if mark then mark:close() end
    hl.exec_cmd("hyprctl setcursor " .. shq(cursor) .. " " .. cursorSize)
    -- Variables de session (thème Qt, curseur…) pour les applis lancées par D-Bus et
    -- les portails. Hyprland transmet déjà WAYLAND_DISPLAY et XDG_CURRENT_DESKTOP.
    hl.exec_cmd("dbus-update-activation-environment --systemd --all")
    -- Délais de Paramètres → Veille (services/Idle.qml), sinon ceux du dépôt
    local idle = STATE .. "/hypridle.conf"
    hl.exec_cmd("hypridle -c " .. shq(exists(idle) and idle or HYPR .. "/hypridle.conf"))
    -- Historique du presse-papier ; le shell est prévenu à chaque copie.
    -- Mêmes commandes que services/Clipboard.qml, qui les relance quand le réglage change.
    if bool("clipHistory", true) then
        -- Copie marquée secrète par un gestionnaire de mots de passe (KeePassXC, Firefox…) :
        -- jamais gardée dans l'historique
        -- Copie faite par frost lui-même d'un secret (mot de passe Wi-Fi) : marqueur
        -- posé le temps de la copie (services/Network.qml). Le shell n'est prévenu (un
        -- processus qs) que si l'historique est affiché (marqueur frost-clip-view)
        local store = "[ -e $XDG_RUNTIME_DIR/frost-clip-secret ] && exit 0; wl-paste --list-types | grep -qxE '(application/)?x-kde-passwordManagerHint' && exit 0; cliphist -max-items " .. math.floor(num("clipMax", 750)) .. " store && [ -e $XDG_RUNTIME_DIR/frost-clip-view ] && exec qs -c frost ipc call cliphistService update; exit 0"
        hl.exec_cmd("wl-paste --type text --watch sh -c \"" .. store .. "\"")
        hl.exec_cmd("wl-paste --type image --watch sh -c \"" .. store .. "\"")
    end
    -- Après le démarrage du shell, qui reçoit les notifications
    notify_errors(3)
    for _, cmd in ipairs(FROST_AUTOSTART) do
        hl.exec_cmd(cmd)
    end
end)

dofile(HYPR .. "/rules.lua")
dofile(HYPR .. "/keybinds.lua")

-- Réglages de Paramètres : écrans, applis par défaut et au démarrage (services/Prefs.qml).
-- En cas d'erreur, la config reste celle du dépôt.
if exists(STATE .. "/hyprland.lua") then
    local ok, err = pcall(dofile, STATE .. "/hyprland.lua")
    if not ok then config_errors[#config_errors + 1] = "Réglages ignorés : " .. tostring(err) end
end

-- nwg-displays : écrans et workspaces réglés graphiquement, s'ils existent. Une erreur
-- dans l'un d'eux est signalée sans faire tomber le reste de la config
for _, name in ipairs({ "monitors", "workspaces" }) do
    local path = HOME .. "/.config/hypr/" .. name .. ".lua"
    if exists(path) then
        local ok, err = pcall(dofile, path)
        if not ok then config_errors[#config_errors + 1] = name .. ".lua ignoré : " .. tostring(err) end
    end
end

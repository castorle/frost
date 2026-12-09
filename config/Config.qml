pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

// Config par machine (machines.json : profil « fixe » ou « portable », réglé dans
// Paramètres → Machine et synchro, sinon détecté par la batterie) + état persistant (state.json).
Singleton {
    id: root

    property var machines: ({})
    property bool machinesParsed: false

    // Type de machine : réglé (state.machine), sinon portable s'il y a une batterie
    readonly property bool machineDetected: stateAdapter.machine === ""
    readonly property string machine: !machineDetected ? stateAdapter.machine : UPower.displayDevice.isLaptopBattery ? "portable" : "fixe"
    readonly property var profile: merge(machines["default"] ?? {}, machines[machine] ?? {})
    readonly property bool ready: machinesParsed

    // Capacités résolues : "auto" = détection
    readonly property bool hasBattery: resolve(profile.battery, UPower.displayDevice.isLaptopBattery)
    readonly property bool hasBrightness: resolve(profile.brightness, backlightProbe.found)
    readonly property string modes: profile.modes ?? "desktop"
    readonly property bool vr: profile.vr === true
    // true / false / "auto" (résolu par le service Session selon le bootloader)
    readonly property var rebootToWindows: profile.rebootToWindows ?? "auto"
    // Ville de la météo : choisie dans Paramètres → Date, heure et météo (state.json, hors du dépôt)
    readonly property var weather: stateAdapter.weatherLabel !== "" ? { lat: stateAdapter.weatherLat, lon: stateAdapter.weatherLon, label: stateAdapter.weatherLabel } : profile.weather ?? ({})
    readonly property bool hasWeather: typeof weather.lat === "number" && typeof weather.lon === "number"
    readonly property string screenRes: profile.screenRes ?? "auto"
    // Ombre de la surface « blob » : un flou plein écran recalculé à chaque image
    // d'animation, coûteux sur un GPU intégré. « auto » : selon le profil (coupée sur le
    // portable, machines.json), sinon réglée pour cette machine (jamais synchronisée)
    readonly property bool surfaceShadow: stateAdapter.surfaceShadow === "auto" ? profile.surfaceShadow !== false : stateAdapter.surfaceShadow === "on"

    // État écrit par le shell
    readonly property alias state: stateAdapter

    function resolve(value, detected: bool): bool {
        return value === "auto" || value === undefined ? detected : value === true;
    }

    // Fusion récursive : les objets imbriqués (weather, ai) sont fusionnés clé par clé
    function merge(base, over) {
        const out = Object.assign({}, base);
        for (const k in over) {
            const b = base[k], o = over[k];
            const isObj = v => v !== null && typeof v === "object" && !Array.isArray(v);
            out[k] = isObj(b) && isObj(o) ? merge(b, o) : o;
        }
        return out;
    }

    FileView {
        id: machinesFile
        path: Quickshell.shellPath("config/machines.json")
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                root.machines = JSON.parse(text());
            } catch (e) {
                console.warn("frost: machines.json illisible :", e);
                root.machines = {};
            }
            root.machinesParsed = true;
        }
    }

    FileView {
        id: stateFile
        path: Quickshell.shellPath("config/state.json")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        // Premier lancement : crée le fichier avec les valeurs par défaut
        onLoadFailed: err => {
            if (err === FileViewError.FileNotFound)
                writeAdapter();
        }

        JsonAdapter {
            id: stateAdapter

            // Nom du mode courant ("" = mode par défaut du profil)
            property string mode: ""
            // "auto" (matugen) | "mint" | "lavender" | "ocean" | "peach"
            property string theme: "auto"
            property bool dark: true
            property string wallpaper: ""
            property bool nightLight: false
            // Veilleuse du coucher au lever du soleil (services/Sun.qml)
            property bool nightLightAuto: false
            // Clair le jour, sombre la nuit
            property bool darkAuto: false
            property int nightLightTemp: 4000
            // Luminosité perçue la nuit (gamma de hyprsunset), en % ; 100 : inchangée
            property int nightLightDim: 85
            // Fondu de la veilleuse automatique autour du coucher, en minutes (0 : immédiat)
            property int nightLightFade: 60
            // Ne pas déranger activé à la main (les modes et le plein écran s'y ajoutent, phase 6)
            property bool dnd: false
            // Mode jeu automatique (services/GameMode.qml)
            property bool gameModeAuto: true
            // Thème des fonds aléatoires Wallhaven (mots-clés, vide : tous)
            property string wallhavenTheme: ""
            // « fixe », « portable », ou vide : détecté (Paramètres → Machine et synchro)
            property string machine: ""

            // Design, réglé dans la fenêtre Paramètres (valeurs par défaut : services/Design.qml)
            property real barOpacity: 0.58
            property real panelOpacity: 0.72
            property real glassSheen: 1
            property bool glassEdge: true
            property bool shadows: true
            // Surface « blob » : barre et panneaux d'un seul tenant (services/Surface.qml)
            property bool blobSurface: true
            property bool frameBottomCorners: false
            // Ombre de la surface sur cette machine : "auto" (profil) | "on" | "off"
            property string surfaceShadow: "auto"
            property int panelRadius: 16
            property real fontScale: 1
            property int barHeight: 34
            property int workspaceCount: 6
            property bool showMedia: true
            property bool showLyrics: true
            property bool showWeather: true
            property bool showKeyboard: true
            property bool showTray: true
            // Icône d'alerte des fichiers synchronisés (erreur, conflit, invitation)
            property bool showSyncthing: true
            property string launcherIcon: "archlinux"
            property bool animations: true
            property real animSpeed: 1
            property int windowRounding: 14
            property int gapsIn: 4
            property int gapsOut: 5
            property int borderSize: 1
            property int blurSize: 10
            property int blurPasses: 3
            // Transparence des applis : 0 (opaques) à 0,3 (Design.qml, tools/apply-app-opacity.sh)
            property real appTransparency: 0.08
            property string cursorTheme: "macOS"
            property int cursorSize: 24

            // Réglages système (Paramètres). Les valeurs simples sont aussi lues par
            // hypr/hyprland.lua au démarrage ; écrans, applis et démarrage passent par
            // le fichier généré par services/Prefs.qml.

            // Veille (services/Idle.qml), en secondes, 0 = jamais ; « Bat » : sur batterie
            property int idleLock: 300
            property int idleScreen: 600
            property int idleSuspend: 900
            property int idleLockBat: 180
            property int idleScreenBat: 300
            property int idleSuspendBat: 600
            // Écrans : { "<description>": { mode: "1920x1080@60.00", scale: 1 } }
            property var monitors: ({})
            // Fréquence variable : 0 coupée, 1 toujours, 2 plein écran seulement
            property int vrr: 0
            // Souris
            property real mouseSensitivity: 0
            property string mouseAccel: "adaptive"
            property bool mouseNatural: false
            // Pavé tactile
            property bool touchpadNatural: true
            property real touchpadScroll: 0.7
            property bool touchpadTap: true
            property bool touchpadDwt: true
            property bool touchpadAutoOff: false
            // Applis par défaut : { terminal, browser, files, editor } → id de l'entrée .desktop
            property var apps: ({})
            // Applis lancées à l'ouverture de session (ids .desktop)
            property var autostart: []
            // Presse-papier (cliphist)
            property bool clipHistory: true
            property int clipMax: 750
            // Météo : ville choisie, unités « metric » ou « imperial »
            property string weatherLabel: ""
            property real weatherLat: 0
            property real weatherLon: 0
            property string weatherUnits: "metric"
            // Horloge et calendrier
            property bool clock24: true
            property bool clockSeconds: false
            property bool clockDate: true
            property int weekStart: 1
            // Limite de charge de la batterie (%), 100 = aucune
            property int batteryLimit: 100

            // Clavier : dispositions, variantes et options XKB (listes séparées par des virgules)
            property string kbLayout: "fr,us"
            property string kbVariant: ","
            property string kbOptions: ""
            // Fenêtres : focus « mouse » (suit la souris) ou « click », disposition
            // « dwindle » ou « master », nouvelles fenêtres flottantes
            property string focusMode: "mouse"
            property string layoutMode: "dwindle"
            property bool floatDefault: false
            // Notifications : règles par appli (« silent » sans popup, « block » ignorées),
            // applis déjà vues, position et durée des popups
            property var notifRules: ({})
            property var notifApps: []
            property string notifPosition: "top-right"
            property int notifTimeout: 5000
            // Écran de verrouillage : lecteur « full », « noart » (sans pochette) ou « off » ;
            // notifications « apps » (applis et nombre), « count » (total) ou « off »
            property string lockMedia: "full"
            property string lockNotifs: "apps"
            // Captures et enregistrements (dossier vide : celui par défaut)
            property string captureDir: ""
            property string captureFormat: "png"
            property bool captureCopy: true
            property string recordDir: ""
            property int recordFps: 60
            property string recordQuality: "very_high"
            property bool recordCursor: true
            // Coins actifs : { tl, tr, bl, br } → action (services/HotCorners.qml)
            property var hotCorners: ({})
            // Sons d'interface (coupés par défaut)
            property bool sounds: false
            property real soundVolume: 0.6
            property bool soundNotif: true
            property bool soundCapture: true
            property bool soundVolumeKeys: true
            property bool soundDevices: true
            // Moteur de la recherche web du lanceur (launcher/Search.qml)
            property string searchEngine: "duckduckgo"
            // Design partagé entre machines par config/shared.json (services/Sync.qml)
            property bool syncDesign: false
            // Temps d'écran (services/ScreenTime.qml), propre à la machine et jamais
            // synchronisé ; corrections de catégorie : { "<classe>": "<catégorie>" }
            property bool screenTime: true
            property var screenTimeCategories: ({})
            // VPN (services/Vpn.qml) : lieux favoris et récents (« France », « France/Paris »,
            // « #Double_VPN »), lieu de la connexion automatique ("" : le plus rapide)
            property var vpnFavorites: []
            property var vpnRecent: []
            property string vpnAutoLocation: ""
            // Fichiers synchronisés (services/Syncthing.qml), propres à la machine : pause
            // pendant une partie, sur batterie ("never", "low" sous 20 %, "always"), et
            // notifications par sorte
            property bool syncthingPauseGame: true
            property string syncthingPauseBattery: "never"
            property bool syncthingNotifyInvites: true
            property bool syncthingNotifyErrors: true
            property bool syncthingNotifyConflicts: true
            // Pause faite par frost (mode jeu, batterie), à reprendre par lui
            property bool syncthingAutoPaused: false
        }
    }

    // Luminosité "auto" : présence d'un rétroéclairage pilotable
    Process {
        id: backlightProbe

        property bool found: false

        running: true
        command: ["sh", "-c", "ls -A /sys/class/backlight"]
        stdout: StdioCollector {
            onStreamFinished: backlightProbe.found = text.trim() !== ""
        }
    }
}

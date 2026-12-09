import QtQuick
import Quickshell
import Quickshell.Hyprland

// Raccourcis globaux « frost:<action> », liés dans hypr/keybinds.lua.
// Chargé seulement si aucun autre shell Quickshell ne tourne (voir shell.qml) :
// Hyprland refuse un raccourci global déjà déclaré et couperait la connexion du shell.
Scope {
    component Action: GlobalShortcut {
        appid: "frost"
    }

    Action {
        name: "launcher"
        description: "Lanceur"
        onPressed: Panels.toggle("launcher", null)
    }

    // Super seul (voir hypr/keybinds.lua) : selon le contexte, Hyprland transmet un appui,
    // un relâchement ou les deux ; un seul basculement par tape
    Action {
        id: launcherTap

        property real last: 0

        function tap(): void {
            const now = Date.now();
            if (now - last < 300)
                return;
            last = now;
            Panels.toggle("launcher", null);
        }

        name: "launcherTap"
        description: "Lanceur (Super seul)"
        onPressed: tap()
        onReleased: tap()
    }

    Action {
        name: "controlCenter"
        description: "Centre de contrôle"
        onPressed: Panels.toggle("control", null)
    }

    Action {
        name: "session"
        description: "Menu session"
        onPressed: Panels.toggle("session", null)
    }

    Action {
        name: "clipboard"
        description: "Historique du presse-papier"
        onPressed: Panels.toggle("clipboard", null)
    }

    Action {
        name: "emoji"
        description: "Emoji"
        onPressed: {
            Panels.launcherQuery = ":";
            Panels.show("launcher", null);
        }
    }

    Action {
        name: "wallpapers"
        description: "Fonds d'écran"
        onPressed: Panels.toggle("wallpapers", null)
    }

    Action {
        name: "wallpaperRandom"
        description: "Fond d'écran aléatoire"
        onPressed: Wallpaper.random()
    }

    Action {
        name: "toggleDark"
        description: "Mode clair / sombre"
        onPressed: Appearance.toggleDark()
    }

    Action {
        name: "settings"
        description: "Paramètres"
        onPressed: Panels.toggle("settings", null)
    }

    Action {
        name: "keybinds"
        description: "Raccourcis clavier"
        onPressed: Panels.toggle("keybinds", null)
    }

    Action {
        name: "switcherNext"
        description: "Fenêtre suivante"
        onPressed: Switcher.step(1)
    }

    Action {
        name: "switcherPrev"
        description: "Fenêtre précédente"
        onPressed: Switcher.step(-1)
    }

    Action {
        name: "captureRegion"
        description: "Capture de zone"
        onPressed: Capture.region()
    }

    Action {
        name: "captureText"
        description: "Copier le texte d'une zone (OCR)"
        onPressed: Capture.ocr()
    }

    Action {
        name: "captureScreen"
        description: "Capture de l'écran"
        onPressed: Capture.take("screen")
    }

    Action {
        name: "captureWindow"
        description: "Capture de la fenêtre active"
        onPressed: Capture.take("window")
    }

    Action {
        name: "recordToggle"
        description: "Démarrer / arrêter l'enregistrement"
        onPressed: Recorder.toggle()
    }

    // Super + L et hypridle (lock_cmd, hypr/hypridle.conf)
    Action {
        name: "lock"
        description: "Verrouiller"
        onPressed: Session.lock()
    }

    // Touches de luminosité (portable), répétées tant qu'elles sont maintenues
    Action {
        name: "brightnessUp"
        description: "Luminosité +"
        onPressed: Brightness.step(0.05)
    }

    Action {
        name: "brightnessDown"
        description: "Luminosité −"
        onPressed: Brightness.step(-0.05)
    }
}

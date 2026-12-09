import Quickshell
import Quickshell.Io

// Points d'entrée IPC : qs -c frost ipc call <cible> <fonction> [args]
// (les raccourcis clavier passent par les raccourcis globaux, services/Shortcuts.qml)
Scope {
    IpcHandler {
        target: "panels"

        function toggle(name: string): void {
            Panels.toggle(name, null);
        }

        function close(): void {
            Panels.close();
        }

        // Paramètres ouverts sur une section : wifi, display, idle, keyboard, apps…
        function settings(section: string): void {
            Panels.showSettings(section);
        }
    }

    IpcHandler {
        target: "notifs"

        function toggleDnd(): void {
            Notifs.toggleDnd();
        }

        function clear(): void {
            Notifs.clearAll();
        }
    }

    IpcHandler {
        target: "switcher"

        function next(): void {
            Switcher.step(1);
        }

        function cancel(): void {
            Switcher.cancel();
        }
    }

    IpcHandler {
        target: "capture"

        function region(): void {
            Capture.take("region");
        }

        function window(): void {
            Capture.take("window");
        }

        function screen(): void {
            Capture.take("screen");
        }

        function ocr(): void {
            Capture.ocr();
        }
    }

    IpcHandler {
        target: "updates"

        function check(): void {
            Updates.check();
        }

        function upgrade(): void {
            Updates.startUpgrade();
        }

        function rice(): void {
            Updates.updateRice();
        }
    }

    IpcHandler {
        target: "recorder"

        function toggle(): void {
            Recorder.toggle();
        }

        function stop(): void {
            Recorder.stop();
        }
    }

    // Avant un redémarrage forcé du shell (Ctrl + Super + R), en un seul appel : enregistrement
    // d'écran arrêté (sinon gpu-screen-recorder, orphelin, filmerait sans fin) et compteurs
    // du temps d'écran écrits tout de suite plutôt qu'à la minute suivante
    IpcHandler {
        target: "shell"

        function prepareRestart(): void {
            Recorder.stop();
            ScreenTime.sync();
            ScreenTime.flush();
        }
    }

    // Verrouillage depuis un script : qs -c frost ipc call lock lock.
    // « state » (secours de Super + L, keybinds.lua) : « locked » si Hyprland a confirmé
    // le verrou, « locking » en attente de confirmation (refus traité par
    // lock/LockScreen.qml au bout de 3 s), sinon « unlocked »
    IpcHandler {
        target: "lock"

        function lock(): void {
            Session.lock();
        }

        function state(): string {
            return Session.secure ? "locked" : Session.locked ? "locking" : "unlocked";
        }
    }

    // VPN (NordVPN) : qs -c frost ipc call vpn toggle | open | connect France/Paris | disconnect.
    // « refresh » : appelée par tools/nordvpn-link.sh au retour de la connexion au compte.
    // « state » : disconnected, connecting, connected, paused ; absent ou down sans démon.
    IpcHandler {
        target: "vpn"

        function toggle(): void {
            Vpn.toggle();
        }

        // Page VPN du centre de contrôle
        function open(): void {
            Panels.showControl("vpn");
        }

        function connect(location: string): void {
            Vpn.connectTo(location);
        }

        function disconnect(): void {
            Vpn.disconnect();
        }

        function refresh(): void {
            Vpn.probe();
        }

        function state(): string {
            return Vpn.ready ? Vpn.state : Vpn.daemon;
        }
    }

    // Fichiers synchronisés (Syncthing) : qs -c frost ipc call syncthing toggle | open | state.
    // « toggle » : pause ou reprise de tout (raccourci clavier, README). « state » : idle,
    // syncing, paused ; probing, absent, stopped ou nokey sans démon joignable.
    IpcHandler {
        target: "syncthing"

        function toggle(): void {
            Syncthing.toggle();
        }

        // Paramètres → Fichiers synchronisés
        function open(): void {
            Panels.showSettings("syncthing");
        }

        function state(): string {
            return !Syncthing.ready ? Syncthing.daemon : Syncthing.allPaused ? "paused" : Syncthing.syncing ? "syncing" : "idle";
        }
    }

    // Luminosité depuis un script (les touches passent par Shortcuts.qml)
    IpcHandler {
        target: "brightness"

        function increment(): void {
            Brightness.step(0.05);
        }

        function decrement(): void {
            Brightness.step(-0.05);
        }
    }

    // Appelée à chaque copie par les observateurs wl-paste (hypr/hyprland.lua)
    IpcHandler {
        target: "cliphistService"

        function update(): void {
            if (Panels.open === "clipboard")
                Clipboard.refresh();
        }
    }
}

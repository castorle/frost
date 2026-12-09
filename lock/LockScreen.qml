import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// Verrouillage de session (SPEC §11) : une surface par écran, contexte partagé.
// Au déverrouillage, la session est rendue AVANT de décharger ce composant :
// détruire un verrou actif laisserait la session bloquée.
// Verrou refusé par Hyprland (un autre écran de verrouillage le tient déjà, protocole
// indisponible) : au bout de 3 s sans confirmation, hyprlock prend le relais s'il ne
// tourne pas déjà, et le shell cesse de se croire verrouillé (sinon les demandes
// suivantes ne feraient plus rien).
Scope {
    id: root

    LockContext {
        id: lockContext

        onUnlocked: {
            lock.locked = false;
            release.start();
        }
    }

    Timer {
        id: release

        interval: 150
        onTriggered: {
            Session.secure = false;
            Session.locked = false;
        }
    }

    // État confirmé, lu par l'IPC (lock state) et le secours de Super + L
    Binding {
        target: Session
        property: "secure"
        value: lock.secure && lock.locked
        restoreMode: Binding.RestoreNone
    }

    Timer {
        running: true
        interval: 3000
        onTriggered: {
            if (!lock.locked || lock.secure)
                return;
            console.warn("frost: verrouillage refusé par Hyprland, hyprlock prend le relais");
            Quickshell.execDetached(["sh", "-c", 'pidof hyprlock >/dev/null || exec hyprlock -c "$1"', "sh", Quickshell.shellPath("hypr/hyprlock.conf")]);
            lock.locked = false;
            Session.secure = false;
            Session.locked = false;
        }
    }

    WlSessionLock {
        id: lock

        locked: true

        WlSessionLockSurface {
            color: "black"

            LockSurface {
                anchors.fill: parent
                context: lockContext
            }
        }
    }
}

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.config

// Actions de session (SPEC §7, §11).
Singleton {
    id: root

    // Écran de verrouillage frost (lock/LockScreen.qml), chargé à la demande
    property bool locked: false
    // Verrou confirmé par Hyprland (WlSessionLock.secure, lock/LockScreen.qml). `locked`
    // seul n'en dit rien : Hyprland refuse un second verrou (hyprlock déjà là…)
    property bool secure: false

    function lock(): void {
        Panels.close();
        locked = true;
    }

    function suspend(): void {
        Quickshell.execDetached(["systemctl", "suspend"]);
    }

    function logout(): void {
        Hyprland.dispatch("hl.dsp.exit()");
    }

    function reboot(): void {
        Quickshell.execDetached(["systemctl", "reboot"]);
    }

    function poweroff(): void {
        Quickshell.execDetached(["systemctl", "poweroff"]);
    }

    // Redémarrer sous Windows (SPEC §11). systemd-boot : entrée lue via logind, sans
    // droits root. GRUB : seulement si GRUB_DEFAULT=saved et que la config machine
    // donne le nom exact de l'entrée (« windowsEntry ») ; grub-reboot passe par pkexec.
    // Rien n'est modifié dans GRUB ni dans sudoers.
    property string windowsMethod: ""
    property string windowsEntry: ""
    readonly property bool canRebootToWindows: Config.rebootToWindows !== false && windowsMethod !== ""

    function rebootToWindows(): void {
        if (windowsMethod === "systemd-boot")
            Quickshell.execDetached(["systemctl", "reboot", `--boot-loader-entry=${windowsEntry}`]);
        else if (windowsMethod === "grub")
            Quickshell.execDetached(["sh", "-c", "pkexec grub-reboot \"$1\" && systemctl reboot", "sh", windowsEntry]);
    }

    Process {
        running: Config.ready && Config.rebootToWindows !== false
        command: ["sh", "-c", `e=$(busctl --json=short get-property org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager BootLoaderEntries 2>/dev/null | jq -r '.data[]' 2>/dev/null | grep -i windows | head -n1)
if [ -n "$e" ]; then printf 'systemd-boot\n%s' "$e"; exit 0; fi
if [ -n "$1" ] && grep -qs '^GRUB_DEFAULT=saved' /etc/default/grub && command -v grub-reboot >/dev/null; then printf 'grub\n%s' "$1"; fi`, "sh", Config.profile.windowsEntry ?? ""]
        stdout: StdioCollector {
            onStreamFinished: {
                const [method, entry] = text.split("\n");
                if (method && entry) {
                    root.windowsMethod = method;
                    root.windowsEntry = entry;
                }
            }
        }
    }
}

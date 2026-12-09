pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth as Bt
import Quickshell.Services.Pipewire

// Bluetooth via BlueZ (module natif Quickshell.Bluetooth).
Singleton {
    id: root

    readonly property var adapter: Bt.Bluetooth.defaultAdapter
    readonly property bool available: adapter !== null
    readonly property bool enabled: adapter?.enabled ?? false
    // Bloqué par rfkill (fréquent sur portable : touche Fn, KDE, état restauré au boot)
    readonly property bool blocked: adapter?.state === Bt.BluetoothAdapterState.Blocked
    readonly property bool discovering: adapter?.discovering ?? false
    readonly property var devices: adapter?.devices.values ?? []
    readonly property var paired: devices.filter(d => d.paired || d.bonded).sort((a, b) => b.connected - a.connected)
    readonly property var nearby: devices.filter(d => !d.paired && !d.bonded && d.deviceName !== "")
    readonly property int connectedCount: devices.filter(d => d.connected).length
    property var pairing: null
    property bool pendingEnable: false

    function toggle(): void {
        if (!adapter)
            return;
        if (adapter.enabled) {
            adapter.enabled = false;
        } else if (blocked) {
            // BlueZ refuse d'allumer un adaptateur bloqué : on lève le blocage rfkill,
            // puis on l'allume dès qu'il repasse en « Disabled » (voir Connections plus bas)
            pendingEnable = true;
            Quickshell.execDetached(["rfkill", "unblock", "bluetooth"]);
        } else {
            adapter.enabled = true;
        }
    }

    function setDiscovering(on: bool): void {
        if (adapter && adapter.enabled)
            adapter.discovering = on;
    }

    // Adresses dont la dernière tentative a échoué (affiché dans l'UI, effacé au prochain essai)
    property var failed: ({})

    function isBusy(device: var): bool {
        return device?.state === Bt.BluetoothDeviceState.Connecting || device?.state === Bt.BluetoothDeviceState.Disconnecting;
    }

    function setFailed(device: var, on: bool): void {
        const f = Object.assign({}, failed);
        if (on)
            f[device.address] = true;
        else
            delete f[device.address];
        failed = f;
    }

    // Casque : BlueZ dit « Connected » dès que le lien radio monte, même si le profil
    // audio (A2DP) a échoué. La vraie preuve, c'est la sortie PipeWire de l'appareil.
    function hasAudio(device: var): bool {
        const key = (device?.address ?? "").replace(/:/g, "_");
        return Pipewire.nodes.values.some(n => n.type === PwNodeType.AudioSink && (n.name ?? "").indexOf(key) !== -1);
    }

    function isAudioDevice(device: var): bool {
        return (device?.icon ?? "").startsWith("audio");
    }

    function connectDevice(device: var): void {
        // Pas de connect() concurrent : BlueZ répond « Operation already in progress »
        // et fait souvent échouer la tentative en cours avec.
        if (!device || device.connected || isBusy(device))
            return;
        setFailed(device, false);
        device.connect();
    }

    function disconnectDevice(device: var): void {
        device.disconnect();
    }

    // Appairage « Just Works » (casques, souris…) : pas d'agent pour les codes PIN
    function pair(device: var): void {
        pairing = device;
        device.trusted = true;
        device.pair();
    }

    function deviceIcon(device: var): string {
        const i = device?.icon ?? "";
        if (i.startsWith("audio"))
            return "headphones";
        if (i === "input-gaming")
            return "gamepad-2";
        if (i === "input-mouse" || i === "input-tablet")
            return "mouse";
        if (i === "input-keyboard")
            return "keyboard";
        if (i === "phone")
            return "smartphone";
        if (i === "computer")
            return "laptop";
        return "bluetooth";
    }

    Connections {
        target: root.adapter

        function onStateChanged(): void {
            if (root.pendingEnable && target.state === Bt.BluetoothAdapterState.Disabled) {
                root.pendingEnable = false;
                target.enabled = true;
            }
        }
    }

    // Suivi par appareil : une tentative qui retombe sur « Disconnected » sans être passée
    // par « Connected » est un échec → un nouvel essai automatique, puis on le signale.
    Variants {
        model: root.devices

        QtObject {
            id: watcher

            required property var modelData
            property bool attempting: false
            property int retriesLeft: 1

            readonly property Connections conn: Connections {
                target: watcher.modelData

                function onStateChanged(): void {
                    const d = watcher.modelData;
                    if (d.state === Bt.BluetoothDeviceState.Connecting) {
                        watcher.attempting = true;
                        root.setFailed(d, false);
                    } else if (d.state === Bt.BluetoothDeviceState.Connected) {
                        watcher.attempting = false;
                        watcher.retriesLeft = 1;
                    } else if (d.state === Bt.BluetoothDeviceState.Disconnected && watcher.attempting) {
                        watcher.attempting = false;
                        if (watcher.retriesLeft > 0) {
                            watcher.retriesLeft--;
                            watcher.retry.restart();
                        } else {
                            watcher.retriesLeft = 1;
                            root.setFailed(d, true);
                        }
                    }
                }
            }

            readonly property Timer retry: Timer {
                interval: 1500
                onTriggered: watcher.modelData.connect()
            }
        }
    }

    Connections {
        target: root.pairing

        function onPairedChanged(): void {
            if (target.paired) {
                target.connect();
                root.pairing = null;
            }
        }
    }
}

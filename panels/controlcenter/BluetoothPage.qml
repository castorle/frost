pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Bluetooth as Bt
import qs.components
import qs.services
import qs.theme

// Sous-page Bluetooth : appareils appairés, appairage (scan seulement à la demande).
ColumnLayout {
    id: root

    // Intégrée à la fenêtre Paramètres : pas de retour ni de titre
    property bool embedded: false

    signal back

    spacing: Theme.gap

    Component.onDestruction: Bluetooth.setDiscovering(false)

    PageHeader {
        compact: root.embedded
        title: "Bluetooth"
        onBack: root.back()

        Switch {
            checked: Bluetooth.enabled
            onToggled: Bluetooth.toggle()
        }
    }

    StyledText {
        Layout.fillWidth: true
        Layout.margins: 12
        visible: !Bluetooth.enabled
        horizontalAlignment: Text.AlignHCenter
        text: "Bluetooth désactivé"
        color: Theme.muted
    }

    SectionTitle {
        visible: Bluetooth.enabled
        text: "Appareils appairés"
    }

    StyledText {
        Layout.leftMargin: 12
        visible: Bluetooth.enabled && Bluetooth.paired.length === 0
        text: "Aucun appareil appairé"
        color: Theme.muted
        font.weight: Font.Medium
    }

    Repeater {
        model: Bluetooth.enabled ? Bluetooth.paired : []

        delegate: ListRow {
            id: row

            required property var modelData
            readonly property bool busy: Bluetooth.isBusy(modelData)
            // Lien radio monté mais pas de sortie audio : connexion à moitié faite
            readonly property bool noAudio: modelData.connected && Bluetooth.isAudioDevice(modelData) && !Bluetooth.hasAudio(modelData)

            icon: Bluetooth.deviceIcon(modelData)
            title: modelData.name || modelData.deviceName
            subtitle: {
                if (busy)
                    return modelData.connected ? "Déconnexion…" : "Connexion…";
                if (!modelData.connected)
                    return Bluetooth.failed[modelData.address] ? "Échec de la connexion" : "Déconnecté";
                if (noAudio)
                    return "Connecté · audio indisponible";
                return modelData.batteryAvailable ? `Connecté · ${Math.round(modelData.battery * 100)} %` : "Connecté";
            }
            highlighted: modelData.connected && !noAudio
            onClicked: {
                if (busy)
                    return;
                modelData.connected ? Bluetooth.disconnectDevice(modelData) : Bluetooth.connectDevice(modelData);
            }

            TextButton {
                text: row.modelData.connected ? "Déconnecter" : "Connecter"
                implicitHeight: 26
                enabled: !row.busy
                onClicked: row.clicked(null)
            }
        }
    }

    SectionTitle {
        visible: Bluetooth.enabled
        text: "Appareils à proximité"

        TextButton {
            icon: Bluetooth.discovering ? "loader-circle" : "bluetooth-searching"
            text: Bluetooth.discovering ? "Arrêter" : "Appairer un appareil"
            implicitHeight: 26
            onClicked: Bluetooth.setDiscovering(!Bluetooth.discovering)
        }
    }

    StyledText {
        Layout.leftMargin: 12
        visible: Bluetooth.enabled && Bluetooth.discovering && Bluetooth.nearby.length === 0
        text: "Recherche…"
        color: Theme.muted
        font.weight: Font.Medium
    }

    Repeater {
        model: Bluetooth.enabled && Bluetooth.discovering ? Bluetooth.nearby : []

        delegate: ListRow {
            required property var modelData

            icon: Bluetooth.deviceIcon(modelData)
            title: modelData.deviceName
            subtitle: modelData.pairing ? "Appairage…" : "Cliquer pour appairer"
            onClicked: Bluetooth.pair(modelData)
        }
    }
}

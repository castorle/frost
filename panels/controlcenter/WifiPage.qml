pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services
import qs.theme

// Sous-page Wi-Fi : réseaux triés par signal, mot de passe, recherche, oubli.
// Le scan ne tourne que tant que la page est ouverte.
ColumnLayout {
    id: root

    // Réseau sécurisé inconnu en attente de mot de passe
    property var asking: null

    // Intégrée à la fenêtre Paramètres : pas de retour ni de titre
    property bool embedded: false

    signal back

    spacing: Theme.gap

    Component.onCompleted: Network.scanning = true
    Component.onDestruction: {
        Network.scanning = false;
        Network.hidePassword();
    }

    PageHeader {
        compact: root.embedded
        title: "Wi-Fi"
        onBack: root.back()

        Switch {
            checked: Network.wifiEnabled
            onToggled: Network.toggleWifi()
        }
    }

    StyledText {
        Layout.fillWidth: true
        Layout.margins: 12
        visible: !Network.wifiEnabled
        horizontalAlignment: Text.AlignHCenter
        text: "Wi-Fi désactivé"
        color: Theme.muted
    }

    Repeater {
        model: Network.wifiEnabled ? Network.networks : []

        delegate: ColumnLayout {
            id: entry

            required property var modelData
            readonly property bool secure: Network.isSecure(modelData)
            readonly property bool expanded: root.asking === modelData

            Layout.fillWidth: true
            spacing: 6

            ListRow {
                icon: Network.signalIcon(entry.modelData.signalStrength)
                title: entry.modelData.name
                subtitle: entry.modelData.connected ? "Connecté" : entry.modelData.stateChanging ? "Connexion…" : entry.modelData.known ? "Enregistré" : entry.secure ? "Sécurisé" : "Ouvert"
                highlighted: entry.modelData.connected
                onClicked: {
                    if (entry.modelData.connected)
                        return;
                    if (entry.secure && !entry.modelData.known) {
                        root.asking = entry.expanded ? null : entry.modelData;
                        return;
                    }
                    Network.connectTo(entry.modelData, "");
                }

                Icon {
                    visible: entry.secure
                    name: "lock"
                    size: 14
                    color: Theme.muted
                }
            }

            // Mot de passe pour un réseau sécurisé inconnu
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 12
                Layout.rightMargin: 12
                Layout.bottomMargin: 6
                visible: entry.expanded
                spacing: 8

                InputField {
                    id: psk

                    Layout.fillWidth: true
                    placeholder: "Mot de passe"
                    password: true
                    onAccepted: {
                        if (connectButton.enabled)
                            connectButton.clicked(null);
                    }
                    onVisibleChanged: {
                        text = "";
                        if (visible)
                            focusInput();
                    }
                }

                RowLayout {
                    Layout.alignment: Qt.AlignRight
                    spacing: 6

                    TextButton {
                        text: "Annuler"
                        onClicked: root.asking = null
                    }

                    TextButton {
                        id: connectButton

                        primary: true
                        text: "Se connecter"
                        enabled: psk.text.length >= 8
                        onClicked: {
                            Network.connectTo(entry.modelData, psk.text);
                            root.asking = null;
                        }
                    }
                }
            }
        }
    }

    // Mot de passe du réseau connecté, affiché en clair à la demande
    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 12
        Layout.rightMargin: 4
        // Réservé au panneau Paramètres, pas au popup Wi-Fi de la barre
        visible: root.embedded && Network.wifiEnabled && Network.passwordShown
        spacing: 6

        Icon {
            name: "lock"
            size: 14
            color: Theme.muted
        }

        StyledText {
            Layout.fillWidth: true
            text: Network.password
            elide: Text.ElideRight
        }

        TextButton {
            icon: "copy"
            text: "Copier"
            onClicked: Network.copyPassword()
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 4
        visible: Network.wifiEnabled
        spacing: 6

        TextButton {
            icon: "refresh-cw"
            text: "Rechercher"
            onClicked: Network.rescan()
        }

        TextButton {
            visible: root.embedded && Network.active !== null && Network.active.known && Network.isSecure(Network.active)
            icon: Network.passwordShown ? "eye-off" : "eye"
            text: Network.passwordShown ? "Masquer" : "Mot de passe"
            enabled: !Network.passwordLoading
            onClicked: Network.passwordShown ? Network.hidePassword() : Network.revealPassword()
        }

        Item {
            Layout.fillWidth: true
        }

        TextButton {
            visible: Network.active !== null && Network.active.known
            icon: "trash-2"
            danger: true
            text: `Oublier ${Network.active?.name ?? ""}`
            Layout.maximumWidth: 230
            onClicked: Network.forget(Network.active)
        }
    }
}

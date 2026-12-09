pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.panels.controlcenter
import qs.services
import qs.theme

// Paramètres → Connexions → VPN : NordVPN (services/Vpn.qml). Les réglages sont ceux de
// l'appli de Nord, appliqués par `nordvpn set` ; le choix du pays se fait dans le centre
// de contrôle.
Section {
    id: root

    required property var settings
    readonly property bool usable: Vpn.ready && Vpn.loggedIn

    Component.onCompleted: {
        Vpn.viewers++;
        Vpn.probe();
    }
    Component.onDestruction: Vpn.viewers--

    VpnSetup {}

    SettingsCard {
        title: "Connexion"
        visible: root.usable

        SettingRow {
            visible: root.usable
            title: "VPN"
            description: ({
                    connected: `${Vpn.currentLabel || "Connecté"}${Vpn.protocolName !== "" ? ` · ${Vpn.protocolName}` : ""}`,
                    connecting: "Connexion…",
                    paused: "En pause",
                    disconnected: Vpn.blocking ? "Coupé : le kill switch bloque Internet" : "Désactivé"
                })[Vpn.state] ?? ""

            TextButton {
                icon: "map-pin"
                text: "Choisir un lieu"
                onClicked: Panels.showControl("vpn")
            }

            Switch {
                checked: Vpn.up
                onToggled: Vpn.toggle()
            }
        }

        SettingRow {
            visible: root.usable && Vpn.settingsLoaded
            title: "Connexion automatique"
            description: "Dès le démarrage du système"

            Switch {
                checked: Vpn.autoConnect
                onToggled: Vpn.setAutoConnect(!Vpn.autoConnect, Config.state.vpnAutoLocation)
            }
        }

        SettingRow {
            visible: root.usable && Vpn.settingsLoaded && Vpn.autoConnect
            title: "Lieu au démarrage"
            description: "Le plus rapide, ou le dernier lieu choisi"

            Segmented {
                model: [{ id: "", label: "Le plus rapide" }].concat(Vpn.last !== "" ? [{ id: Vpn.last, label: Vpn.label(Vpn.last) }] : []).concat(Config.state.vpnAutoLocation !== "" && Config.state.vpnAutoLocation !== Vpn.last ? [{ id: Config.state.vpnAutoLocation, label: Vpn.label(Config.state.vpnAutoLocation) }] : [])
                current: Config.state.vpnAutoLocation
                onSelected: id => Vpn.setAutoConnect(true, id)
            }
        }

        ChoiceChips {
            visible: root.usable && Vpn.settingsLoaded
            title: "Protocole"
            description: "NordLynx (WireGuard) est le plus rapide ; NordWhisper passe les réseaux qui bloquent les VPN. Pris en compte à la prochaine connexion."
            model: Vpn.protocols
            current: Vpn.protocolId
            onSelected: id => Vpn.setProtocol(id)
        }

        SettingRow {
            visible: root.usable && Vpn.settingsLoaded && Vpn.protocolId === "nordlynx"
            title: "Post-quantique"
            description: "Chiffrement prévu pour résister aux ordinateurs quantiques (NordLynx, sans Meshnet)"

            Switch {
                checked: Vpn.postQuantum
                onToggled: Vpn.setBool("post-quantum", "Post-quantum VPN", !Vpn.postQuantum)
            }
        }
    }

    SettingsCard {
        title: "Protection"
        visible: root.usable

        SettingRow {
            visible: root.usable && Vpn.settingsLoaded
            title: "Kill switch"
            description: "Internet ne passe que par le VPN : sans lui (coupure, déconnexion, compte déconnecté), plus aucun accès"

            Switch {
                checked: Vpn.killSwitch
                onToggled: Vpn.setBool("killswitch", "Kill Switch", !Vpn.killSwitch)
            }
        }

        SettingRow {
            visible: root.usable && Vpn.settingsLoaded
            title: "Protection en temps réel"
            description: "Bloque publicités, traqueurs et sites malveillants pendant la connexion"

            Switch {
                checked: Vpn.protection
                onToggled: Vpn.setBool("protection", "Real-time protection", !Vpn.protection)
            }
        }

        SettingRow {
            visible: root.usable && Vpn.settingsLoaded
            title: "Découverte du réseau local"
            description: "Imprimantes, partages et appareils du réseau local restent joignables"

            Switch {
                checked: Vpn.lanDiscovery
                onToggled: Vpn.setBool("lan-discovery", "LAN Discovery", !Vpn.lanDiscovery)
            }
        }
    }

    SettingsCard {
        title: "Compte"
        visible: root.usable

        SettingRow {
            visible: root.usable
            title: "Compte Nord"
            description: Vpn.account === "unknown" ? "Pas encore vérifié (hors ligne ?)" : Vpn.demo ? "Connecté" : Vpn.email || "Connecté"
        }

        SettingRow {
            visible: root.usable && Vpn.subscription !== ""
            title: "Abonnement"
            description: Vpn.subscription
        }

        SettingRow {
            id: logoutRow

            property bool confirming: false

            visible: root.usable && Vpn.account === "in"
            title: "Se déconnecter du compte"
            description: "Le VPN est coupé ; il faudra se reconnecter dans le navigateur"

            TextButton {
                visible: logoutRow.confirming
                text: "Annuler"
                onClicked: logoutRow.confirming = false
            }

            // Deux clics : pas de déconnexion par erreur
            TextButton {
                danger: true
                icon: "log-out"
                text: logoutRow.confirming ? "Confirmer" : "Se déconnecter"
                onClicked: {
                    if (logoutRow.confirming)
                        Vpn.logout();
                    logoutRow.confirming = !logoutRow.confirming;
                }
            }
        }
    }

    SettingsCard {
        title: "Appli de Nord"
        visible: root.usable
        description: "frost affiche déjà l'état du VPN dans la barre et prévient des coupures : l'icône et les notifications de Nord font doublon."

        SettingRow {
            visible: root.usable && Vpn.settingsLoaded
            title: "Icône NordVPN"
            description: "Dans la zone de notification de la barre"

            Switch {
                checked: Vpn.nordTray
                onToggled: Vpn.setBool("tray", "Tray", !Vpn.nordTray)
            }
        }

        SettingRow {
            visible: root.usable && Vpn.settingsLoaded
            title: "Notifications de NordVPN"
            description: "Connexion et déconnexion annoncées par Nord"

            Switch {
                checked: Vpn.nordNotify
                onToggled: Vpn.setBool("notify", "Notify", !Vpn.nordNotify)
            }
        }

        SettingRow {
            visible: root.usable && Vpn.settingsLoaded
            title: "Statistiques pour Nord"
            description: "Données d'utilisation de l'appli envoyées à Nord"

            Switch {
                checked: Vpn.analytics
                onToggled: Vpn.setBool("analytics", "User Consent", !Vpn.analytics)
            }
        }
    }
}

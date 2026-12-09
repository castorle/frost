pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services
import qs.theme

// VPN pas encore utilisable : NordVPN absent, service arrêté, session sans accès, compte
// à connecter. Une carte qui dit quoi faire, avec le bouton qui le fait. Masquée quand
// tout est prêt (centre de contrôle et Paramètres → VPN).
Rectangle {
    id: root

    readonly property string mode: Vpn.daemon === "probing" ? "probing" : !Vpn.installed ? "absent" : Vpn.daemon === "down" ? "down" : Vpn.daemon === "denied" ? (Vpn.groupPending ? "relogin" : "denied") : !Vpn.loggedIn ? "login" : ""
    // Statistiques d'utilisation envoyées à Nord : refusées sauf choix contraire
    property bool shareStats: false

    Layout.fillWidth: true
    visible: mode !== ""
    implicitHeight: body.implicitHeight + 28
    radius: Theme.tileRadius + 2
    color: Theme.soft
    border.width: 1
    border.color: Theme.line

    ColumnLayout {
        id: body

        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: 14
        }
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Icon {
                name: root.mode === "login" ? "log-in" : root.mode === "probing" ? "shield" : "shield-alert"
                size: 20
                color: Theme.accentText
            }

            StyledText {
                Layout.fillWidth: true
                text: ({
                        probing: "Recherche de NordVPN…",
                        absent: "NordVPN n'est pas installé",
                        down: "Le service NordVPN est arrêté",
                        relogin: "Reconnecte ta session",
                        denied: "Accès à NordVPN refusé",
                        login: Vpn.loginWaiting ? "Termine dans le navigateur" : "Connecte ton compte Nord"
                    })[root.mode] ?? ""
                font.weight: Font.Bold
                wrapMode: Text.Wrap
            }
        }

        StyledText {
            Layout.fillWidth: true
            visible: text !== ""
            text: ({
                    absent: "frost s'appuie sur l'appli officielle de Nord en ligne de commande (paquet AUR nordvpn-bin) et fournit l'interface. L'installation se fait dans un terminal : ton mot de passe est demandé.",
                    down: "Le service nordvpnd doit tourner en arrière-plan. Il démarrera aussi avec le système.",
                    relogin: "Ton compte a bien accès à NordVPN (groupe nordvpn), mais la session ouverte date d'avant : déconnecte-toi puis reconnecte-toi.",
                    denied: "Ton compte doit faire partie du groupe nordvpn pour piloter le VPN.",
                    login: Vpn.loginWaiting ? "La page de Nord est ouverte dans ton navigateur. Une fois connecté, le bouton « Continue » revient ici." : "La connexion se fait sur la page de Nord, dans ton navigateur."
                })[root.mode] ?? ""
            color: Theme.muted
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.Medium
            wrapMode: Text.Wrap
        }

        // Statistiques demandées par Nord à la première connexion
        RowLayout {
            Layout.fillWidth: true
            visible: root.mode === "login" && !Vpn.loginWaiting
            spacing: 10

            StyledText {
                Layout.fillWidth: true
                text: "Envoyer des statistiques d'utilisation à Nord"
                color: Theme.fg2
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
                wrapMode: Text.Wrap
            }

            Switch {
                checked: root.shareStats
                onToggled: root.shareStats = !root.shareStats
            }
        }

        // Lien collé à la main si le navigateur ne revient pas
        ColumnLayout {
            Layout.fillWidth: true
            visible: root.mode === "login" && Vpn.loginWaiting
            spacing: 6

            StyledText {
                Layout.fillWidth: true
                text: "Rien ne se passe ? Copie le lien du bouton « Continue » et colle-le ici."
                color: Theme.muted
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
                wrapMode: Text.Wrap
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                InputField {
                    id: link

                    Layout.fillWidth: true
                    placeholder: "nordvpn://login?…"
                    onAccepted: validate.clicked(null)
                }

                TextButton {
                    id: validate

                    text: "Valider"
                    enabled: link.text.trim() !== ""
                    onClicked: {
                        Vpn.loginWithLink(link.text);
                        link.text = "";
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: root.mode !== "probing"
            spacing: 6

            TextButton {
                visible: root.mode === "absent" || root.mode === "denied"
                primary: true
                icon: "package"
                text: root.mode === "absent" ? "Installer NordVPN" : "Réparer l'accès"
                onClicked: Vpn.install()
            }

            TextButton {
                visible: root.mode === "down"
                primary: true
                icon: "power"
                text: "Démarrer le service"
                onClicked: Vpn.startService()
            }

            TextButton {
                visible: root.mode === "relogin"
                primary: true
                icon: "log-out"
                text: "Se déconnecter"
                onClicked: Panels.show("session", null)
            }

            TextButton {
                visible: root.mode === "login" && !Vpn.loginWaiting
                primary: true
                icon: "log-in"
                text: "Se connecter"
                onClicked: Vpn.login(root.shareStats)
            }

            TextButton {
                visible: root.mode === "login" && Vpn.loginWaiting
                text: "Annuler"
                onClicked: Vpn.cancelLogin()
            }

            Item {
                Layout.fillWidth: true
            }

            TextButton {
                visible: root.mode !== "login"
                icon: "refresh-cw"
                text: "Vérifier"
                onClicked: {
                    Vpn.daemon = "probing";
                    Vpn.probe();
                }
            }
        }
    }
}

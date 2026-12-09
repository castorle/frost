import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.components
import qs.services
import qs.theme

// Demande d'autorisation polkit : carte de verre centrée, même style et même
// animation que les panneaux. Le mot de passe va directement à polkit.
PanelWindow {
    id: root

    readonly property var flow: Auth.flow
    readonly property int cardWidth: 420
    readonly property int shadowPad: 32
    property bool ready: false
    property real reveal: ready ? 1 : 0

    Behavior on reveal {
        NumberAnimation {
            duration: Theme.durNormal
            easing.type: Theme.easing
        }
    }

    screen: Panels.focusedScreen()
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: cardWidth + 2 * shadowPad
    implicitHeight: column.implicitHeight + 40 + 2 * shadowPad
    color: "transparent"

    WlrLayershell.namespace: "frost-polkit"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    mask: Region {
        item: card.visible ? card : null
    }
    BackgroundEffect.blurRegion: Region {
        item: card.visible ? card : null
        radius: card.radius
    }

    Component.onCompleted: ready = true

    function submit(): void {
        if (root.flow?.isResponseRequired) {
            root.flow.submit(field.text);
            field.text = "";
        }
    }

    GlassSurface {
        id: card

        readonly property real fullHeight: column.implicitHeight + 40

        x: (root.width - width) / 2
        y: (root.height - height) / 2
        width: root.cardWidth * (0.95 + 0.05 * root.reveal)
        height: fullHeight * (0.9 + 0.1 * root.reveal)
        radius: Theme.launcherRadius
        clip: true
        visible: Auth.active

        layer.enabled: Theme.shadows
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Qt.rgba(0, 0, 0, Theme.dark ? 0.55 : 0.22)
            shadowBlur: 1
            shadowVerticalOffset: 10
            blurMax: 40
        }

        FocusScope {
            x: (card.width - root.cardWidth) / 2
            y: (card.height - card.fullHeight) / 2
            width: root.cardWidth
            height: card.fullHeight
            opacity: root.reveal
            focus: true
            Keys.onEscapePressed: root.flow?.cancelAuthenticationRequest()

            ColumnLayout {
                id: column

                x: 20
                y: 20
                width: parent.width - 40
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Rectangle {
                        implicitWidth: 40
                        implicitHeight: 40
                        radius: 14
                        color: Theme.accentSoft
                        border.width: 1
                        border.color: Theme.accentLine

                        Icon {
                            anchors.centerIn: parent
                            name: "lock"
                            size: 20
                            color: Theme.accentText
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        StyledText {
                            Layout.fillWidth: true
                            text: "Authentification requise"
                            font.pixelSize: Theme.fontSizeLarge + 1
                            font.weight: Font.ExtraBold
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: root.flow?.actionId ?? ""
                            color: Theme.muted
                            font.family: Theme.fontMono
                            font.pixelSize: Theme.fontSizeSmall
                            elide: Text.ElideMiddle
                        }
                    }
                }

                StyledText {
                    Layout.fillWidth: true
                    text: root.flow?.message ?? ""
                    color: Theme.fg2
                    font.weight: Font.Medium
                    wrapMode: Text.Wrap
                }

                InputField {
                    id: field

                    Layout.fillWidth: true
                    visible: root.flow?.isResponseRequired ?? false
                    placeholder: "Mot de passe"
                    password: !(root.flow?.responseVisible ?? false)
                    onAccepted: root.submit()
                    Component.onCompleted: focusInput()
                }

                StyledText {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: root.flow?.failed ? "Mot de passe incorrect, réessaie." : (root.flow?.supplementaryMessage ?? "")
                    color: root.flow?.failed || root.flow?.supplementaryIsError ? Theme.danger : Theme.muted
                    font.pixelSize: Theme.fontSizeSmall + 1
                    wrapMode: Text.Wrap
                }

                RowLayout {
                    Layout.alignment: Qt.AlignRight
                    spacing: 8

                    TextButton {
                        text: "Annuler"
                        onClicked: root.flow?.cancelAuthenticationRequest()
                    }

                    TextButton {
                        primary: true
                        icon: "check"
                        text: "Autoriser"
                        enabled: field.text !== ""
                        onClicked: root.submit()
                    }
                }
            }
        }
    }
}

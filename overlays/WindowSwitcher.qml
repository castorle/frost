pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import qs.components
import qs.services
import qs.theme

// Sélecteur Alt + Tab : carte de verre centrée, aperçus des fenêtres, titre de la
// fenêtre choisie. Préchargé (fenêtre masquée) pour prendre le clavier aussitôt ;
// valide au relâchement d'Alt, Échap annule. Se déplie à l'ouverture comme les panneaux.
PanelWindow {
    id: root

    readonly property int shadowPad: 32
    readonly property int cellWidth: 208
    readonly property int perRow: Math.max(1, Math.min(Switcher.windows.length, Math.floor((screen.width - 160) / (cellWidth + Theme.gap))))
    readonly property var selected: Switcher.windows[Switcher.index] ?? null
    property real reveal: 0

    function workspaceLabel(t: HyprlandToplevel): string {
        const name = t?.workspace?.name ?? "";
        if (!name.startsWith("special:"))
            return name;
        const s = Workspaces.specials.find(x => x.name === name.slice(8));
        return s ? s.label : name.slice(8);
    }

    function appClass(t: HyprlandToplevel): string {
        return t?.wayland?.appId || t?.lastIpcObject?.class || "";
    }

    // La fenêtre reste affichée deux ou trois images après la carte (voir Panels.closing).
    // Modifié explicitement : une liaison pouvait masquer la fenêtre dans la même image.
    property bool windowShown: false

    visible: windowShown
    screen: Panels.focusedScreen()
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: flow.width + 32 + 2 * shadowPad
    implicitHeight: column.implicitHeight + 32 + 2 * shadowPad
    onVisibleChanged: {
        if (visible)
            unfold.restart();
    }

    Connections {
        target: Switcher

        function onOpenChanged(): void {
            if (Switcher.open) {
                hideDelay.stop();
                root.windowShown = true;
            } else {
                hideDelay.restart();
            }
        }
    }

    Timer {
        id: hideDelay

        interval: 120
        onTriggered: root.windowShown = Switcher.open
    }
    color: "transparent"

    WlrLayershell.namespace: "frost-switcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    mask: Region {
        item: card.visible ? card : null
    }
    BackgroundEffect.blurRegion: Region {
        item: card.visible ? card : null
        radius: card.radius
    }

    NumberAnimation {
        id: unfold

        target: root
        property: "reveal"
        from: 0
        to: 1
        duration: Theme.durNormal
        easing.type: Theme.easing
    }

    HyprlandFocusGrab {
        active: Switcher.open
        windows: [root]
        onCleared: Switcher.cancel()
    }

    Item {
        anchors.fill: parent
        focus: true
        Keys.onReleased: event => {
            if (event.key === Qt.Key_Alt || event.key === Qt.Key_AltGr)
                Switcher.commit();
        }
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape)
                Switcher.cancel();
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                Switcher.commit();
            else if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab)
                Switcher.step(1);
            else if (event.key === Qt.Key_Left || event.key === Qt.Key_Backtab)
                Switcher.step(-1);
        }
    }

    GlassSurface {
        id: card

        x: (root.width - width) / 2
        y: (root.height - height) / 2
        width: (flow.width + 32) * (0.94 + 0.06 * root.reveal)
        height: (column.implicitHeight + 32) * (0.9 + 0.1 * root.reveal)
        radius: 22
        clip: true
        visible: Switcher.open

        layer.enabled: Theme.shadows
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Qt.rgba(0, 0, 0, Theme.dark ? 0.55 : 0.22)
            shadowBlur: 1
            shadowVerticalOffset: 10
            blurMax: 40
        }

        ColumnLayout {
            id: column

            x: (card.width - flow.width) / 2
            y: (card.height - implicitHeight) / 2
            opacity: root.reveal
            spacing: 14

            Flow {
                id: flow

                Layout.preferredWidth: root.perRow * (root.cellWidth + spacing) - spacing
                spacing: Theme.gap

                Repeater {
                    model: root.visible ? Switcher.windows : []

                    delegate: MouseArea {
                        id: cell

                        required property HyprlandToplevel modelData
                        required property int index
                        readonly property bool current: Switcher.index === index

                        width: root.cellWidth
                        height: 172
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Switcher.index = index;
                            Switcher.commit();
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: 16
                            color: cell.current ? Theme.accentSoft : cell.containsMouse ? Theme.hover : "transparent"
                            border.width: cell.current ? 1 : 0
                            border.color: Theme.accentLine

                            Behavior on color {
                                ColorAnimation {
                                    duration: Theme.durFast
                                    easing.type: Theme.easing
                                }
                            }
                        }

                        ColumnLayout {
                            anchors {
                                fill: parent
                                margins: 8
                            }
                            spacing: 8

                            // Aperçu, entouré d'accent quand la fenêtre est choisie
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 12
                                color: cell.current ? Theme.accent : Theme.line

                                ClippingRectangle {
                                    anchors {
                                        fill: parent
                                        margins: cell.current ? 2 : 1
                                    }
                                    radius: 11
                                    color: Theme.soft2

                                    ScreencopyView {
                                        anchors.fill: parent
                                        captureSource: cell.modelData.wayland
                                        live: false
                                        constraintSize: Qt.size(width, height)
                                    }

                                    // Workspace de la fenêtre
                                    Rectangle {
                                        x: 6
                                        y: 6
                                        implicitWidth: wsLabel.implicitWidth + 12
                                        implicitHeight: 18
                                        radius: 9
                                        color: Theme.alpha(Theme.card, 0.85)
                                        border.width: 1
                                        border.color: Theme.line

                                        StyledText {
                                            id: wsLabel

                                            anchors.centerIn: parent
                                            text: root.workspaceLabel(cell.modelData)
                                            color: Theme.fg2
                                            font.family: Theme.fontMono
                                            font.pixelSize: 10
                                            font.weight: Font.Bold
                                        }
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                IconImage {
                                    implicitSize: 16
                                    source: Quickshell.iconPath(DesktopEntries.heuristicLookup(root.appClass(cell.modelData))?.icon ?? root.appClass(cell.modelData), "application-x-executable")
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    text: DesktopEntries.heuristicLookup(root.appClass(cell.modelData))?.name ?? root.appClass(cell.modelData)
                                    color: cell.current ? Theme.fg : Theme.fg2
                                    font.pixelSize: Theme.fontSizeSmall + 1
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }
            }

            // Titre complet de la fenêtre choisie
            StyledText {
                Layout.fillWidth: true
                Layout.preferredWidth: flow.width
                Layout.leftMargin: 8
                Layout.rightMargin: 8
                horizontalAlignment: Text.AlignHCenter
                text: root.selected?.title ?? ""
                font.pixelSize: Theme.fontSizeLarge
                font.weight: Font.Bold
                elide: Text.ElideMiddle
            }
        }
    }
}

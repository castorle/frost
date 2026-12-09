pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import qs.components
import qs.services
import qs.theme

// Workspaces 1 à 6 en points (SPEC §5.2). Une pilule d'accent glisse d'un point à
// l'autre en s'étirant (le bord avant part le premier). Clic sur le point actif :
// menu des workspaces spéciaux, en pastilles teintées. Workspace spécial affiché :
// son icône seule, dans une pilule de sa teinte.
Item {
    id: root

    required property var bar
    readonly property HyprlandMonitor monitor: bar.monitor
    readonly property string special: Workspaces.specialOn(monitor?.name ?? "")
    readonly property bool menuOpen: Panels.isOpen("specials", bar.screen)
    readonly property Item current: special !== "" ? specialPill : menuOpen ? menu : dots

    readonly property int cellWidth: 22
    readonly property int pillWidth: 26

    // Teinte d'un workspace spécial : l'accent décalé sur le cercle chromatique
    // (Musique, Discussion = accent, Notes), pour rester accordé au thème
    function tint(index: int): color {
        const a = Theme.accent;
        const shift = [-0.11, 0, 0.11][index] ?? 0;
        return Qt.hsla((Math.max(0, a.hslHue) + shift + 1) % 1, Math.max(0.5, a.hslSaturation), a.hslLightness, 1);
    }

    // Même teinte, lisible en icône sur le verre (clair ou sombre)
    function tintText(index: int): color {
        const c = tint(index);
        return Qt.hsla(c.hslHue, c.hslSaturation, Theme.dark ? 0.8 : 0.34, 1);
    }

    implicitWidth: current.implicitWidth + 20
    implicitHeight: Theme.barButtonHeight
    clip: true

    // Capsule de verre derrière les points, légèrement bombée
    Rectangle {
        anchors.fill: parent
        anchors.topMargin: 3
        anchors.bottomMargin: 3
        radius: height / 2
        border.width: 1
        border.color: Theme.line
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Theme.soft2
            }
            GradientStop {
                position: 1
                color: Theme.soft
            }
        }
    }

    Behavior on implicitWidth {
        NumberAnimation {
            duration: Theme.durNormal
            easing.type: Theme.easing
        }
    }

    // Clic ailleurs que sur la barre : referme le menu
    HyprlandFocusGrab {
        active: root.menuOpen
        windows: [root.bar]
        onCleared: Panels.close()
    }

    component Swap: Item {
        property bool active

        anchors.centerIn: parent
        implicitHeight: Theme.barButtonHeight
        opacity: active ? 1 : 0
        scale: active ? 1 : 0.6
        visible: opacity > 0
        enabled: active

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durFast
                easing.type: Theme.easing
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: Theme.durNormal
                easing.type: Easing.OutBack
            }
        }
    }

    // Pilule unie avec halo de sa teinte (indicateur actif, workspace spécial)
    component Glow: Rectangle {
        property color tint: Theme.accent

        radius: height / 2
        color: tint

        layer.enabled: Theme.shadows
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Theme.alpha(tint, Theme.dark ? 0.75 : 0.55)
            shadowBlur: 0.5
            blurMax: 12
        }
    }

    Swap {
        id: dots

        readonly property var ids: Workspaces.ids(root.monitor)
        readonly property int activeIndex: ids.indexOf(root.monitor?.activeWorkspace?.id ?? -1)
        // Position affichée de la pilule, et sens du dernier déplacement. Modifiées
        // ensemble dans le gestionnaire : le sens doit être connu avant l'animation.
        property int shownIndex: -1
        property bool forward: true

        active: root.current === dots
        implicitWidth: ids.length * root.cellWidth
        Component.onCompleted: shownIndex = activeIndex
        onActiveIndexChanged: {
            forward = activeIndex > shownIndex;
            shownIndex = activeIndex;
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter

            Repeater {
                model: dots.ids

                delegate: MouseArea {
                    id: cell

                    required property int modelData
                    required property int index
                    readonly property bool isActive: dots.activeIndex === index
                    readonly property bool occupied: Workspaces.occupied(modelData)

                    width: root.cellWidth
                    height: Theme.barButtonHeight
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (isActive)
                            Panels.toggle("specials", root.bar.screen);
                        else
                            Workspaces.focus(modelData);
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: 8
                        height: 8
                        radius: 4
                        scale: cell.pressed ? 0.8 : cell.containsMouse && !cell.isActive ? 1.35 : 1
                        color: cell.occupied ? (cell.containsMouse ? Theme.accent : Theme.fg2) : "transparent"
                        border.width: cell.occupied ? 0 : 1.5
                        border.color: cell.containsMouse ? Theme.accent : Theme.sub

                        Behavior on scale {
                            NumberAnimation {
                                duration: Theme.durNormal
                                easing.type: Easing.OutBack
                            }
                        }
                        Behavior on color {
                            ColorAnimation {
                                duration: Theme.durFast
                                easing.type: Theme.easing
                            }
                        }
                    }
                }
            }
        }

        // Indicateur actif : deux bords animés, le bord avant plus vite (effet chenille)
        Glow {
            id: indicator

            readonly property real slot: dots.shownIndex * root.cellWidth + (root.cellWidth - root.pillWidth) / 2
            property real edgeL: slot
            property real edgeR: slot + root.pillWidth

            visible: dots.shownIndex >= 0
            x: edgeL
            width: edgeR - edgeL
            height: 10
            anchors.verticalCenter: parent.verticalCenter

            Behavior on edgeL {
                NumberAnimation {
                    duration: dots.forward ? Math.round(Theme.durNormal * 1.6) : Theme.durNormal
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on edgeR {
                NumberAnimation {
                    duration: dots.forward ? Theme.durNormal : Math.round(Theme.durNormal * 1.6)
                    easing.type: Easing.OutCubic
                }
            }
        }
    }

    Swap {
        id: menu

        active: root.current === menu
        implicitWidth: menuRow.implicitWidth

        Row {
            id: menuRow

            anchors.verticalCenter: parent.verticalCenter
            spacing: 4

            Repeater {
                model: Workspaces.specials

                delegate: MouseArea {
                    id: chip

                    required property var modelData
                    required property int index
                    readonly property color tint: root.tint(index)
                    readonly property bool occupied: Workspaces.specialOccupied(modelData.name)

                    width: 22
                    height: Theme.barButtonHeight
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        Panels.close();
                        Workspaces.toggleSpecial(modelData.name);
                    }

                    // Apparition en cascade à l'ouverture du menu
                    Connections {
                        target: menu

                        function onActiveChanged(): void {
                            if (menu.active)
                                popIn.restart();
                        }
                    }

                    SequentialAnimation {
                        id: popIn

                        PropertyAction {
                            target: face
                            property: "scale"
                            value: 0.3
                        }
                        PauseAnimation {
                            duration: Theme.durNormal > 0 ? chip.index * 45 : 0
                        }
                        NumberAnimation {
                            target: face
                            property: "scale"
                            to: 1
                            duration: Theme.durNormal + 60
                            easing.type: Easing.OutBack
                        }
                    }

                    Rectangle {
                        id: face

                        anchors.centerIn: parent
                        width: 20
                        height: 20
                        radius: 10
                        color: Theme.alpha(chip.tint, chip.pressed ? 0.4 : chip.containsMouse ? 0.3 : 0.14)
                        border.width: 1
                        border.color: Theme.alpha(chip.tint, chip.containsMouse ? 0.7 : 0.4)

                        Behavior on color {
                            ColorAnimation {
                                duration: Theme.durFast
                                easing.type: Theme.easing
                            }
                        }

                        Icon {
                            anchors.centerIn: parent
                            name: chip.modelData.icon
                            size: 12
                            color: chip.containsMouse ? Theme.fg : root.tintText(chip.index)
                        }

                        // Pastille : le workspace contient des fenêtres
                        Rectangle {
                            visible: chip.occupied
                            x: parent.width - width + 1
                            y: -1
                            width: 8
                            height: 8
                            radius: 4
                            color: chip.tint
                            border.width: 1.5
                            border.color: Theme.bar
                        }
                    }
                }
            }
        }
    }

    Swap {
        id: specialPill

        readonly property int index: Workspaces.specials.findIndex(s => s.name === root.special)

        active: root.current === specialPill
        implicitWidth: pill.width + 4

        MouseArea {
            id: pill

            anchors.centerIn: parent
            width: 44
            height: 22
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Workspaces.toggleSpecial(root.special)

            Glow {
                anchors.fill: parent
                tint: pill.containsMouse ? Qt.lighter(root.tint(specialPill.index), 1.08) : root.tint(specialPill.index)
            }

            Icon {
                anchors.centerIn: parent
                name: Workspaces.specialIcon(root.special)
                size: 14
                color: Theme.textOnAccent
            }
        }
    }
}

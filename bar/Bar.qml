import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.components
import qs.config
import qs.services
import qs.theme

// Barre du haut (SPEC §5) : pleine largeur, 34 px, trois zones.
// Surface « blob » (BLOB_SPEC) : trois fenêtres par écran.
// - Le fond : fenêtre plein écran sur la couche Top, sans clics, qui dessine en un seul
//   tracé le fond de la barre et des éléments qui en sortent (services/Surface.qml). Elle
//   ne se redessine que quand un élément bouge.
// - Le contenu de la barre : fenêtre de 34 px, transparente, sur la couche Overlay (donc
//   toujours au-dessus du fond). Ce qui s'y anime (égaliseur, horloge, survols) ne
//   redessine que cette bande, pas tout l'écran. Masquée en plein écran, comme l'ancienne
//   barre que la fenêtre plein écran recouvrait.
// - La zone réservée : petite fenêtre invisible (une fenêtre ancrée sur les 4 bords n'a pas
//   de bord pour la sienne, et le contenu masqué en plein écran ne doit pas la libérer).
Scope {
    id: scope

    required property ShellScreen modelData

    // Zone réservée
    PanelWindow {
        screen: scope.modelData
        anchors {
            top: true
            left: true
            right: true
        }
        implicitHeight: Theme.barHeight
        color: "transparent"
        mask: Region {}

        WlrLayershell.namespace: "frost-bar-zone"
        WlrLayershell.layer: WlrLayer.Bottom
    }

    // Fond de la surface
    PanelWindow {
        id: surface

        readonly property bool blob: Surface.enabled
        // { rects, fillets, fill, outline } en coordonnées de la fenêtre (= de l'écran)
        readonly property var geo: Surface.geometry(scope.modelData, width, height)

        screen: scope.modelData
        anchors {
            top: true
            left: true
            right: true
            bottom: true
        }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        WlrLayershell.namespace: "frost-surface"
        WlrLayershell.layer: WlrLayer.Top

        // Aucun clic : la bande de la barre est captée par la fenêtre du contenu
        mask: Region {}

        // Flou : barre, éléments (coins libres arrondis) et arrondis inversés (carré moins
        // disque). Emplacements fixes, vides quand ils ne servent pas.
        BackgroundEffect.blurRegion: Region {
            Region {
                width: surface.width
                height: Theme.barHeight
            }

            SurfaceRectRegion {
                rect: surface.geo.rects[1] ?? null
            }

            SurfaceRectRegion {
                rect: surface.geo.rects[2] ?? null
            }

            SurfaceRectRegion {
                rect: surface.geo.rects[3] ?? null
            }

            // Pile de notifications en plus de l'îlot, d'un panneau et du lanceur
            SurfaceRectRegion {
                rect: surface.geo.rects[4] ?? null
            }

            FilletRegion {
                fillet: surface.geo.fillets[0] ?? null
            }

            FilletRegion {
                fillet: surface.geo.fillets[1] ?? null
            }

            FilletRegion {
                fillet: surface.geo.fillets[2] ?? null
            }

            FilletRegion {
                fillet: surface.geo.fillets[3] ?? null
            }

            FilletRegion {
                fillet: surface.geo.fillets[4] ?? null
            }

            FilletRegion {
                fillet: surface.geo.fillets[5] ?? null
            }

            FilletRegion {
                fillet: surface.geo.fillets[6] ?? null
            }

            FilletRegion {
                fillet: surface.geo.fillets[7] ?? null
            }

            FilletRegion {
                fillet: surface.geo.fillets[8] ?? null
            }

            FilletRegion {
                fillet: surface.geo.fillets[9] ?? null
            }

            FilletRegion {
                fillet: surface.geo.fillets[10] ?? null
            }

            FilletRegion {
                fillet: surface.geo.fillets[11] ?? null
            }
        }

        // Emplacements de flou ci-dessus : 5 rectangles, 12 arrondis. Au-delà, le reste de la
        // surface ne serait plus flouté : signalé une fois dans le journal
        property bool blurOverflowWarned: false
        onGeoChanged: {
            if (!blurOverflowWarned && (geo.rects.length > 5 || geo.fillets.length > 12)) {
                blurOverflowWarned = true;
                console.warn(`frost: surface avec ${geo.rects.length} rectangles et ${geo.fillets.length} arrondis, flou limité à 5 et 12 (bar/Bar.qml)`);
            }
        }

        // Porte l'inhibiteur de veille : toujours affichée, sur la couche de l'ancienne barre
        Component.onCompleted: Panels.registerSurface(scope.modelData, surface)

        // Ombre unique de la surface, seulement à l'extérieur : la même forme, opaque,
        // portant l'ombre, masquée par la forme elle-même (sinon l'ombre se verrait à
        // travers le verre translucide)
        Loader {
            anchors.fill: parent
            // Coupée par défaut sur le portable (Config.surfaceShadow)
            active: surface.blob && Theme.shadows && Config.surfaceShadow

            sourceComponent: Item {
                Shape {
                    id: shadowShape

                    anchors.fill: parent
                    visible: false
                    preferredRendererType: Shape.CurveRenderer
                    layer.enabled: true

                    ShapePath {
                        fillColor: "black"
                        strokeColor: "transparent"
                        strokeWidth: -1
                        fillRule: ShapePath.WindingFill

                        PathSvg {
                            path: surface.geo.fill
                        }
                    }
                }

                MultiEffect {
                    anchors.fill: parent
                    source: shadowShape
                    shadowEnabled: true
                    shadowColor: Qt.rgba(0, 0, 0, Theme.dark ? 0.45 : 0.18)
                    shadowBlur: 1
                    shadowVerticalOffset: 4
                    blurMax: 32
                    maskEnabled: true
                    maskInverted: true
                    maskSource: shadowShape
                }
            }
        }

        // Remplissage (une seule couleur, chaque pixel peint une fois) et liseré qui suit
        // le contour extérieur, sans ligne aux jonctions
        Shape {
            anchors.fill: parent
            visible: surface.blob
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: Theme.bar
                strokeColor: "transparent"
                strokeWidth: -1
                fillRule: ShapePath.WindingFill

                PathSvg {
                    path: surface.geo.fill
                }
            }

            ShapePath {
                fillColor: "transparent"
                strokeColor: Theme.line
                strokeWidth: 1
                capStyle: ShapePath.FlatCap
                joinStyle: ShapePath.RoundJoin

                PathSvg {
                    path: surface.geo.outline
                }
            }
        }

        Item {
            width: parent.width
            height: Theme.barHeight

            // Ancien rendu (surface « blob » désactivée) : verre dépoli pleine largeur,
            // teinte, reflet, liseré bas
            GlassSurface {
                anchors.fill: parent
                visible: !surface.blob
                color: Theme.bar
                border.width: 0
                edge: false

                Rectangle {
                    anchors {
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                    }
                    height: 1
                    color: Theme.line
                }

                Rectangle {
                    anchors {
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                        bottomMargin: 1
                    }
                    height: 1
                    color: Theme.alpha(Theme.glassEdge, 0.25)
                }
            }
        }
    }

    // Contenu de la barre
    PanelWindow {
        id: root

        readonly property HyprlandMonitor monitor: Hyprland.monitorFor(scope.modelData)

        screen: scope.modelData
        visible: !Surface.fullscreenOn(scope.modelData)
        anchors {
            top: true
            left: true
            right: true
        }
        implicitHeight: Theme.barHeight
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        WlrLayershell.namespace: "frost-bar"
        WlrLayershell.layer: WlrLayer.Overlay

        // Les 2 × 2 px des coins laissent passer la souris vers les coins actifs
        // (overlays/Corners.qml, couche Top, sous cette fenêtre)
        mask: Region {
            width: root.width
            height: root.height

            Region {
                intersection: Intersection.Subtract
                width: 2
                height: 2
            }

            Region {
                intersection: Intersection.Subtract
                x: root.width - 2
                width: 2
                height: 2
            }
        }

        Component.onCompleted: Panels.registerBar(scope.modelData, root)

        // Clic sur une zone vide : referme le panneau ou le menu ouvert
        MouseArea {
            anchors.fill: parent
            onClicked: Panels.close()
        }

        RowLayout {
            anchors {
                left: parent.left
                leftMargin: 6
                verticalCenter: parent.verticalCenter
            }
            spacing: 4

            LauncherButton {
                screen: root.screen
            }

            WorkspaceDots {
                bar: root
            }
        }

        RowLayout {
            anchors.centerIn: parent
            spacing: 4

            // Média, heure et météo : ouvre l'îlot central (island/IslandWindow.qml)
            IslandPill {
                screen: root.screen
            }
        }

        RowLayout {
            anchors {
                right: parent.right
                rightMargin: 6
                verticalCenter: parent.verticalCenter
            }
            spacing: 4

            KeyboardLayout {}

            Tray {
                bar: root
            }

            RecordIndicator {}

            UpdatesButton {
                screen: root.screen
            }

            SyncthingAlert {
                screen: root.screen
            }

            StatusGroup {
                screen: root.screen
            }


            PowerButton {
                screen: root.screen
            }
        }
    }
}

import QtQuick
import qs.theme

// Surface en verre dépoli : teinte translucide (le flou vient du compositeur via
// BackgroundEffect sur la fenêtre), reflet dégradé vers le haut et liseré lumineux
// le long du bord supérieur. Les enfants se dessinent par-dessus.
// `bare` : aucun fond (élément attaché à la surface « blob », dessiné par la barre).
Rectangle {
    id: root

    property bool edge: true
    property bool bare: false
    property color tint: Theme.panel

    color: bare ? "transparent" : tint
    border.width: bare ? 0 : 1
    border.color: Theme.line

    Rectangle {
        visible: !root.bare
        anchors {
            fill: parent
            margins: root.border.width
        }
        radius: Math.max(0, root.radius - root.border.width)
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Theme.glassSheen
            }
            GradientStop {
                position: 0.5
                color: "transparent"
            }
        }
    }

    Rectangle {
        visible: root.edge && !root.bare
        x: root.radius * 0.7
        y: 1
        width: parent.width - 2 * x
        height: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal

            GradientStop {
                position: 0
                color: "transparent"
            }
            GradientStop {
                position: 0.5
                color: Theme.glassEdge
            }
            GradientStop {
                position: 1
                color: "transparent"
            }
        }
    }
}

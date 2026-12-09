import QtQuick
import QtQuick.Shapes
import qs.theme
import "icons.js" as Icons

// Icône Lucide au trait, ou logo plein (simple-icons), dessinée en vectoriel
// depuis icons.js (viewBox 24×24).
Item {
    id: root

    property string name
    property color color: Theme.fg2
    property real size: Theme.iconSize
    readonly property bool filled: Icons.filled[name] === true

    implicitWidth: size
    implicitHeight: size

    onNameChanged: {
        if (name !== "" && Icons.paths[name] === undefined)
            console.warn(`frost: icône inconnue « ${name} » (à ajouter dans tools/gen-icons.py)`);
    }

    Shape {
        anchors.centerIn: parent
        width: 24
        height: 24
        scale: root.size / 24
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: root.filled ? root.color : "transparent"
            strokeColor: root.filled ? "transparent" : root.color
            strokeWidth: root.filled ? -1 : Theme.iconStroke
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            PathSvg {
                path: Icons.paths[root.name] ?? ""
            }
        }
    }
}

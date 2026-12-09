import QtQuick
import Quickshell

// Région d'un arrondi inversé (flou de la surface « blob ») : le carré r × r au point
// de contact (fx, fy), côté (dx, dy), moins le disque de rayon r centré en
// (fx + dx·r, fy + dy·r). `fillet` : objet { x, y, dx, dy, r } de Surface.geometry().
Region {
    id: root

    property var fillet: null
    readonly property real r: fillet?.r ?? 0
    readonly property real cx: fillet ? fillet.x + fillet.dx * r : 0
    readonly property real cy: fillet ? fillet.y + fillet.dy * r : 0

    x: fillet ? Math.floor(Math.min(fillet.x, cx)) : 0
    y: fillet ? Math.floor(Math.min(fillet.y, cy)) : 0
    width: r > 0.5 ? Math.ceil(r) : 0
    height: r > 0.5 ? Math.ceil(r) : 0

    Region {
        shape: RegionShape.Ellipse
        intersection: Intersection.Subtract
        x: Math.round(root.cx - root.r)
        y: Math.round(root.cy - root.r)
        width: Math.round(2 * root.r)
        height: Math.round(2 * root.r)
    }
}

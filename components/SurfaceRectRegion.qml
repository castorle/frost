import QtQuick
import Quickshell

// Région d'un élément de la surface « blob » (flou) : rectangle à coins indépendants.
// `rect` : objet { x, y, w, h, tl, tr, br, bl } de Surface.geometry().
Region {
    property var rect: null

    x: rect ? Math.floor(rect.x) : 0
    y: rect ? Math.floor(rect.y) : 0
    width: rect ? Math.ceil(rect.w) : 0
    height: rect ? Math.ceil(rect.h) : 0
    topLeftRadius: rect ? Math.round(rect.tl) : 0
    topRightRadius: rect ? Math.round(rect.tr) : 0
    bottomRightRadius: rect ? Math.round(rect.br) : 0
    bottomLeftRadius: rect ? Math.round(rect.bl) : 0
}

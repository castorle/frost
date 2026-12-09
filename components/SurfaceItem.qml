import QtQuick
import Quickshell
import qs.services

// Élément attaché à la surface « blob » (services/Surface.qml). Géométrie en
// coordonnées de l'écran, liée aux propriétés animées de l'élément pour que le fond
// (dessiné par la barre) et le contenu bougent dans la même image. Déclaré tant qu'il
// existe : un panneau qui se replie reste chargé jusqu'à la fin de son animation.
QtObject {
    property ShellScreen screen: null
    // Dessiné par la surface (faux en mode détaché)
    property bool active: true
    // L'élément s'ouvre : prioritaire pour le liseré quand deux éléments se chevauchent
    property bool opening: false
    property real x: 0
    property real y: 0
    property real width: 0
    property real height: 0
    // Rayon des coins libres (ceux qui ne touchent ni la barre ni un bord)
    property real radius: 0

    Component.onCompleted: Surface.register(this)
    Component.onDestruction: Surface.unregister(this)
}

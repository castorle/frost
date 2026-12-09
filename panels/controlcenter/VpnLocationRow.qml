import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services
import qs.theme

// Lieu VPN (page VPN) : drapeau et nom ; clic = connexion. Étoile : favori ; flèche :
// villes du pays. `loc` : « France », « France/Paris », « #Double_VPN ».
ListRow {
    id: root

    property string loc
    property bool current: false
    property bool expandable: false
    property bool expanded: false
    property bool city: false

    signal toggleExpand

    emoji: city ? "" : Vpn.flag(Vpn.locationCountry(loc))
    icon: city ? "map-pin" : Vpn.locationIcon(loc)
    title: city ? Vpn.plain(loc.split("/")[1] ?? "") : Vpn.label(loc)
    subtitle: current ? "Connecté" : ""
    highlighted: current
    onClicked: {
        if (!current)
            Vpn.connectTo(loc);
    }

    IconButton {
        icon: "star"
        iconColor: Vpn.isFavorite(root.loc) ? Theme.accentText : Theme.muted
        highlighted: Vpn.isFavorite(root.loc)
        onClicked: Vpn.toggleFavorite(root.loc)
    }

    IconButton {
        visible: root.expandable
        icon: root.expanded ? "chevron-up" : "chevron-down"
        onClicked: root.toggleExpand()
    }
}

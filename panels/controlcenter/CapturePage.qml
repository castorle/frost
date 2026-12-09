import QtQuick
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import Quickshell.Widgets
import qs.components
import qs.services
import qs.theme

// Sous-page Capture : type, délai, éditeur satty, dernières captures.
ColumnLayout {
    id: root

    // Intégrée à la fenêtre Paramètres : pas de retour ni de titre
    property bool embedded: false

    signal back

    spacing: 10

    PageHeader {
        compact: root.embedded
        title: "Capture"
        onBack: root.back()
    }

    SectionTitle {
        text: "Type"
    }

    Segmented {
        Layout.fillWidth: true
        model: [{ id: "region", label: "Zone" }, { id: "window", label: "Fenêtre" }, { id: "screen", label: "Écran entier" }]
        current: Capture.mode
        onSelected: id => Capture.mode = id
    }

    SectionTitle {
        text: "Délai"
    }

    Segmented {
        Layout.fillWidth: true
        model: [{ id: 0, label: "Aucun" }, { id: 3, label: "3 s" }, { id: 5, label: "5 s" }]
        current: Capture.delay
        onSelected: id => Capture.delay = id
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 4

        StyledText {
            Layout.fillWidth: true
            text: "Ouvrir dans l'éditeur (satty)"
        }

        Switch {
            checked: Capture.editor
            onToggled: Capture.editor = !Capture.editor
        }
    }

    StyledText {
        Layout.fillWidth: true
        text: `Copie dans le presse-papier et enregistrement dans ${Capture.dir.replace(/^\/home\/[^/]+/, "~")}`
        color: Theme.muted
        font.pixelSize: Theme.fontSizeSmall
        font.weight: Font.Medium
        wrapMode: Text.Wrap
    }

    // Dernières captures (6 plus récentes) : clic pour ouvrir, bouton pour le dossier
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 6
        visible: captures.count > 0

        StyledText {
            Layout.fillWidth: true
            text: "Dernières captures"
            color: Theme.sub
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.ExtraBold
        }

        TextButton {
            icon: "folder"
            text: "Dossier"
            onClicked: Qt.openUrlExternally(`file://${Capture.dir}`)
        }
    }

    FolderListModel {
        id: captures

        folder: Capture.dir !== "" ? `file://${Capture.dir}` : ""
        nameFilters: ["*.png", "*.jpg"]
        showDirs: false
        sortField: FolderListModel.Time
    }

    Grid {
        Layout.fillWidth: true
        visible: captures.count > 0
        columns: 3
        spacing: 6

        Repeater {
            model: captures

            delegate: MouseArea {
                id: shot

                required property url fileUrl
                required property int index

                visible: index < 6
                // Largeur de la page, pas de la grille (sinon boucle de mise en page)
                width: (root.width - 12) / 3
                height: width * 0.62
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Qt.openUrlExternally(fileUrl)

                ClippingRectangle {
                    anchors.fill: parent
                    radius: 10
                    color: Theme.soft2
                    border.width: 1
                    border.color: shot.containsMouse ? Theme.accentLine : Theme.line

                    Image {
                        anchors.fill: parent
                        source: shot.fileUrl
                        sourceSize: Qt.size(240, 150)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                }
            }
        }
    }

    TextButton {
        Layout.alignment: Qt.AlignRight
        primary: true
        icon: "scan"
        text: "Capturer"
        onClicked: Capture.take(Capture.mode)
    }
}

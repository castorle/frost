pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services
import qs.theme

// Focus média : pochette, titre, artiste · source, contrôles ; progression cliquable ;
// paroles (3 lignes, 7 une fois dépliées) seulement si le morceau en a.
ColumnLayout {
    id: root

    readonly property real position: Media.player?.position ?? 0
    readonly property bool canSeek: (Media.player?.canSeek ?? false) && Media.length > 0

    spacing: 10

    function seek(seconds: real): void {
        if (canSeek)
            Media.player.position = Math.max(0, Math.min(Media.length, seconds));
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        Artwork {
            size: 48
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            StyledText {
                Layout.fillWidth: true
                text: Media.title || "Rien en lecture"
                font.pixelSize: Theme.fontSizeLarge - 1
                font.weight: Font.Bold
                elide: Text.ElideRight
            }

            StyledText {
                Layout.fillWidth: true
                visible: text !== ""
                text: [Media.artist, Media.source].filter(s => s !== "").join(" · ")
                color: Theme.muted
                font.pixelSize: Theme.fontSizeSmall
                elide: Text.ElideRight
            }
        }

        MediaControls {
            visible: Media.available
        }
    }

    // Progression : position, barre (clic ou glisser pour se déplacer), durée
    RowLayout {
        Layout.fillWidth: true
        visible: Media.length > 0
        spacing: 8

        StyledText {
            text: Media.formatTime(root.position)
            color: Theme.muted
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeSmall
        }

        Item {
            id: seekBar

            readonly property real shown: seekArea.pressed ? seekArea.value : Math.min(1, root.position / Math.max(1, Media.length))

            Layout.fillWidth: true
            implicitHeight: 14

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: seekArea.containsMouse || seekArea.pressed ? 5 : 3
                radius: height / 2
                color: Theme.soft2

                Behavior on height {
                    NumberAnimation {
                        duration: Theme.durFast
                    }
                }

                Rectangle {
                    width: Math.max(parent.height, parent.width * seekBar.shown)
                    height: parent.height
                    radius: parent.radius
                    color: Theme.accent
                }
            }

            MouseArea {
                id: seekArea

                property real value: 0

                anchors.fill: parent
                enabled: root.canSeek
                hoverEnabled: true
                preventStealing: true
                cursorShape: Qt.PointingHandCursor
                onPressed: mouse => value = Math.max(0, Math.min(1, mouse.x / width))
                onPositionChanged: mouse => {
                    if (pressed)
                        value = Math.max(0, Math.min(1, mouse.x / width));
                }
                onReleased: root.seek(value * Media.length)
            }
        }

        StyledText {
            text: Media.formatTime(Media.length)
            color: Theme.muted
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeSmall
        }
    }

    // Paroles : clic pour déplier / replier ; dépliées, clic sur une autre ligne → s'y rendre
    Item {
        id: lyrics

        readonly property bool synced: Lyrics.status === "synced"
        readonly property int rows: Island.lyricsExpanded ? 7 : 3
        readonly property int rowHeight: 22
        property real position: root.position
        readonly property int current: Lyrics.indexAt(position)

        Layout.fillWidth: true
        Layout.preferredHeight: rows * rowHeight + 8
        visible: Lyrics.hasLyrics

        Rectangle {
            anchors.fill: parent
            radius: Theme.tileRadius
            color: lyricsArea.containsMouse ? Theme.soft : "transparent"

            Behavior on color {
                ColorAnimation {
                    duration: Theme.durFast
                }
            }
        }

        MouseArea {
            id: lyricsArea

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => {
                if (Island.lyricsExpanded && lyrics.synced) {
                    const p = mapToItem(lyricsList.contentItem, mouse.x, mouse.y);
                    const i = lyricsList.indexAt(p.x, p.y);
                    if (i >= 0 && i !== lyrics.current) {
                        root.seek(Lyrics.lines[i].time);
                        return;
                    }
                }
                Island.lyricsExpanded = !Island.lyricsExpanded;
            }
            onWheel: wheel => {
                if (!lyrics.synced)
                    plainFlick.flick(0, wheel.angleDelta.y * 8);
            }
        }

        ListView {
            id: lyricsList

            anchors.fill: parent
            anchors.topMargin: 4
            anchors.bottomMargin: 4
            visible: lyrics.synced
            clip: true
            interactive: false
            model: lyrics.synced ? Lyrics.lines : []
            // Réglé à la main : le ListView remet currentIndex à 0 à chaque nouveau modèle
            readonly property int target: Math.max(0, lyrics.current)
            onTargetChanged: currentIndex = target
            onCountChanged: {
                currentIndex = target;
                positionViewAtIndex(target, ListView.Center);
            }
            highlightRangeMode: ListView.StrictlyEnforceRange
            preferredHighlightBegin: (height - lyrics.rowHeight) / 2
            preferredHighlightEnd: (height + lyrics.rowHeight) / 2
            highlightMoveDuration: Theme.durIslandContent

            delegate: StyledText {
                required property var modelData
                required property int index
                readonly property int offset: index - lyrics.current

                width: ListView.view.width
                height: lyrics.rowHeight
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: modelData.text === "" ? "♪" : modelData.text
                color: offset === 0 ? Theme.accentText : offset === 1 ? Theme.fg2 : Theme.muted
                opacity: offset === 0 || offset === 1 ? 1 : 0.6
                font.pixelSize: offset === 0 ? 15 : Theme.fontSize
                font.weight: offset === 0 ? Font.Bold : Font.Medium

                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.durNormal
                    }
                }
            }
        }

        // Paroles non synchronisées : texte statique, qui défile à la molette
        Flickable {
            id: plainFlick

            anchors.fill: parent
            anchors.margins: 4
            visible: Lyrics.status === "plain"
            clip: true
            interactive: false
            contentHeight: plainText.implicitHeight
            boundsBehavior: Flickable.StopAtBounds

            StyledText {
                id: plainText

                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                lineHeight: 22
                lineHeightMode: Text.FixedHeight
                text: Lyrics.plain
                color: Theme.fg2
                font.weight: Font.Medium
            }
        }
    }
}

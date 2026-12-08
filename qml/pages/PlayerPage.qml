import QtQuick 2.6
import Sailfish.Silica 1.0

// Uppspelningssida: omslag, titel, seek, hastighet och play/paus.
Page {
    id: playerPage
    allowedOrientations: Orientation.All
    backNavigation: player.playing ? false : true

    property string errorText: ""

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: playerColumn.height
        contentWidth: parent.width

        PullDownMenu {
            MenuItem {
                text: "Stäng spelaren"
                onClicked: {
                    player.stop()
                    pageStack.pop()
                }
            }
        }

        Column {
            id: playerColumn
            width: parent.width
            spacing: Theme.paddingLarge
            topPadding: Theme.paddingLarge

            Image {
                id: cover
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width * 0.7, Theme.itemSizeLarge * 2.4)
                height: width
                fillMode: Image.PreserveAspectCrop
                source: player.coverUrl
                asynchronous: true
                Rectangle {
                    anchors.fill: parent
                    color: Theme.rgba(Theme.highlightBackgroundColor, 0.3)
                    visible: cover.status !== Image.Ready
                }
            }

            Label {
                visible: playerPage.errorText.length > 0
                width: parent.width - 2 * Theme.horizontalPageMargin
                x: Theme.horizontalPageMargin
                wrapMode: Text.Wrap
                color: Theme.errorColor
                font.pixelSize: Theme.fontSizeSmall
                text: playerPage.errorText
            }

            Column {
                width: parent.width - 2 * Theme.horizontalPageMargin
                x: Theme.horizontalPageMargin
                spacing: Theme.paddingSmall
                Label {
                    width: parent.width
                    wrapMode: Text.Wrap
                    horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: Theme.fontSizeLarge
                    text: player.title
                }
                Label {
                    width: parent.width
                    wrapMode: Text.Wrap
                    horizontalAlignment: Text.AlignHCenter
                    color: Theme.secondaryColor
                    text: player.author
                    visible: text.length > 0
                }
            }

            // Position och seek
            Column {
                width: parent.width - 2 * Theme.horizontalPageMargin
                x: Theme.horizontalPageMargin
                spacing: Theme.paddingSmall

                Slider {
                    id: seekSlider
                    width: parent.width
                    minimumValue: 0
                    maximumValue: player.duration > 0 ? player.duration : 1
                    value: player.position
                    enabled: player.duration > 0
                    onDownChanged: {
                        if (!down)
                            player.seek(value)
                    }
                    // Följ uppspelningen när användaren inte drar
                    Connections {
                        target: player
                        onPositionChanged: {
                            if (!seekSlider.down)
                                seekSlider.value = player.position
                        }
                    }
                }
                Row {
                    width: parent.width
                    Label {
                        width: parent.width / 2
                        font.pixelSize: Theme.fontSizeExtraSmall
                        color: Theme.secondaryColor
                        text: formatTime(player.position)
                    }
                    Label {
                        width: parent.width / 2
                        horizontalAlignment: Text.AlignRight
                        font.pixelSize: Theme.fontSizeExtraSmall
                        color: Theme.secondaryColor
                        text: formatTime(player.duration)
                    }
                }
            }

            // Kontroller
            Row {
                width: parent.width
                spacing: Theme.paddingMedium
                Button {
                    width: (parent.width - Theme.paddingMedium * 2) / 3
                    text: "-15 s"
                    onClicked: player.seekRelative(-15000)
                }
                Button {
                    width: (parent.width - Theme.paddingMedium * 2) / 3
                    text: player.playing ? "Paus" : "Spela"
                    onClicked: player.togglePlayPause()
                }
                Button {
                    width: (parent.width - Theme.paddingMedium * 2) / 3
                    text: "+30 s"
                    onClicked: player.seekRelative(30000)
                }
            }

            // Hastighet
            Row {
                width: parent.width
                spacing: Theme.paddingSmall
                Repeater {
                    model: [0.75, 1.0, 1.25, 1.5, 2.0]
                    delegate: Button {
                        width: (parent.width - Theme.paddingSmall * 4) / 5
                        text: modelData + "×"
                        highlighted: Math.abs(player.speed - modelData) < 0.01
                        onClicked: player.speed = modelData
                    }
                }
            }
        }

        VerticalScrollDecorator { }
    }

    function formatTime(ms) {
        if (ms <= 0)
            return "0:00"
        var totalSec = Math.floor(ms / 1000)
        var h = Math.floor(totalSec / 3600)
        var m = Math.floor((totalSec % 3600) / 60)
        var s = totalSec % 60
        var mm = m < 10 ? "0" + m : "" + m
        var ss = s < 10 ? "0" + s : "" + s
        return h > 0 ? h + ":" + mm + ":" + ss : mm + ":" + ss
    }

    Connections {
        target: player
        onPlaybackError: {
            playerPage.errorText = message
            console.log("Uppspelningsfel: " + message)
        }
    }
}

import QtQuick 2.6
import Sailfish.Silica 1.0

// Detaljsida för ett biblioteksobjekt: omslag, metadata, förlopp och uppspelning.
Page {
    id: detailsPage

    property string itemId: ""
    property var item: null
    property var progress: null
    property int pendingItem: -1
    property int pendingProgress: -1

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: contentColumn.height
        contentWidth: parent.width

        PullDownMenu {
            MenuItem {
                text: "Spela upp"
                enabled: detailsPage.item !== null
                onClicked: startPlayback(false)
            }
            MenuItem {
                text: "Spela från början"
                enabled: detailsPage.item !== null
                onClicked: startPlayback(true)
            }
        }

        Column {
            id: contentColumn
            width: parent.width
            spacing: Theme.paddingMedium

            PageHeader { title: "Detaljer" }

            Item {
                width: parent.width
                height: coverImage.height + Theme.paddingMedium
                Image {
                    id: coverImage
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(parent.width * 0.5, Theme.itemSizeLarge * 2)
                    height: width * 1.5
                    fillMode: Image.PreserveAspectCrop
                    source: absClient.coverUrl(detailsPage.itemId)
                    asynchronous: true
                    Rectangle {
                        anchors.fill: parent
                        color: Theme.rgba(Theme.highlightBackgroundColor, 0.3)
                        visible: coverImage.status !== Image.Ready
                    }
                }
            }

            Column {
                width: parent.width - 2 * Theme.horizontalPageMargin
                x: Theme.horizontalPageMargin
                spacing: Theme.paddingSmall

                Label {
                    width: parent.width
                    wrapMode: Text.Wrap
                    font.pixelSize: Theme.fontSizeLarge
                    text: metadata.title || ""
                }
                Label {
                    width: parent.width
                    wrapMode: Text.Wrap
                    color: Theme.secondaryColor
                    font.pixelSize: Theme.fontSizeMedium
                    text: metadata.authorName ? "Av " + metadata.authorName : ""
                    visible: text.length > 0
                }
                Label {
                    width: parent.width
                    wrapMode: Text.Wrap
                    color: Theme.secondaryColor
                    font.pixelSize: Theme.fontSizeSmall
                    visible: text.length > 0
                    text: {
                        if (!detailsPage.item || !detailsPage.item.media)
                            return ""
                        var mins = Math.floor(detailsPage.item.media.duration / 60)
                        return mins + " min"
                    }
                }
                ProgressBar {
                    width: parent.width
                    visible: detailsPage.progress !== null && detailsPage.progress.progress > 0
                    minimumValue: 0
                    maximumValue: 1
                    value: detailsPage.progress ? detailsPage.progress.progress : 0
                    valueText: detailsPage.progress
                        ? Math.round(detailsPage.progress.progress * 100) + " % klart"
                        : ""
                }
                Label {
                    width: parent.width
                    wrapMode: Text.Wrap
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.secondaryColor
                    text: metadata.description || ""
                    visible: text.length > 0
                }
            }

            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                text: hasProgress() ? "Fortsätt lyssna" : "Spela upp"
                onClicked: startPlayback(false)
            }
        }

        VerticalScrollDecorator { }
    }

    // metadata-objekt från item.media.metadata (bok) eller item.media.metadata (podcast)
    property var metadata: {
        if (!item || !item.media || !item.media.metadata)
            return ({})
        return item.media.metadata
    }

    function hasProgress() {
        return detailsPage.progress !== null && detailsPage.progress.progress > 0
    }

    function startPlayback(fromStart) {
        var resume = -1
        if (!fromStart && hasProgress())
            resume = detailsPage.progress.time
        player.play(detailsPage.itemId,
                    metadata.title || "",
                    metadata.authorName || "",
                    resume)
        pageStack.push(Qt.resolvedUrl("PlayerPage.qml"))
    }

    function refresh() {
        pendingItem = absClient.getItem(itemId)
        pendingProgress = absClient.getMediaProgress(itemId)
    }

    onStatusChanged: {
        if (status === PageStatus.Active && item === null)
            refresh()
    }

    Connections {
        target: absClient
        onRequestFinished: {
            if (id === detailsPage.pendingItem) {
                detailsPage.pendingItem = -1
                detailsPage.item = result
            } else if (id === detailsPage.pendingProgress) {
                detailsPage.pendingProgress = -1
                detailsPage.progress = result
            }
        }
        onRequestFailed: {
            if (id === detailsPage.pendingProgress) {
                // Saknar progress = aldrig påbörjad; inte ett fel för användaren
                detailsPage.pendingProgress = -1
                detailsPage.progress = null
            } else if (id === detailsPage.pendingItem) {
                detailsPage.pendingItem = -1
            }
        }
    }
}

import QtQuick 2.6
import Sailfish.Silica 1.0
import ".."

// Biblioteksvy: rutnät över alla objekt i ett bibliotek.
Page {
    id: bookshelfPage

    property string libraryId: ""
    property string libraryName: ""
    property var items: []
    property int pendingItems: -1
    property bool loading: false

    SilicaGridView {
        id: grid
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: parent.height - (AppGlobals.playerVisible ? AppGlobals.playerBarHeight : 0)
        cellWidth: Math.floor(width / 3)
        cellHeight: cellWidth * 1.5
        header: PageHeader { title: libraryName }
        model: items
        delegate: Item {
            width: grid.cellWidth
            height: grid.cellHeight
            Rectangle {
                anchors.fill: parent
                anchors.margins: Theme.paddingSmall
                color: Theme.rgba(Theme.highlightBackgroundColor, 0.15)
                radius: Theme.paddingSmall
                Image {
                    id: cover
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    source: absClient.coverUrl(modelData.id)
                    asynchronous: true
                    clip: true
                    Rectangle {
                        anchors.fill: parent
                        color: Theme.rgba(0, 0, 0, 0.35)
                        visible: cover.status !== Image.Ready
                    }
                }
                Label {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: Theme.paddingSmall
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: Theme.primaryColor
                    text: modelData.media && modelData.media.metadata ? modelData.media.metadata.title : ""
                }
            }
            MouseArea {
                anchors.fill: parent
                onClicked: {
                    // Poddar öppnar poddsidan, böcker detaljsidan
                    var page = modelData.mediaType === "podcast"
                            ? "PodcastPage.qml" : "BookDetailsPage.qml"
                    pageStack.push(Qt.resolvedUrl(page), {
                        "itemId": modelData.id,
                        "item": modelData
                    })
                }
            }
        }

        PullDownMenu {
            MenuItem {
                text: "Uppdatera"
                onClicked: bookshelfPage.refresh()
            }
        }

        ViewPlaceholder {
            enabled: !loading && items.length === 0
            text: "Inga objekt i biblioteket"
        }
    }

    function refresh() {
        loading = true
        pendingItems = absClient.getLibraryItems(libraryId)
    }

    onStatusChanged: {
        if (status === PageStatus.Active)
            refresh()
    }

    Connections {
        target: absClient
        onRequestFinished: {
            if (id === bookshelfPage.pendingItems) {
                bookshelfPage.pendingItems = -1
                bookshelfPage.items = result.results || []
                bookshelfPage.loading = false
            }
        }
        onRequestFailed: {
            if (id === bookshelfPage.pendingItems) {
                bookshelfPage.pendingItems = -1
                bookshelfPage.loading = false
            }
        }
    }
}

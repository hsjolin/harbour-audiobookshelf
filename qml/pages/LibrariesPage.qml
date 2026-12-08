import QtQuick 2.6
import Sailfish.Silica 1.0

// Huvudsida: "Fortsätt lyssna" överst, sedan lista över bibliotek.
Page {
    id: librariesPage
    allowedOrientations: Orientation.Portrait

    property var pending: ({})   // requestId -> "libraries" | "continue"
    property var libraries: []
    property var continueListening: []
    property bool loading: false

    SilicaListView {
        id: listView
        anchors.fill: parent
        header: Column {
            width: listView.width
            spacing: Theme.paddingMedium

            PageHeader { title: "Audiobookshelf" }

            // --- Fortsätt lyssna ---
            SectionHeader {
                visible: continueListening.length > 0
                text: "Fortsätt lyssna"
            }
            SilicaListView {
                visible: continueListening.length > 0
                width: parent.width
                height: Theme.itemSizeMedium
                orientation: ListView.Horizontal
                spacing: Theme.paddingMedium
                model: continueListening
                delegate: Item {
                    width: Theme.itemSizeMedium * 0.8
                    height: listView.height
                    Rectangle {
                        anchors.fill: parent
                        color: Theme.rgba(Theme.highlightBackgroundColor, 0.2)
                        radius: Theme.paddingSmall
                        Image {
                            anchors.fill: parent
                            fillMode: Image.PreserveAspectCrop
                            source: absClient.coverUrl(modelData.id)
                            asynchronous: true
                            clip: true
                        }
                        Rectangle {
                            anchors.left: parent.left
                            anchors.bottom: parent.bottom
                            height: Theme.paddingSmall
                            color: Theme.highlightColor
                            visible: modelData.userMediaProgress && modelData.userMediaProgress.progress > 0
                            width: parent.width * (modelData.userMediaProgress ? modelData.userMediaProgress.progress : 0)
                        }
                        Label {
                            anchors.fill: parent
                            anchors.margins: Theme.paddingSmall
                            verticalAlignment: Text.AlignBottom
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            font.pixelSize: Theme.fontSizeExtraSmall
                            color: Theme.primaryColor
                            text: modelData.media && modelData.media.metadata ? modelData.media.metadata.title : ""
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: pageStack.push(Qt.resolvedUrl("BookDetailsPage.qml"), {
                            "itemId": modelData.id,
                            "item": modelData,
                            "episodeId": modelData.episodeId || ""
                        })
                    }
                }
            }

            SectionHeader { text: "Bibliotek" }
        }
        model: libraries
        delegate: ListItem {
            contentHeight: Theme.itemSizeMedium
            Label {
                x: Theme.horizontalPageMargin
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 2 * Theme.horizontalPageMargin - Theme.paddingMedium
                truncationMode: TruncationMode.Fade
                text: modelData.name
            }
            Label {
                anchors.right: parent.right
                anchors.rightMargin: Theme.horizontalPageMargin
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.secondaryColor
                font.pixelSize: Theme.fontSizeSmall
                text: modelData.mediaType === "book" ? "Böcker" : "Poddar"
            }
            onClicked: pageStack.push(Qt.resolvedUrl("BookshelfPage.qml"), {
                "libraryId": modelData.id,
                "libraryName": modelData.name
            })
        }

        PullDownMenu {
            MenuItem {
                text: "Logga ut"
                onClicked: absClient.logout()
            }
            MenuItem {
                text: "Uppdatera"
                onClicked: librariesPage.refresh()
            }
        }

        ViewPlaceholder {
            enabled: !loading && libraries.length === 0
            text: "Inga bibliotek hittades"
            hintText: "Kontrollera server-URL och att du har åtkomst"
        }
    }

    function refresh() {
        loading = true
        var id1 = absClient.getLibraries()
        pending[id1] = "libraries"
        var id2 = absClient.getContinueListening()
        pending[id2] = "continue"
    }

    onStatusChanged: {
        if (status === PageStatus.Active)
            refresh()
    }

    Connections {
        target: absClient
        onRequestFinished: {
            var kind = librariesPage.pending[id]
            if (!kind)
                return
            delete librariesPage.pending[id]
            if (kind === "libraries") {
                librariesPage.libraries = result.libraries || []
                loading = false
            } else if (kind === "continue") {
                librariesPage.continueListening = result.items || []
            }
        }
        onRequestFailed: {
            if (librariesPage.pending[id]) {
                delete librariesPage.pending[id]
                loading = false
            }
        }
    }
}

import QtQuick 2.6
import Sailfish.Silica 1.0
import ".."

// Bibliotekslista: öppnas från startsidans pulldown-meny ("Alla poddar").
// Startsidas hyllor (Fortsätt lyssna m.m.) ligger i HomePage.qml.
Page {
    id: librariesPage
    allowedOrientations: Orientation.Portrait

    property int pendingLibraries: -1
    property var libraries: []
    property bool loading: false

    SilicaListView {
        id: listView
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: parent.height - (AppGlobals.playerVisible ? AppGlobals.playerBarHeight : 0)

        header: PageHeader { title: "Bibliotek" }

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
        pendingLibraries = absClient.getLibraries()
    }

    onStatusChanged: {
        if (status === PageStatus.Active)
            refresh()
    }

    Connections {
        target: absClient
        onRequestFinished: {
            if (id === librariesPage.pendingLibraries) {
                librariesPage.pendingLibraries = -1
                librariesPage.libraries = result.libraries || []
                librariesPage.loading = false
            }
        }
        onRequestFailed: {
            if (id === librariesPage.pendingLibraries) {
                librariesPage.pendingLibraries = -1
                librariesPage.loading = false
            }
        }
    }
}

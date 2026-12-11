import QtQuick 2.6
import QtQuick.Window 2.2
import Sailfish.Silica 1.0
import ".."

// Startsidan: fyra horisontellt scrollbara hyllor (segment) med omslagsbilder
// och namn, hämtade från serverns "personalized"-endpoint — samma data som
// webbappens startsida:
//   1. "Fortsätt lyssna"         — påbörjade avsnitt, senast uppspelad först
//   2. "Senast tillagda avsnitt" — avsnitt sorterade på tillagt-datum
//   3. "Senast tillagda poddar"  — podd-objekt sorterade på tillagt-datum
//   4. "Lyssna igen"             — avslutade avsnitt, senast uppspelad först
// Hyll-id:n är serverns: continue-listening, newest-episodes,
// recently-added och listen-again.
Page {
    id: homePage
    allowedOrientations: Orientation.Portrait

    // hyll-id -> [{ entity, isEpisode }, ...]
    property var sections: ({})
    property var pending: ({})     // requestId -> "libraries" | libraryId
    property int pendingPersonalized: 0
    property bool loading: false

    property real cardWidth: Theme.itemSizeLarge * 2.5
    property real listHeight: cardWidth + Theme.fontSizeSmall * 2.6
                              + Theme.fontSizeExtraSmall * 1.4
                              + Theme.paddingSmall * 3
    // ~3 mm marginal mellan segmenten och från skärmens ytterkanter
    property real pageMargin: Screen.pixelDensity > 0 ? Screen.pixelDensity * 3
                                                     : Theme.paddingMedium

    SilicaFlickable {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: parent.height - (AppGlobals.playerVisible ? AppGlobals.playerBarHeight : 0)
        contentHeight: column.height
        contentWidth: parent.width

        PullDownMenu {
            MenuItem {
                text: "Logga ut"
                onClicked: absClient.logout()
            }
            MenuItem {
                text: "Alla poddar"
                onClicked: pageStack.push(Qt.resolvedUrl("LibrariesPage.qml"))
            }
            MenuItem {
                text: "Uppdatera"
                onClicked: homePage.refresh()
            }
        }

        Column {
            id: column
            width: parent.width
            spacing: homePage.pageMargin

            PageHeader { title: "Audiobookshelf" }

            // 1. Fortsätt lyssna
            Column {
                width: parent.width
                spacing: Theme.paddingSmall
                visible: sectionCount("continue-listening") > 0
                Label {
                    x: homePage.pageMargin
                    width: parent.width - 2 * homePage.pageMargin
                    font.pixelSize: Theme.fontSizeLarge
                    font.family: Theme.fontFamilyHeading
                    color: Theme.highlightColor
                    text: "Fortsätt lyssna"
                }
                SilicaListView {
                    x: homePage.pageMargin
                    width: parent.width - 2 * homePage.pageMargin
                    height: homePage.listHeight
                    orientation: ListView.Horizontal
                    spacing: Theme.paddingMedium
                    clip: true
                    model: homePage.sections["continue-listening"] || []
                    delegate: cardDelegate
                }
            }

            // 2. Senast tillagda avsnitt
            Column {
                width: parent.width
                spacing: Theme.paddingSmall
                visible: sectionCount("newest-episodes") > 0
                Label {
                    x: homePage.pageMargin
                    width: parent.width - 2 * homePage.pageMargin
                    font.pixelSize: Theme.fontSizeLarge
                    font.family: Theme.fontFamilyHeading
                    color: Theme.highlightColor
                    text: "Senast tillagda avsnitt"
                }
                SilicaListView {
                    x: homePage.pageMargin
                    width: parent.width - 2 * homePage.pageMargin
                    height: homePage.listHeight
                    orientation: ListView.Horizontal
                    spacing: Theme.paddingMedium
                    clip: true
                    model: homePage.sections["newest-episodes"] || []
                    delegate: cardDelegate
                }
            }

            // 3. Senast tillagda poddar
            Column {
                width: parent.width
                spacing: Theme.paddingSmall
                visible: sectionCount("recently-added") > 0
                Label {
                    x: homePage.pageMargin
                    width: parent.width - 2 * homePage.pageMargin
                    font.pixelSize: Theme.fontSizeLarge
                    font.family: Theme.fontFamilyHeading
                    color: Theme.highlightColor
                    text: "Senast tillagda poddar"
                }
                SilicaListView {
                    x: homePage.pageMargin
                    width: parent.width - 2 * homePage.pageMargin
                    height: homePage.listHeight
                    orientation: ListView.Horizontal
                    spacing: Theme.paddingMedium
                    clip: true
                    model: homePage.sections["recently-added"] || []
                    delegate: cardDelegate
                }
            }

            // 4. Lyssna igen
            Column {
                width: parent.width
                spacing: Theme.paddingSmall
                visible: sectionCount("listen-again") > 0
                Label {
                    x: homePage.pageMargin
                    width: parent.width - 2 * homePage.pageMargin
                    font.pixelSize: Theme.fontSizeLarge
                    font.family: Theme.fontFamilyHeading
                    color: Theme.highlightColor
                    text: "Lyssna igen"
                }
                SilicaListView {
                    x: homePage.pageMargin
                    width: parent.width - 2 * homePage.pageMargin
                    height: homePage.listHeight
                    orientation: ListView.Horizontal
                    spacing: Theme.paddingMedium
                    clip: true
                    model: homePage.sections["listen-again"] || []
                    delegate: cardDelegate
                }
            }
        }

        VerticalScrollDecorator { }

        ViewPlaceholder {
            enabled: !homePage.loading && homePage.sectionsEmpty()
            text: "Inget att visa än"
            hintText: "Spela ett avsnitt för att se det här"
        }
    }

    // Gemensamt kort för alla hyllor: poddens omslag, avsnittets (eller
    // poddens) namn, och poddnamnet som underrad för avsnittshyllor.
    // Kortdata wrappas vid hämtningen (entity/isEpisode) eftersom
    // ListView.view inte är pålitligt i delade delegater (Qt 5.6 ger null).
    Component {
        id: cardDelegate

        Item {
            width: homePage.cardWidth
            height: homePage.listHeight

            Rectangle {
                id: cover
                width: parent.width
                height: width
                radius: Theme.paddingSmall
                color: Theme.rgba(Theme.highlightBackgroundColor, 0.2)
                clip: true

                Image {
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    source: absClient.coverUrl(modelData.entity.id)
                    asynchronous: true
                }
            }

            Column {
                id: labels
                anchors.top: cover.bottom
                anchors.topMargin: Theme.paddingSmall
                width: parent.width
                spacing: Theme.paddingSmall

                Label {
                    width: parent.width
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.primaryColor
                    text: {
                        var ep = modelData.entity.recentEpisode
                        if (modelData.isEpisode && ep && ep.title)
                            return ep.title
                        var md = modelData.entity.media ? modelData.entity.media.metadata : null
                        return md && md.title ? md.title : ""
                    }
                }

                Label {
                    width: parent.width
                    visible: modelData.isEpisode
                    truncationMode: TruncationMode.Fade
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: Theme.secondaryColor
                    text: modelData.entity.media && modelData.entity.media.metadata
                          ? modelData.entity.media.metadata.title : ""
                }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: {
                    var epId = ""
                    if (modelData.isEpisode && modelData.entity.recentEpisode)
                        epId = modelData.entity.recentEpisode.id
                    // Avsnittskort öppnar avsnittssidan, poddkort poddsidan
                    if (epId.length === 0) {
                        pageStack.push(Qt.resolvedUrl("PodcastPage.qml"), {
                            "itemId": modelData.entity.id
                        })
                        return
                    }
                    pageStack.push(Qt.resolvedUrl("BookDetailsPage.qml"), {
                        "itemId": modelData.entity.id,
                        "episodeId": epId
                    })
                }
            }
        }
    }

    function sectionCount(shelfId) {
        var list = sections[shelfId]
        return list ? list.length : 0
    }

    function sectionsEmpty() {
        return sectionCount("continue-listening") === 0
                && sectionCount("newest-episodes") === 0
                && sectionCount("recently-added") === 0
                && sectionCount("listen-again") === 0
    }

    function refresh() {
        loading = true
        var id = absClient.getLibraries()
        pending[id] = "libraries"
    }

    onStatusChanged: {
        if (status === PageStatus.Active)
            refresh()
    }

    Connections {
        target: absClient
        onRequestFinished: {
            var kind = homePage.pending[id]
            if (!kind)
                return
            delete homePage.pending[id]

            if (kind === "libraries") {
                var libraries = result.libraries || []
                var requested = 0
                for (var i = 0; i < libraries.length; i++) {
                    // Appen är podd-fokuserad: hämta bara hyllor för poddbibliotek
                    if (libraries[i].mediaType === "podcast") {
                        var rid = absClient.getPersonalized(libraries[i].id)
                        homePage.pending[rid] = libraries[i].id
                        requested++
                    }
                }
                homePage.pendingPersonalized = requested
                if (requested === 0)
                    homePage.loading = false
            } else {
                // Svaret är en JSON-array -> wrappat som { "array": [...] }.
                // Wrappa varje kort med hyll-flaggor så att delegaten slipper
                // använda ListView.view (opålitligt i Qt 5.6).
                var shelves = result.array || []
                var merged = {}
                for (var key in homePage.sections)
                    merged[key] = homePage.sections[key]
                for (var j = 0; j < shelves.length; j++) {
                    var shelf = shelves[j]
                    var isEpisode = shelf.id !== "recently-added"
                    var cards = []
                    var entities = shelf.entities || []
                    for (var k = 0; k < entities.length; k++) {
                        cards.push({ entity: entities[k], isEpisode: isEpisode })
                    }
                    var existing = merged[shelf.id] || []
                    merged[shelf.id] = existing.concat(cards)
                }
                homePage.sections = merged
                homePage.pendingPersonalized--
                if (homePage.pendingPersonalized <= 0)
                    homePage.loading = false
            }
        }
        onRequestFailed: {
            if (homePage.pending[id]) {
                delete homePage.pending[id]
                if (homePage.pendingPersonalized > 0)
                    homePage.pendingPersonalized--
                homePage.loading = false
            }
        }
    }
}

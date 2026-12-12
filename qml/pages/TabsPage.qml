import QtQuick 2.6
import QtQuick.Window 2.2
import Sailfish.Silica 1.0
import ".."

// Appens huvudsida med tre vyer. Silica saknar inbyggd TabBar och dess
// pulldown-menyer fungerar inte tillsammans med fast huvudnavigation, så
// vyerna växlas via en sidomeny som öppnas med hamburgerikonen:
//   0. Startsidan — fyra hyllor från serverns "personalized"-endpoint
//   1. Bibliotek  — alla poddar, filtrerbara (Genre/Tagg/Språk) och
//                   sorterbara (Titel, Författare, Tillagd, Storlek,
//                   Antal avsnitt, Skapad, Ändrad)
//   2. Senaste    — senast spelade avsnitt (från listening-sessions)
Page {
    id: tabsPage
    allowedOrientations: Orientation.Portrait

    property int currentTab: 0

    // Globala marginaler (definierade i AppGlobals): ~3 mm sidmarginal,
    // ~8 mm toppmarginal för kameraön, ~4 mm bottenmarginal
    property real pageMargin: AppGlobals.pageMargin

    // ---------- Tab 0: Startsidan ----------
    property var sections: ({})          // hyll-id -> [{ entity, isEpisode }, ...]
    property var homePending: ({})       // requestId -> "libraries" | libraryId
    property int pendingPersonalized: 0
    property var incomingSections: ({})  // hyllor som samlas under en uppdatering
    property bool homeLoaded: false
    property bool homeLoading: false
    property real cardWidth: Theme.itemSizeLarge * 2.5
    property real listHeight: cardWidth + Theme.fontSizeSmall * 2.6
                              + Theme.fontSizeExtraSmall * 1.4
                              + Theme.paddingSmall * 3

    // ---------- Tab 1: Bibliotek ----------
    property var libraries: []
    property var libItems: []            // alla poddobjekt
    property var libVisible: []          // filtrerade + sorterade
    property int pendingLibraries: -1
    property var libItemPending: ({})
    property int libPendingCount: 0
    property bool libLoading: false
    property var genreValues: []
    property var tagValues: []
    property var langValues: []
    property int filterGenre: -1        // index i genreValues, -1 = Alla
    property int filterTag: -1
    property int filterLang: -1
    property int libSort: 0              // 0..6, standard Titel

    // ---------- Tab 2: Senaste ----------
    // Byggs fran all mediaProgress (alla poddar, oavsett sessionshistorik):
    // senast spelade avsnitt forst, titlar hamtas per podd.
    property var recentSessions: []      // visningslista, senast först
    property int pendingSessions: -1     // request-id for /api/me/progress
    property var recentProgress: []      // sorterade progressposter
    property var recentItemMap: ({})     // libraryItemId -> item
    property var recentItemPending: ({}) // request-id -> sant
    property var recentItemReq: ({})     // request-id -> libraryItemId
    property int recentItemsToFetch: 0
    property bool recentLoading: false

    Column {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: AppGlobals.topInset
        anchors.bottom: parent.bottom
        anchors.bottomMargin: AppGlobals.playerVisible ? AppGlobals.playerBarHeight : 0

        // =============================================================
        // Tab 0: Startsidan
        // =============================================================
        Item {
            width: parent.width
            height: parent.height
            visible: tabsPage.currentTab === 0

            SilicaFlickable {
                id: homeFlick
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: parent.height
                contentHeight: homeColumn.height
                contentWidth: parent.width

                Column {
                    id: homeColumn
                    width: parent.width
                    spacing: tabsPage.pageMargin

                    PageHeader { title: "Audiobookshelf" }

                    // 1. Fortsätt lyssna
                    Column {
                        width: parent.width
                        spacing: Theme.paddingSmall
                        visible: tabsPage.sectionCount("continue-listening") > 0
                        Label {
                            x: tabsPage.pageMargin
                            width: parent.width - 2 * tabsPage.pageMargin
                            font.pixelSize: Theme.fontSizeLarge
                            font.family: Theme.fontFamilyHeading
                            color: Theme.highlightColor
                            text: qsTr("Continue listening")
                        }
                        SilicaListView {
                            x: tabsPage.pageMargin
                            width: parent.width - 2 * tabsPage.pageMargin
                            height: tabsPage.listHeight
                            orientation: ListView.Horizontal
                            spacing: Theme.paddingMedium
                            clip: true
                            model: tabsPage.sections["continue-listening"] || []
                            delegate: cardDelegate
                        }
                    }

                    // 2. Senast tillagda avsnitt
                    Column {
                        width: parent.width
                        spacing: Theme.paddingSmall
                        visible: tabsPage.sectionCount("newest-episodes") > 0
                        Label {
                            x: tabsPage.pageMargin
                            width: parent.width - 2 * tabsPage.pageMargin
                            font.pixelSize: Theme.fontSizeLarge
                            font.family: Theme.fontFamilyHeading
                            color: Theme.highlightColor
                            text: qsTr("Recently added episodes")
                        }
                        SilicaListView {
                            x: tabsPage.pageMargin
                            width: parent.width - 2 * tabsPage.pageMargin
                            height: tabsPage.listHeight
                            orientation: ListView.Horizontal
                            spacing: Theme.paddingMedium
                            clip: true
                            model: tabsPage.sections["newest-episodes"] || []
                            delegate: cardDelegate
                        }
                    }

                    // 3. Senast tillagda poddar
                    Column {
                        width: parent.width
                        spacing: Theme.paddingSmall
                        visible: tabsPage.sectionCount("recently-added") > 0
                        Label {
                            x: tabsPage.pageMargin
                            width: parent.width - 2 * tabsPage.pageMargin
                            font.pixelSize: Theme.fontSizeLarge
                            font.family: Theme.fontFamilyHeading
                            color: Theme.highlightColor
                            text: qsTr("Recently added podcasts")
                        }
                        SilicaListView {
                            x: tabsPage.pageMargin
                            width: parent.width - 2 * tabsPage.pageMargin
                            height: tabsPage.listHeight
                            orientation: ListView.Horizontal
                            spacing: Theme.paddingMedium
                            clip: true
                            model: tabsPage.sections["recently-added"] || []
                            delegate: cardDelegate
                        }
                    }

                    // 4. Lyssna igen
                    Column {
                        width: parent.width
                        spacing: Theme.paddingSmall
                        visible: tabsPage.sectionCount("listen-again") > 0
                        Label {
                            x: tabsPage.pageMargin
                            width: parent.width - 2 * tabsPage.pageMargin
                            font.pixelSize: Theme.fontSizeLarge
                            font.family: Theme.fontFamilyHeading
                            color: Theme.highlightColor
                            text: qsTr("Listen again")
                        }
                        SilicaListView {
                            x: tabsPage.pageMargin
                            width: parent.width - 2 * tabsPage.pageMargin
                            height: tabsPage.listHeight
                            orientation: ListView.Horizontal
                            spacing: Theme.paddingMedium
                            clip: true
                            model: tabsPage.sections["listen-again"] || []
                            delegate: cardDelegate
                        }
                    }

                    // Luft under sista hyllan (global bottenmarginal)
                    Item {
                        width: parent.width
                        height: AppGlobals.bottomInset
                    }
                }

                VerticalScrollDecorator { }

                ViewPlaceholder {
                    enabled: !tabsPage.homeLoading && tabsPage.sectionsEmpty()
                    text: qsTr("Nothing to show yet")
                    hintText: qsTr("Play an episode to see it here")
                }
            }
        }

        // =============================================================
        // Tab 1: Bibliotek
        // =============================================================
        Item {
            width: parent.width
            height: parent.height
            visible: tabsPage.currentTab === 1

            SilicaListView {
                id: libraryView
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: parent.height
                clip: true
                spacing: AppGlobals.listSpacing
                model: tabsPage.libVisible

                header: Column {
                    width: libraryView.width
                    spacing: Theme.paddingSmall

                    PageHeader { title: qsTr("Library") }

                    Row {
                        x: tabsPage.pageMargin
                        width: parent.width - 2 * tabsPage.pageMargin
                        spacing: Theme.paddingSmall

                        ValueButton {
                            width: (parent.width - parent.spacing) / 2
                            label: qsTr("Genre")
                            value: tabsPage.filterGenre >= 0
                                   ? tabsPage.genreValues[tabsPage.filterGenre] : qsTr("All")
                            onClicked: {
                                var dialog = pageStack.push(genreDialog,
                                                             { currentIndex: tabsPage.filterGenre + 1 })
                                dialog.accepted.connect(function() {
                                    tabsPage.filterGenre = dialog.currentIndex - 1
                                    tabsPage.applyLibFilter()
                                })
                            }
                        }

                        ValueButton {
                            width: (parent.width - parent.spacing) / 2
                            label: qsTr("Tag")
                            value: tabsPage.filterTag >= 0
                                   ? tabsPage.tagValues[tabsPage.filterTag] : qsTr("All")
                            onClicked: {
                                var dialog = pageStack.push(tagDialog,
                                                             { currentIndex: tabsPage.filterTag + 1 })
                                dialog.accepted.connect(function() {
                                    tabsPage.filterTag = dialog.currentIndex - 1
                                    tabsPage.applyLibFilter()
                                })
                            }
                        }
                    }

                    Row {
                        x: tabsPage.pageMargin
                        width: parent.width - 2 * tabsPage.pageMargin
                        spacing: Theme.paddingSmall

                        ValueButton {
                            width: (parent.width - parent.spacing) / 2
                            label: qsTr("Language")
                            value: tabsPage.filterLang >= 0
                                   ? tabsPage.langValues[tabsPage.filterLang] : qsTr("All")
                            onClicked: {
                                var dialog = pageStack.push(langDialog,
                                                             { currentIndex: tabsPage.filterLang + 1 })
                                dialog.accepted.connect(function() {
                                    tabsPage.filterLang = dialog.currentIndex - 1
                                    tabsPage.applyLibFilter()
                                })
                            }
                        }

                        ValueButton {
                            width: (parent.width - parent.spacing) / 2
                            label: qsTr("Sorting")
                            value: tabsPage.libSortName()
                            onClicked: {
                                var dialog = pageStack.push(libSortDialog,
                                                             { currentIndex: tabsPage.libSort })
                                dialog.accepted.connect(function() {
                                    tabsPage.libSort = dialog.currentIndex
                                    tabsPage.applyLibFilter()
                                })
                            }
                        }
                    }
                }

                delegate: ListItem {
                    id: libItem
                    contentHeight: AppGlobals.listThumbSize + Theme.paddingSmall

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: tabsPage.pageMargin
                        anchors.right: parent.right
                        anchors.rightMargin: tabsPage.pageMargin
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.paddingMedium

                        Rectangle {
                            id: libThumbFrame
                            width: AppGlobals.listThumbSize
                            height: width
                            radius: Theme.paddingSmall
                            color: Theme.rgba(Theme.highlightBackgroundColor, 0.2)
                            clip: true

                            Image {
                                anchors.fill: parent
                                fillMode: Image.PreserveAspectCrop
                                source: absClient.coverUrl(modelData.id)
                                asynchronous: true
                            }
                        }

                        Column {
                            width: parent.width - libThumbFrame.width - parent.spacing
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Theme.paddingSmall

                            Label {
                                width: parent.width
                                truncationMode: TruncationMode.Fade
                                font.pixelSize: Theme.fontSizeMedium
                                color: libItem.highlighted ? Theme.highlightColor : Theme.primaryColor
                                text: (modelData.media && modelData.media.metadata)
                                      ? (modelData.media.metadata.title || "") : ""
                            }

                            Label {
                                width: parent.width
                                truncationMode: TruncationMode.Fade
                                font.pixelSize: Theme.fontSizeExtraSmall
                                color: Theme.secondaryColor
                                text: {
                                    var parts = []
                                    var md = modelData.media ? modelData.media.metadata : null
                                    if (md && md.author)
                                        parts.push(md.author)
                                    var num = modelData.media ? modelData.media.numEpisodes : 0
                                    if (num > 0)
                                        parts.push(num + " " + qsTr("episodes"))
                                    var size = tabsPage.formatSize(modelData.size)
                                    if (size.length > 0)
                                        parts.push(size)
                                    return parts.join(" · ")
                                }
                            }
                        }
                    }

                    onClicked: pageStack.push(Qt.resolvedUrl("PodcastPage.qml"), {
                        "itemId": modelData.id
                    })
                }

                // Luft under sista raden (global bottenmarginal)
                footer: Item {
                    width: libraryView.width
                    height: AppGlobals.bottomInset
                }

                ViewPlaceholder {
                    enabled: !tabsPage.libLoading && tabsPage.libVisible.length === 0
                    text: qsTr("No podcasts match the filter")
                }
            }
        }

        // =============================================================
        // Tab 2: Senaste
        // =============================================================
        Item {
            width: parent.width
            height: parent.height
            visible: tabsPage.currentTab === 2

            SilicaListView {
                id: recentView
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: parent.height
                clip: true
                spacing: AppGlobals.listSpacing
                model: tabsPage.recentSessions

                header: PageHeader { title: qsTr("Recently played") }

                delegate: ListItem {
                    id: recentItem
                    contentHeight: AppGlobals.listThumbSize + Theme.paddingSmall

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: tabsPage.pageMargin
                        anchors.right: parent.right
                        anchors.rightMargin: tabsPage.pageMargin
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.paddingMedium

                        Rectangle {
                            id: recentThumbFrame
                            width: AppGlobals.listThumbSize
                            height: width
                            radius: Theme.paddingSmall
                            color: Theme.rgba(Theme.highlightBackgroundColor, 0.2)
                            clip: true

                            Image {
                                anchors.fill: parent
                                fillMode: Image.PreserveAspectCrop
                                source: absClient.coverUrl(modelData.libraryItemId)
                                asynchronous: true
                            }
                        }

                        Column {
                            width: parent.width - recentThumbFrame.width - parent.spacing
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Theme.paddingSmall

                            Label {
                                width: parent.width
                                truncationMode: TruncationMode.Fade
                                font.pixelSize: Theme.fontSizeMedium
                                color: recentItem.highlighted ? Theme.highlightColor : Theme.primaryColor
                                text: modelData.displayTitle || ""
                            }

                            Label {
                                width: parent.width
                                truncationMode: TruncationMode.Fade
                                font.pixelSize: Theme.fontSizeExtraSmall
                                color: Theme.secondaryColor
                                text: {
                                    var parts = []
                                    if (modelData.displayAuthor)
                                        parts.push(modelData.displayAuthor)
                                    parts.push(tabsPage.formatAgo(modelData.updatedAt))
                                    return parts.join(" · ")
                                }
                            }
                        }
                    }

                    onClicked: {
                        var epId = modelData.episodeId || ""
                        pageStack.push(Qt.resolvedUrl("BookDetailsPage.qml"), {
                            "itemId": modelData.libraryItemId,
                            "episodeId": epId
                        })
                    }
                }

                // Luft under sista raden (global bottenmarginal)
                footer: Item {
                    width: recentView.width
                    height: AppGlobals.bottomInset
                }

                ViewPlaceholder {
                    enabled: !tabsPage.recentLoading && tabsPage.recentSessions.length === 0
                    text: qsTr("Nothing played yet")
                }
            }
        }
    }

    // Sidomeny: öppnas med hamburgerikonen högst upp till vänster. Innehåller
    // de tre vyerna (Startsidan/Bibliotek/Senaste) samt Uppdatera och Logga ut.
    property bool menuOpen: false
    property bool menuDragged: false

    function openMenu() {
        menuOpen = true
        menuIn.restart()
    }

    function closeMenu() {
        menuOpen = false
        menuOut.restart()
    }

    function refreshCurrentTab() {
        if (currentTab === 0)
            homeRefresh()
        else if (currentTab === 1)
            libRefresh()
        else
            recentRefresh()
    }

    // Hamburgerikon högst upp till vänster: öppnar sidomenyn. Rund bakgrund,
    // göms medan menyn är öppen.
    Item {
        id: menuButton
        anchors.top: parent.top
        anchors.topMargin: AppGlobals.topInset
        anchors.left: parent.left
        width: Theme.itemSizeMedium
        height: width
        z: 32
        visible: !tabsPage.menuOpen

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: menuMouse.pressed
                   ? Theme.rgba(Theme.highlightBackgroundColor, 0.5)
                   : Theme.rgba(Theme.highlightBackgroundColor, 0.25)
        }

        Image {
            anchors.centerIn: parent
            width: Theme.iconSizeMedium
            height: width
            source: "image://theme/icon-m-menu"
        }

        MouseArea {
            id: menuMouse
            anchors.fill: parent
            onClicked: tabsPage.openMenu()
        }
    }

    Item {
        id: sideMenuLayer
        anchors.fill: parent
        z: 31
        visible: menuPanel.x > -menuPanel.width

        // Mörkläggning bakom menyn; tryck här för att stänga
        Rectangle {
            anchors.fill: parent
            color: "#000000"
            opacity: 0.6 * (menuPanel.x + menuPanel.width) / menuPanel.width

            MouseArea {
                anchors.fill: parent
                onClicked: tabsPage.closeMenu()
            }
        }

        // Själva menypanelen
        Rectangle {
            id: menuPanel
            width: parent.width * 0.72
            height: parent.height
            x: -width
            color: Theme.highlightDimmerColor

            Column {
                anchors.top: parent.top
                anchors.topMargin: AppGlobals.topInset
                width: parent.width
                spacing: Theme.paddingSmall

                Label {
                    x: tabsPage.pageMargin
                    width: parent.width - 2 * tabsPage.pageMargin
                    font.pixelSize: Theme.fontSizeLarge
                    font.family: Theme.fontFamilyHeading
                    color: Theme.highlightColor
                    text: qsTr("Menu")
                }

                // De tre vyerna; aktiv vy markeras
                ListItem {
                    id: menuTab0
                    width: parent.width
                    contentHeight: Theme.itemSizeSmall

                    Label {
                        x: tabsPage.pageMargin
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 2 * tabsPage.pageMargin
                        font.pixelSize: Theme.fontSizeMedium
                        color: tabsPage.currentTab === 0 || menuTab0.highlighted
                               ? Theme.highlightColor : Theme.primaryColor
                        text: qsTr("Home")
                    }

                    onClicked: {
                        tabsPage.closeMenu()
                        tabsPage.switchTab(0)
                    }
                }

                ListItem {
                    id: menuTab1
                    width: parent.width
                    contentHeight: Theme.itemSizeSmall

                    Label {
                        x: tabsPage.pageMargin
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 2 * tabsPage.pageMargin
                        font.pixelSize: Theme.fontSizeMedium
                        color: tabsPage.currentTab === 1 || menuTab1.highlighted
                               ? Theme.highlightColor : Theme.primaryColor
                        text: qsTr("Library")
                    }

                    onClicked: {
                        tabsPage.closeMenu()
                        tabsPage.switchTab(1)
                    }
                }

                ListItem {
                    id: menuTab2
                    width: parent.width
                    contentHeight: Theme.itemSizeSmall

                    Label {
                        x: tabsPage.pageMargin
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 2 * tabsPage.pageMargin
                        font.pixelSize: Theme.fontSizeMedium
                        color: tabsPage.currentTab === 2 || menuTab2.highlighted
                               ? Theme.highlightColor : Theme.primaryColor
                        text: qsTr("Recent")
                    }

                    onClicked: {
                        tabsPage.closeMenu()
                        tabsPage.switchTab(2)
                    }
                }

                // Inställningar
                ListItem {
                    id: menuSettingsItem
                    width: parent.width
                    contentHeight: Theme.itemSizeSmall

                    Label {
                        x: tabsPage.pageMargin
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 2 * tabsPage.pageMargin
                        font.pixelSize: Theme.fontSizeMedium
                        color: menuSettingsItem.highlighted
                               ? Theme.highlightColor : Theme.primaryColor
                        text: qsTr("Settings")
                    }

                    onClicked: {
                        tabsPage.closeMenu()
                        pageStack.push(Qt.resolvedUrl("SettingsPage.qml"))
                    }
                }

                // Uppdatera aktuell vy
                ListItem {
                    id: menuRefreshItem
                    width: parent.width
                    contentHeight: Theme.itemSizeSmall

                    Label {
                        x: tabsPage.pageMargin
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 2 * tabsPage.pageMargin
                        font.pixelSize: Theme.fontSizeMedium
                        color: menuRefreshItem.highlighted
                               ? Theme.highlightColor : Theme.primaryColor
                        text: qsTr("Refresh")
                    }

                    onClicked: {
                        tabsPage.closeMenu()
                        tabsPage.refreshCurrentTab()
                    }
                }

                // Logga ut
                ListItem {
                    id: menuLogoutItem
                    width: parent.width
                    contentHeight: Theme.itemSizeSmall

                    Label {
                        x: tabsPage.pageMargin
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 2 * tabsPage.pageMargin
                        font.pixelSize: Theme.fontSizeMedium
                        color: menuLogoutItem.highlighted
                               ? Theme.highlightColor : Theme.primaryColor
                        text: qsTr("Log out")
                    }

                    onClicked: {
                        tabsPage.closeMenu()
                        absClient.logout()
                    }
                }
            }
        }
    }

    NumberAnimation {
        id: menuIn
        target: menuPanel
        property: "x"
        to: 0
        duration: 180
        easing.type: Easing.OutQuad
    }

    NumberAnimation {
        id: menuOut
        target: menuPanel
        property: "x"
        to: -menuPanel.width
        duration: 180
        easing.type: Easing.OutQuad
    }

    // Gemensamt kort för startsidans hyllor: poddens omslag, avsnittets
    // (eller poddens) namn, och poddnamnet som underrad för avsnittshyllor.
    // Kortdata wrappas vid hämtningen (entity/isEpisode) eftersom
    // ListView.view inte är pålitligt i delade delegater (Qt 5.6 ger null).
    Component {
        id: cardDelegate

        Item {
            width: tabsPage.cardWidth
            height: tabsPage.listHeight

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

    // Valdialoger (Silica saknar SelectionDialog): en lista med bock
    Component {
        id: genreDialog
        Dialog {
            id: genreDlg
            property int currentIndex: 0
            canAccept: true
            SilicaListView {
                anchors.fill: parent
                model: [qsTr("All")].concat(tabsPage.genreValues)
                header: DialogHeader { title: qsTr("Filter by genre"); acceptText: "OK" }
                delegate: ListItem {
                    id: genreOption
                    contentHeight: Theme.itemSizeSmall
                    Label {
                        x: Theme.horizontalPageMargin
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 2 * Theme.horizontalPageMargin - genreCheck.width
                        truncationMode: TruncationMode.Fade
                        color: genreOption.highlighted ? Theme.highlightColor : Theme.primaryColor
                        text: modelData
                    }
                    Image {
                        id: genreCheck
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.horizontalPageMargin
                        anchors.verticalCenter: parent.verticalCenter
                        source: "image://theme/icon-m-accept"
                        visible: index === genreDlg.currentIndex
                    }
                    onClicked: { genreDlg.currentIndex = index; genreDlg.accept() }
                }
            }
        }
    }

    Component {
        id: tagDialog
        Dialog {
            id: tagDlg
            property int currentIndex: 0
            canAccept: true
            SilicaListView {
                anchors.fill: parent
                model: [qsTr("All")].concat(tabsPage.tagValues)
                header: DialogHeader { title: qsTr("Filter by tag"); acceptText: "OK" }
                delegate: ListItem {
                    id: tagOption
                    contentHeight: Theme.itemSizeSmall
                    Label {
                        x: Theme.horizontalPageMargin
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 2 * Theme.horizontalPageMargin - tagCheck.width
                        truncationMode: TruncationMode.Fade
                        color: tagOption.highlighted ? Theme.highlightColor : Theme.primaryColor
                        text: modelData
                    }
                    Image {
                        id: tagCheck
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.horizontalPageMargin
                        anchors.verticalCenter: parent.verticalCenter
                        source: "image://theme/icon-m-accept"
                        visible: index === tagDlg.currentIndex
                    }
                    onClicked: { tagDlg.currentIndex = index; tagDlg.accept() }
                }
            }
        }
    }

    Component {
        id: langDialog
        Dialog {
            id: langDlg
            property int currentIndex: 0
            canAccept: true
            SilicaListView {
                anchors.fill: parent
                model: [qsTr("All")].concat(tabsPage.langValues)
                header: DialogHeader { title: qsTr("Filter by language"); acceptText: "OK" }
                delegate: ListItem {
                    id: langOption
                    contentHeight: Theme.itemSizeSmall
                    Label {
                        x: Theme.horizontalPageMargin
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 2 * Theme.horizontalPageMargin - langCheck.width
                        truncationMode: TruncationMode.Fade
                        color: langOption.highlighted ? Theme.highlightColor : Theme.primaryColor
                        text: modelData
                    }
                    Image {
                        id: langCheck
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.horizontalPageMargin
                        anchors.verticalCenter: parent.verticalCenter
                        source: "image://theme/icon-m-accept"
                        visible: index === langDlg.currentIndex
                    }
                    onClicked: { langDlg.currentIndex = index; langDlg.accept() }
                }
            }
        }
    }

    Component {
        id: libSortDialog
        Dialog {
            id: libSortDlg
            property int currentIndex: 0
            canAccept: true
            SilicaListView {
                anchors.fill: parent
                model: [qsTr("Title"), qsTr("Author"), qsTr("Added"), qsTr("Size"),
                        qsTr("Episodes"), qsTr("Created"), qsTr("Modified")]
                header: DialogHeader { title: qsTr("Sort library"); acceptText: "OK" }
                delegate: ListItem {
                    id: sortOption
                    contentHeight: Theme.itemSizeSmall
                    Label {
                        x: Theme.horizontalPageMargin
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 2 * Theme.horizontalPageMargin - sortCheck.width
                        truncationMode: TruncationMode.Fade
                        color: sortOption.highlighted ? Theme.highlightColor : Theme.primaryColor
                        text: modelData
                    }
                    Image {
                        id: sortCheck
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.horizontalPageMargin
                        anchors.verticalCenter: parent.verticalCenter
                        source: "image://theme/icon-m-accept"
                        visible: index === libSortDlg.currentIndex
                    }
                    onClicked: { libSortDlg.currentIndex = index; libSortDlg.accept() }
                }
            }
        }
    }

    // ---------------------------------------------------------------
    // Startsidan
    // ---------------------------------------------------------------
    function switchTab(index) {
        currentTab = index
        if (index === 0) {
            // Uppdatera startsidan varje gang den visas
            if (!homeLoading)
                homeRefresh()
        } else if (index === 1 && libVisible.length === 0 && !libLoading)
            libRefresh()
        else if (index === 2 && recentSessions.length === 0 && !recentLoading)
            recentRefresh()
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

    function homeRefresh() {
        homeLoading = true
        incomingSections = ({})
        var id = absClient.getLibraries()
        homePending[id] = "libraries"
    }

    // ---------------------------------------------------------------
    // Bibliotek
    // ---------------------------------------------------------------
    function libRefresh() {
        libLoading = true
        libItems = []
        libVisible = []
        filterGenre = -1
        filterTag = -1
        filterLang = -1
        var id = absClient.getLibraries()
        pendingLibraries = id
    }

    function buildFilterValues() {
        var g = {}, t = {}, l = {}
        var gs = [], ts = [], ls = []
        for (var i = 0; i < libItems.length; i++) {
            var it = libItems[i]
            var md = it.media && it.media.metadata ? it.media.metadata : null
            var genres = md && md.genres ? md.genres : []
            for (var j = 0; j < genres.length; j++) {
                if (!g[genres[j]]) { g[genres[j]] = 1; gs.push(genres[j]) }
            }
            var tags = it.media && it.media.tags ? it.media.tags : []
            for (var k = 0; k < tags.length; k++) {
                if (!t[tags[k]]) { t[tags[k]] = 1; ts.push(tags[k]) }
            }
            var lang = md && md.language ? md.language : ""
            if (lang.length > 0 && !l[lang]) { l[lang] = 1; ls.push(lang) }
        }
        gs.sort()
        ts.sort()
        ls.sort()
        genreValues = gs
        tagValues = ts
        langValues = ls
    }

    function applyLibFilter() {
        var list = []
        for (var i = 0; i < libItems.length; i++) {
            var it = libItems[i]
            var md = it.media && it.media.metadata ? it.media.metadata : null
            if (filterGenre >= 0) {
                var genres = md && md.genres ? md.genres : []
                if (genres.indexOf(genreValues[filterGenre]) < 0)
                    continue
            }
            if (filterTag >= 0) {
                var tags = it.media && it.media.tags ? it.media.tags : []
                if (tags.indexOf(tagValues[filterTag]) < 0)
                    continue
            }
            if (filterLang >= 0) {
                var lang = md && md.language ? md.language : ""
                if (lang !== langValues[filterLang])
                    continue
            }
            list.push(it)
        }

        var md0 = function(it) {
            return it.media && it.media.metadata ? it.media.metadata : {}
        }
        if (libSort === 0) {
            list.sort(function(a, b) {
                return String(md0(a).title || "").localeCompare(String(md0(b).title || ""))
            })
        } else if (libSort === 1) {
            list.sort(function(a, b) {
                return String(md0(a).author || "").localeCompare(String(md0(b).author || ""))
            })
        } else if (libSort === 2) {
            list.sort(function(a, b) { return (b.addedAt || 0) - (a.addedAt || 0) })
        } else if (libSort === 3) {
            list.sort(function(a, b) { return (b.size || 0) - (a.size || 0) })
        } else if (libSort === 4) {
            list.sort(function(a, b) {
                return (b.media && b.media.numEpisodes ? b.media.numEpisodes : 0)
                        - (a.media && a.media.numEpisodes ? a.media.numEpisodes : 0)
            })
        } else if (libSort === 5) {
            list.sort(function(a, b) { return (b.birthtimeMs || 0) - (a.birthtimeMs || 0) })
        } else {
            list.sort(function(a, b) { return (b.updatedAt || 0) - (a.updatedAt || 0) })
        }
        libVisible = list
    }

    function libSortName() {
        return [qsTr("Title"), qsTr("Author"), qsTr("Added"), qsTr("Size"),
                qsTr("Episodes"), qsTr("Created"), qsTr("Modified")][libSort] || qsTr("Title")
    }

    // ---------------------------------------------------------------
    // Senaste
    // ---------------------------------------------------------------
    function recentRefresh() {
        recentLoading = true
        recentSessions = []
        recentProgress = []
        recentItemMap = {}
        pendingSessions = absClient.getAllProgress()
    }

    // Bygg visningslistan nar alla poddobjekt hamtats
    function buildRecentDisplay() {
        var list = []
        for (var i = 0; i < recentProgress.length; i++) {
            var prog = recentProgress[i]
            var item = recentItemMap[prog.libraryItemId]
            if (!item || !item.media || !item.media.episodes)
                continue
            var ep = null
            for (var j = 0; j < item.media.episodes.length; j++) {
                if (item.media.episodes[j].id === prog.episodeId) {
                    ep = item.media.episodes[j]
                    break
                }
            }
            if (!ep)
                continue
            var md = item.media.metadata ? item.media.metadata : null
            list.push({
                libraryItemId: prog.libraryItemId,
                episodeId: prog.episodeId,
                displayTitle: ep.title || "",
                displayAuthor: md ? (md.title || "") : "",
                updatedAt: prog.lastUpdate || 0
            })
        }
        recentSessions = list
    }

    // ---------------------------------------------------------------
    // Formateringshjälp
    // ---------------------------------------------------------------
    function formatSize(bytes) {
        if (!bytes || bytes <= 0)
            return ""
        if (bytes >= 1073741824)
            return (Math.round(bytes / 107374182.4) / 10).toFixed(1).replace(".", ",") + " GB"
        return Math.round(bytes / 1048576) + " MB"
    }

    function formatAgo(ms) {
        if (!ms)
            return ""
        var diff = Date.now() - ms
        if (diff < 0)
            diff = 0
        if (diff < 3600000)
            return Math.max(1, Math.floor(diff / 60000)) + " " + qsTr("min ago")
        if (diff < 86400000)
            return Math.floor(diff / 3600000) + " " + qsTr("h ago")
        return Math.floor(diff / 86400000) + " " + qsTr("days ago")
    }

    onStatusChanged: {
        if (status === PageStatus.Active)
            switchTab(currentTab)
    }

    Connections {
        target: absClient
        onRequestFinished: {
            // ---- Startsidan ----
            var kind = tabsPage.homePending[id]
            if (kind) {
                delete tabsPage.homePending[id]
                if (kind === "libraries") {
                    tabsPage.incomingSections = ({})
                    var libraries = result.libraries || []
                    var requested = 0
                    for (var i = 0; i < libraries.length; i++) {
                        // Appen är podd-fokuserad: hämta bara hyllor för poddbibliotek
                        if (libraries[i].mediaType === "podcast") {
                            var rid = absClient.getPersonalized(libraries[i].id)
                            tabsPage.homePending[rid] = libraries[i].id
                            requested++
                        }
                    }
                    tabsPage.pendingPersonalized = requested
                    if (requested === 0)
                        tabsPage.homeLoading = false
                } else {
                    // Svaret är en JSON-array -> wrappat som { "array": [...] }.
                    // Korten samlas i incomingSections; de byter ut de gamla
                    // hyllorna forst nar hela uppdateringen ar klar, s att
                    // sidan inte blinkar tom under latningen.
                    var shelves = result.array || []
                    for (var j = 0; j < shelves.length; j++) {
                        var shelf = shelves[j]
                        var isEpisode = shelf.id !== "recently-added"
                        var cards = []
                        var entities = shelf.entities || []
                        for (var k = 0; k < entities.length; k++) {
                            cards.push({ entity: entities[k], isEpisode: isEpisode })
                        }
                        var existing = tabsPage.incomingSections[shelf.id] || []
                        tabsPage.incomingSections[shelf.id] = existing.concat(cards)
                    }
                    tabsPage.pendingPersonalized--
                    if (tabsPage.pendingPersonalized <= 0) {
                        tabsPage.sections = tabsPage.incomingSections
                        tabsPage.incomingSections = ({})
                        tabsPage.homeLoading = false
                        tabsPage.homeLoaded = true
                    }
                }
                return
            }

            // ---- Bibliotek: bibliotekslistan ----
            if (id === tabsPage.pendingLibraries) {
                tabsPage.pendingLibraries = -1
                tabsPage.libraries = result.libraries || []
                var count = 0
                for (var n = 0; n < tabsPage.libraries.length; n++) {
                    if (tabsPage.libraries[n].mediaType === "podcast") {
                        var rid2 = absClient.getLibraryItems(tabsPage.libraries[n].id)
                        tabsPage.libItemPending[rid2] = true
                        count++
                    }
                }
                tabsPage.libPendingCount = count
                if (count === 0) {
                    tabsPage.libLoading = false
                    tabsPage.buildFilterValues()
                    tabsPage.applyLibFilter()
                }
                return
            }

            // ---- Bibliotek: objekt per bibliotek ----
            if (tabsPage.libItemPending[id]) {
                delete tabsPage.libItemPending[id]
                var items = result.results || []
                tabsPage.libItems = tabsPage.libItems.concat(items)
                tabsPage.libPendingCount--
                if (tabsPage.libPendingCount <= 0) {
                    tabsPage.libLoading = false
                    tabsPage.buildFilterValues()
                    tabsPage.applyLibFilter()
                }
                return
            }

            // ---- Senaste: alla progressposter, senast först ----
            if (id === tabsPage.pendingSessions) {
                tabsPage.pendingSessions = -1
                var progress = result.mediaProgress || []
                // Bara avsnitt (poddar); en post per biblioteksobjekt+avsnitt
                var eps = []
                for (var m = 0; m < progress.length; m++) {
                    var p = progress[m]
                    if (p.episodeId && p.episodeId.length > 0)
                        eps.push(p)
                }
                eps.sort(function(a, b) { return (b.lastUpdate || 0) - (a.lastUpdate || 0) })
                var seen = {}
                var list = []
                var itemIds = []
                for (var n = 0; n < eps.length; n++) {
                    var key2 = eps[n].libraryItemId + "|" + eps[n].episodeId
                    if (!seen[key2]) {
                        seen[key2] = 1
                        list.push(eps[n])
                        if (itemIds.indexOf(eps[n].libraryItemId) < 0)
                            itemIds.push(eps[n].libraryItemId)
                    }
                }
                tabsPage.recentProgress = list.slice(0, 50)

                // Hamta varje unik podd for att fa avsnittstitlar
                tabsPage.recentItemMap = {}
                tabsPage.recentItemPending = {}
                tabsPage.recentItemReq = {}
                var count = 0
                for (var q = 0; q < itemIds.length; q++) {
                    var rid = absClient.getItem(itemIds[q])
                    tabsPage.recentItemPending[rid] = true
                    tabsPage.recentItemReq[rid] = itemIds[q]
                    count++
                }
                tabsPage.recentItemsToFetch = count
                if (count === 0) {
                    tabsPage.recentLoading = false
                    tabsPage.recentSessions = []
                }
                return
            }

            // ---- Senaste: ett poddobjekt har hamtats ----
            if (tabsPage.recentItemPending[id]) {
                var itemId = tabsPage.recentItemReq[id]
                delete tabsPage.recentItemPending[id]
                tabsPage.recentItemMap[itemId] = result
                tabsPage.recentItemsToFetch--
                if (tabsPage.recentItemsToFetch <= 0) {
                    tabsPage.recentLoading = false
                    tabsPage.buildRecentDisplay()
                }
                return
            }
        }
        onRequestFailed: {
            if (tabsPage.homePending[id]) {
                delete tabsPage.homePending[id]
                if (tabsPage.pendingPersonalized > 0)
                    tabsPage.pendingPersonalized--
                tabsPage.homeLoading = false
            } else if (id === tabsPage.pendingLibraries) {
                tabsPage.pendingLibraries = -1
                tabsPage.libLoading = false
            } else if (tabsPage.libItemPending[id]) {
                delete tabsPage.libItemPending[id]
                if (tabsPage.libPendingCount > 0)
                    tabsPage.libPendingCount--
                tabsPage.libLoading = false
            } else if (id === tabsPage.pendingSessions) {
                tabsPage.pendingSessions = -1
                tabsPage.recentLoading = false
            } else if (tabsPage.recentItemPending[id]) {
                delete tabsPage.recentItemPending[id]
                if (tabsPage.recentItemsToFetch > 0)
                    tabsPage.recentItemsToFetch--
                if (tabsPage.recentItemsToFetch <= 0) {
                    tabsPage.recentLoading = false
                    tabsPage.buildRecentDisplay()
                }
            }
        }
    }
}

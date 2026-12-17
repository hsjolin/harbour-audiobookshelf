import QtQuick 2.6
import QtQuick.Window 2.2
import Sailfish.Silica 1.0
import ".."

// Poddsida: öppnas från startsidans "Senast tillagda poddar" och bokhyllan.
// Visar poddens omslag, namn, summerad metadata (över alla avsnitt), en
// play-knapp (pågående avsnitt i förekommande fall, annars senaste avsnittet)
// samt en filtrerbar, sorterbar avsnittslista. Listan rullas vid första
// visningen ned till det senast spelade avsnittet.
Page {
    id: podcastPage
    allowedOrientations: Orientation.Portrait

    property string itemId: ""
    property var item: null
    property var progresses: []
    property var episodeList: []   // filtrerad + sorterad visningslista
    property int pendingItem: -1
    property int pendingProgress: -1
    property int pendingMark: -1
    property bool scrolledToLastPlayed: false

    // Filter: 0=alla, 1=pågående, 2=slutförda, 3=ofullständiga.
    // Standardvärdena kommer från inställningssidan (settings.defaultFilter/
    // defaultSort; båda 0 = Alla/Avsnitt stigande).
    property int filterIndex: settings.defaultFilter
    // Sortering: 0=avsnitt stigande, 1=avsnitt fallande, 2=senast tillagt,
    // 3=längd, 4=titel
    property int sortIndex: settings.defaultSort

    SilicaListView {
        id: episodeView
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: AppGlobals.topInset
        height: parent.height - (AppGlobals.playerVisible ? AppGlobals.playerBarHeight : 0)
        clip: true
        spacing: AppGlobals.listSpacing

        header: Column {
            width: episodeView.width
            spacing: Theme.paddingSmall

            PageHeader { title: metadata.title || "" }

            // Omslagsbild med marginal
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width - 2 * podcastPage.pageMargin
                height: width * 1.5

                Rectangle {
                    anchors.fill: parent
                    color: Theme.rgba(Theme.highlightBackgroundColor, 0.2)
                    visible: coverImage.status !== Image.Ready
                }
                Image {
                    id: coverImage
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    source: absClient.coverUrl(podcastPage.itemId)
                    asynchronous: true
                }
            }

            Column {
                x: podcastPage.pageMargin
                width: parent.width - 2 * podcastPage.pageMargin
                spacing: Theme.paddingSmall

                // Poddens namn + upphovsperson
                Label {
                    width: parent.width
                    wrapMode: Text.Wrap
                    font.pixelSize: Theme.fontSizeLarge
                    color: Theme.highlightColor
                    text: metadata.title || ""
                }
                Label {
                    width: parent.width
                    wrapMode: Text.Wrap
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.secondaryColor
                    visible: (metadata.author || "").length > 0
                    text: metadata.author || ""
                }

                // Play-knapp: pågående avsnitt om det finns, annars senaste
                Item {
                    id: playButton
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Theme.itemSizeLarge
                    height: width

                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: playMouse.pressed
                               ? Theme.rgba(Theme.highlightBackgroundColor, 0.5)
                               : Theme.rgba(Theme.highlightBackgroundColor, 0.25)
                    }

                    Image {
                        anchors.centerIn: parent
                        source: "image://theme/icon-m-play"
                        width: Theme.iconSizeMedium
                        height: width
                    }

                    MouseArea {
                        id: playMouse
                        anchors.fill: parent
                        onClicked: playDefault()
                    }
                }
            }

            // Summerad metadata över alla avsnitt
            Column {
                x: podcastPage.pageMargin
                width: parent.width - 2 * podcastPage.pageMargin

                DetailItem {
                    label: qsTr("By")
                    value: metadata.author || ""
                    visible: (metadata.author || "").length > 0
                }
                DetailItem {
                    label: qsTr("Type")
                    visible: (metadata.type || "").length > 0
                    value: metadata.type === "serial" ? qsTr("Serial") : qsTr("Episodic")
                }
                DetailItem {
                    label: qsTr("Genre")
                    value: genresText
                    visible: genresText.length > 0
                }
                DetailItem {
                    label: qsTr("Language")
                    value: (metadata.language || "").toUpperCase()
                    visible: (metadata.language || "").length > 0
                }
                DetailItem {
                    label: qsTr("Episodes")
                    value: episodes.length > 0 ? String(episodes.length) : ""
                    visible: episodes.length > 0
                }
                DetailItem {
                    label: qsTr("Total length")
                    value: totalDurationText
                    visible: totalDurationText.length > 0
                }
                DetailItem {
                    label: qsTr("Total size")
                    value: totalSizeText
                    visible: totalSizeText.length > 0
                }
            }

            // Filtrering och sortering: ValueButton som öppnar en valsida
            ValueButton {
                x: podcastPage.pageMargin
                width: parent.width - 2 * podcastPage.pageMargin
                label: qsTr("Filter")
                value: podcastPage.filterName()
                onClicked: {
                    var dialog = pageStack.push(filterDialog,
                                                 { currentIndex: podcastPage.filterIndex })
                    dialog.accepted.connect(function() {
                        podcastPage.filterIndex = dialog.currentIndex
                        podcastPage.rebuild()
                    })
                }
            }

            ValueButton {
                x: podcastPage.pageMargin
                width: parent.width - 2 * podcastPage.pageMargin
                label: qsTr("Sorting")
                value: podcastPage.sortName()
                onClicked: {
                    var dialog = pageStack.push(sortDialog,
                                                 { currentIndex: podcastPage.sortIndex })
                    dialog.accepted.connect(function() {
                        podcastPage.sortIndex = dialog.currentIndex
                        podcastPage.rebuild()
                    })
                }
            }
        }

        model: episodeList

        delegate: ListItem {
            id: episodeItem
            contentHeight: AppGlobals.listThumbSize + Theme.paddingSmall

            Row {
                anchors.left: parent.left
                anchors.leftMargin: podcastPage.pageMargin
                anchors.right: parent.right
                anchors.rightMargin: podcastPage.pageMargin
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.paddingMedium

                // Omslagsbild (poddens omslag)
                Rectangle {
                    id: episodeThumbFrame
                    width: AppGlobals.listThumbSize
                    height: width
                    radius: Theme.paddingSmall
                    color: Theme.rgba(Theme.highlightBackgroundColor, 0.2)
                    clip: true

                    Image {
                        anchors.fill: parent
                        fillMode: Image.PreserveAspectCrop
                        source: absClient.coverUrl(podcastPage.itemId)
                        asynchronous: true
                    }
                }

                Column {
                    width: parent.width - episodeThumbFrame.width - playedButton.width
                           - 2 * parent.spacing
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.paddingSmall

                    Row {
                        width: parent.width
                        spacing: Theme.paddingSmall

                        Label {
                            width: parent.width - statusLabel.width - Theme.paddingSmall
                            truncationMode: TruncationMode.Fade
                            font.pixelSize: Theme.fontSizeMedium
                            color: episodeItem.highlighted ? Theme.highlightColor : Theme.primaryColor
                            text: modelData.ep.title || qsTr("Episode")
                        }
                        Label {
                            id: statusLabel
                            anchors.verticalCenter: parent.verticalCenter
                            font.pixelSize: Theme.fontSizeExtraSmall
                            color: Theme.secondaryColor
                            text: episodeStatusText(modelData.prog)
                        }
                    }

                    Label {
                        width: parent.width
                        truncationMode: TruncationMode.Fade
                        font.pixelSize: Theme.fontSizeExtraSmall
                        color: Theme.secondaryColor
                        text: {
                            var parts = []
                            if (modelData.ep.episode)
                                parts.push(qsTr("Episode") + " " + modelData.ep.episode)
                            var dur = episodeDuration(modelData.ep)
                            if (dur > 0)
                                parts.push(formatSec(dur))
                            return parts.join(" · ")
                        }
                    }
                }

                // Knapp: markera avsnittet som spelat (ikon med full
                // opacitet) eller ospelat (dimmad)
                IconButton {
                    id: playedButton
                    anchors.verticalCenter: parent.verticalCenter
                    icon.source: "image://theme/icon-m-accept"
                    opacity: modelData.prog && modelData.prog.isFinished ? 1.0 : 0.35
                    onClicked: podcastPage.toggleFinished(modelData.ep, modelData.prog)
                }
            }

            onClicked: pageStack.push(Qt.resolvedUrl("BookDetailsPage.qml"), {
                "itemId": podcastPage.itemId,
                "episodeId": modelData.ep.id
            })
        }

        // Luft under sista raden (global bottenmarginal)
        footer: Item {
            width: parent.width
            height: AppGlobals.bottomInset
        }

        PullDownMenu {
            MenuItem {
                text: qsTr("Refresh")
                onClicked: podcastPage.refresh()
            }
        }

        ViewPlaceholder {
            enabled: !loadingData() && podcastPage.episodeList.length === 0
            text: qsTr("No episodes match the filter")
        }
    }

    // Globala marginaler (definierade i AppGlobals)
    property real pageMargin: AppGlobals.pageMargin

    property var metadata: {
        if (!item || !item.media || !item.media.metadata)
            return ({})
        return item.media.metadata
    }

    property var episodes: item && item.media && item.media.episodes
                           ? item.media.episodes : []

    property string genresText: {
        var g = metadata.genres
        if (!g || g.length === 0)
            return ""
        var parts = []
        for (var i = 0; i < g.length; i++)
            parts.push(g[i])
        return parts.join(", ")
    }

    property string totalDurationText: {
        var total = 0
        for (var i = 0; i < episodes.length; i++)
            total += episodeDuration(episodes[i])
        if (total <= 0)
            return ""
        return formatSec(total)
    }

    property string totalSizeText: {
        var total = 0
        for (var i = 0; i < episodes.length; i++)
            total += episodeSize(episodes[i])
        if (total <= 0)
            return ""
        if (total >= 1073741824)
            return (Math.round(total / 107374182.4) / 10).toFixed(1).replace(".", ",") + " GB"
        return Math.round(total / 1048576) + " MB"
    }

    function formatSec(sec) {
        var hours = Math.floor(sec / 3600)
        var mins = Math.floor((sec % 3600) / 60)
        if (hours > 0)
            return hours + " " + qsTr("h") + " " + mins + " " + qsTr("min")
        return mins + " min"
    }

    // Filterläge (0=alla, 1=pågående, 2=slutförda, 3=ofullständiga)
    function filterMode() {
        return ["all", "ongoing", "finished", "incomplete"][filterIndex] || "all"
    }

    function filterName() {
        return [qsTr("All"), qsTr("In progress"), qsTr("Finished"), qsTr("Unfinished")][filterIndex] || qsTr("All")
    }

    function sortName() {
        return [qsTr("Episode ascending"), qsTr("Episode descending"), qsTr("Recently added"),
                qsTr("Length"), qsTr("Title")][sortIndex] || qsTr("Episode ascending")
    }


    function loadingData() {
        return pendingItem !== -1 || pendingProgress !== -1
    }

    function episodeDuration(ep) {
        return ep && ep.audioFile && ep.audioFile.duration > 0
                ? ep.audioFile.duration : (ep ? ep.duration : 0)
    }

    function episodeSize(ep) {
        return ep && ep.audioFile && ep.audioFile.size ? ep.audioFile.size : 0
    }

    // Progresser för just denna podden, nycklade på avsnitts-id
    function progressMap() {
        var map = {}
        for (var i = 0; i < progresses.length; i++) {
            var p = progresses[i]
            if (p.libraryItemId === itemId && p.episodeId && p.episodeId.length > 0)
                map[p.episodeId] = p
        }
        return map
    }

    function episodeStatusText(prog) {
        if (!prog)
            return ""
        if (prog.isFinished)
            return qsTr("Finished")
        if (prog.progress > 0)
            return Math.round(prog.progress * 100) + " %"
        return ""
    }

    // Play-knappen: pågående avsnitt (senast uppdaterat) i förekommande fall,
    // annars senaste avsnittet
    function playDefault() {
        if (episodes.length === 0)
            return
        var map = progressMap()
        var ongoing = null
        var ongoingUpdate = 0
        for (var i = 0; i < episodes.length; i++) {
            var ep = episodes[i]
            var prog = map[ep.id]
            if (prog && !prog.isFinished && prog.lastUpdate > ongoingUpdate) {
                ongoing = ep
                ongoingUpdate = prog.lastUpdate
            }
        }
        var chosen = ongoing
        if (!chosen) {
            var newest = 0
            for (var j = 0; j < episodes.length; j++) {
                var date = episodes[j].publishedAt || episodes[j].addedAt || 0
                if (date >= newest) {
                    newest = date
                    chosen = episodes[j]
                }
            }
        }
        if (!chosen)
            return
        player.play(itemId,
                    chosen.title || "",
                    metadata.title || "",
                    -1,
                    chosen.id)
    }

    function episodeSortValue(ep) {
        // Avsnittsnummer med reserv på index (avsnitt utan nummer)
        return ep.episode || ep.index || 0
    }

    function rebuild() {
        if (!item)
            return

        // Ankare: avsnittet som syns överst i vyn nu, så att listan inte
        // hoppar till toppen när sorteringen eller filtret ändras
        var anchorId = ""
        var anchorIndex = topVisibleIndex()
        if (anchorIndex >= 0 && anchorIndex < episodeList.length
                && episodeList[anchorIndex] && episodeList[anchorIndex].ep)
            anchorId = episodeList[anchorIndex].ep.id

        var map = progressMap()
        var list = []
        for (var i = 0; i < episodes.length; i++) {
            var ep = episodes[i]
            var prog = map[ep.id] || null
            var mode = filterMode()
            if (mode === "ongoing" && !(prog && !prog.isFinished && prog.progress > 0))
                continue
            if (mode === "finished" && !(prog && prog.isFinished))
                continue
            if (mode === "incomplete" && prog && prog.isFinished)
                continue
            list.push({ ep: ep, prog: prog })
        }

        if (sortIndex === 0) {
            list.sort(function(a, b) { return episodeSortValue(a.ep) - episodeSortValue(b.ep) })
        } else if (sortIndex === 1) {
            list.sort(function(a, b) { return episodeSortValue(b.ep) - episodeSortValue(a.ep) })
        } else if (sortIndex === 2) {
            list.sort(function(a, b) {
                return (b.ep.addedAt || 0) - (a.ep.addedAt || 0)
            })
        } else if (sortIndex === 3) {
            list.sort(function(a, b) { return episodeDuration(b.ep) - episodeDuration(a.ep) })
        } else {
            list.sort(function(a, b) {
                return String(a.ep.title || "").localeCompare(String(b.ep.title || ""))
            })
        }
        episodeList = list

        // Behåll positionen: rulla till ankarets nya plats i listan (via
        // timern, efter att delegaterna layoutats om)
        if (anchorId.length > 0) {
            pendingAnchorId = anchorId
            anchorTimer.restart()
            return
        }

        // Rulla ned till det senast spelade avsnittet vid första visningen —
        // oavsett standardfilter/sortering, men bara om avsnittet inte är
        // bortfiltrerat just nu
        if (!scrolledToLastPlayed) {
            scrolledToLastPlayed = true
            var map2 = progressMap()
            var lastUpdate = 0
            var lastId = ""
            for (var k = 0; k < episodes.length; k++) {
                var p = map2[episodes[k].id]
                if (p && p.lastUpdate > lastUpdate) {
                    lastUpdate = p.lastUpdate
                    lastId = episodes[k].id
                }
            }
            if (lastId.length > 0) {
                var inList = false
                for (var q = 0; q < list.length; q++) {
                    if (list[q].ep && list[q].ep.id === lastId) {
                        inList = true
                        break
                    }
                }
                if (inList) {
                    pendingAnchorId = lastId
                    anchorTimer.restart()
                }
            }
        }
    }

    // Index för delegaten som syns överst; indexAt kan missa mellanrum
    // mellan delegater, så testa några punkter nedåt
    function topVisibleIndex() {
        var y = episodeView.contentY
        for (var dy = 2; dy <= AppGlobals.listThumbSize + 2; dy += 4) {
            var idx = episodeView.indexAt(episodeView.width / 2, y + dy)
            if (idx >= 0)
                return idx
        }
        return -1
    }

    function refresh() {
        pendingItem = absClient.getItem(itemId)
        pendingProgress = absClient.getAllProgress()
    }

    // Knappen i listraden: markera avsnittet som spelat/ospelat.
    // Statusen uppdateras optimistiskt lokalt (listan byggs om direkt);
    // misslyckas anropet synas det genom att datat hämtas igen.
    function toggleFinished(ep, prog) {
        var finished = !(prog && prog.isFinished)
        pendingMark = absClient.markEpisodeFinished(itemId, ep.id, finished)
        var list = []
        var found = false
        for (var i = 0; i < progresses.length; i++) {
            var p = progresses[i]
            if (p.libraryItemId === itemId && p.episodeId === ep.id) {
                var copy = {}
                for (var k in p)
                    copy[k] = p[k]
                copy.isFinished = finished
                list.push(copy)
                found = true
            } else {
                list.push(p)
            }
        }
        if (!found) {
            list.push({ libraryItemId: itemId, episodeId: ep.id,
                         isFinished: finished, progress: finished ? 1 : 0,
                         lastUpdate: Math.floor(Date.now() / 1000) })
        }
        progresses = list
        rebuild()
    }

    onStatusChanged: {
        if (status === PageStatus.Active)
            refresh()
    }

    Component {
        id: filterDialog
        Dialog {
            id: filterDlg
            property int currentIndex: podcastPage.filterIndex
            canAccept: true

            SilicaListView {
                anchors.fill: parent
                model: [qsTr("All"), qsTr("In progress"), qsTr("Finished"), qsTr("Unfinished")]
                header: DialogHeader {
                    title: qsTr("Filter episodes")
                    acceptText: "OK"
                }
                delegate: ListItem {
                    id: filterOption
                    contentHeight: Theme.itemSizeSmall
                    Label {
                        x: Theme.horizontalPageMargin
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 2 * Theme.horizontalPageMargin - acceptIcon.width
                        truncationMode: TruncationMode.Fade
                        color: filterOption.highlighted ? Theme.highlightColor : Theme.primaryColor
                        text: modelData
                    }
                    Image {
                        id: acceptIcon
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.horizontalPageMargin
                        anchors.verticalCenter: parent.verticalCenter
                        source: "image://theme/icon-m-accept"
                        visible: index === filterDlg.currentIndex
                    }
                    onClicked: {
                        filterDlg.currentIndex = index
                        filterDlg.accept()
                    }
                }
            }
        }
    }

    Component {
        id: sortDialog
        Dialog {
            id: sortDlg
            property int currentIndex: podcastPage.sortIndex
            canAccept: true

            SilicaListView {
                anchors.fill: parent
                model: [qsTr("Episode ascending"), qsTr("Episode descending"), qsTr("Recently added"),
                        qsTr("Length"), qsTr("Title")]
                header: DialogHeader {
                    title: qsTr("Sort episodes")
                    acceptText: "OK"
                }
                delegate: ListItem {
                    id: sortOption
                    contentHeight: Theme.itemSizeSmall
                    Label {
                        x: Theme.horizontalPageMargin
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 2 * Theme.horizontalPageMargin - acceptIcon2.width
                        truncationMode: TruncationMode.Fade
                        color: sortOption.highlighted ? Theme.highlightColor : Theme.primaryColor
                        text: modelData
                    }
                    Image {
                        id: acceptIcon2
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.horizontalPageMargin
                        anchors.verticalCenter: parent.verticalCenter
                        source: "image://theme/icon-m-accept"
                        visible: index === sortDlg.currentIndex
                    }
                    onClicked: {
                        sortDlg.currentIndex = index
                        sortDlg.accept()
                    }
                }
            }
        }
    }

    // Positionering måste ske efter att ListView layoutat om delegaterna
    // efter en modelländring — därför via en kort timer
    property string pendingAnchorId: ""

    Timer {
        id: anchorTimer
        interval: 60
        onTriggered: {
            var idx = -1
            for (var i = 0; i < podcastPage.episodeList.length; i++) {
                if (podcastPage.episodeList[i].ep.id === podcastPage.pendingAnchorId) {
                    idx = i
                    break
                }
            }
            if (idx >= 0) {
                episodeView.currentIndex = idx
                episodeView.positionViewAtIndex(idx, ListView.Beginning)
            }
            podcastPage.pendingAnchorId = ""
        }
    }

    Connections {
        target: absClient
        onRequestFinished: {
            if (id === podcastPage.pendingItem) {
                podcastPage.pendingItem = -1
                podcastPage.item = result
            } else if (id === podcastPage.pendingProgress) {
                podcastPage.pendingProgress = -1
                // Svaret är ett objekt: { "mediaProgress": [...] }
                podcastPage.progresses = result.mediaProgress || []
            }
            if (podcastPage.pendingItem === -1 && podcastPage.pendingProgress === -1)
                podcastPage.rebuild()
        }
        onRequestFailed: {
            if (id === podcastPage.pendingItem)
                podcastPage.pendingItem = -1
            else if (id === podcastPage.pendingProgress)
                podcastPage.pendingProgress = -1
            else if (id === podcastPage.pendingMark) {
                // Markeringen nådde inte servern: hämta om och visa rätt status
                podcastPage.pendingMark = -1
                podcastPage.refresh()
            }
        }
    }
}

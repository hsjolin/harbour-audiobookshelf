import QtQuick 2.6
import Sailfish.Silica 1.0
import "."
import "pages"

// Appens huvudfönster. Växlar mellan inloggningssidan och startsidan
// beroende på om en sparad session finns. Minispelaren längst ner är
// appens enda spelare och ligger kvar oavsett navigation.
ApplicationWindow {
    id: window
    cover: null
    initialPage: absClient.loggedIn ? tabsPage : loginPage
    allowedOrientations: Orientation.Portrait

    Component {
        id: loginPage
        LoginPage { }
    }

    Component {
        id: tabsPage
        TabsPage { }
    }

    // Det spelade objektets avsnittslista (för föregående/nästa avsnitt)
    property var podcastItem: null
    property int pendingPodcastItem: -1
    // Alla användarens progresser (för inställningen "Skippa spelade avsnitt":
    // avsnitt med isFinished hoppas över vid automatisk nästa avsnitt)
    property var progresses: []
    property int pendingProgresses: -1
    property string playbackError: ""

    Connections {
        target: absClient
        onLoginSucceeded: {
            window.pageStack.clear()
            window.pageStack.replace(tabsPage)
        }
        onSessionRestored: {
            // Sessionen återupptogs med refresh-token vid appstart
            window.pageStack.clear()
            window.pageStack.replace(tabsPage)
        }
        onLoggedInChanged: {
            if (!absClient.loggedIn && window.pageStack.depth > 0) {
                window.pageStack.clear()
                window.pageStack.replace(loginPage)
            }
        }
        onRequestFinished: {
            if (id === window.pendingPodcastItem) {
                window.pendingPodcastItem = -1
                window.podcastItem = result
                // Avsnittslistan är klar: MPRIS kan styra nästa/föregående
                mpris.setCanGoNext(window.hasNextEpisode())
                mpris.setCanGoPrevious(window.hasPreviousEpisode())
            } else if (id === window.pendingProgresses) {
                window.pendingProgresses = -1
                // Svaret är ett objekt: { "mediaProgress": [...] }
                window.progresses = result.mediaProgress || []
            }
        }
        onRequestFailed: {
            if (id === window.pendingPodcastItem)
                window.pendingPodcastItem = -1
            else if (id === window.pendingProgresses)
                window.pendingProgresses = -1
        }
    }

    Connections {
        target: player
        onHasItemChanged: {
            window.playbackError = ""
            AppGlobals.playerVisible = player.hasItem
            if (player.hasItem) {
                window.pendingPodcastItem = absClient.getItem(player.itemId)
                // Progresser behövs för att kunna skippa spelade avsnitt
                window.pendingProgresses = absClient.getAllProgress()
                // Metadata till systemets media-kontroller (MPRIS)
                mpris.setTrack(player.title, player.author,
                               player.duration, player.coverUrl)
            }
        }
        onPlaybackError: {
            window.playbackError = message
        }
    }

    // Systemets media-kontroller (MPRIS): nästa/föregående avsnitt
    Connections {
        target: mpris
        onNextRequested: window.playEpisodeAt(window.currentEpisodeIndex() + 1)
        onPreviousRequested: window.playEpisodeAt(window.currentEpisodeIndex() - 1)
    }

    // Spåret spelat klart: markera slutfört på servern respektive starta
    // nästa avsnitt i kön, beroende på inställningarna
    Connections {
        target: player
        onEndOfTrack: {
            if (settings.autoMarkFinished && player.episodeId.length > 0) {
                absClient.markEpisodeFinished(player.itemId, player.episodeId)
                window.setEpisodeFinished(player.itemId, player.episodeId, true)
            }
            if (settings.autoPlayNext) {
                var next = window.currentEpisodeIndex() + 1
                // Inställning "Skippa spelade avsnitt": hitta nästa avsnitt
                // som inte redan är markerat slutfört (ingen = spela inget)
                if (settings.skipPlayedEpisodes)
                    next = window.nextUnplayedIndex(next)
                window.playEpisodeAt(next)
            }
        }
    }

    // Inställningar som ska slå igenom direkt: synkningsintervallet
    Connections {
        target: settings
        onSyncIntervalSecChanged: player.syncIntervalSec = settings.syncIntervalSec
    }

    Component.onCompleted: player.syncIntervalSec = settings.syncIntervalSec

    // Håll AppGlobals höjd synkad (växer t.ex. när ett felmeddelande visas)
    Binding {
        target: AppGlobals
        property: "playerBarHeight"
        value: miniPlayer.height
    }

    // Minispelare: backa 10 s, framåt 30 s, play/paus, föregående/nästa
    // avsnitt, miniatyrbild, avsnittets namn, förloppsindikator och stäng.
    Rectangle {
        id: miniPlayer
        z: 20
        anchors.bottom: parent.bottom
        width: parent.width
        height: miniColumn.height + 2 * Theme.paddingSmall
        visible: player.hasItem
        color: Theme.highlightDimmerColor

        Column {
            id: miniColumn
            x: Theme.paddingSmall
            y: Theme.paddingSmall
            width: parent.width - 2 * Theme.paddingSmall
            spacing: Theme.paddingSmall

            // Rad 1: miniatyrbild, avsnittets namn, stäng-knapp
            Item {
                width: parent.width
                height: Theme.itemSizeSmall

                Rectangle {
                    id: thumbFrame
                    width: Theme.itemSizeSmall
                    height: Theme.itemSizeSmall
                    color: Theme.rgba(Theme.highlightBackgroundColor, 0.3)

                    Image {
                        id: miniThumb
                        anchors.fill: parent
                        fillMode: Image.PreserveAspectCrop
                        source: player.coverUrl
                        asynchronous: true
                        visible: status === Image.Ready
                    }
                }

                Label {
                    anchors.left: thumbFrame.right
                    anchors.leftMargin: Theme.paddingSmall
                    anchors.right: closeButton.left
                    anchors.rightMargin: Theme.paddingSmall
                    anchors.verticalCenter: parent.verticalCenter
                    truncationMode: TruncationMode.Fade
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.primaryColor
                    text: player.title
                }

                IconButton {
                    id: closeButton
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    icon.source: "image://theme/icon-m-clear"
                    onClicked: player.stop()
                }
            }

            // Felmeddelande (t.ex. om servern omkodat ljudet)
            Label {
                width: parent.width
                visible: window.playbackError.length > 0
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.errorColor
                text: window.playbackError
            }

            // Klickbar progress-stapel: tryck för att spola dit
            Item {
                width: parent.width
                height: Theme.itemSizeSmall
                visible: window.playbackError.length === 0

                ProgressBar {
                    id: miniProgress
                    width: parent.width
                    anchors.verticalCenter: parent.verticalCenter
                    maximumValue: player.duration > 0 ? player.duration : 1
                    value: player.duration > 0 ? player.position : 0
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (player.duration > 0)
                            player.seek(mouse.x / width * player.duration)
                    }
                }
            }

            // Aktuell tid / total tid
            Label {
                width: parent.width
                horizontalAlignment: Text.AlignRight
                visible: window.playbackError.length === 0
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
                text: window.formatTime(player.position) + " / "
                      + window.formatTime(player.duration)
            }

            // Rad 2: kontroller
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.paddingLarge

                IconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    icon.source: "image://theme/icon-m-previous"
                    enabled: window.hasPreviousEpisode()
                    onClicked: window.playEpisodeAt(window.currentEpisodeIndex() - 1)
                }

                IconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    icon.source: "image://theme/icon-m-media-rewind"
                    onClicked: player.seekRelative(-10000)
                }

                IconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    icon.source: player.playing
                                 ? "image://theme/icon-m-pause"
                                 : "image://theme/icon-m-play"
                    onClicked: player.togglePlayPause()
                }

                IconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    icon.source: "image://theme/icon-m-media-forward"
                    onClicked: player.seekRelative(30000)
                }

                IconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    icon.source: "image://theme/icon-m-next"
                    enabled: window.hasNextEpisode()
                    onClicked: window.playEpisodeAt(window.currentEpisodeIndex() + 1)
                }
            }
        }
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

    // Avsnittslista för det spelade objektet
    function episodeList() {
        return window.podcastItem && window.podcastItem.media
                && window.podcastItem.media.episodes
              ? window.podcastItem.media.episodes : []
    }

    // Avsnittslista för det spelade objektet, sorterad enligt inställningens
    // kösortering (inställningsobjektet "settings" sätts i main.cpp)
    function queueSortValue(ep) {
        // Avsnittsnummer med reserv på index (avsnitt utan nummer)
        return ep.episode || ep.index || 0
    }

    function sortedQueue() {
        var eps = window.episodeList().slice(0)
        var sort = settings.queueSort
        if (sort === 1) {
            eps.sort(function(a, b) { return window.queueSortValue(b) - window.queueSortValue(a) })
        } else if (sort === 2) {
            eps.sort(function(a, b) { return (a.addedAt || 0) - (b.addedAt || 0) })
        } else if (sort === 3) {
            eps.sort(function(a, b) { return (b.addedAt || 0) - (a.addedAt || 0) })
        } else if (sort === 4) {
            eps.sort(function(a, b) {
                return String(a.title || "").localeCompare(String(b.title || ""))
            })
        } else if (sort === 5) {
            eps.sort(function(a, b) {
                return String(b.title || "").localeCompare(String(a.title || ""))
            })
        } else {
            // 0: Avsnitt stigande (standard)
            eps.sort(function(a, b) { return window.queueSortValue(a) - window.queueSortValue(b) })
        }
        return eps
    }

    function currentEpisodeIndex() {
        var eps = window.sortedQueue()
        if (player.episodeId.length === 0)
            return -1
        for (var i = 0; i < eps.length; i++) {
            if (eps[i].id === player.episodeId)
                return i
        }
        return -1
    }

    function hasPreviousEpisode() {
        return window.currentEpisodeIndex() > 0
    }

    function hasNextEpisode() {
        var idx = window.currentEpisodeIndex()
        return idx >= 0 && idx < window.episodeList().length - 1
    }

    // Sant om avsnittet (i det spelade objektet) är markerat slutfört.
    // Avsnitt utan progress alls räknas som ospelade.
    function episodeFinished(epId) {
        for (var i = 0; i < window.progresses.length; i++) {
            var p = window.progresses[i]
            if (p.libraryItemId === player.itemId && p.episodeId === epId)
                return p.isFinished === true
        }
        return false
    }

    // Index för nästa ospelade avsnitt i den sorterade kön med start på
    // from-index; -1 om inget finns (uppspelningen får då ta slut)
    function nextUnplayedIndex(from) {
        var eps = window.sortedQueue()
        for (var i = from; i < eps.length; i++) {
            if (!window.episodeFinished(eps[i].id))
                return i
        }
        return -1
    }

    // Optimistisk lokal uppdatering av progress-listan (markera/avmarkera
    // slutfört), så att skip-logiken ser rätt status direkt
    function setEpisodeFinished(itemId, epId, finished) {
        var list = []
        var found = false
        for (var i = 0; i < window.progresses.length; i++) {
            var p = window.progresses[i]
            if (p.libraryItemId === itemId && p.episodeId === epId) {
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
            list.push({ libraryItemId: itemId, episodeId: epId,
                        isFinished: finished })
        }
        window.progresses = list
    }

    function playEpisodeAt(index) {
        var eps = window.sortedQueue()
        if (index < 0 || index >= eps.length)
            return
        var ep = eps[index]
        var md = window.podcastItem.media ? window.podcastItem.media.metadata : null
        player.play(player.itemId,
                    ep.title || "",
                    md ? md.title : "",
                    -1,
                    ep.id)
    }
}

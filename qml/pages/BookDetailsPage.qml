import QtQuick 2.6
import QtQuick.Window 2.2
import Sailfish.Silica 1.0
import ".."

// Detaljsida för ett biblioteksobjekt: omslagsbild med marginal, poddens och
// avsnittets fullständiga namn, metadata (upphovsperson, typ, genre, språk,
// längd, storlek, avsnittsnummer) samt en uppspelningsknapp. Uppspelningen
// startar inte automatiskt — användaren trycker på knappen.
Page {
    id: detailsPage
    allowedOrientations: Orientation.Portrait

    property string itemId: ""
    property string episodeId: ""
    property var item: null
    // Avsnittets progress på servern (null = ingen progress, ospelat)
    property var progress: null
    property int pendingItem: -1
    property int pendingProgress: -1
    property int pendingMark: -1

    property bool isPodcast: item !== null && item.mediaType === "podcast"

    property bool episodeFinished: progress !== null && progress.isFinished === true

    // Globala marginaler (definierade i AppGlobals)
    property real pageMargin: AppGlobals.pageMargin

    SilicaFlickable {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: AppGlobals.topInset
        height: parent.height - (AppGlobals.playerVisible ? AppGlobals.playerBarHeight : 0)
        contentHeight: contentColumn.height
        contentWidth: parent.width

        Column {
            id: contentColumn
            width: parent.width
            spacing: Theme.paddingSmall

            PageHeader { title: qsTr("Details") }

            // Omslagsbild med marginal runt om
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width - 2 * detailsPage.pageMargin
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
                    source: absClient.coverUrl(detailsPage.itemId)
                    asynchronous: true
                }
            }

            Column {
                x: detailsPage.pageMargin
                width: parent.width - 2 * detailsPage.pageMargin
                spacing: Theme.paddingSmall

                // Poddens namn
                Label {
                    width: parent.width
                    wrapMode: Text.Wrap
                    font.pixelSize: Theme.fontSizeLarge
                    color: Theme.highlightColor
                    text: metadata.title || ""
                }

                // Avsnittets fullständiga namn
                Label {
                    width: parent.width
                    wrapMode: Text.Wrap
                    font.pixelSize: Theme.fontSizeMedium
                    color: Theme.primaryColor
                    visible: episode !== null
                    text: episode ? (episode.title || "") : ""
                }

                // Uppspelningsknapp + knapp för att markera avsnittet som
                // spelat/ospelat, direkt under titeln
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: Theme.paddingLarge

                    Column {
                        spacing: Theme.paddingSmall

                        Item {
                            id: playButton
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Theme.itemSizeLarge
                            height: width
                            visible: !detailsPage.isPodcast || detailsPage.episode !== null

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
                                onClicked: startPlayback()
                            }
                        }

                        Label {
                            anchors.horizontalCenter: parent.horizontalCenter
                            visible: playButton.visible
                            font.pixelSize: Theme.fontSizeExtraSmall
                            color: Theme.secondaryColor
                            text: qsTr("Play")
                        }
                    }

                    // Knapp: markera avsnittet som spelat (fylld cirkel) eller
                    // ospelat; texten under visar vad ett tryck gör
                    Column {
                        spacing: Theme.paddingSmall
                        visible: detailsPage.isPodcast && detailsPage.episode !== null

                        Item {
                            id: markButton
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Theme.itemSizeLarge
                            height: width

                            Rectangle {
                                anchors.fill: parent
                                radius: width / 2
                                color: markMouse.pressed
                                       ? Theme.rgba(Theme.highlightBackgroundColor, 0.5)
                                       : (detailsPage.episodeFinished
                                          ? Theme.rgba(Theme.highlightBackgroundColor, 0.5)
                                          : Theme.rgba(Theme.highlightBackgroundColor, 0.25))
                            }

                            Image {
                                anchors.centerIn: parent
                                source: "image://theme/icon-m-accept"
                                width: Theme.iconSizeMedium
                                height: width
                            }

                            MouseArea {
                                id: markMouse
                                anchors.fill: parent
                                onClicked: detailsPage.toggleFinished()
                            }
                        }

                        Label {
                            anchors.horizontalCenter: parent.horizontalCenter
                            font.pixelSize: Theme.fontSizeExtraSmall
                            color: Theme.secondaryColor
                            text: detailsPage.episodeFinished
                                  ? qsTr("Mark as unplayed")
                                  : qsTr("Mark as played")
                        }
                    }
                }
            }

            Column {
                x: detailsPage.pageMargin
                width: parent.width - 2 * detailsPage.pageMargin

                DetailItem {
                    label: qsTr("By")
                    value: metadata.author || ""
                    visible: (metadata.author || "").length > 0
                }
                DetailItem {
                    label: qsTr("Type")
                    visible: isPodcast && (metadata.type || "").length > 0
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
                    label: qsTr("Length")
                    value: durationText
                    visible: durationText.length > 0
                }
                DetailItem {
                    label: qsTr("Size")
                    value: sizeText
                    visible: sizeText.length > 0
                }
                DetailItem {
                    label: qsTr("Episode")
                    visible: isPodcast && episode !== null
                    value: episodeIndex + " " + qsTr("of") + " " + episodeCount
                }
            }

            // Luft under sista raden (global bottenmarginal)
            Item {
                width: parent.width
                height: AppGlobals.bottomInset
            }
        }

        VerticalScrollDecorator { }
    }

    property var metadata: {
        if (!item || !item.media || !item.media.metadata)
            return ({})
        return item.media.metadata
    }

    // Aktuellt avsnitt: det som länkades hit, annars det senaste i podden
    property var episode: {
        if (!isPodcast || !item || !item.media || !item.media.episodes
                || item.media.episodes.length === 0)
            return null
        for (var i = 0; i < item.media.episodes.length; i++) {
            if (item.media.episodes[i].id === episodeId)
                return item.media.episodes[i]
        }
        return item.media.episodes[0]
    }

    property int episodeIndex: {
        if (!episode || !item || !item.media || !item.media.episodes)
            return 0
        for (var i = 0; i < item.media.episodes.length; i++) {
            if (item.media.episodes[i].id === episode.id)
                return i + 1
        }
        return 0
    }

    property int episodeCount: item && item.media && item.media.episodes
                              ? item.media.episodes.length : 0

    property var durationData: {
        if (episode)
            return { duration: episode.audioFile ? episode.audioFile.duration
                                                 : episode.duration,
                     size: episode.audioFile ? episode.audioFile.size : 0 }
        if (item)
            return { duration: item.media ? item.media.duration : 0,
                     size: item.size }
        return { duration: 0, size: 0 }
    }

    property string durationText: {
        var total = Math.floor(durationData.duration || 0)
        if (total <= 0)
            return ""
        var hours = Math.floor(total / 3600)
        var mins = Math.floor((total % 3600) / 60)
        if (hours > 0)
            return hours + " " + qsTr("h") + " " + mins + " " + qsTr("min")
        return mins + " min"
    }

    property string sizeText: {
        var bytes = durationData.size || 0
        if (bytes <= 0)
            return ""
        return (Math.round(bytes / 104857.6) / 10) + " MB"
    }

    property string genresText: {
        var g = metadata.genres
        if (!g || g.length === 0)
            return ""
        var parts = []
        for (var i = 0; i < g.length; i++)
            parts.push(g[i])
        return parts.join(", ")
    }

    function startPlayback() {
        if (isPodcast) {
            if (!episode)
                return
            // resumeTime -1: servern återupptar vid avsnittets sparade position.
            // Stora spelaren öppnas via minispelaren, inte automatiskt.
            player.play(itemId,
                        episode.title || "",
                        metadata.title || "",
                        -1,
                        episode.id)
        } else {
            player.play(itemId,
                        metadata.title || "",
                        metadata.author || "",
                        -1)
        }
    }

    function refresh() {
        pendingItem = absClient.getItem(itemId)
    }

    // Knappen: markera avsnittet som spelat/ospelat. Statusen uppdateras
    // optimistiskt lokalt; misslyckas anropet hämtas progressen igen.
    function toggleFinished() {
        if (!episode)
            return
        var finished = !episodeFinished
        pendingMark = absClient.markEpisodeFinished(itemId, episode.id, finished)
        if (progress !== null) {
            var copy = {}
            for (var k in progress)
                copy[k] = progress[k]
            copy.isFinished = finished
            progress = copy
        } else {
            progress = { libraryItemId: itemId, episodeId: episode.id,
                         isFinished: finished }
        }
    }

    onStatusChanged: {
        if (status === PageStatus.Active)
            refresh()
    }

    Connections {
        target: absClient
        onRequestFinished: {
            if (id === detailsPage.pendingItem) {
                detailsPage.pendingItem = -1
                detailsPage.item = result
                // Avsnittets progress behövs för knappens spelat/ospelat-läge.
                // Hämtas när avsnittet är känt: det som länkades hit, annars
                // det första i podden (podd öppnad från hyllan).
                if (detailsPage.episode !== null && detailsPage.pendingProgress === -1)
                    detailsPage.pendingProgress = absClient.getMediaProgress(itemId,
                                                                             detailsPage.episode.id)
            } else if (id === detailsPage.pendingProgress) {
                detailsPage.pendingProgress = -1
                detailsPage.progress = result
            }
        }
        onRequestFailed: {
            if (id === detailsPage.pendingItem)
                detailsPage.pendingItem = -1
            else if (id === detailsPage.pendingProgress) {
                // 404 = ingen progress finns ännu: avsnittet är ospelat
                detailsPage.pendingProgress = -1
                detailsPage.progress = null
            } else if (id === detailsPage.pendingMark) {
                // Markeringen nådde inte servern: hämta om och visa rätt status
                detailsPage.pendingMark = -1
                detailsPage.refresh()
            }
        }
    }
}

import QtQuick 2.6
import Sailfish.Silica 1.0
import ".."

// Inställningssidan. Värdena binds mot C++-objektet "settings" (AppSettings)
// som sparar dem i QSettings — de kvarstår mellan appstarter.
Page {
    id: settingsPage
    allowedOrientations: Orientation.Portrait

    // Kösorteringens val (måste stämma med sortedQueue() i huvudfönstret)
    property var queueSortNames: [
        qsTr("Episode ascending"),
        qsTr("Episode descending"),
        qsTr("Added ascending"),
        qsTr("Added descending"),
        qsTr("Title ascending"),
        qsTr("Title descending")
    ]

    property var syncIntervalNames: [
        qsTr("5 seconds"),
        qsTr("15 seconds"),
        qsTr("30 seconds"),
        qsTr("1 minute")
    ]
    property var syncIntervalValues: [ 5, 15, 30, 60 ]

    // Filter/sorteringsvalen på poddsidan
    property var filterNames: [ qsTr("All"), qsTr("In progress"), qsTr("Finished"), qsTr("Unfinished") ]
    property var episodeSortNames: [
        qsTr("Episode ascending"),
        qsTr("Episode descending"),
        qsTr("Recently added"),
        qsTr("Length"),
        qsTr("Title")
    ]

    // Språkvalen; koderna måste stämma med main.cpp (settings/language).
    // Språken visas på sitt eget språk enligt konvention.
    property var languageCodes: [ "", "en", "sv" ]
    property var languageNames: [ qsTr("System default"), "English", "Svenska" ]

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

            PageHeader { title: qsTr("Settings") }

            Label {
                x: AppGlobals.pageMargin
                width: parent.width - 2 * AppGlobals.pageMargin
                font.pixelSize: Theme.fontSizeLarge
                font.family: Theme.fontFamilyHeading
                color: Theme.highlightColor
                text: qsTr("Language")
            }

            ValueButton {
                x: AppGlobals.pageMargin
                width: parent.width - 2 * AppGlobals.pageMargin
                label: qsTr("Language")
                value: settingsPage.languageName(settings.language)
                onClicked: {
                    var dialog = pageStack.push(languageDialog,
                                                 { currentIndex: settingsPage.languageIndex(settings.language) })
                    dialog.accepted.connect(function() {
                        settings.language = settingsPage.languageCodes[dialog.currentIndex]
                    })
                }
            }

            Label {
                x: AppGlobals.pageMargin
                width: parent.width - 2 * AppGlobals.pageMargin
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
                text: qsTr("The change applies immediately; open pages are reloaded.")
            }

            Label {
                x: AppGlobals.pageMargin
                width: parent.width - 2 * AppGlobals.pageMargin
                font.pixelSize: Theme.fontSizeLarge
                font.family: Theme.fontFamilyHeading
                color: Theme.highlightColor
                text: qsTr("Playback")
            }

            // Automatisk uppspelning av nästa avsnitt
            TextSwitch {
                x: AppGlobals.pageMargin
                width: parent.width - 2 * AppGlobals.pageMargin
                text: qsTr("Play next episode automatically")
                description: qsTr("The next episode in the play queue starts when ") +
                             qsTr("the current one has finished playing")
                checked: settings.autoPlayNext
                onCheckedChanged: settings.autoPlayNext = checked
            }

            ValueButton {
                x: AppGlobals.pageMargin
                width: parent.width - 2 * AppGlobals.pageMargin
                visible: settings.autoPlayNext
                label: qsTr("Queue sorting")
                value: settingsPage.queueSortNames[settings.queueSort]
                       || qsTr("Episode ascending")
                onClicked: {
                    var dialog = pageStack.push(queueSortDialog,
                                                 { currentIndex: settings.queueSort })
                    dialog.accepted.connect(function() {
                        settings.queueSort = dialog.currentIndex
                    })
                }
            }

            // Skippa redan spelade avsnitt vid automatisk nästa avsnitt
            TextSwitch {
                x: AppGlobals.pageMargin
                width: parent.width - 2 * AppGlobals.pageMargin
                visible: settings.autoPlayNext
                text: qsTr("Skip played episodes")
                description: qsTr("Episodes already marked as finished are ") +
                             qsTr("skipped when the next episode starts automatically")
                checked: settings.skipPlayedEpisodes
                onCheckedChanged: settings.skipPlayedEpisodes = checked
            }

            // Markera avsnitt slutfört på servern
            TextSwitch {
                x: AppGlobals.pageMargin
                width: parent.width - 2 * AppGlobals.pageMargin
                text: qsTr("Mark episodes finished")
                description: qsTr("The episode is marked as finished on the server ") +
                             qsTr("when it has been fully played")
                checked: settings.autoMarkFinished
                onCheckedChanged: settings.autoMarkFinished = checked
            }

            Label {
                x: AppGlobals.pageMargin
                width: parent.width - 2 * AppGlobals.pageMargin
                font.pixelSize: Theme.fontSizeLarge
                font.family: Theme.fontFamilyHeading
                color: Theme.highlightColor
                text: qsTr("Syncing")
            }

            // Hur ofta positionen sparas mot servern
            ValueButton {
                x: AppGlobals.pageMargin
                width: parent.width - 2 * AppGlobals.pageMargin
                label: qsTr("Sync interval")
                value: settingsPage.syncIntervalName(settings.syncIntervalSec)
                onClicked: {
                    var dialog = pageStack.push(syncIntervalDialog,
                                                 { currentIndex: settingsPage.syncIntervalIndex(settings.syncIntervalSec) })
                    dialog.accepted.connect(function() {
                        settings.syncIntervalSec = settingsPage.syncIntervalValues[dialog.currentIndex]
                    })
                }
            }

            Label {
                x: AppGlobals.pageMargin
                width: parent.width - 2 * AppGlobals.pageMargin
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
                text: qsTr("How often the playback position is saved to the ") +
                      qsTr("server. Longer intervals save battery and data.")
            }

            Label {
                x: AppGlobals.pageMargin
                width: parent.width - 2 * AppGlobals.pageMargin
                font.pixelSize: Theme.fontSizeLarge
                font.family: Theme.fontFamilyHeading
                color: Theme.highlightColor
                text: qsTr("Podcast pages")
            }

            // Standardfilter/sortering för poddsidans avsnittslista
            ValueButton {
                x: AppGlobals.pageMargin
                width: parent.width - 2 * AppGlobals.pageMargin
                label: qsTr("Default filter")
                value: settingsPage.filterNames[settings.defaultFilter] || qsTr("All")
                onClicked: {
                    var dialog = pageStack.push(filterDialog,
                                                 { currentIndex: settings.defaultFilter })
                    dialog.accepted.connect(function() {
                        settings.defaultFilter = dialog.currentIndex
                    })
                }
            }

            ValueButton {
                x: AppGlobals.pageMargin
                width: parent.width - 2 * AppGlobals.pageMargin
                label: qsTr("Default sorting")
                value: settingsPage.episodeSortNames[settings.defaultSort]
                       || qsTr("Episode ascending")
                onClicked: {
                    var dialog = pageStack.push(episodeSortDialog,
                                                 { currentIndex: settings.defaultSort })
                    dialog.accepted.connect(function() {
                        settings.defaultSort = dialog.currentIndex
                    })
                }
            }

            Label {
                x: AppGlobals.pageMargin
                width: parent.width - 2 * AppGlobals.pageMargin
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
                text: qsTr("Preset filter and sorting for the episode list ") +
                      qsTr("when opening a podcast.")
            }
        }

        VerticalScrollDecorator { }
    }

    function syncIntervalIndex(sec) {
        var idx = syncIntervalValues.indexOf(sec)
        return idx >= 0 ? idx : 1
    }

    function syncIntervalName(sec) {
        return syncIntervalNames[syncIntervalIndex(sec)] || qsTr("15 seconds")
    }

    function languageIndex(code) {
        var idx = languageCodes.indexOf(code)
        return idx >= 0 ? idx : 0
    }

    function languageName(code) {
        return languageNames[languageIndex(code)] || qsTr("System default")
    }

    // Valdialog för kösortering (samma mönster som övriga valdialoger)
    Component {
        id: queueSortDialog
        ValueDialog {
            title: qsTr("Sort play queue")
            model: settingsPage.queueSortNames
        }
    }

    Component {
        id: syncIntervalDialog
        ValueDialog {
            title: qsTr("Sync interval")
            model: settingsPage.syncIntervalNames
        }
    }

    Component {
        id: filterDialog
        ValueDialog {
            title: qsTr("Default filter")
            model: settingsPage.filterNames
        }
    }

    Component {
        id: episodeSortDialog
        ValueDialog {
            title: qsTr("Default sorting")
            model: settingsPage.episodeSortNames
        }
    }

    Component {
        id: languageDialog
        ValueDialog {
            title: qsTr("Language")
            model: settingsPage.languageNames
        }
    }
}

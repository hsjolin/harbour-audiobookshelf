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
        "Avsnitt stigande",
        "Avsnitt fallande",
        "Tillagd stigande",
        "Tillagd fallande",
        "Titel stigande",
        "Titel fallande"
    ]

    property var syncIntervalNames: [
        "5 sekunder",
        "15 sekunder",
        "30 sekunder",
        "1 minut"
    ]
    property var syncIntervalValues: [ 5, 15, 30, 60 ]

    // Filter/sorteringsvalen på poddsidan
    property var filterNames: [ "Alla", "Pågående", "Slutförda", "Ofullständiga" ]
    property var episodeSortNames: [
        "Avsnitt stigande",
        "Avsnitt fallande",
        "Senast tillagt",
        "Längd",
        "Titel"
    ]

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

            PageHeader { title: "Inställningar" }

            Label {
                x: AppGlobals.pageMargin
                width: parent.width - 2 * AppGlobals.pageMargin
                font.pixelSize: Theme.fontSizeLarge
                font.family: Theme.fontFamilyHeading
                color: Theme.highlightColor
                text: "Uppspelning"
            }

            // Automatisk uppspelning av nästa avsnitt
            TextSwitch {
                x: AppGlobals.pageMargin
                width: parent.width - 2 * AppGlobals.pageMargin
                text: "Spela nästa avsnitt automatiskt"
                description: "Nästa avsnitt i uppspelningskön startar när " +
                             "det aktuella är spelat klart"
                checked: settings.autoPlayNext
                onCheckedChanged: settings.autoPlayNext = checked
            }

            ValueButton {
                x: AppGlobals.pageMargin
                width: parent.width - 2 * AppGlobals.pageMargin
                visible: settings.autoPlayNext
                label: "Kösortering"
                value: settingsPage.queueSortNames[settings.queueSort]
                       || "Avsnitt stigande"
                onClicked: {
                    var dialog = pageStack.push(queueSortDialog,
                                                 { currentIndex: settings.queueSort })
                    dialog.accepted.connect(function() {
                        settings.queueSort = dialog.currentIndex
                    })
                }
            }

            // Markera avsnitt slutfört på servern
            TextSwitch {
                x: AppGlobals.pageMargin
                width: parent.width - 2 * AppGlobals.pageMargin
                text: "Markera avsnitt slutfört"
                description: "Avsnittet markeras som slutfört på servern när " +
                             "det spelats klart"
                checked: settings.autoMarkFinished
                onCheckedChanged: settings.autoMarkFinished = checked
            }

            Label {
                x: AppGlobals.pageMargin
                width: parent.width - 2 * AppGlobals.pageMargin
                font.pixelSize: Theme.fontSizeLarge
                font.family: Theme.fontFamilyHeading
                color: Theme.highlightColor
                text: "Synkning"
            }

            // Hur ofta positionen sparas mot servern
            ValueButton {
                x: AppGlobals.pageMargin
                width: parent.width - 2 * AppGlobals.pageMargin
                label: "Synkningsintervall"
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
                text: "Hur ofta uppspelningspositionen sparas mot servern. " +
                      "Längre intervall spar batteri och data."
            }

            Label {
                x: AppGlobals.pageMargin
                width: parent.width - 2 * AppGlobals.pageMargin
                font.pixelSize: Theme.fontSizeLarge
                font.family: Theme.fontFamilyHeading
                color: Theme.highlightColor
                text: "Poddsidor"
            }

            // Standardfilter/sortering för poddsidans avsnittslista
            ValueButton {
                x: AppGlobals.pageMargin
                width: parent.width - 2 * AppGlobals.pageMargin
                label: "Standardfilter"
                value: settingsPage.filterNames[settings.defaultFilter] || "Alla"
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
                label: "Standardsortering"
                value: settingsPage.episodeSortNames[settings.defaultSort]
                       || "Avsnitt stigande"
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
                text: "Förinställt filter och sortering på poddsidans " +
                      "avsnittslista när den öppnas."
            }
        }

        VerticalScrollDecorator { }
    }

    function syncIntervalIndex(sec) {
        var idx = syncIntervalValues.indexOf(sec)
        return idx >= 0 ? idx : 1
    }

    function syncIntervalName(sec) {
        return syncIntervalNames[syncIntervalIndex(sec)] || "15 sekunder"
    }

    // Valdialog för kösortering (samma mönster som övriga valdialoger)
    Component {
        id: queueSortDialog
        ValueDialog {
            title: "Sortera uppspelningskön"
            model: settingsPage.queueSortNames
        }
    }

    Component {
        id: syncIntervalDialog
        ValueDialog {
            title: "Synkningsintervall"
            model: settingsPage.syncIntervalNames
        }
    }

    Component {
        id: filterDialog
        ValueDialog {
            title: "Standardfilter"
            model: settingsPage.filterNames
        }
    }

    Component {
        id: episodeSortDialog
        ValueDialog {
            title: "Standardsortering"
            model: settingsPage.episodeSortNames
        }
    }
}

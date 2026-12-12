import QtQuick 2.6
import Sailfish.Silica 1.0

// Delad valsida: rubrik + lista med alternativ, bock vid aktuellt val.
// Ersätter Silicas SelectionDialog (som saknas i denna Silica-version).
// Används via pageStack.push(komponent, { title, model, currentIndex });
// vald rad sparas i currentIndex när dialogen accepteras.
Dialog {
    id: valueDialog

    property string title: ""
    property var model: []
    property int currentIndex: 0

    SilicaListView {
        anchors.fill: parent
        model: valueDialog.model

        header: DialogHeader {
            title: valueDialog.title
            acceptText: qsTr("OK")
        }

        delegate: ListItem {
            id: optionItem
            contentHeight: Theme.itemSizeSmall

            Label {
                x: Theme.horizontalPageMargin
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 2 * Theme.horizontalPageMargin - acceptMark.width
                truncationMode: TruncationMode.Fade
                color: optionItem.highlighted ? Theme.highlightColor : Theme.primaryColor
                text: modelData
            }

            Image {
                id: acceptMark
                anchors.right: parent.right
                anchors.rightMargin: Theme.horizontalPageMargin
                anchors.verticalCenter: parent.verticalCenter
                source: "image://theme/icon-m-accept"
                visible: index === valueDialog.currentIndex
            }

            onClicked: {
                valueDialog.currentIndex = index
                valueDialog.accept()
            }
        }
    }
}

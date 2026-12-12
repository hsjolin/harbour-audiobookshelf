import QtQuick 2.6
import Sailfish.Silica 1.0
import ".."

// Inloggningssida: server-URL, användarnamn och lösenord.
// Server-URL och användarnamn förifylls; sessionen återupptas vid appstart
// med sparade tokens (sessionRestored), utan att lösenordet sparas.
Page {
    id: loginPage
    allowedOrientations: Orientation.Portrait

    property bool busy: false
    property string errorText: ""

    SilicaFlickable {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: AppGlobals.topInset
        height: parent.height - (AppGlobals.playerVisible ? AppGlobals.playerBarHeight : 0)
        contentHeight: column.height
        contentWidth: parent.width

        PullDownMenu {
            MenuItem {
                text: qsTr("Forget saved login")
                onClicked: {
                    absClient.forgetCredentials()
                    usernameField.text = ""
                    passwordField.text = ""
                }
            }
        }

        Column {
            id: column
            width: parent.width
            spacing: Theme.paddingLarge
            topPadding: Theme.paddingLarge * 2

            PageHeader {
                title: "Audiobookshelf"
            }

            Image {
                anchors.horizontalCenter: parent.horizontalCenter
                source: "image://theme/harbour-audiobookshelf"
                width: Theme.iconSizeLarge * 1.6
                height: width
                sourceSize.width: width
                sourceSize.height: height
            }

            TextField {
                id: serverField
                width: parent.width
                label: qsTr("Server")
                placeholderText: "https://audiobookshelf.example.com"
                text: absClient.serverUrl
                inputMethodHints: Qt.ImhUrlCharactersOnly
                EnterKey.iconSource: "image://theme/icon-m-enter-next"
                EnterKey.onClicked: usernameField.focus = true
            }

            TextField {
                id: usernameField
                width: parent.width
                label: qsTr("Username")
                placeholderText: qsTr("username")
                text: absClient.userName
                EnterKey.iconSource: "image://theme/icon-m-enter-next"
                EnterKey.onClicked: passwordField.focus = true
            }

            PasswordField {
                id: passwordField
                width: parent.width
                label: qsTr("Password")
                // Utan Qt.ImhHiddenText fungerar den inbyggda inklistringen
                // (tangentbordet/urklipp); texten döljs ändå via echoMode och
                // PasswordFieldens egna visa-knapp finns kvar.
                inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText | Qt.ImhSensitiveData
                EnterKey.iconSource: "image://theme/icon-m-enter-accept"
                EnterKey.onClicked: doLogin()
            }

            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                text: busy ? qsTr("Logging in…") : qsTr("Log in")
                enabled: !busy && serverField.text.length > 0 &&
                         usernameField.text.length > 0 && passwordField.text.length > 0
                onClicked: doLogin()
            }

            Label {
                visible: errorText.length > 0
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                wrapMode: Text.Wrap
                color: Theme.errorColor
                font.pixelSize: Theme.fontSizeSmall
                text: errorText
            }
        }

        VerticalScrollDecorator { }
    }

    function doLogin() {
        busy = true
        errorText = ""
        absClient.login(serverField.text, usernameField.text, passwordField.text)
    }

    Connections {
        target: absClient
        onLoginFailed: {
            loginPage.busy = false
            loginPage.errorText = message
        }
        onLoginSucceeded: {
            loginPage.busy = false
        }
    }
}

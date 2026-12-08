import QtQuick 2.6
import Sailfish.Silica 1.0

// Inloggningssida: server-URL, användarnamn och lösenord.
// Server-URL och inloggningsuppgifter cachelas; vid appstart loggas man
// in automatiskt om sparade uppgifter finns.
Page {
    id: loginPage
    allowedOrientations: Orientation.Portrait

    property bool busy: false
    property string errorText: ""
    property bool showPassword: false

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height
        contentWidth: parent.width

        PullDownMenu {
            MenuItem {
                text: "Glöm sparad inloggning"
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
                label: "Server"
                placeholderText: "https://audiobookshelf.example.com"
                text: absClient.serverUrl
                inputMethodHints: Qt.ImhUrlCharactersOnly
                EnterKey.iconSource: "image://theme/icon-m-enter-next"
                EnterKey.onClicked: usernameField.focus = true
            }

            TextField {
                id: usernameField
                width: parent.width
                label: "Användarnamn"
                placeholderText: "användarnamn"
                text: absClient.userName
                EnterKey.iconSource: "image://theme/icon-m-enter-next"
                EnterKey.onClicked: passwordField.focus = true
            }

            PasswordField {
                id: passwordField
                width: parent.width
                label: "Lösenord"
                // Tillåt att lösenordet visas: gör även långtryck-klistra
                // och felkontroll möjlig
                echoMode: showPassword ? TextInput.Normal : TextInput.Password
                EnterKey.iconSource: "image://theme/icon-m-enter-accept"
                EnterKey.onClicked: doLogin()
            }

            // Klistra in/visa: Sailfish erbjuder inte alltid klistra-menyn
            // i dolda lösenordsfält
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.paddingMedium
                Button {
                    text: "Klistra in"
                    onClicked: passwordField.paste()
                }
                Button {
                    text: showPassword ? "Dölj" : "Visa"
                    onClicked: loginPage.showPassword = !loginPage.showPassword
                }
            }

            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                text: busy ? "Loggar in…" : "Logga in"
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

    Component.onCompleted: {
        // Auto-logga in med sparade uppgifter när appen startas
        if (absClient.autoLogin())
            busy = true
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

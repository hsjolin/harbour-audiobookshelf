import QtQuick 2.6
import Sailfish.Silica 1.0
import "pages"

// Appens huvudfönster. Växlar mellan inloggningssidan och biblioteksvyn
// beroende på om en sparad session finns.
ApplicationWindow {
    id: window
    cover: null
    initialPage: absClient.loggedIn ? librariesPage : loginPage
    allowedOrientations: Orientation.Portrait

    Component {
        id: loginPage
        LoginPage { }
    }

    Component {
        id: librariesPage
        LibrariesPage { }
    }

    Connections {
        target: absClient
        onLoginSucceeded: {
            window.pageStack.clear()
            window.pageStack.replace(librariesPage)
        }
        onSessionRestored: {
            // Sessionen återupptogs med refresh-token vid appstart
            window.pageStack.clear()
            window.pageStack.replace(librariesPage)
        }
        onLoggedInChanged: {
            if (!absClient.loggedIn && window.pageStack.depth > 0) {
                window.pageStack.clear()
                window.pageStack.replace(loginPage)
            }
        }
    }
}

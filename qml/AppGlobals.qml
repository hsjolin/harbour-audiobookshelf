pragma Singleton
import QtQuick 2.6

// Global delat läge: minispelarens höjd, så att sidorna kan reservera
// plats i stället för att låta spelaren ligga över innehållet.
QtObject {
    property bool playerVisible: false
    property real playerBarHeight: 0
}

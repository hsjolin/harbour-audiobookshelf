pragma Singleton
import QtQuick 2.6
import QtQuick.Window 2.2
import Sailfish.Silica 1.0

// Global delat läge + appens globala marginaler.
//
// Marginalerna definieras här en gång så att alla sidor och listor i appen
// använder samma mått:
//   pageMargin    ~3 mm luft i sidled mellan innehåll och skärmkant
//   topInset      ~8 mm toppmarginal som reder ut kameraön
//   bottomInset   ~4 mm luft under sist raden i listor
//   listSpacing   radavstånd mellan objekt i listor
//   listThumbSize storlek på miniatyrbilder i listor
QtObject {
    property bool playerVisible: false
    property real playerBarHeight: 0

    // Skärmens pixeltäthet (px/mm); reservvärde om den inte rapporteras
    property real density: Screen.pixelDensity > 0 ? Screen.pixelDensity : 6

    property real pageMargin: density * 3
    property real topInset: density * 8
    property real bottomInset: density * 4
    property real listSpacing: Theme.paddingMedium
    property real listThumbSize: Theme.itemSizeMedium
}

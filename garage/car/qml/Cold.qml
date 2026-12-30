// "The engine is still cold": the words in a blue capsule, in the header beside the battery (Home.qml) and on the page "Sport". reader/cold.h decides: it says
// nothing in the electric drive modes. In the header only once the engine has run since the ignition came on.
import QtQuick 2.0
import UiKit 1.0

Rectangle {
    id: cold
    property var live: ({})
    property real size: ScreenInfo.dpiPx(18)
    readonly property bool on: !!live.cold && !!live.ran
    width: words.implicitWidth + 1.4 * size
    height: Math.round(1.7 * size)
    radius: height / 2
    color: "#048ee5"                              // the car's own blue: the sign of a cold engine in any theme
    Text1 { id: words; anchors.centerIn: parent; size: cold.size; text: "Cold engine" }
}

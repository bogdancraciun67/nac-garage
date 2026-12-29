// One tile of the start page: the car's own tile button with a small value below the name.
import QtQuick 2.0
import UiKit 1.0

Item {
    id: tile
    property string icon                          // a file in /opt/garage/icons, or an image of the car ("image://...")
    property alias text: button.text
    property string value
    signal tapped()

    TwoToneButton {
        id: button
        width: Math.min(implicitWidth, tile.width)       // five in a row are a little narrower than the car's own
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: Math.max(0, Math.round((parent.height - height - valueLabel.height) / 2)) }
        directSource: tile.icon.indexOf("image:") === 0 ? tile.icon : "file:///opt/garage/icons/" + tile.icon
        onClicked: tile.tapped()
    }
    Text1 {
        id: valueLabel
        anchors { top: button.bottom; horizontalCenter: parent.horizontalCenter }
        width: Math.min(implicitWidth, parent.width)
        elide: Text.ElideRight
        size: Style.ambiance.font_size_16
        color: Style.ambiance.color_1
        text: tile.value
    }
}

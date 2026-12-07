import QtQuick
import qs.services

// A Material Symbols Rounded icon by name ("wifi", "volume_up", …), in a
// square box of `size`. `fill` 0 is outlined, 1 is solid.
Text {
    id: root

    property real size: 20
    property real fill: 0
    property int weight: 500

    width: size
    height: size
    font.family: Theme.iconFont
    font.pixelSize: size
    font.variableAxes: ({
            "FILL": fill,
            "wght": weight,
            "opsz": 24
        })
    color: Theme.barIcon
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter

    Behavior on color {
        ColorAnimation {
            duration: 200
        }
    }
}

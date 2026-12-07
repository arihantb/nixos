import QtQuick
import QtQuick.Effects
import qs.services

// The rounded, translucent card every panel sits on, with a soft shadow.
Rectangle {
    id: card

    property bool shadow: true

    color: Theme.panel
    radius: Theme.radius
    border.width: 1
    border.color: Theme.alpha(Theme.line, 0.9)
    layer.enabled: shadow
    layer.effect: MultiEffect {
        shadowEnabled: true
        shadowColor: "#000000"
        shadowOpacity: 0.55
        shadowBlur: 0.8
        shadowVerticalOffset: 6
        blurMax: 32
    }
}

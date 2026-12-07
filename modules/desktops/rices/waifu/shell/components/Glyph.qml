import QtQuick
import qs.services

// A Nerd Font (Font Awesome) icon, centred in a square box. Many icons are
// drawn wider than the character cell the font gives them (the volume waves
// stick out to the right), so the icon is centred by its drawn outline, not
// by its cell.
Text {
    id: root

    property real size: 16

    width: size * 1.4
    height: size * 1.4
    font.family: Theme.font
    font.pixelSize: size
    color: Theme.fg
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    renderType: Text.NativeRendering

    TextMetrics {
        id: ink

        font: root.font
        text: root.text
    }

    FontMetrics {
        id: fm

        font: root.font
    }

    transform: Translate {
        // Cell centre minus ink centre, across and down (y measured from the baseline).
        x: Math.round(ink.advanceWidth / 2 - (ink.tightBoundingRect.x + ink.tightBoundingRect.width / 2))
        y: Math.round((fm.descent - fm.ascent) / 2 - (ink.tightBoundingRect.y + ink.tightBoundingRect.height / 2))
    }
}

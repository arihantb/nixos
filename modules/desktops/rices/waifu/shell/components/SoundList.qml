import QtQuick
import qs.services

// A ListView that ticks as rows go by: each row scrolled past, and each move
// of the keyboard selection, plays the step sound.
ListView {
    id: list

    property real rowHeight: 52
    property int lastRow: 0

    clip: true
    boundsBehavior: Flickable.StopAtBounds
    highlightMoveDuration: 160
    keyNavigationEnabled: true
    keyNavigationWraps: true
    currentIndex: -1

    onContentYChanged: {
        const row = Math.round((contentY - originY) / rowHeight);
        if (row !== lastRow) {
            lastRow = row;
            if (moving || flicking)
                Sfx.play("step");
        }
    }

    onCurrentIndexChanged: if (currentIndex >= 0 && activeFocus)
        Sfx.play("step")

    // Slow wheel scrolling down to a row at a time, so the ticks keep up.
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: e => {
            const d = e.angleDelta.y !== 0 ? e.angleDelta.y : e.pixelDelta.y * 4;
            const max = Math.max(list.originY, list.contentHeight - list.height + list.originY);
            const y = Math.max(list.originY, Math.min(max, list.contentY - d / 120 * list.rowHeight));
            if (Math.round(y) !== Math.round(list.contentY)) {
                list.contentY = y;
                Sfx.play("step");
            }
        }
    }
}

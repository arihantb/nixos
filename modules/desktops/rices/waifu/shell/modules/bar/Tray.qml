import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.services

// Tray icons: click to activate, middle click for the secondary action, right
// click for the app's menu, scroll passes through. Spotify's icon opens the
// player drop-down under it instead; its window stays a middle click away.
Row {
    id: root

    readonly property int count: SystemTray.items.values.length

    // A click on a music app's icon; the bar opens the player under `item`.
    signal mediaRequested(Item item)
    // The pointer reached a music app's icon (to move an open drop-down there).
    signal entered(Item item)

    function isMusic(item) {
        return /spotify/i.test((item.id || "") + " " + (item.title || "") + " " + (item.tooltipTitle || ""));
    }

    spacing: 12

    Repeater {
        model: SystemTray.items

        Item {
            id: entry

            required property SystemTrayItem modelData

            implicitWidth: 20
            implicitHeight: 20
            anchors.verticalCenter: parent.verticalCenter

            IconImage {
                anchors.fill: parent
                source: entry.modelData.icon
                scale: mouse.pressed ? 0.88 : 1
            }

            QsMenuAnchor {
                id: menu

                menu: entry.modelData.menu
                anchor.item: entry
                anchor.edges: Edges.Bottom
                anchor.gravity: Edges.Bottom
                anchor.rect.y: 11
                anchor.rect.width: entry.width
                anchor.rect.height: entry.height
            }

            MouseArea {
                id: mouse

                anchors.fill: parent
                anchors.margins: -6
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true
                onEntered: if (root.isMusic(entry.modelData))
                    root.entered(entry)
                onClicked: e => {
                    const item = entry.modelData;
                    if (e.button === Qt.LeftButton && root.isMusic(item)) {
                        Sfx.play("click");
                        root.mediaRequested(entry);
                        return;
                    }
                    if (e.button === Qt.MiddleButton && root.isMusic(item)) {
                        Quickshell.execDetached(["music-toggle"]);
                        return;
                    }
                    if (e.button === Qt.RightButton || (item.onlyMenu && e.button === Qt.LeftButton)) {
                        if (item.hasMenu)
                            menu.open();
                    } else if (e.button === Qt.MiddleButton)
                        item.secondaryActivate();
                    else
                        item.activate();
                }
                onWheel: w => {
                    const horizontal = w.angleDelta.x !== 0;
                    entry.modelData.scroll(horizontal ? w.angleDelta.x : w.angleDelta.y, horizontal);
                }
            }
        }
    }
}

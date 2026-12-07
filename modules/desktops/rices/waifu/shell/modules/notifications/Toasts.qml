import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications
import qs.services

// New notifications slide in under the bar on the right and leave on their
// own after a while (critical ones stay). Hovering one holds it.
PanelWindow {
    id: win

    screen: Panels.screen
    visible: Notifs.toasts.length > 0 || stack.count > 0
    color: "transparent"
    anchors.top: true
    anchors.right: true
    margins.top: 46
    margins.right: 8
    implicitWidth: 420
    implicitHeight: Math.max(1, stack.contentHeight + 24)
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "waifu-toasts"
    WlrLayershell.layer: WlrLayer.Overlay

    // Only the cards take input; the gaps between them click through.
    mask: Region {
        item: stack.contentItem
    }

    ListView {
        id: stack

        x: 12
        y: 6
        width: 396
        height: contentHeight
        spacing: 10
        interactive: false
        // Hide while the notification centre is open: it shows them all anyway.
        opacity: Panels.open === "center" ? 0 : 1

        Behavior on opacity {
            NumberAnimation {
                duration: 200
            }
        }

        model: ScriptModel {
            values: Notifs.toasts
        }

        add: Transition {
            NumberAnimation {
                property: "x"
                from: 420
                to: 0
                duration: 420
                easing.type: Easing.OutExpo
            }

            NumberAnimation {
                property: "opacity"
                from: 0
                to: 1
                duration: 260
            }
        }

        remove: Transition {
            NumberAnimation {
                property: "x"
                to: 440
                duration: 260
                easing.type: Easing.InCubic
            }

            NumberAnimation {
                property: "opacity"
                to: 0
                duration: 240
            }
        }

        displaced: Transition {
            NumberAnimation {
                property: "y"
                duration: 300
                easing.type: Easing.OutCubic
            }
        }

        delegate: NotifCard {
            id: card

            required property var modelData
            readonly property int timeout: modelData.expireTimeout > 0 ? modelData.expireTimeout : critical ? 0 : 6000

            notif: modelData
            toast: true
            width: 396
            onDismissed: {
                Notifs.dropToast(modelData);
                modelData.dismiss();
            }

            NumberAnimation on remaining {
                id: countdown

                running: card.timeout > 0
                paused: card.hovered
                from: 1
                to: 0
                duration: card.timeout
                onFinished: Notifs.dropToast(card.modelData)
            }

            // A click on the body opens the default action, or the centre.
            TapHandler {
                onTapped: {
                    const def = card.modelData.actions.find(a => a.identifier === "default");
                    if (def)
                        def.invoke();
                    else
                        Panels.show("center");
                    Notifs.dropToast(card.modelData);
                }
            }
        }
    }
}

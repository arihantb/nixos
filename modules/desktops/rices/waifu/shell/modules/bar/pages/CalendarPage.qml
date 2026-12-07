import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.components
import qs.services

// Calendar page of the bar's drop-down, under the clock: the time and date in
// large type, then a month you can page through (arrows, scroll, ← →). Today
// is pink; a click on the month name comes back to it.
Item {
    id: root

    property bool here: false

    // The month shown, as its first day.
    property date month: first(new Date())
    readonly property date today: clock.date

    function first(d) {
        return new Date(d.getFullYear(), d.getMonth(), 1);
    }

    function shift(n) {
        month = new Date(month.getFullYear(), month.getMonth() + n, 1);
        Sfx.play("step");
    }

    // 42 days from the Monday on or before the 1st.
    readonly property var days: {
        const start = new Date(month);
        start.setDate(1 - (month.getDay() + 6) % 7);
        const out = [];
        for (let i = 0; i < 42; i++)
            out.push(new Date(start.getFullYear(), start.getMonth(), start.getDate() + i));
        return out;
    }

    onHereChanged: if (here)
        month = first(new Date())

    implicitWidth: 330
    implicitHeight: col.implicitHeight + 14 + 18

    focus: here
    Keys.onLeftPressed: shift(-1)
    Keys.onRightPressed: shift(1)

    SystemClock {
        id: clock

        precision: SystemClock.Seconds
    }

    ColumnLayout {
        id: col

        x: 18
        y: 14
        width: parent.width - 36
        spacing: 12

        // Time and date
        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Label {
                text: Qt.formatDateTime(root.today, "HH:mm")
                size: Theme.textHero
                bold: true
                color: Theme.accent
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Label {
                    Layout.fillWidth: true
                    text: Qt.formatDateTime(root.today, "dddd")
                    size: Theme.textTitle
                    bold: true
                }

                Label {
                    Layout.fillWidth: true
                    text: Qt.formatDateTime(root.today, "d MMMM yyyy")
                    size: Theme.textSmall
                    color: Theme.sub
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Theme.surface2
        }

        // Month header
        RowLayout {
            Layout.fillWidth: true

            MouseArea {
                Layout.fillWidth: true
                Layout.preferredHeight: 28
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.month = root.first(new Date());
                    Sfx.play("click");
                }

                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Qt.formatDate(root.month, "MMMM yyyy")
                    size: Theme.textBody
                    bold: true
                    color: parent.containsMouse ? Theme.accent : Theme.fg
                }
            }

            Arrow {
                icon: "chevron_left"
                onClicked: root.shift(-1)
            }

            Arrow {
                icon: "chevron_right"
                onClicked: root.shift(1)
            }
        }

        // Days
        Grid {
            id: grid

            Layout.fillWidth: true
            columns: 7
            rowSpacing: 2

            readonly property real cell: width / 7

            Repeater {
                model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]

                Item {
                    required property string modelData
                    required property int index

                    width: grid.cell
                    height: 26

                    Label {
                        anchors.centerIn: parent
                        text: parent.modelData
                        size: Theme.textSmall
                        bold: true
                        color: parent.index >= 5 ? Theme.accentDeep : Theme.dim
                    }
                }
            }

            Repeater {
                model: root.days

                Item {
                    id: day

                    required property var modelData
                    readonly property bool inMonth: modelData.getMonth() === root.month.getMonth()
                    readonly property bool isToday: modelData.toDateString() === root.today.toDateString()

                    width: grid.cell
                    height: 34

                    Rectangle {
                        anchors.centerIn: parent
                        width: 32
                        height: 32
                        radius: 16
                        color: day.isToday ? Theme.accent : dayArea.containsMouse ? Theme.surface2 : "transparent"
                    }

                    Label {
                        anchors.centerIn: parent
                        text: day.modelData.getDate()
                        size: Theme.textSmall
                        bold: day.isToday
                        color: day.isToday ? Theme.accentInk : day.inMonth ? Theme.fg : Theme.dim
                        opacity: day.inMonth ? 1 : 0.5
                    }

                    MouseArea {
                        id: dayArea

                        anchors.fill: parent
                        hoverEnabled: true
                    }
                }
            }
        }

        WheelHandler {
            onWheel: e => root.shift(e.angleDelta.y > 0 ? -1 : 1)
        }
    }

    component Arrow: MouseArea {
        property string icon

        implicitWidth: 28
        implicitHeight: 28
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: Sfx.play("hover")

        Rectangle {
            anchors.fill: parent
            radius: 14
            color: parent.containsMouse ? Theme.surface2 : "transparent"
        }

        Icon {
            anchors.centerIn: parent
            size: 20
            text: parent.icon
            color: parent.containsMouse ? Theme.accent : Theme.sub
        }
    }
}

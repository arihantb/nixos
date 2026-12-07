import QtQuick
import QtQuick.Layouts
import qs.services

// One setting in the Settings window: title and note on the left, the control on the right.
RowLayout {
    property string title
    property string note
    default property alias control: holder.data

    Layout.fillWidth: true
    Layout.preferredHeight: 56
    spacing: 16

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2

        Label {
            Layout.fillWidth: true
            text: parent.parent.title
            size: Theme.textBody
        }

        Label {
            Layout.fillWidth: true
            visible: text !== ""
            text: parent.parent.note
            size: Theme.textSmall
            color: Theme.sub
        }
    }

    Item {
        id: holder

        Layout.preferredWidth: childrenRect.width
        Layout.preferredHeight: childrenRect.height
    }
}

import QtQuick
import QtQuick.Layouts
import qs.services

// A section heading in the Settings window, with an optional note under it.
ColumnLayout {
    property string title
    property string note

    Layout.fillWidth: true
    spacing: 4

    Label {
        text: parent.title.toUpperCase()
        size: Theme.textSmall
        bold: true
        color: Theme.accent
        font.letterSpacing: 1.3
    }

    Label {
        Layout.fillWidth: true
        visible: text !== ""
        text: parent.note
        size: Theme.textSmall
        color: Theme.sub
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }
}

import QtQuick
import QtQuick.Layouts
import qs.sdk

// A label with something to choose below it
ColumnLayout {
    id: root

    required property var plugin
    property string label: ""

    Layout.fillWidth: true
    spacing: plugin.s(6)

    PluginText {
        visible: root.label !== ""
        text: root.label
        font.pixelSize: root.plugin.s(12)
        color: root.plugin.theme.subtext0
    }
}

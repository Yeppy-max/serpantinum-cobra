import QtQuick
import QtQuick.Layouts
import qs.sdk

// A panel on top of the deck: a title, a button to close it, and what is in it. It scrolls when there is not enough room.
PluginCard {
    id: root

    required property var view
    property string title: ""
    property real most: view.height * 0.7
    property alias spacing: column.spacing
    // Stays in place above what scrolls
    property alias head: pinned.data
    default property alias content: column.data
    readonly property var plugin: view.host.plugin
    readonly property var host: view.host

    baseColor: plugin.theme.base
    height: Math.min(most, Math.ceil(header.height + column.implicitHeight + plugin.s(44)))

    MouseArea {
        anchors.fill: parent
        onWheel: event => event.accepted = true
    }

    ColumnLayout {
        id: header
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: root.plugin.s(16) }
        spacing: root.plugin.s(12)

        RowLayout {
            Layout.fillWidth: true

            PluginText {
                Layout.fillWidth: true
                text: root.title
                font.pixelSize: root.plugin.s(16)
                font.bold: true
                elide: Text.ElideRight
            }

            PluginIconButton {
                icon: "󰅖"
                size: root.plugin.s(28)
                accentColor: "transparent"
                onClicked: root.view.panel = ""
            }
        }

        ColumnLayout {
            id: pinned
            Layout.fillWidth: true
            visible: children.length > 0
            spacing: root.plugin.s(10)
        }
    }

    Flickable {
        id: flick
        anchors { left: parent.left; right: parent.right; top: header.bottom; bottom: parent.bottom; margins: root.plugin.s(16); topMargin: root.plugin.s(12) }
        contentHeight: column.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        ColumnLayout {
            id: column
            width: flick.width
            spacing: root.plugin.s(12)
        }
    }
}

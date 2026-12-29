import QtQuick
import qs.sdk
import "../lib/Colour.js" as Colour

// A theme as a small button: its background, its name and its colours
Rectangle {
    id: root

    required property var plugin
    property string name: ""
    property string note: ""
    property color back: "#202020"
    property color words: "#ffffff"
    property var colours: []
    property bool chosen: false
    property bool busy: false

    signal clicked()

    height: plugin.s(58)
    radius: plugin.theme.borderRadius
    color: back

    PluginText {
        id: label
        anchors { left: parent.left; right: mark.left; top: parent.top; leftMargin: root.plugin.s(12); topMargin: root.plugin.s(9); rightMargin: root.plugin.s(4) }
        text: root.name
        textFormat: Text.PlainText
        elide: Text.ElideRight
        font.pixelSize: root.plugin.s(12)
        font.bold: true
        color: root.words
    }

    PluginText {
        anchors { left: dots.right; right: parent.right; verticalCenter: dots.verticalCenter; leftMargin: root.plugin.s(8); rightMargin: root.plugin.s(10) }
        horizontalAlignment: Text.AlignRight
        text: root.note
        textFormat: Text.PlainText
        elide: Text.ElideRight
        font.pixelSize: root.plugin.s(10)
        color: root.words
        opacity: 0.75
    }

    Row {
        id: dots
        anchors { left: parent.left; bottom: parent.bottom; leftMargin: root.plugin.s(12); bottomMargin: root.plugin.s(10) }
        spacing: root.plugin.s(4)

        Repeater {
            model: root.colours
            Rectangle {
                required property var modelData
                width: root.plugin.s(13)
                height: width
                radius: width / 2
                color: modelData
            }
        }
    }

    // Chosen: the same mark in a colour that can be seen on any background
    Rectangle {
        id: mark
        anchors { right: parent.right; top: parent.top; margins: root.plugin.s(8) }
        width: visible ? root.plugin.s(20) : 0
        height: root.plugin.s(20)
        radius: width / 2
        visible: root.chosen || root.busy
        color: root.words

        PluginIcon {
            anchors.centerIn: parent
            text: root.busy ? "󰔟" : "󰄬"
            font.pixelSize: root.plugin.s(13)
            color: root.back
        }
    }

    scale: mouse.pressed ? 0.985 : mouse.containsMouse ? 1.012 : 1
    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}

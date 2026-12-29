import QtQuick

// A strip of colour with a handle, for the hue or for anything between two colours
Item {
    id: root

    required property var plugin
    property real value: 0
    property real to: 360
    property var stops: null
    property color knob: "white"

    signal moved(real value)

    implicitHeight: plugin.s(24)

    Rectangle {
        anchors { fill: parent; topMargin: root.plugin.s(4); bottomMargin: root.plugin.s(4) }
        radius: height / 2
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: root.stops ? root.stops[0] : "#ff0000" }
            GradientStop { position: 1 / 6; color: root.stops ? root.stops[1] : "#ffff00" }
            GradientStop { position: 2 / 6; color: root.stops ? root.stops[2] : "#00ff00" }
            GradientStop { position: 3 / 6; color: root.stops ? root.stops[3] : "#00ffff" }
            GradientStop { position: 4 / 6; color: root.stops ? root.stops[4] : "#0000ff" }
            GradientStop { position: 5 / 6; color: root.stops ? root.stops[5] : "#ff00ff" }
            GradientStop { position: 1; color: root.stops ? root.stops[6] : "#ff0000" }
        }
    }

    Rectangle {
        x: Math.max(0, Math.min(1, root.value / root.to)) * (root.width - width)
        width: root.height
        height: width
        radius: width / 2
        color: "white"

        Rectangle {
            anchors { fill: parent; margins: root.plugin.s(3) }
            radius: width / 2
            color: root.knob
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        function follow(x) {
            root.moved(Math.max(0, Math.min(1, (x - root.height / 2) / (root.width - root.height))) * root.to);
        }
        onPressed: event => follow(event.x)
        onPositionChanged: event => follow(event.x)
    }
}

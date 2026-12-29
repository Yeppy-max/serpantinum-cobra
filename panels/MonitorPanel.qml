import QtQuick
import QtQuick.Layouts
import Quickshell
import qs as Shell
import qs.sdk
import "../parts"

// The monitors as they stand, each with its wallpaper. A click takes one in or out.
Sheet {
    id: root

    readonly property var chosen: host.targets
    readonly property var all: Quickshell.screens
    readonly property real west: Math.min(...all.map(screen => screen.x))
    readonly property real north: Math.min(...all.map(screen => screen.y))
    readonly property real wide: Math.max(...all.map(screen => screen.x + screen.width)) - west
    readonly property real tall: Math.max(...all.map(screen => screen.y + screen.height)) - north

    title: plugin.t("monitors")
    width: plugin.s(440)

    function flip(name) {
        const names = chosen.includes(name) ? chosen.filter(other => other !== name) : chosen.concat([name]);
        // None would mean nothing happens when you press Apply, and all is stored as "all", also for monitors that come later
        if (names.length > 0) plugin.setSetting("targets", names.length === host.screens.length ? [] : names);
    }

    Item {
        id: plan
        Layout.fillWidth: true
        implicitHeight: Math.min(root.plugin.s(220), width * root.tall / root.wide)

        readonly property real ratio: Math.min(width / root.wide, height / root.tall)

        Repeater {
            model: root.all

            Rectangle {
                id: monitor
                required property var modelData
                readonly property bool on: root.chosen.includes(modelData.name)

                x: (plan.width - root.wide * plan.ratio) / 2 + (modelData.x - root.west) * plan.ratio + 2
                y: (modelData.y - root.north) * plan.ratio + 2
                width: modelData.width * plan.ratio - 4
                height: modelData.height * plan.ratio - 4
                radius: root.plugin.s(6)
                color: on ? root.plugin.theme.mauve : root.plugin.theme.surface0

                Image {
                    anchors { fill: parent; margins: root.plugin.s(4) }
                    readonly property string path: Shell.Wallpaper.screenWallpaperPaths[monitor.modelData.name] || ""
                    source: /\.(mp4|mkv|mov|webm)$/i.test(path) ? "" : Shell.Caching.fileUrl(path)
                    sourceSize.width: 480
                    asynchronous: true
                    fillMode: Image.PreserveAspectCrop
                    opacity: monitor.on ? 1 : 0.45
                }

                PluginButton {
                    anchors { left: parent.left; bottom: parent.bottom; margins: root.plugin.s(8) }
                    text: monitor.modelData.name
                    icon: monitor.on ? "󰄬" : ""
                    accentColor: monitor.on ? root.plugin.theme.mauve : root.plugin.theme.surface0
                    textColor: monitor.on ? root.plugin.theme.crust : root.plugin.theme.text
                    onClicked: root.flip(monitor.modelData.name)
                }

                MouseArea {
                    z: -1
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.flip(monitor.modelData.name)
                }
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true

        PluginText {
            Layout.fillWidth: true
            text: root.plugin.t("monitors_hint")
            wrapMode: Text.WordWrap
            font.pixelSize: root.plugin.s(11)
            color: root.plugin.theme.subtext0
        }

        PluginButton {
            text: root.plugin.t("all_monitors")
            onClicked: root.plugin.setSetting("targets", [])
        }
    }
}

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.sdk

// Two widget profiles are tied to the wallpaper that was just set, and nobody is in the deck. A small question at the
// bottom of that monitor. It goes away by itself, and then everything stays as it is.
PluginWindow {
    id: root

    readonly property var profiles: plugin.main.profiles
    readonly property var question: profiles.question

    screen: Quickshell.screens.find(screen => root.question && root.question.screens.includes(screen.name)) || Quickshell.screens[0]
    layer: "overlay"
    anchors.bottom: true
    margins.bottom: plugin.s(80)
    implicitWidth: card.width
    implicitHeight: card.height

    onQuestionChanged: question ? patience.restart() : close()

    PluginCard {
        id: card
        width: Math.min(root.plugin.s(640), ask.implicitWidth + root.plugin.s(32))
        height: ask.implicitHeight + root.plugin.s(28)
        baseColor: root.plugin.theme.base

        QuestionRow {
            id: ask
            anchors.centerIn: parent
            plugin: root.plugin
            profiles: root.profiles
        }
    }

    Timer {
        id: patience
        interval: 15000
        running: true
        onTriggered: root.profiles.answer("")
    }
}

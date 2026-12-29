import QtQuick
import QtQuick.Layouts
import qs.sdk

// Which of the fitting widget profiles? In the deck and in a window of its own.
ColumnLayout {
    id: root

    required property var plugin
    required property var profiles
    readonly property var question: profiles.question

    spacing: plugin.s(10)

    PluginText {
        Layout.alignment: Qt.AlignHCenter
        text: root.question ? root.plugin.t("which_profile").replace("{screen}", root.question.screens.join(", ")) : ""
        textFormat: Text.PlainText
        font.bold: true
    }

    Flow {
        Layout.alignment: Qt.AlignHCenter
        Layout.maximumWidth: root.plugin.s(600)
        Layout.preferredWidth: Math.min(root.plugin.s(600), childrenRect.width)
        spacing: root.plugin.s(8)

        Repeater {
            model: root.question ? root.question.profiles : []

            PluginButton {
                required property var modelData
                text: modelData.name
                accentColor: root.plugin.theme.mauve
                textColor: root.plugin.theme.crust
                onClicked: root.profiles.answer(modelData.id)
            }
        }

        PluginButton {
            text: root.plugin.t("keep_layout")
            onClicked: root.profiles.answer("")
        }
    }
}

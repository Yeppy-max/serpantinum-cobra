import QtQuick
import qs.sdk

// A row of buttons of which one is on, or several
Flow {
    id: root

    required property var plugin
    // [{ value, text, icon, hint, off }]
    property var options: []
    property var value
    property bool several: false
    property real tall: plugin.s(32)

    // How wide it is in one line. A Flow forgets that once it was squeezed or hidden.
    readonly property real natural: {
        let sum = -spacing;
        for (const child of children) if (child.implicitWidth > 0) sum += Math.ceil(child.implicitWidth) + spacing;
        return Math.max(0, sum + 1);
    }

    signal picked(var value)

    function on(option) {
        return several ? (value || []).includes(option) : value === option;
    }

    spacing: plugin.s(4)

    Repeater {
        model: root.options

        PluginButton {
            required property var modelData
            readonly property bool chosen: root.on(modelData.value)

            implicitHeight: root.tall
            text: modelData.text || ""
            icon: modelData.icon || ""
            subText: modelData.hint || ""
            enabled: modelData.off !== true
            opacity: enabled ? 1 : 0.45
            accentColor: chosen ? root.plugin.theme.mauve : root.plugin.theme.surface0
            textColor: chosen ? root.plugin.theme.crust : root.plugin.theme.text
            onClicked: if (enabled) root.picked(modelData.value)
        }
    }
}

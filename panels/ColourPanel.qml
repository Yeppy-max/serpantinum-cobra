import QtQuick
import QtQuick.Layouts
import qs.sdk
import "../parts"
import "../lib/Colour.js" as Colour

// Which hue the wallpapers should have, how close they have to be, and where in their palette it may be
Sheet {
    id: root

    readonly property var tint: host.tint || { hue: 210, width: 24, roles: Colour.ROLES }

    title: plugin.t("by_colour")
    width: plugin.s(380)

    function change(key, value) {
        host.tint = Object.assign({}, tint, { [key]: value });
    }

    HueBar {
        Layout.fillWidth: true
        plugin: root.plugin
        value: root.tint.hue
        knob: Colour.fromHsl(root.tint.hue, 0.75, 0.6)
        onMoved: value => root.change("hue", Math.round(value) % 360)
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: root.plugin.s(10)

        Repeater {
            model: [0, 28, 50, 120, 175, 210, 270, 325]
            Rectangle {
                id: dot
                required property int modelData
                Layout.fillWidth: true
                implicitHeight: root.plugin.s(26)
                radius: root.plugin.theme.borderRadius
                color: Colour.fromHsl(modelData, 0.72, 0.6)

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.change("hue", dot.modelData)
                }
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true

        PluginText {
            Layout.fillWidth: true
            text: root.plugin.t("exact_colour")
            font.pixelSize: root.plugin.s(12)
        }

        PluginInput {
            id: hex
            plugin: null
            implicitWidth: root.plugin.s(120)
            placeholderText: "#3b82f6"
            hasError: text !== "" && !Colour.valid(text.charAt(0) === "#" ? text : "#" + text)
            onTextEdited: {
                const value = text.charAt(0) === "#" ? text : "#" + text;
                if (Colour.valid(value) && Colour.toHsl(value).s > 0) root.change("hue", Math.round(Colour.toHsl(value).h) % 360);
            }
        }
    }

    Field {
        plugin: root.plugin
        label: root.plugin.t("closeness").replace("{n}", root.tint.width)

        PluginSlider {
            id: width_
            Layout.fillWidth: true
            from: 6
            to: 60
            stepSize: 2
            showValueBubble: false
            onMoved: value => root.change("width", value)
            Binding {
                target: width_
                property: "value"
                value: root.tint.width
                when: !width_.isDragging
            }
        }
    }

    Field {
        plugin: root.plugin
        label: root.plugin.t("where")

        Choice {
            Layout.fillWidth: true
            plugin: root.plugin
            several: true
            value: root.tint.roles
            options: Colour.ROLES.map(role => ({ value: role, text: root.plugin.t("role_" + role) }))
            onPicked: role => {
                const roles = Colour.ROLES.filter(other => other === role ? !root.tint.roles.includes(role) : root.tint.roles.includes(other));
                if (roles.length > 0) root.change("roles", roles);
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true

        PluginText {
            Layout.fillWidth: true
            text: root.host.tint ? root.plugin.t("found").replace("{n}", root.view.cards.length) : ""
            color: root.plugin.theme.subtext0
            font.pixelSize: root.plugin.s(12)
        }

        PluginButton {
            text: root.plugin.t("clear")
            enabled: root.host.tint !== null
            opacity: enabled ? 1 : 0.45
            onClicked: {
                root.host.tint = null;
                root.view.panel = "";
            }
        }
    }
}

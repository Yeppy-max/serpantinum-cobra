import QtQuick
import QtQuick.Layouts
import qs.sdk
import "../parts"
import "../lib/Layouts.js" as Layouts

// Layouts of the desktop widgets: save them, put them back, and tie them to the wallpaper of the chosen card
Sheet {
    id: root

    readonly property var profiles: host.profiles
    readonly property var item: view.current && !view.current.online ? view.current : null
    // Which monitor the ties are for: one, or "*" for all
    property string screen: host.targets.length === 1 ? host.targets[0] : "*"
    readonly property var screens: screen === "*" ? host.screens : [screen]
    property string renaming: ""
    property string leaving: ""

    title: plugin.t("widget_profiles")
    width: plugin.s(420)
    most: view.height

    component Note: PluginText {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        font.pixelSize: root.plugin.s(12)
        color: root.plugin.theme.subtext0
        textFormat: Text.PlainText
    }

    head: [
        Choice {
            Layout.fillWidth: true
            visible: root.host.screens.length > 1
            plugin: root.plugin
            value: root.screen
            options: [{ value: "*", text: root.plugin.t("all_monitors") }].concat(root.host.screens.map(name => ({ value: name, text: name })))
            onPicked: value => root.screen = value
        },
        RowLayout {
            Layout.fillWidth: true
            spacing: root.plugin.s(8)

            PluginInput {
                id: name
                plugin: null
                Layout.fillWidth: true
                placeholderText: root.plugin.t("profile_name")
                maximumLength: 40
                onAccepted: save.clicked()
            }

            PluginButton {
                id: save
                icon: "󰆓"
                text: root.plugin.t("save_layout")
                accentColor: root.plugin.theme.mauve
                textColor: root.plugin.theme.crust
                onClicked: {
                    const id = root.profiles.snapshot(name.text, root.screens, "");
                    if (id === "") return;
                    name.text = "";
                    if (root.item) root.profiles.tie(id, root.item.path, root.screen, true);
                }
            }
        }
    ]

    Note {
        text: root.item ? root.plugin.t("tie_hint").replace("{name}", root.item.title) : root.plugin.t("tie_hint_none")
    }

    Repeater {
        model: root.profiles.profiles

        PluginCard {
            id: row

            required property var modelData
            readonly property bool tied: root.item !== null && Layouts.tied(root.profiles.state, modelData.id, root.item.path).includes(root.screen)
            readonly property int ties: root.profiles.state.links.filter(link => link.profile === modelData.id).length
            readonly property var fits: root.screens.filter(name => Layouts.layoutFor(modelData, name) !== null)

            Layout.fillWidth: true
            implicitHeight: inside.implicitHeight + root.plugin.s(20)

            ColumnLayout {
                id: inside
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: root.plugin.s(10) }
                spacing: root.plugin.s(8)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.plugin.s(4)

                    PluginText {
                        Layout.fillWidth: true
                        visible: root.renaming !== row.modelData.id
                        text: row.modelData.name
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.bold: true
                    }

                    PluginInput {
                        id: rename
                        plugin: null
                        Layout.fillWidth: true
                        visible: root.renaming === row.modelData.id
                        text: row.modelData.name
                        baseColor: root.plugin.theme.surface1
                        onAccepted: {
                            root.profiles.rename(row.modelData.id, text);
                            root.renaming = "";
                        }
                    }

                    PluginIconButton {
                        icon: "󰏫"
                        size: root.plugin.s(28)
                        iconFontSize: root.plugin.s(14)
                        accentColor: "transparent"
                        onClicked: {
                            root.renaming = root.renaming === row.modelData.id ? "" : row.modelData.id;
                            if (root.renaming !== "") rename.forceInputFocus();
                        }
                    }

                    PluginIconButton {
                        icon: root.leaving === row.modelData.id ? "󰗨" : "󰩺"
                        size: root.plugin.s(28)
                        iconFontSize: root.plugin.s(14)
                        accentColor: root.leaving === row.modelData.id ? root.plugin.theme.red : "transparent"
                        textColor: root.leaving === row.modelData.id ? root.plugin.theme.crust : root.plugin.theme.text
                        onClicked: {
                            if (root.leaving === row.modelData.id) root.profiles.remove(row.modelData.id);
                            else root.leaving = row.modelData.id;
                        }
                    }
                }

                Note {
                    text: Object.keys(row.modelData.screens).map(name => name + "  ·  " + root.plugin.t("widgets").replace("{n}", row.modelData.screens[name].widgets.length)).join("\n")
                        + (row.ties > 0 ? "\n" + root.plugin.t("tied_to").replace("{n}", row.ties) : "")
                    font.pixelSize: root.plugin.s(11)
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: root.plugin.s(6)

                    PluginButton {
                        text: root.plugin.t("apply")
                        enabled: row.fits.length > 0
                        opacity: enabled ? 1 : 0.45
                        onClicked: row.fits.forEach(name => root.profiles.apply(row.modelData.id, name))
                    }

                    PluginButton {
                        visible: root.item !== null
                        icon: row.tied ? "󰌹" : "󰌺"
                        text: row.tied ? root.plugin.t("tied") : root.plugin.t("tie")
                        accentColor: row.tied ? root.plugin.theme.mauve : root.plugin.theme.surface1
                        textColor: row.tied ? root.plugin.theme.crust : root.plugin.theme.text
                        onClicked: root.profiles.tie(row.modelData.id, root.item.path, root.screen, !row.tied)
                    }

                    PluginButton {
                        icon: "󰑐"
                        text: root.plugin.t("update_layout")
                        onClicked: root.profiles.snapshot("", root.screens, row.modelData.id)
                    }
                }
            }
        }
    }

    Note {
        visible: root.profiles.profiles.length === 0
        text: root.plugin.t("no_profiles")
    }

    RowLayout {
        Layout.fillWidth: true

        PluginText {
            Layout.fillWidth: true
            text: root.plugin.t("auto_profiles")
            wrapMode: Text.WordWrap
            font.pixelSize: root.plugin.s(12)
        }

        PluginSwitch {
            plugin: root.plugin
            settingKey: "autoProfiles"
            defaultValue: true
        }
    }

    Field {
        plugin: root.plugin
        label: root.plugin.t("backups")
        visible: root.profiles.backups.length > 0

        Repeater {
            model: root.profiles.backups.slice(0, 6)

            RowLayout {
                id: backup
                required property var modelData
                required property int index
                Layout.fillWidth: true

                PluginText {
                    Layout.fillWidth: true
                    text: Qt.formatDateTime(new Date(backup.modelData.time), "d MMM, HH:mm") + " · " + backup.modelData.screen + "\n" + root.plugin.t("widgets").replace("{n}", backup.modelData.layout.widgets.length)
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.pixelSize: root.plugin.s(11)
                }

                PluginButton {
                    icon: "󰕌"
                    text: root.plugin.t("restore")
                    implicitHeight: root.plugin.s(28)
                    onClicked: root.profiles.restore(backup.index)
                }
            }
        }
    }
}

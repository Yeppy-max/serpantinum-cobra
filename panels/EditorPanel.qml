import QtQuick
import QtQuick.Layouts
import qs.sdk
import qs.reusables
import "../parts"
import "../lib/Colour.js" as Colour

// Makes a theme. Three colours are enough, the rest is worked out from them. Any single one can be set by hand.
Sheet {
    id: root

    // The theme that is being changed, or null for a new one
    readonly property var original: view.editing
    property var draft: Colour.complete({})
    property string key: "base"
    property string problem: ""
    property bool sure: false
    readonly property var weak: Colour.unreadable(draft)
    readonly property var three: ["base", "text", "mauve"]

    title: original ? plugin.t("edit_theme") : plugin.t("new_theme")
    width: Math.min(plugin.s(960), view.width - plugin.s(40))
    most: view.height * 0.9

    Component.onCompleted: {
        draft = Colour.complete(original ? original.colors : host.looks.current());
        name.text = original ? original.name : "";
        choose("base");
    }

    function choose(which) {
        key = which;
        const c = Qt.color(draft[which]);
        picker.hsv = { h: Math.max(0, c.hsvHue), s: c.hsvSaturation, v: c.hsvValue };
    }

    function set(which, value) {
        const next = Object.assign({}, draft);
        next[which] = value;
        draft = next;
    }

    // From the three that matter to all the others
    function fill(seed) {
        draft = Colour.complete(seed);
        choose(key);
    }

    function fromCard() {
        const dress = Colour.dress(view.current, host.looks.shown);
        fill({ base: Colour.mix(dress.surface, host.looks.shown === "light" ? "#ffffff" : "#000000", 0.2), text: dress.text, mauve: dress.primary });
    }

    function save() {
        problem = host.looks.saveTheme(name.text, draft, original ? original.name : "");
        if (problem === "") view.panel = "looks";
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: root.plugin.s(20)

        ColumnLayout {
            Layout.preferredWidth: root.plugin.s(290)
            Layout.maximumWidth: root.plugin.s(290)
            Layout.alignment: Qt.AlignTop
            spacing: root.plugin.s(10)

            PluginText {
                text: root.plugin.t("c_" + root.key)
                font.bold: true
            }

            ColorPicker {
                id: picker
                Layout.fillWidth: true
                areaHeight: root.plugin.s(170)
                onHsvEdited: next => {
                    picker.hsv = next;
                    root.set(root.key, String(Qt.hsva(next.h, next.s, next.v, 1)).slice(0, 7));
                }
            }

            PluginButton {
                Layout.fillWidth: true
                icon: "󰁨"
                text: root.plugin.t("fill_rest")
                onClicked: root.fill({ base: root.draft.base, text: root.draft.text, mauve: root.draft.mauve })
            }

            PluginButton {
                Layout.fillWidth: true
                visible: root.view.current !== null
                icon: "󰋩"
                text: root.plugin.t("from_card")
                onClicked: root.fromCard()
            }

            PluginText {
                Layout.fillWidth: true
                text: root.plugin.t("three_hint")
                wrapMode: Text.WordWrap
                font.pixelSize: root.plugin.s(11)
                color: root.plugin.theme.subtext0
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignTop
            spacing: root.plugin.s(12)

            Repeater {
                model: Colour.GROUPS

                Field {
                    id: group
                    required property var modelData
                    plugin: root.plugin
                    label: root.plugin.t("group_" + modelData.id)

                    Flow {
                        Layout.fillWidth: true
                        spacing: root.plugin.s(6)

                        Repeater {
                            model: group.modelData.keys

                            Rectangle {
                                id: swatch
                                required property string modelData
                                readonly property bool on: root.key === modelData

                                width: label.implicitWidth + root.plugin.s(18)
                                height: root.plugin.s(34)
                                radius: root.plugin.theme.borderRadius
                                color: root.draft[modelData]

                                PluginText {
                                    id: label
                                    anchors.centerIn: parent
                                    text: (swatch.on ? "● " : "") + root.plugin.t("c_" + swatch.modelData)
                                    font.pixelSize: root.plugin.s(11)
                                    font.bold: root.three.includes(swatch.modelData) || swatch.on
                                    color: Colour.light(root.draft[swatch.modelData]) < 0.25 ? "#ffffff" : "#000000"
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.choose(swatch.modelData)
                                }
                            }
                        }
                    }
                }
            }

            // How it looks: a bar, a card, a terminal
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: root.plugin.s(160)
                radius: root.plugin.theme.borderRadius
                color: root.draft.crust

                Rectangle {
                    id: bar
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: root.plugin.s(10) }
                    height: root.plugin.s(28)
                    radius: root.plugin.s(7)
                    color: root.draft.base

                    Row {
                        anchors { left: parent.left; verticalCenter: parent.verticalCenter; leftMargin: root.plugin.s(8) }
                        spacing: root.plugin.s(6)
                        Repeater {
                            model: 4
                            Rectangle {
                                required property int index
                                width: root.plugin.s(index === 0 ? 26 : 12)
                                height: root.plugin.s(12)
                                radius: height / 2
                                color: index === 0 ? root.draft.mauve : root.draft.surface1
                            }
                        }
                    }

                    PluginText {
                        anchors.centerIn: parent
                        text: "12:45"
                        font.pixelSize: root.plugin.s(12)
                        font.bold: true
                        color: root.draft.blue
                    }
                }

                Rectangle {
                    id: sample
                    anchors { left: parent.left; top: bar.bottom; bottom: parent.bottom; margins: root.plugin.s(10) }
                    width: parent.width * 0.4
                    radius: root.plugin.s(7)
                    color: root.draft.base

                    Column {
                        anchors { fill: parent; margins: root.plugin.s(12) }
                        spacing: root.plugin.s(6)

                        PluginText {
                            text: root.plugin.t("sample_title")
                            font.pixelSize: root.plugin.s(13)
                            font.bold: true
                            color: root.draft.text
                        }
                        PluginText {
                            width: parent.width
                            text: root.plugin.t("sample_text")
                            wrapMode: Text.WordWrap
                            font.pixelSize: root.plugin.s(11)
                            color: root.draft.subtext0
                        }
                        Rectangle {
                            width: root.plugin.s(80)
                            height: root.plugin.s(24)
                            radius: root.plugin.s(6)
                            color: root.draft.mauve
                            PluginText {
                                anchors.centerIn: parent
                                text: root.plugin.t("apply")
                                font.pixelSize: root.plugin.s(11)
                                color: root.draft.crust
                            }
                        }
                    }
                }

                Rectangle {
                    anchors { left: sample.right; right: parent.right; top: bar.bottom; bottom: parent.bottom; margins: root.plugin.s(10) }
                    radius: root.plugin.s(7)
                    color: root.draft.base

                    Column {
                        id: shell
                        anchors { fill: parent; margins: root.plugin.s(12) }
                        spacing: root.plugin.s(7)
                        readonly property var ansi: Colour.terminal(root.draft)

                        PluginText {
                            text: "<font color='" + shell.ansi[2] + "'>~/Pictures</font> <font color='" + shell.ansi[5] + "'>❯</font> ls"
                            textFormat: Text.StyledText
                            font.family: "monospace"
                            font.pixelSize: root.plugin.s(12)
                            color: root.draft.text
                        }
                        PluginText {
                            text: "<font color='" + shell.ansi[4] + "'>Wallpapers</font>  <font color='" + shell.ansi[6] + "'>notes.md</font>  <font color='" + shell.ansi[1] + "'>old.zip</font>"
                            textFormat: Text.StyledText
                            font.family: "monospace"
                            font.pixelSize: root.plugin.s(12)
                            color: root.draft.text
                        }
                        Grid {
                            columns: 8
                            spacing: root.plugin.s(4)
                            Repeater {
                                model: shell.ansi
                                Rectangle {
                                    required property var modelData
                                    width: root.plugin.s(20)
                                    height: root.plugin.s(16)
                                    radius: root.plugin.s(3)
                                    color: modelData
                                }
                            }
                        }
                    }
                }
            }

            PluginText {
                Layout.fillWidth: true
                visible: root.weak.length > 0
                wrapMode: Text.WordWrap
                font.pixelSize: root.plugin.s(12)
                color: root.plugin.theme.red
                text: root.plugin.t("hard_to_read").replace("{pairs}", root.weak.map(pair => pair.map(key => root.plugin.t("c_" + key)).join(" / ")).join(", "))
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: root.plugin.s(8)

                PluginInput {
                    id: name
                    plugin: null
                    Layout.fillWidth: true
                    placeholderText: root.plugin.t("theme_name")
                    maximumLength: 40
                    hasError: root.problem !== ""
                    onTextEdited: root.problem = ""
                    onAccepted: root.save()
                }

                PluginButton {
                    visible: root.original !== null
                    icon: "󰩺"
                    text: root.sure ? root.plugin.t("sure") : root.plugin.t("delete")
                    accentColor: root.sure ? root.plugin.theme.red : root.plugin.theme.surface1
                    textColor: root.sure ? root.plugin.theme.crust : root.plugin.theme.text
                    onClicked: {
                        if (!root.sure) {
                            root.sure = true;
                            return;
                        }
                        root.host.looks.removeTheme(root.original.name);
                        root.view.panel = "looks";
                    }
                }

                PluginButton {
                    icon: "󰆓"
                    text: root.plugin.t("save_theme")
                    accentColor: root.plugin.theme.mauve
                    textColor: root.plugin.theme.crust
                    onClicked: root.save()
                }
            }

            PluginText {
                Layout.fillWidth: true
                visible: text !== ""
                wrapMode: Text.WordWrap
                font.pixelSize: root.plugin.s(12)
                color: root.problem !== "" ? root.plugin.theme.red : root.plugin.theme.subtext0
                text: root.problem !== "" ? root.plugin.t("err_" + root.problem) : root.plugin.t("theme_note")
            }
        }
    }
}

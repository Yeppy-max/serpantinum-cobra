import QtQuick
import QtQuick.Layouts
import qs as Shell
import qs.sdk
import "../parts"
import "../lib/Colour.js" as Colour

// Where the colours of the shell come from: the wallpaper, a theme, someone else's theme or one of your own
Sheet {
    id: root

    readonly property var looks: host.looks
    readonly property var item: view.current
    property string source: looks.fromWallpaper ? "wallpaper" : looks.own.some(theme => theme.name === looks.theme) ? "own" : "builtin"
    property string query: ""
    readonly property var tried: item && item.thumbFile !== "" ? looks.tried[item.thumbFile] : undefined

    title: plugin.t("colours")
    width: plugin.s(400)
    most: view.height

    onSourceChanged: {
        query = "";
        if (source === "community" && looks.shared.length === 0) looks.askShared("", false);
        glance();
    }
    onItemChanged: glance()
    Component.onCompleted: glance()

    // Matugen runs nine times for one picture, so not while the deck is still moving
    function glance() {
        if (source === "wallpaper") wait.restart();
    }

    Timer {
        id: wait
        interval: 350
        onTriggered: root.looks.tryOn(root.item)
    }

    head: [
        Choice {
            Layout.fillWidth: true
            plugin: root.plugin
            value: root.source
            options: [
                { value: "wallpaper", text: root.plugin.t("from_wallpaper") },
                { value: "builtin", text: root.plugin.t("built_in") },
                { value: "community", text: root.plugin.t("community") },
                { value: "own", text: root.plugin.t("own_themes") }
            ]
            onPicked: value => root.source = value
        },
        PluginInput {
            plugin: null
            Layout.fillWidth: true
            visible: root.source === "builtin" || root.source === "community"
            leadingIcon: "󰍉"
            placeholderText: root.plugin.t("search_themes")
            text: root.query
            onTextEdited: {
                root.query = text;
                if (root.source === "community") ask.restart();
            }
            Timer {
                id: ask
                interval: 450
                onTriggered: root.looks.askShared(root.query, false)
            }
        }
    ]

    component Note: PluginText {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        font.pixelSize: root.plugin.s(12)
        color: root.plugin.theme.subtext0
    }

    component Tiles: GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: root.plugin.s(8)
        rowSpacing: root.plugin.s(8)
    }

    // From the wallpaper
    Note {
        visible: root.source === "wallpaper"
        text: root.item && root.item.thumbFile !== "" ? root.plugin.t("scheme_hint").replace("{name}", root.item.title) : root.plugin.t("scheme_hint_none")
        textFormat: Text.PlainText
    }

    Tiles {
        visible: root.source === "wallpaper"

        Repeater {
            model: root.looks.schemes

            Swatches {
                required property string modelData
                readonly property var made: root.tried ? (root.tried[modelData] || {})[root.looks.shown] : null

                Layout.fillWidth: true
                plugin: root.plugin
                name: root.plugin.t("scheme_" + modelData.replace("-", "_"))
                back: made ? made.surface : root.plugin.theme.surface0
                words: made ? made.text : root.plugin.theme.text
                colours: made ? [made.primary, made.secondary, made.tertiary, made.container] : []
                chosen: root.looks.fromWallpaper && root.looks.scheme === modelData
                onClicked: root.looks.useWallpaper(modelData)
            }
        }
    }

    // Built in, and yours
    Tiles {
        // An empty grid keeps the height it had before
        visible: (root.source === "builtin" || root.source === "own") && themes.count > 0

        Repeater {
            id: themes
            model: {
                const all = root.source === "builtin" ? root.looks.builtIn : root.source === "own" ? root.looks.own : [];
                const query = root.query.trim().toLowerCase();
                return query === "" || root.source === "own" ? all : all.filter(theme => theme.name.toLowerCase().includes(query));
            }

            Swatches {
                id: tile
                required property var modelData

                Layout.fillWidth: true
                plugin: root.plugin
                name: modelData.name
                back: modelData.colors.base
                words: modelData.colors.text
                colours: ["mauve", "blue", "green", "peach", "red"].map(key => modelData.colors[key]).filter(Colour.valid)
                chosen: root.looks.theme === modelData.name
                onClicked: root.looks.useTheme(modelData)

                PluginIconButton {
                    anchors { right: parent.right; bottom: parent.bottom; margins: root.plugin.s(5) }
                    visible: root.source === "own"
                    icon: "󰏫"
                    size: root.plugin.s(26)
                    iconFontSize: root.plugin.s(14)
                    accentColor: "transparent"
                    textColor: tile.words
                    onClicked: root.view.edit(tile.modelData)
                }
            }
        }
    }

    Note {
        visible: root.source === "own" && root.looks.own.length === 0
        text: root.plugin.t("no_own_themes")
    }

    PluginButton {
        visible: root.source === "own" || root.source === "builtin" && root.looks.theme !== ""
        Layout.fillWidth: true
        icon: "󰐕"
        text: root.source === "own" ? root.plugin.t("new_theme") : root.plugin.t("change_copy").replace("{name}", root.looks.theme)
        accentColor: root.plugin.theme.mauve
        textColor: root.plugin.theme.crust
        onClicked: root.view.edit(null)
    }

    // From other people
    Tiles {
        visible: root.source === "community" && shared.count > 0

        Repeater {
            id: shared
            model: root.source === "community" ? root.looks.shared : []

            Swatches {
                required property var modelData

                Layout.fillWidth: true
                plugin: root.plugin
                name: modelData.name
                note: modelData.author
                back: modelData.accent[0] || root.plugin.theme.surface0
                words: Colour.light(modelData.accent[0] || "#000000") < 0.3 ? "#f2f2f5" : "#1c1c22"
                colours: modelData.accent.slice(1)
                chosen: root.looks.theme === modelData.name
                busy: root.looks.wanted === modelData.id
                onClicked: root.looks.useShared(modelData)
            }
        }
    }

    Note {
        visible: root.source === "community" && (root.looks.sharedBusy || root.looks.sharedTrouble !== "" || root.looks.shared.length === 0)
        text: root.looks.sharedBusy ? root.plugin.t("loading") : root.looks.sharedTrouble !== "" ? root.plugin.t("err_" + root.looks.sharedTrouble) : root.plugin.t("nothing_found")
    }

    PluginButton {
        Layout.fillWidth: true
        visible: root.source === "community" && root.looks.next !== "" && !root.looks.sharedBusy
        text: root.plugin.t("more")
        onClicked: root.looks.askShared(root.query, true)
    }
}

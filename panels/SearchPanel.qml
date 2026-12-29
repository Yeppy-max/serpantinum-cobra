import QtQuick
import QtQuick.Layouts
import qs.sdk
import "../parts"

// What Wallhaven should look for
Sheet {
    id: root

    readonly property var online: host.online
    readonly property var wishes: online.wishes

    title: plugin.t("wallhaven_filters")
    width: plugin.s(480)

    component Pick: Choice {
        Layout.fillWidth: true
        plugin: root.plugin
    }

    function flags(names) {
        return names.filter(name => wishes[name]);
    }

    // At least one has to stay on
    function flip(name, names) {
        if (!wishes[name] || flags(names).length > 1) online.wish(name, !wishes[name]);
    }

    Field {
        plugin: root.plugin
        label: root.plugin.t("sorting")

        Pick {
            value: root.wishes.sorting
            options: root.online.sortings.map(name => ({ value: name, text: root.plugin.t("sort_" + name) }))
            onPicked: name => root.online.wish("sorting", name)
        }

        Pick {
            visible: root.wishes.sorting === "toplist"
            value: root.wishes.range
            options: root.online.ranges.map(name => ({ value: name, text: root.plugin.t("range_" + name) }))
            onPicked: name => root.online.wish("range", name)
        }

        Pick {
            visible: root.wishes.sorting !== "random"
            value: root.wishes.order
            options: [{ value: "desc", text: root.plugin.t("descending"), icon: "󰒼" }, { value: "asc", text: root.plugin.t("ascending"), icon: "󰒽" }]
            onPicked: name => root.online.wish("order", name)
        }
    }

    Field {
        plugin: root.plugin
        label: root.plugin.t("categories")

        Pick {
            readonly property var names: ["general", "anime", "people"]
            several: true
            value: root.flags(names)
            options: names.map(name => ({ value: name, text: root.plugin.t(name) }))
            onPicked: name => root.flip(name, names)
        }
    }

    Field {
        plugin: root.plugin
        label: root.plugin.t("purity")

        Pick {
            readonly property var names: ["sfw", "sketchy", "nsfw"]
            several: true
            value: root.flags(names).filter(name => name !== "nsfw" || root.online.key !== "")
            options: names.map(name => ({ value: name, text: root.plugin.t(name), off: name === "nsfw" && root.online.key === "" }))
            onPicked: name => root.flip(name, names)
        }

        PluginText {
            Layout.fillWidth: true
            visible: root.online.key === ""
            text: root.plugin.t("nsfw_key")
            wrapMode: Text.WordWrap
            font.pixelSize: root.plugin.s(11)
            color: root.plugin.theme.subtext0
        }
    }

    Field {
        plugin: root.plugin
        label: root.plugin.t("resolution")

        RowLayout {
            Layout.fillWidth: true
            spacing: root.plugin.s(8)

            Choice {
                Layout.fillWidth: true
                plugin: root.plugin
                value: root.wishes.size
                options: ["any", "least", "exact"].map(name => ({ value: name, text: root.plugin.t("size_" + name) }))
                onPicked: name => root.online.wish("size", name)
            }

            PluginDropdown {
                id: resolution
                visible: root.wishes.size !== "any"
                implicitWidth: root.plugin.s(150)
                options: root.online.resolutions.map(name => name.replace("x", " × "))
                boundsItem: root
                onValueChanged: at => root.online.wish("resolution", root.online.resolutions[at])
                Binding {
                    target: resolution
                    property: "currentIndex"
                    value: Math.max(0, root.online.resolutions.indexOf(root.wishes.resolution))
                }
            }
        }
    }

    Field {
        plugin: root.plugin
        label: root.plugin.t("shape")

        Pick {
            several: true
            value: root.wishes.ratios.length > 0 ? root.wishes.ratios : ["any"]
            options: [{ value: "any", text: root.plugin.t("size_any") }].concat(root.online.shapes.map(name => ({ value: name, text: name.replace("x", ":") })))
            onPicked: name => {
                const now = root.wishes.ratios;
                root.online.wish("ratios", name === "any" ? [] : now.includes(name) ? now.filter(other => other !== name) : now.concat([name]));
            }
        }
    }
}

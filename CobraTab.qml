import QtQuick
import QtQuick.Layouts
import qs.sdk
import qs.reusables

// The page in Settings. What belongs to the deck itself, such as sorting and filters, is in the deck.
SettingsTab {
    id: root

    readonly property var host: plugin ? plugin.main : null
    readonly property var folders: host ? host.library.moreFolders : []
    readonly property bool ownEngine: plugin ? plugin.setting("engine", "shell") === "own" : false

    function text(key) {
        return plugin ? plugin.t(key) : "";
    }

    spacing: plugin ? plugin.s(14) : 14

    component Line: PluginInput {
        implicitWidth: root.plugin.s(300)
        defaultValue: ""
    }

    PluginButton {
        text: root.text("open")
        icon: root.plugin.manifest.icon
        accentColor: root.plugin.theme.mauve
        textColor: root.plugin.theme.crust
        onClicked: root.plugin.windows.open("deck")
    }

    PluginText {
        text: root.text("s_wallpapers")
        font.bold: true
    }

    SettingsBlob {
        Layout.fillWidth: true

        SettingsRow {
            title: root.text("s_main_folder")
            description: root.host ? root.host.library.mainFolder + "\n" + root.text("s_main_folder_desc") : ""
            icon: "󰉏"
        }

        SettingsRow {
            title: root.text("s_folders")
            description: root.text("s_folders_desc")
            icon: "󰉗"

            PluginInput {
                id: folder
                plugin: null
                implicitWidth: root.plugin.s(300)
                placeholderText: "~/Pictures/More"
                onAccepted: {
                    const path = root.host.library.tidy(text);
                    if (!path.startsWith("/") || root.folders.includes(path)) {
                        triggerShake();
                        return;
                    }
                    root.plugin.setSetting("folders", root.folders.concat([path]));
                    text = "";
                }
            }
        }

        Repeater {
            model: root.folders

            SettingsRow {
                id: extra
                required property string modelData
                searchable: false
                title: modelData

                PluginButton {
                    text: root.text("remove")
                    onClicked: root.plugin.setSetting("folders", root.folders.filter(other => other !== extra.modelData))
                }
            }
        }

        SettingsRow {
            title: root.text("s_deep")
            icon: "󰙅"

            PluginSwitch {
                settingKey: "deep"
                defaultValue: true
            }
        }
    }

    PluginText {
        text: root.text("s_deck")
        font.bold: true
    }

    SettingsBlob {
        Layout.fillWidth: true

        SettingsRow {
            title: root.text("s_bobbing")
            description: root.text("s_bobbing_desc")
            icon: "󰪞"

            PluginSwitch {
                settingKey: "bobbing"
                defaultValue: true
            }
        }

        SettingsRow {
            title: root.text("s_stay")
            icon: "󰐃"

            PluginSwitch {
                settingKey: "stay"
                defaultValue: false
            }
        }

        SettingsRow {
            title: root.text("s_remember")
            description: root.text("s_remember_desc")
            icon: "󰋚"

            PluginSwitch {
                settingKey: "remember"
                defaultValue: false
            }
        }

        SettingsRow {
            title: root.text("s_profiles")
            description: root.text("s_profiles_desc")
            icon: "󰕮"

            PluginSwitch {
                settingKey: "autoProfiles"
                defaultValue: true
            }
        }
    }

    PluginText {
        text: "Wallhaven"
        font.bold: true
    }

    SettingsBlob {
        Layout.fillWidth: true

        SettingsRow {
            title: root.text("s_key")
            description: root.text("s_key_desc")
            icon: "󰌆"

            Line {
                settingKey: "key"
                masked: true
                revealTyping: false
            }
        }

        SettingsRow {
            title: root.text("s_downloads")
            description: root.text("s_downloads_desc")
            icon: "󰇚"

            Line {
                settingKey: "downloads"
                placeholderText: root.host ? root.host.library.mainFolder : ""
            }
        }

        SettingsRow {
            title: root.text("s_sharp")
            description: root.text("s_sharp_desc")
            icon: "󰈟"

            PluginSwitch {
                settingKey: "sharp"
                defaultValue: true
            }
        }

        SettingsRow {
            title: root.text("s_cache")
            description: root.text("s_cache_desc")
            icon: "󰆼"

            PluginNumber {
                settingKey: "cacheLimit"
                from: 50
                to: 2000
                stepSize: 50
                suffix: " MB"
                defaultValue: 300
            }
        }
    }

    PluginText {
        text: root.text("s_engine")
        font.bold: true
    }

    SettingsBlob {
        Layout.fillWidth: true

        SettingsRow {
            title: root.text("s_engine_who")
            description: root.text("s_engine_desc")
            icon: "󰸉"

            PluginDropdown {
                settingKey: "engine"
                options: [root.text("engine_shell"), root.text("engine_own")]
                values: ["shell", "own"]
                defaultValue: "shell"
            }
        }

        SettingsRow {
            visible: root.ownEngine
            title: root.text("s_command")
            description: root.text("s_command_desc")
            icon: "󰆍"
            stackBelowWidth: 2000

            Line {
                implicitWidth: root.plugin.s(560)
                settingKey: "command"
                placeholderText: 'awww img --outputs "{output}" --transition-type grow "{path}"'
            }
        }

        SettingsRow {
            title: root.text("s_hook")
            description: root.text("s_hook_desc")
            icon: "󱐋"
            stackBelowWidth: 2000

            Line {
                implicitWidth: root.plugin.s(560)
                settingKey: "hook"
                placeholderText: 'matugen image "{path}"'
            }
        }
    }
}

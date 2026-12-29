import QtQuick
import qs.sdk

// The button in the bar. A click opens the deck, a right click its settings, a middle click takes a wallpaper by chance.
BarFace {
    id: root

    tooltip: plugin ? plugin.t("bar_hint") : ""

    onClicked: toggleWindow("deck")
    onRightClicked: if (!isPreview) plugin.settingsTabs.open("cobra")
    onMiddleClicked: {
        if (isPreview || !plugin.main || plugin.main.library.items.length === 0) return;
        const items = plugin.main.library.items;
        plugin.main.apply(items[Math.floor(Math.random() * items.length)], () => {});
    }

    PluginIcon {
        text: root.plugin ? root.plugin.manifest.icon : ""
        font.pixelSize: root.s(root.isCompact ? 14 : 16)
    }
}

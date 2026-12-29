import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs as Shell
import qs.sdk
import "parts"
import "panels"
import "lib/Cards.js" as Cards

// The window over the whole screen: the wallpaper itself at the back, the deck in front of it, the hues along the top edge.
PluginWindow {
    id: root

    readonly property var host: plugin.main
    readonly property var library: host.library
    readonly property var online: host.online
    // One pixel of a screen with 1080 lines. Cards and ribbon are measured in it, buttons keep the size of the shell.
    readonly property real u: Math.max(0.55, Math.min(2.2, Math.min(width / 1920, height / 1080)))
    readonly property bool tight: width < plugin.s(1400)

    readonly property var cards: {
        if (host.tab === "online") return online.items;
        const all = host.tab === "stars" ? library.items.filter(library.hasStar) : library.items;
        return Cards.tinted(Cards.sort(Cards.search(all, host.query), host.sorting), host.tint);
    }
    readonly property var current: fan.index >= 0 && fan.index < cards.length ? cards[fan.index] : null

    // What this monitor shows. The deck begins there.
    property string wallpaper: ""
    property string panel: ""
    property var editing: null
    property bool peek: false
    property bool leaving: false
    property bool applying: false
    property real reveal: 0
    property string fit: host.setting("fit", "cover")
    // A frame of each video, once it was made
    property var stills: ({})

    readonly property var tabs: ["local", "stars", "online"]
    readonly property var fits: ["cover", "contain", "stretch"]
    readonly property bool drawer: panel === "looks" || panel === "profiles"

    layer: "overlay"
    exclusiveZone: -1
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    Component.onCompleted: {
        const focused = Shell.Compositor.focusedScreen();
        if (focused) screen = focused;
        // An open panel of the shell, such as its settings, would lie on top of the cards
        Shell.ShellRouter.closeAll();
        wallpaper = Shell.Wallpaper.getWallpaperPath(screen ? screen.name : "");
        if (!/\.(mp4|mkv|mov|webm)$/i.test(wallpaper)) backdrop.show(Shell.Caching.fileUrl(wallpaper));
        settle();
        if (host.tab === "online" && !online.asked) online.search("");
        // Files that came since the last time
        if (!library.busy) library.rescan();
        Qt.callLater(() => reveal = 1);
        keys.forceActiveFocus();
    }

    Behavior on reveal {
        NumberAnimation {
            duration: root.leaving ? 170 : 420
            easing.type: root.leaving ? Easing.InCubic : Easing.OutBack
            easing.overshoot: 0.9
        }
    }

    // Moving

    onCardsChanged: settle()

    // The list is another one: stay with the same wallpaper if it is still there
    function settle() {
        // The window is going, and what it shows went first
        if (!cards) return;
        const chosen = host.chosen[host.tab] || wallpaper;
        const at = Math.max(0, cards.findIndex(item => item.id === chosen));
        if (at !== Math.round(fan.target)) fan.place(at);
        view.restart();
    }

    onCurrentChanged: view.restart()
    // A field in the panel that goes would take the keyboard with it
    onPanelChanged: keys.forceActiveFocus()
    onPeekChanged: keys.forceActiveFocus()

    function sharpOf(item) {
        const file = online.looks[item.full];
        return file ? Shell.Caching.fileUrl(file) : "";
    }

    // The small picture comes up right away and the whole one when the deck rests
    Timer {
        id: view
        interval: 30
        onTriggered: {
            const item = root.current;
            if (!item) return;
            const file = root.whole(item);
            if (file === "" || !fan.settled) backdrop.show(item.thumb);
            if (fan.settled) root.load(item, file);
            else rest.restart();
        }
    }

    Timer {
        id: rest
        interval: 90
        onTriggered: {
            if (!root.current) return;
            if (fan.settled) root.load(root.current, root.whole(root.current));
            else restart();
        }
    }

    // The address of the whole picture, if it is on this computer
    function whole(item) {
        return item.online ? sharpOf(item) : item.video ? stills[item.path] || "" : item.full;
    }

    function load(item, file) {
        if (file !== "") {
            backdrop.show(file);
        } else if (item.online) {
            online.look(item);
        } else if (item.video && stills[item.path] === undefined) {
            remember(item.path, "");
            host.ask(["still", "--cache", plugin.cacheDir, "--", item.path], answer => {
                if (answer.file) remember(item.path, Shell.Caching.fileUrl(answer.file));
            });
        }
    }

    function remember(path, url) {
        const all = Object.assign({}, stills);
        all[path] = url;
        stills = all;
        if (url !== "") view.restart();
    }

    Connections {
        target: root.online
        function onLooksChanged() {
            view.restart();
        }
    }

    // Doing

    function show(name) {
        panel = panel === name ? "" : name;
    }

    function edit(theme) {
        editing = theme;
        panel = "editor";
    }

    function openTab(name) {
        host.tab = name;
        if (panel === "colour" || panel === "search") panel = "";
        if (name === "online" && !online.asked) online.search("");
        search.text = name === "online" ? online.query : host.query;
        keys.forceActiveFocus();
    }

    function apply() {
        if (!current || applying) return;
        applying = true;
        host.apply(current, ok => {
            applying = false;
            if (ok && !host.setting("stay", false)) leave();
        });
    }

    function star() {
        const item = current;
        if (!item || applying) return;
        if (!item.online || library.hasStar(item)) {
            library.toggleStar(item.online ? { path: item.full } : item);
            return;
        }
        // A favourite has to be a file of yours, so it is downloaded
        applying = true;
        online.take(item, path => {
            applying = false;
            if (path === "") return;
            if (!library.stars[Cards.bare(path)]) library.toggleStar({ path: path });
            say(plugin.t("kept").replace("{name}", path.split("/").pop()));
        });
    }

    function shuffle() {
        if (cards.length < 2) return;
        const other = Math.floor(Math.random() * (cards.length - 1));
        fan.go(other >= fan.index ? other + 1 : other);
    }

    function turnFit() {
        fit = fits[(fits.indexOf(fit) + 1) % fits.length];
        plugin.setSetting("fit", fit);
    }

    function turnSorting() {
        host.sorting = Cards.SORTS[(Cards.SORTS.indexOf(host.sorting) + 1) % Cards.SORTS.length];
        plugin.setSetting("sorting", host.sorting);
    }

    function leave() {
        if (leaving) return;
        leaving = true;
        reveal = 0;
        host.rememberDeck();
        farewell.start();
    }

    Timer {
        id: farewell
        interval: 175
        onTriggered: {
            if (root.host.profiles.question) root.plugin.windows.open("choose");
            root.close();
        }
    }

    function say(text) {
        note.text = text;
        noteTime.restart();
    }

    Connections {
        target: root.host
        function onTroubled() {
            root.say(root.host.trouble);
        }
    }

    // Seeing

    Backdrop {
        id: backdrop
        anchors.fill: parent
        opacity: Math.min(1, root.reveal * 1.4)
        back: root.plugin.theme.crust
        fit: root.fit === "contain" ? Image.PreserveAspectFit : root.fit === "stretch" ? Image.Stretch : Image.PreserveAspectCrop
    }

    Rectangle {
        anchors.fill: parent
        color: root.plugin.theme.crust
        opacity: (root.peek ? 0 : 0.42) * Math.min(1, root.reveal)
        Behavior on opacity { NumberAnimation { duration: 200 } }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: {
            if (root.peek) root.peek = false;
            else if (root.panel !== "") root.panel = "";
            else root.leave();
        }
        // Nothing above takes the wheel, so it arrives here from everywhere
        onWheel: event => fan.wheel(event)
    }

    Item {
        id: keys
        anchors.fill: parent
        focus: true

        // Enter in a field gives the keyboard back to the deck, and then the same Enter arrives here.
        // Only the keys after it are meant for the cards.
        property bool awake: false
        onActiveFocusChanged: {
            awake = false;
            if (activeFocus) Qt.callLater(() => awake = activeFocus);
        }

        Keys.onPressed: event => {
            const typing = search.hasFocus;
            const key = event.key;
            event.accepted = true;
            if (root.peek) root.peek = false;
            else if (key === Qt.Key_Escape) {
                if (typing) keys.forceActiveFocus();
                else if (root.panel === "editor") root.panel = "looks";
                else if (root.panel !== "") root.panel = "";
                else root.leave();
            }
            else if (root.panel === "editor") event.accepted = false;
            else if (key === Qt.Key_Tab) root.openTab(root.tabs[(root.tabs.indexOf(root.host.tab) + 1) % 3]);
            else if (key === Qt.Key_Backtab) root.openTab(root.tabs[(root.tabs.indexOf(root.host.tab) + 2) % 3]);
            else if (key === Qt.Key_Up || key === Qt.Key_PageUp) fan.step(-5);
            else if (key === Qt.Key_Down || key === Qt.Key_PageDown) fan.step(5);
            else if (typing || !keys.awake || event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) event.accepted = false;
            else if (key === Qt.Key_Left || key === Qt.Key_H) fan.step(-1);
            else if (key === Qt.Key_Right || key === Qt.Key_L) fan.step(1);
            else if (key === Qt.Key_K || key === Qt.Key_U) fan.step(-5);
            else if (key === Qt.Key_J || key === Qt.Key_D) fan.step(5);
            else if (key === Qt.Key_Home) fan.go(0);
            else if (key === Qt.Key_End) fan.go(root.cards.length - 1);
            else if (key === Qt.Key_Return || key === Qt.Key_Enter) root.apply();
            else if (key === Qt.Key_Space) root.peek = true;
            else if (key === Qt.Key_Slash) search.forceInputFocus();
            else if (key === Qt.Key_F) root.star();
            else if (key === Qt.Key_R) root.shuffle();
            else if (key === Qt.Key_V) root.turnFit();
            else if (key === Qt.Key_S) root.host.tab === "online" ? root.show("search") : root.turnSorting();
            else if (key === Qt.Key_M) root.show("monitors");
            else if (key === Qt.Key_C) root.show("colour");
            else if (key === Qt.Key_T) root.show("looks");
            else if (key === Qt.Key_W) root.show("profiles");
            else if (key === Qt.Key_P) {
                if (root.host.tab === "online") root.plugin.setSetting("sharp", !root.online.sharp);
                else root.peek = true;
            }
            else event.accepted = false;
        }

        Item {
            id: stage
            anchors.fill: parent
            opacity: root.peek ? 0 : Math.max(0, Math.min(1, root.reveal))
            // Not visible: false. The buttons would have to be laid out again each time.
            enabled: !root.peek
            Behavior on opacity {
                enabled: !root.leaving && root.reveal > 0.99
                NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
            }

            Fan {
                id: fan
                view: root
                cards: root.cards || []
                anchors { left: parent.left; right: parent.right; top: header.bottom; bottom: footer.top; topMargin: 34 * root.u; bottomMargin: 34 * root.u }
                middle: root.drawer ? (width - root.plugin.s(420)) / 2 : width / 2
                reveal: root.reveal
                floating: root.host.setting("bobbing", true) && !root.peek
                onActivated: root.apply()
                onNudged: keys.forceActiveFocus()
                onTargetChanged: {
                    // Place() only follows the list. What the person does is what counts.
                    if (!springy) return;
                    // Not index: that follows target, but only after this
                    const at = clamped(Math.round(target));
                    if (root.cards[at]) root.host.chosen[root.host.tab] = root.cards[at].id;
                    if (root.host.tab === "online" && at > root.cards.length - 9) root.online.more();
                }
            }

            // Nothing to show
            PluginCard {
                anchors.centerIn: fan
                visible: root.cards.length === 0
                baseColor: root.plugin.theme.base
                width: Math.min(root.plugin.s(460), empty.implicitWidth + root.plugin.s(48))
                height: empty.implicitHeight + root.plugin.s(36)

                ColumnLayout {
                    id: empty
                    anchors.centerIn: parent
                    width: parent.width - root.plugin.s(48)
                    spacing: root.plugin.s(12)

                    PluginText {
                        Layout.fillWidth: true
                        Layout.preferredWidth: root.plugin.s(400)
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: {
                            const t = root.plugin.t;
                            if (root.host.tab === "online") return root.online.busy ? t("loading") : root.online.trouble !== "" ? t("err_" + root.online.trouble) : t("nothing_found");
                            if (root.library.items.length === 0) return root.library.busy ? t("reading") : t("no_wallpapers").replace("{folder}", root.library.mainFolder);
                            if (root.host.query !== "" || root.host.tint) return t("nothing_fits");
                            return t("no_favourites");
                        }
                    }

                    PluginButton {
                        Layout.alignment: Qt.AlignHCenter
                        readonly property bool again: root.host.tab === "online" && root.online.trouble !== ""
                        readonly property bool filtered: root.host.tab !== "online" && root.library.items.length > 0 && (root.host.query !== "" || root.host.tint !== null)
                        visible: again || filtered
                        text: again ? root.plugin.t("again") : root.plugin.t("clear")
                        onClicked: {
                            if (again) {
                                root.online.more();
                            } else {
                                root.host.tint = null;
                                root.host.query = "";
                                search.text = "";
                            }
                        }
                    }
                }
            }

            Ribbon {
                id: ribbon
                view: root
                width: parent.width
                y: -height * (1 - Math.min(1, root.reveal))
                cards: root.cards
                index: fan.index
                onPicked: at => {
                    fan.go(at);
                    keys.forceActiveFocus();
                }
            }

            PluginCard {
                id: header
                anchors.horizontalCenter: parent.horizontalCenter
                y: ribbon.height + 10 * root.u
                width: bar.implicitWidth + root.plugin.s(20)
                height: root.plugin.s(52)
                baseColor: root.plugin.theme.base

                MouseArea { anchors.fill: parent }

                RowLayout {
                    id: bar
                    anchors.centerIn: parent
                    spacing: root.plugin.s(8)

                    Choice {
                        Layout.preferredWidth: natural
                        plugin: root.plugin
                        value: root.host.tab
                        options: [
                            { value: "local", icon: "󰉏", text: root.tight ? "" : root.plugin.t("local") },
                            { value: "stars", icon: "󰓎", text: root.tight ? "" : root.plugin.t("favourites") },
                            { value: "online", icon: "󰖟", text: root.tight ? "" : "Wallhaven" }
                        ]
                        onPicked: value => root.openTab(value)
                    }

                    PluginInput {
                        id: search
                        plugin: null
                        implicitWidth: root.plugin.s(root.tight ? 170 : 250)
                        baseColor: root.plugin.theme.surface0
                        leadingIcon: "󰍉"
                        placeholderText: root.plugin.t(root.host.tab === "online" ? "search_online" : "search_local")
                        text: root.host.tab === "online" ? root.online.query : root.host.query
                        onTextEdited: if (root.host.tab !== "online") root.host.query = text
                        onAccepted: {
                            if (root.host.tab === "online") root.online.search(text);
                            keys.forceActiveFocus();
                        }
                    }

                    Tool {
                        visible: root.host.tab === "online"
                        icon: "󰈲"
                        text: root.tight ? "" : root.plugin.t("filters")
                        on: root.panel === "search"
                        onClicked: root.show("search")
                    }

                    Tool {
                        id: tintButton
                        visible: root.host.tab !== "online"
                        icon: "󰏘"
                        text: root.tight ? "" : root.plugin.t("colour")
                        on: root.panel === "colour" || root.host.tint !== null
                        onClicked: root.show("colour")
                    }

                    Tool {
                        visible: root.host.tab !== "online"
                        icon: "󰒺"
                        text: root.plugin.t("by_" + root.host.sorting)
                        onClicked: root.turnSorting()
                    }

                    Rectangle {
                        implicitWidth: root.plugin.s(2)
                        implicitHeight: root.plugin.s(22)
                        radius: 1
                        color: root.plugin.theme.surface1
                    }

                    Choice {
                        Layout.preferredWidth: natural
                        plugin: root.plugin
                        value: root.host.looks.automatic && root.host.looks.fromWallpaper ? "auto" : root.host.looks.shown
                        options: [
                            { value: "dark", icon: "󰖔", off: !root.host.looks.fromWallpaper },
                            { value: "light", icon: "󰖨", off: !root.host.looks.fromWallpaper },
                            { value: "auto", icon: "󰔎", text: root.plugin.t("auto"), off: !root.host.looks.fromWallpaper }
                        ]
                        onPicked: mode => root.host.looks.setMode(mode)
                    }

                    Tool {
                        icon: "󰸌"
                        text: root.tight ? "" : root.plugin.t("colours")
                        on: root.panel === "looks" || root.panel === "editor"
                        onClicked: root.show("looks")
                    }

                    Tool {
                        icon: "󰕮"
                        text: root.tight ? "" : root.plugin.t("widgets_short")
                        on: root.panel === "profiles"
                        onClicked: root.show("profiles")
                    }
                }
            }

            PluginCard {
                id: footer
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 28 * root.u
                width: actions.implicitWidth + root.plugin.s(20)
                height: root.plugin.s(56)
                baseColor: root.plugin.theme.base

                MouseArea { anchors.fill: parent }

                RowLayout {
                    id: actions
                    anchors.centerIn: parent
                    spacing: root.plugin.s(8)

                    Tool {
                        icon: "󰍹"
                        text: root.host.targets.length === root.host.screens.length ? root.plugin.t("all_monitors") : root.host.targets.join(", ")
                        on: root.panel === "monitors"
                        onClicked: root.show("monitors")
                    }

                    Tool {
                        icon: root.library.hasStar(root.current) ? "󰓎" : "󰓒"
                        text: root.tight ? "" : root.plugin.t("favourite")
                        onClicked: root.star()
                    }

                    Tool {
                        icon: "󰒝"
                        text: root.tight ? "" : root.plugin.t("shuffle")
                        onClicked: root.shuffle()
                    }

                    PluginButton {
                        implicitWidth: root.plugin.s(190)
                        implicitHeight: root.plugin.s(38)
                        icon: root.applying ? "󰔟" : "󰄬"
                        text: root.applying && root.current && root.current.online ? root.plugin.t("downloading") : root.plugin.t("apply")
                        enabled: root.current !== null && !root.applying
                        accentColor: root.plugin.theme.mauve
                        textColor: root.plugin.theme.crust
                        onClicked: root.apply()
                        onRightClicked: root.show("monitors")
                    }

                    Tool {
                        icon: "󰹑"
                        text: root.plugin.t("fit_" + root.fit)
                        onClicked: root.turnFit()
                    }

                    Tool {
                        icon: "󰈈"
                        text: root.tight ? "" : root.plugin.t("peek")
                        onClicked: root.peek = true
                    }

                    Tool {
                        visible: root.host.tab === "online"
                        icon: "󰈟"
                        text: root.tight ? "" : root.plugin.t("sharp")
                        on: root.online.sharp
                        onClicked: root.plugin.setSetting("sharp", !root.online.sharp)
                    }

                    Tool {
                        visible: root.host.tab === "online" && root.current !== null
                        icon: "󰏌"
                        onClicked: root.plugin.openUrl(root.current.page)
                    }
                }
            }

            // One line above the buttons: a problem, a question or how far the reading is
            PluginCard {
                id: line
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: footer.top
                anchors.bottomMargin: root.plugin.s(10)
                readonly property bool asking: root.host.profiles.question !== null
                readonly property bool reading: root.library.busy && root.library.waiting > 0
                visible: asking || noteTime.running || reading
                width: (asking ? question.implicitWidth : words.width) + root.plugin.s(28)
                height: (asking ? question.implicitHeight : words.implicitHeight) + root.plugin.s(18)
                baseColor: root.plugin.theme.base

                PluginText {
                    id: words
                    anchors.centerIn: parent
                    visible: !line.asking
                    width: Math.min(implicitWidth, root.width * 0.6)
                    wrapMode: Text.WordWrap
                    textFormat: Text.PlainText
                    font.pixelSize: root.plugin.s(12)
                    text: noteTime.running ? note.text : root.plugin.t("progress").replace("{n}", root.library.finished).replace("{all}", root.library.waiting)
                }

                QuestionRow {
                    id: question
                    anchors.centerIn: parent
                    visible: line.asking
                    plugin: root.plugin
                    profiles: root.host.profiles
                }

                QtObject {
                    id: note
                    property string text: ""
                }

                Timer {
                    id: noteTime
                    interval: 6000
                }
            }

            // Panels
            Loader {
                id: panels
                readonly property real edge: root.plugin.s(20)

                active: root.panel !== ""
                sourceComponent: ({ colour: colourPanel, search: searchPanel, monitors: monitorPanel, looks: looksPanel, profiles: profilesPanel, editor: editorPanel })[root.panel] || null
                x: {
                    if (!item) return 0;
                    if (root.drawer) return parent.width - item.width - edge;
                    const near = root.panel === "colour" || root.panel === "search" ? header.x + root.plugin.s(150) : root.panel === "monitors" ? footer.x : (parent.width - item.width) / 2;
                    return Math.max(edge, Math.min(parent.width - item.width - edge, near));
                }
                y: {
                    if (!item) return 0;
                    if (root.panel === "monitors") return footer.y - item.height - root.plugin.s(10);
                    if (root.panel === "editor") return Math.max(edge, (parent.height - item.height) / 2);
                    return header.y + header.height + root.plugin.s(10);
                }
                onLoaded: appear.restart()

                NumberAnimation {
                    id: appear
                    target: panels
                    property: "opacity"
                    from: 0
                    to: 1
                    duration: 140
                }
            }
        }
    }

    // A quiet button of the two bars
    component Tool: PluginButton {
        property bool on: false
        horizontalPadding: root.plugin.s(text === "" ? 9 : 12)
        accentColor: on ? root.plugin.theme.mauve : root.plugin.theme.surface0
        textColor: on ? root.plugin.theme.crust : root.plugin.theme.text
    }

    Component { id: colourPanel; ColourPanel { view: root } }
    Component { id: searchPanel; SearchPanel { view: root } }
    Component { id: monitorPanel; MonitorPanel { view: root } }
    Component { id: looksPanel; LooksPanel { view: root; most: footer.y - header.y - header.height - root.plugin.s(20) } }
    Component { id: profilesPanel; ProfilesPanel { view: root; most: footer.y - header.y - header.height - root.plugin.s(20) } }
    Component { id: editorPanel; EditorPanel { view: root } }
}

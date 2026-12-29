import QtQuick
import qs.sdk
import "../lib/Colour.js" as Colour

// One wallpaper as a card. The frame has the colours the shell would get from the picture.
Item {
    id: root

    required property var view
    property var item: null
    property int number: 0
    property int count: 0
    property bool starred: false
    property bool current: false
    // The whole picture of a card from Wallhaven, once it is here
    property string sharp: ""
    // 0 in the middle, up to 1 for the cards at the edge
    property real shade: 0

    // Measured against its own height, so that an upright screen gets the same card, only smaller
    readonly property real u: height / 770
    readonly property var dress: item ? Colour.dress(item, view.host.looks.shown) : Colour.dress({ grey: true }, "dark")
    readonly property bool dark: Colour.light(dress.surface) < 0.3
    readonly property color plate: dress.surface
    readonly property color words: dress.text
    readonly property color frame: Colour.mix(dress.container, dress.surface, 0.25)

    function amount(n) {
        return n >= 10000 ? Math.round(n / 1000) + "k" : String(n);
    }

    function size(bytes) {
        return bytes >= 1048576 ? (bytes / 1048576).toFixed(1) + " MB" : Math.max(1, Math.round(bytes / 1024)) + " kB";
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: -5 * root.u
        anchors.topMargin: 0
        anchors.bottomMargin: -14 * root.u
        radius: 26 * root.u
        color: "black"
        opacity: 0.22
        antialiasing: true
    }

    Rectangle {
        id: body
        anchors.fill: parent
        radius: 22 * root.u
        color: Colour.mix(root.dress.surface, root.dark ? "#000000" : "#ffffff", 0.45)
        antialiasing: true

        Rectangle {
            id: inner
            anchors.fill: parent
            anchors.margins: 9 * root.u
            radius: 14 * root.u
            color: root.frame
            antialiasing: true
        }

        // Name and colours
        Rectangle {
            id: head
            anchors { left: inner.left; right: inner.right; top: inner.top; margins: 8 * root.u }
            height: 42 * root.u
            radius: 9 * root.u
            color: root.plate
            antialiasing: true

            PluginText {
                anchors { left: parent.left; right: pips.left; verticalCenter: parent.verticalCenter; leftMargin: 13 * root.u; rightMargin: 8 * root.u }
                text: root.item ? root.item.online ? root.item.folder.charAt(0).toUpperCase() + root.item.folder.slice(1) + " " + root.item.title : root.item.title : ""
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.pixelSize: 17 * root.u
                font.bold: true
                color: root.words
            }

            Row {
                id: pips
                anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: 11 * root.u }
                spacing: -4 * root.u

                Repeater {
                    model: ["primary", "secondary", "tertiary", "container"]
                    Rectangle {
                        required property string modelData
                        width: 17 * root.u
                        height: width
                        radius: width / 2
                        color: root.dress[modelData]
                        antialiasing: true
                    }
                }
            }
        }

        // The picture
        Rectangle {
            id: window
            anchors { left: inner.left; right: inner.right; top: head.bottom; bottom: kind.top; leftMargin: 8 * root.u; rightMargin: 8 * root.u; topMargin: 6 * root.u; bottomMargin: 6 * root.u }
            color: root.plate
            antialiasing: true

            PluginIcon {
                anchors.centerIn: parent
                visible: art.status !== Image.Ready
                text: art.status === Image.Error ? "󰋮" : root.item && root.item.video ? "󰕧" : "󰋩"
                font.pixelSize: 46 * root.u
                color: root.words
                opacity: 0.35
            }

            Image {
                id: art
                anchors.fill: parent
                asynchronous: true
                fillMode: Image.PreserveAspectCrop
                // Without a thumbnail, as long as they are being made, the file itself has to do
                source: !root.item ? "" : root.item.thumb !== "" ? root.item.thumb : root.item.video ? "" : root.item.full
                sourceSize.height: root.item && root.item.thumb === "" ? 540 : 0
                smooth: true
                mipmap: true
                antialiasing: true
            }

            Image {
                anchors.fill: parent
                asynchronous: true
                fillMode: Image.PreserveAspectCrop
                source: root.sharp
                sourceSize.height: Math.ceil(root.height * 1.5)
                smooth: true
                mipmap: true
                antialiasing: true
                opacity: status === Image.Ready ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 160 } }
            }

            PluginIcon {
                anchors { right: parent.right; top: parent.top; margins: 10 * root.u }
                visible: root.item !== null && root.item.video && art.status === Image.Ready
                text: "󰐊"
                font.pixelSize: 26 * root.u
                color: "white"
                style: Text.Outline
                styleColor: Qt.rgba(0, 0, 0, 0.5)
            }
        }

        // What it is
        Rectangle {
            id: kind
            anchors { left: inner.left; right: inner.right; bottom: foot.top; leftMargin: 8 * root.u; rightMargin: 8 * root.u; bottomMargin: 6 * root.u }
            height: 34 * root.u
            radius: 8 * root.u
            color: root.plate
            antialiasing: true

            PluginText {
                anchors { left: parent.left; right: star.left; verticalCenter: parent.verticalCenter; leftMargin: 13 * root.u; rightMargin: 6 * root.u }
                text: {
                    if (!root.item) return "";
                    const words = [];
                    if (root.item.w > 0) words.push(root.item.w + " × " + root.item.h);
                    if (root.item.online && root.item.purity !== "sfw") words.push(root.view.host.plugin.t(root.item.purity));
                    if (!root.item.online) words.push(root.item.folder);
                    return words.join("  ·  ");
                }
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.pixelSize: 13 * root.u
                color: root.words
            }

            PluginIcon {
                id: star
                anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: 11 * root.u }
                text: "󰓎"
                width: root.starred ? 20 * root.u : 0
                font.pixelSize: 18 * root.u
                color: root.dress.primary
                scale: root.starred ? 1 : 0
                Behavior on scale { SpringAnimation { spring: 4; damping: 0.25 } }
            }
        }

        Item {
            id: foot
            anchors { left: inner.left; right: inner.right; bottom: inner.bottom; leftMargin: 14 * root.u; rightMargin: 14 * root.u; bottomMargin: 5 * root.u }
            height: 22 * root.u

            readonly property color ink: Colour.readable(String(root.frame), root.dress.text, root.dress.surface)

            PluginText {
                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                text: String(root.number).padStart(String(root.count).length, "0") + "/" + root.count
                font.pixelSize: 12 * root.u
                font.bold: true
                color: foot.ink
            }

            PluginText {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                text: !root.item ? "" : root.item.online ? "♥ " + root.amount(root.item.likes) + "   " + root.size(root.item.bytes) : root.size(root.item.bytes)
                font.pixelSize: 12 * root.u
                color: foot.ink
            }
        }

        // The further away, the less light
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: "black"
            opacity: root.shade
            antialiasing: true
        }
    }
}

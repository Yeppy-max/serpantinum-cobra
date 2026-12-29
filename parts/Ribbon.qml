import QtQuick
import qs.sdk
import "../lib/Cards.js" as Cards
import "../lib/Colour.js" as Colour

// The hues of the deck from one edge of the screen to the other. The longer a band, the more cards have that hue.
// The last one is for pictures without colour.
Item {
    id: root

    required property var view
    property var cards: []
    property int index: -1

    readonly property int count: Math.max(24, Math.min(60, Math.round(width / (32 * view.u))))
    readonly property var bands: Cards.bands(cards, count)
    readonly property int most: bands.reduce((most, band) => Math.max(most, band.cards.length), 1)
    readonly property int current: bands.findIndex(band => band.cards.includes(index))
    property int hovered: -1

    signal picked(int at)

    implicitHeight: 56 * view.u

    Rectangle {
        width: parent.width
        height: 9 * root.view.u
        color: root.view.host.plugin.theme.crust
    }

    Row {
        anchors.fill: parent

        Repeater {
            model: root.bands

            Item {
                id: band

                required property var modelData
                required property int index
                readonly property int size: modelData.cards.length
                readonly property bool on: index === root.current

                width: root.width / (root.count + 1)
                height: root.height

                Rectangle {
                    width: Math.ceil(parent.width)
                    height: root.view.u * (band.size === 0 ? 9 : 14 + 30 * Math.sqrt(band.size / root.most) + (band.on ? 8 : 0) + (root.hovered === band.index ? 4 : 0))
                    color: band.modelData.hue < 0 ? "#9a9a9a" : Colour.fromHsl(band.modelData.hue, 0.72, 0.6)
                    opacity: band.size === 0 ? 0.45 : 1
                    bottomLeftRadius: band.size === 0 ? 0 : 5 * root.view.u
                    bottomRightRadius: bottomLeftRadius
                    Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                    Rectangle {
                        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 6 * root.view.u }
                        visible: band.on
                        width: 8 * root.view.u
                        height: width
                        radius: width / 2
                        color: "#101014"
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: root.hovered = band.index
                    onExited: if (root.hovered === band.index) root.hovered = -1
                    onClicked: {
                        const at = Cards.jump(root.cards, band.modelData, root.index);
                        if (at >= 0) root.picked(at);
                    }
                }
            }
        }
    }
}

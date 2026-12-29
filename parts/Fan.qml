import QtQuick
import "../lib/Cards.js" as Cards

// The deck. One number says where it is: pos. A spring pulls it to target, and every card finds its place from
// how far it is away from pos. There are only as many cards as fit on the screen, and each one is used again.
Item {
    id: root

    required property var view
    property var cards: []
    property real target: 0
    property real pos: target
    property bool springy: true
    property bool floating: true
    // 0 closed: all cards in one pile. 1 open.
    property real reveal: 1

    readonly property int index: !cards || cards.length === 0 ? -1 : Math.max(0, Math.min(cards.length - 1, Math.round(target)))
    readonly property int reach: 6
    readonly property int slots: 2 * reach + 1
    readonly property int first: Math.round(pos) - reach
    readonly property bool settled: Math.abs(pos - target) < 0.02 && Math.abs(target - Math.round(target)) < 0.02
    readonly property real cardHeight: Math.min(height * 0.96, width * 0.62)
    readonly property real cardWidth: cardHeight * 0.715
    property real middle: width / 2
    property real bob: 0

    signal activated(int at)
    signal nudged()

    Behavior on pos {
        enabled: root.springy
        SpringAnimation {
            spring: 3.2
            damping: 0.34
            epsilon: 0.0015
        }
    }

    Behavior on middle {
        NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
    }

    function clamped(at) {
        return Math.max(0, Math.min(cards && cards.length > 0 ? cards.length - 1 : 0, at));
    }

    function go(at) {
        const to = clamped(at);
        // Nobody wants to watch two hundred cards go by. The deck starts a few cards before the one it goes to.
        if (Math.abs(to - pos) > 9) {
            springy = false;
            target = to - Math.sign(to - pos) * 4;
            springy = true;
        }
        target = to;
    }

    // Without moving, for when the list itself has changed
    function place(at) {
        springy = false;
        target = clamped(at);
        springy = true;
    }

    function step(by) {
        go(Math.round(target) + by);
    }

    // Fingers on a touchpad: the deck follows them, and rests on a card when they stop
    function slide(by) {
        target = clamped(target + by);
        rest.restart();
        nudged();
    }

    Timer {
        id: rest
        interval: 140
        onTriggered: root.target = root.clamped(Math.round(root.target))
    }

    NumberAnimation on bob {
        // While the window goes, the cards are gone before this is
        running: root.floating && root.visible && root.index >= 0
        loops: Animation.Infinite
        from: 0
        to: 2 * Math.PI
        duration: 4200
        onRunningChanged: if (!running) root.bob = 0
    }

    Repeater {
        model: root.slots

        Card {
            id: card

            required property int index
            readonly property int at: Cards.cardAt(index, root.slots, root.first)
            readonly property real away: at - root.pos
            readonly property real far: Math.abs(away)
            readonly property real near: Math.min(1, far)
            readonly property real beyond: Math.max(0, far - 1)
            readonly property real side: away < 0 ? -1 : 1
            readonly property bool there: at >= 0 && at < root.cards.length
            // The next card is well in sight, and those behind it lie closer and closer together
            readonly property real offset: side * root.cardWidth * (0.8 * near + 0.42 * (1 - Math.pow(0.86, beyond)) / 0.14)
            readonly property real calm: Math.max(0, 1 - 2 * far) * root.reveal

            view: root.view
            item: there ? root.cards[at] : null
            number: at + 1
            count: root.view.host.tab === "online" ? Math.max(root.view.online.total, root.cards.length) : root.cards.length
            current: at === root.index
            starred: there && root.view.host.library.hasStar(item)
            sharp: there && item.online && (far < 1.5) ? root.view.sharpOf(item) : ""
            shade: Math.min(0.62, 0.2 * near + 0.09 * beyond)

            width: root.cardWidth
            height: root.cardHeight
            x: root.middle - width / 2 + offset * root.reveal
            y: (root.height - height) / 2 + root.view.u * ((1 - root.reveal) * (220 + 40 * far) + 7 * Math.sin(root.bob) * calm)
            z: -far
            scale: 1 - 0.17 * near - 0.05 * beyond
            opacity: root.reveal * Math.max(0, Math.min(1, root.reach + 0.5 - far))
            visible: there && opacity > 0.01

            transform: Rotation {
                origin.x: card.width / 2
                origin.y: card.height / 2
                axis { x: 0; y: 1; z: 0 }
                angle: -card.side * (44 * card.near + 3 * Math.min(4, card.beyond)) * root.reveal
            }
            rotation: 0.5 * Math.cos(root.bob) * calm

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (card.at === root.index) root.activated(card.at);
                    else root.go(card.at);
                    root.nudged();
                }
            }
        }
    }

    DragHandler {
        target: null
        yAxis.enabled: false
        property real before: 0
        onActiveChanged: before = 0
        onTranslationChanged: {
            const x = activeTranslation.x;
            root.slide((before - x) / (root.cardWidth * 0.62));
            before = x;
        }
    }

    property real notches: 0

    // A mouse wheel turns in notches. A touchpad sends many small steps and says when the fingers are gone.
    function wheel(event) {
        const pixels = Math.abs(event.pixelDelta.x) > Math.abs(event.pixelDelta.y) ? event.pixelDelta.x : event.pixelDelta.y;
        const angle = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y) ? event.angleDelta.x : event.angleDelta.y;
        if (event.phase !== Qt.NoScrollPhase) {
            if (pixels !== 0) slide(-pixels / (cardWidth * 0.5));
            return;
        }
        notches += angle / 120;
        const whole = Math.trunc(notches);
        if (whole === 0) return;
        notches -= whole;
        step(-whole);
        nudged();
    }
}

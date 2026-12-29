import QtQuick

// The wallpaper over the whole screen, behind the cards. Two pictures take turns: the next one loads out of sight and
// comes up over the one that is there, so the screen is never empty in between.
Item {
    id: root

    property int fit: Image.PreserveAspectCrop
    property color back: "black"
    readonly property bool loading: hidden.status === Image.Loading
    property bool swapped: false
    readonly property Side shown: swapped ? second : first
    readonly property Side hidden: swapped ? first : second
    property string wish: ""

    clip: true

    function show(url) {
        if (url === "" || url === wish) return;
        wish = url;
        if (fade.running) fade.complete();
        // Setting the same address again would not tell that it is ready
        if (hidden.address === url && hidden.status === Image.Ready) rise();
        else hidden.address = url;
    }

    function rise() {
        hidden.z = 1;
        shown.z = 0;
        fade.target = hidden;
        fade.start();
    }

    NumberAnimation {
        id: fade
        property: "opacity"
        from: 0
        to: 1
        duration: 180
        easing.type: Easing.OutQuad
        onFinished: {
            root.shown.opacity = 0;
            root.swapped = !root.swapped;
            // Another one was asked for in the meantime
            if (root.shown.address !== root.wish) {
                const next = root.wish;
                root.wish = "";
                root.show(next);
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: root.back
    }

    component Side: Image {
        id: side

        // As it was given. The source itself comes back in another spelling, with spaces for %20.
        property string address: ""

        source: address
        anchors.fill: parent
        opacity: 0
        asynchronous: true
        cache: false
        fillMode: root.fit
        sourceSize: Qt.size(Math.ceil(root.width * Screen.devicePixelRatio), Math.ceil(root.height * Screen.devicePixelRatio))
        onStatusChanged: {
            if (status !== Image.Ready || side !== root.hidden || address !== root.wish) return;
            root.rise();
        }
    }

    Side { id: first }
    Side { id: second }
}

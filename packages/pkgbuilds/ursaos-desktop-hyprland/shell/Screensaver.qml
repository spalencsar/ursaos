// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Screensaver — animated full-screen idle overlay (pure QML, §3.14).
// Aurora light pools, drifting glow motes, pulsing rings around the logo,
// wordmark and clock. Any key, click, wheel or pointer movement dismisses.
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import "."

PanelWindow {
    id: win
    required property var shellRoot

    visible: shellRoot.screensaverActive && !shellRoot.locked
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: Theme.bg
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusiveZone: -1
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property real reveal: 0
    property real drift: 0
    property bool armed: false
    property string timeText: ""
    property string dateText: ""

    function updateClock() {
        var now = new Date();
        var days = ["Sonntag", "Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag"];
        var months = ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"];
        win.timeText = String(now.getHours()).padStart(2, "0") + ":" + String(now.getMinutes()).padStart(2, "0");
        win.dateText = days[now.getDay()] + ", " + now.getDate() + ". " + months[now.getMonth()];
    }

    function dismiss() {
        win.shellRoot.dismissScreensaver();
    }

    onVisibleChanged: {
        if (visible) {
            reveal = 0;
            armed = false;
            armTimer.restart();
            updateClock();
            openAnim.restart();
            keyCatcher.forceActiveFocus();
        } else {
            armTimer.stop();
            armed = false;
            clockTimer.stop();
        }
    }

    // Deterministic pseudo-random mote field (stable between show cycles)
    readonly property var motes: {
        var arr = [];
        var seed = 20261227;
        function rnd() {
            seed = (seed * 1103515245 + 12345) % 2147483648;
            return seed / 2147483648;
        }
        for (var i = 0; i < 36; i++) {
            var gold = rnd() < 0.3;
            arr.push({
                px: rnd(),
                py: rnd(),
                size: 1.5 + rnd() * 3.2,
                dur: 5200 + Math.floor(rnd() * 9000),
                delay: Math.floor(rnd() * 9000),
                rise: 50 + rnd() * 110,
                sway: -36 + rnd() * 72,
                color: gold ? "gold" : "accent",
                op: 0.22 + rnd() * 0.5
            });
        }
        return arr;
    }

    // Twinkling background specks
    readonly property var specks: {
        var arr = [];
        var seed = 424242;
        function rnd2() {
            seed = (seed * 1103515245 + 12345) % 2147483648;
            return seed / 2147483648;
        }
        for (var i = 0; i < 26; i++) {
            arr.push({
                px: rnd2(),
                py: rnd2() * 0.82,
                size: 1 + rnd2() * 1.6,
                dur: 2400 + Math.floor(rnd2() * 4200),
                delay: Math.floor(rnd2() * 5000),
                op: 0.12 + rnd2() * 0.28
            });
        }
        return arr;
    }

    NumberAnimation {
        id: openAnim
        target: win
        property: "reveal"
        from: 0
        to: 1
        duration: 600
        easing.type: Easing.OutCubic
    }

    // Slow breathing driver used by glow, wordmark and accent line
    SequentialAnimation {
        running: win.visible
        loops: Animation.Infinite
        NumberAnimation { target: win; property: "drift"; from: 0; to: 1; duration: 4200; easing.type: Easing.InOutSine }
        NumberAnimation { target: win; property: "drift"; from: 1; to: 0; duration: 4200; easing.type: Easing.InOutSine }
    }

    Timer {
        id: clockTimer
        interval: 1000
        repeat: true
        running: win.visible
        onTriggered: win.updateClock()
    }

    // Ignore the pointer motion the overlay receives while mapping under the
    // resting cursor; only real movement after this short grace dismisses.
    Timer {
        id: armTimer
        interval: 450
        repeat: false
        onTriggered: win.armed = true
    }

    // Taiga wallpaper, very slow zoom drift
    Image {
        anchors.fill: parent
        source: "file://" + win.shellRoot.wallpaperPath
        fillMode: Image.PreserveAspectCrop
        smooth: true
        cache: true
        scale: 1.07 + 0.06 * win.reveal
        opacity: 0.62 * win.reveal
        Behavior on scale { NumberAnimation { duration: 1400; easing.type: Easing.OutCubic } }
    }

    // Deep Taiga dim wash
    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        opacity: 0.62 * win.reveal
    }

    // Twinkling specks
    Repeater {
        model: win.specks
        Rectangle {
            id: speck
            required property var modelData
            x: speck.modelData.px * win.width
            y: speck.modelData.py * win.height
            width: speck.modelData.size
            height: width
            radius: width / 2
            color: Theme.textMuted
            opacity: 0

            SequentialAnimation {
                running: win.visible
                loops: Animation.Infinite
                PauseAnimation { duration: speck.modelData.delay }
                NumberAnimation { target: speck; property: "opacity"; from: 0; to: speck.modelData.op * win.reveal; duration: speck.modelData.dur * 0.45; easing.type: Easing.InOutSine }
                NumberAnimation { target: speck; property: "opacity"; from: speck.modelData.op * win.reveal; to: 0; duration: speck.modelData.dur * 0.55; easing.type: Easing.InOutSine }
                PauseAnimation { duration: 800 }
            }
        }
    }

    // Aurora field: large soft light pools drifting across the screen
    Repeater {
        model: [
            { base: Theme.accent, size: 760, x0: -0.12, y0: -0.18, x1: 0.40, y1: 0.46, dur: 19000, delay: 0, op: 0.34 },
            { base: Theme.gold,   size: 620, x0: 0.88, y0: 0.08,  x1: 0.46, y1: 0.70, dur: 25000, delay: 5000, op: 0.15 },
            { base: Theme.accent, size: 560, x0: 0.66, y0: 0.82,  x1: 0.16, y1: 0.34, dur: 29000, delay: 9000, op: 0.18 },
            { base: Theme.gold,   size: 420, x0: 0.18, y0: 0.74,  x1: 0.78, y1: 0.22, dur: 22000, delay: 13000, op: 0.12 }
        ]
        Item {
            id: blob
            required property var modelData
            property real phase: 0
            width: blob.modelData.size
            height: blob.modelData.size
            x: (blob.modelData.x0 + (blob.modelData.x1 - blob.modelData.x0) * blob.phase) * win.width - width / 2
            y: (blob.modelData.y0 + (blob.modelData.y1 - blob.modelData.y0) * blob.phase) * win.height - height / 2
            opacity: win.reveal * blob.modelData.op

            SequentialAnimation {
                running: win.visible
                loops: Animation.Infinite
                PauseAnimation { duration: blob.modelData.delay }
                NumberAnimation { target: blob; property: "phase"; from: 0; to: 1; duration: blob.modelData.dur; easing.type: Easing.InOutSine }
                NumberAnimation { target: blob; property: "phase"; from: 1; to: 0; duration: blob.modelData.dur; easing.type: Easing.InOutSine }
            }

            Shape {
                anchors.fill: parent
                ShapePath {
                    strokeWidth: 0
                    fillGradient: RadialGradient {
                        centerX: blob.modelData.size / 2
                        centerY: blob.modelData.size / 2
                        focalX: blob.modelData.size / 2
                        focalY: blob.modelData.size / 2
                        centerRadius: 0
                        focalRadius: 0
                        GradientStop { position: 0.0; color: Qt.rgba(blob.modelData.base.r, blob.modelData.base.g, blob.modelData.base.b, 0.5) }
                        GradientStop { position: 0.45; color: Qt.rgba(blob.modelData.base.r, blob.modelData.base.g, blob.modelData.base.b, 0.16) }
                        GradientStop { position: 1.0; color: Qt.rgba(blob.modelData.base.r, blob.modelData.base.g, blob.modelData.base.b, 0.0) }
                    }
                    PathAngleArc {
                        centerX: blob.modelData.size / 2
                        centerY: blob.modelData.size / 2
                        radiusX: blob.modelData.size / 2
                        radiusY: blob.modelData.size / 2
                        startAngle: 0
                        sweepAngle: 360
                    }
                }
            }
        }
    }

    // Drifting glow motes (fireflies in mint and gold)
    Repeater {
        model: win.motes
        Rectangle {
            id: mote
            required property var modelData
            readonly property real baseY: modelData.py * win.height
            readonly property real baseX: modelData.px * win.width
            x: baseX
            y: baseY
            width: modelData.size
            height: width
            radius: width / 2
            color: modelData.color === "gold" ? Theme.gold : Theme.accent
            opacity: 0

            SequentialAnimation {
                running: win.visible
                loops: Animation.Infinite
                PauseAnimation { duration: mote.modelData.delay }
                ParallelAnimation {
                    NumberAnimation { target: mote; property: "y"; from: mote.baseY; to: mote.baseY - mote.modelData.rise; duration: mote.modelData.dur; easing.type: Easing.InOutSine }
                    NumberAnimation { target: mote; property: "x"; from: mote.baseX; to: mote.baseX + mote.modelData.sway; duration: mote.modelData.dur; easing.type: Easing.InOutSine }
                    SequentialAnimation {
                        NumberAnimation { target: mote; property: "opacity"; from: 0; to: mote.modelData.op * win.reveal; duration: mote.modelData.dur * 0.35 }
                        PauseAnimation { duration: mote.modelData.dur * 0.3 }
                        NumberAnimation { target: mote; property: "opacity"; from: mote.modelData.op * win.reveal; to: 0; duration: mote.modelData.dur * 0.35 }
                    }
                }
                PauseAnimation { duration: 500 }
            }
        }
    }

    // Input catcher: any key press, click, wheel or pointer motion dismisses
    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true
        Keys.onPressed: function(event) {
            win.dismiss();
            event.accepted = true;
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.AllButtons
            onPressed: win.dismiss()
            onPositionChanged: if (win.armed) win.dismiss()
            onWheel: win.dismiss()
        }
    }

    // Soft central glow (breathing)
    Shape {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -12
        width: 420
        height: 420
        opacity: (0.28 + 0.22 * win.drift) * win.reveal
        scale: 0.94 + 0.1 * win.drift
        transformOrigin: Item.Center
        ShapePath {
            strokeWidth: 0
            fillGradient: RadialGradient {
                centerX: 210
                centerY: 210
                focalX: 210
                focalY: 210
                centerRadius: 0
                focalRadius: 0
                GradientStop { position: 0.0; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.38) }
                GradientStop { position: 0.55; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.1) }
                GradientStop { position: 1.0; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.0) }
            }
            PathAngleArc {
                centerX: 210
                centerY: 210
                radiusX: 210
                radiusY: 210
                startAngle: 0
                sweepAngle: 360
            }
        }
    }

    // Expanding pulse rings behind the branding
    Item {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -12
        width: 1
        height: 1

        Repeater {
            model: 3
            Rectangle {
                id: ring
                required property int index
                anchors.centerIn: parent
                width: 300
                height: 300
                radius: 150
                color: "transparent"
                border.color: ring.index === 1 ? Theme.gold : Theme.accent
                border.width: 1.5
                opacity: 0
                scale: 0.5

                SequentialAnimation {
                    running: win.visible
                    loops: Animation.Infinite
                    PauseAnimation { duration: ring.index * 1500 }
                    ParallelAnimation {
                        NumberAnimation { target: ring; property: "scale"; from: 0.5; to: 1.6; duration: 4600; easing.type: Easing.OutCubic }
                        SequentialAnimation {
                            NumberAnimation { target: ring; property: "opacity"; from: 0; to: 0.34; duration: 650 }
                            NumberAnimation { target: ring; property: "opacity"; to: 0; duration: 3950; easing.type: Easing.InQuad }
                        }
                    }
                }
            }
        }
    }

    // Centered Taiga branding, clock and date
    ColumnLayout {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -12
        spacing: 12
        opacity: win.reveal
        scale: 0.97 + 0.03 * win.reveal
        transformOrigin: Item.Center

        Item {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 104
            Layout.preferredHeight: 104

            Image {
                anchors.centerIn: parent
                width: 96
                height: 96
                source: "file:///usr/share/ursaos/branding/ursaos-logo.png"
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
                opacity: 0.86 + 0.14 * win.drift
                scale: 1 + 0.035 * win.drift
                transform: Translate { y: -4 + 8 * win.drift }
            }
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: "UrsaOS"
            color: Theme.text
            font.family: Theme.fontSans
            font.pixelSize: 30
            font.weight: Font.Light
            font.letterSpacing: 4 + 1.6 * win.drift
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: "TAIGA"
            color: Theme.gold
            font.family: Theme.fontMono
            font.pixelSize: 10
            font.letterSpacing: 4
            opacity: 0.7 + 0.3 * win.drift
        }

        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 48 + 52 * win.drift
            Layout.preferredHeight: 2
            radius: 1
            color: Theme.accent
            opacity: 0.35 + 0.4 * win.drift
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 12
            text: win.timeText
            color: Theme.text
            font.family: Theme.fontSans
            font.pixelSize: 54
            font.weight: Font.Light
            font.letterSpacing: -0.5
            opacity: 0.9 + 0.1 * win.drift
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: win.dateText
            color: Theme.textMuted
            font.family: Theme.fontSans
            font.pixelSize: 13
            font.weight: Font.Medium
            font.letterSpacing: 0.4
        }
    }

    // Bottom hint
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 42
        text: "Beliebige Taste drücken oder Maus bewegen"
        color: Theme.textDim
        font.family: Theme.fontSans
        font.pixelSize: 11
        opacity: win.reveal * (0.55 + 0.25 * win.drift)
    }
}

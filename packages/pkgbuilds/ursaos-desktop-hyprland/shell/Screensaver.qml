// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Screensaver — Omarchy-style Terminal-Text-Effects animation
// (pure QML Canvas, zero extra deps, reactive Theme.* colors).
// Pure dark canvas with the solid block-art URSAOS logo cycling through
// rain, decrypt, beams, sweep, waves and middleout effects.
// Never locks the screen — any key, click, wheel or real mouse movement exits.
import QtQuick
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

    // Solid block-art URSAOS logo (matches the Taiga installer, 48x5 grid)
    readonly property var logoLines: [
        "██   ██ ██████  ███████  █████   ██████  ███████",
        "██   ██ ██   ██ ██      ██   ██ ██    ██ ██     ",
        "██   ██ ██████  ███████ ███████ ██    ██ ███████",
        "██   ██ ██   ██      ██ ██   ██ ██    ██      ██",
        " █████  ██   ██ ███████ ██   ██  ██████  ███████"
    ]
    readonly property int logoCols: 48
    readonly property int logoRows: 5
    readonly property string glyphPool: "01█▓▒░#@$%&*+=~:/\\<>[]{}|"

    readonly property var effects: ["rain", "decrypt", "beams", "sweep", "waves", "middleout"]
    property int effectIndex: 0
    property real effectTime: 0
    readonly property real effectDuration: 7.5
    property bool armed: false
    property real frameCount: 0

    // Deterministic per-cell random values so effects stay coherent and flicker-free
    readonly property var cellSeeds: {
        var arr = [];
        var s = 20261228;
        function rnd() {
            s = (s * 1103515245 + 12345) % 2147483648;
            return s / 2147483648;
        }
        for (var r = 0; r < win.logoRows; r++) {
            var row = [];
            for (var c = 0; c < win.logoCols; c++) {
                row.push({
                    r1: rnd(),
                    r2: rnd(),
                    r3: rnd(),
                    ch: win.logoLines[r].charAt(c) === "█"
                });
            }
            arr.push(row);
        }
        return arr;
    }

    // Background falling rain columns (ambient layer for rain effect)
    readonly property var rainDrops: {
        var arr = [];
        var s = 918273;
        function rnd() {
            s = (s * 1103515245 + 12345) % 2147483648;
            return s / 2147483648;
        }
        for (var i = 0; i < 64; i++) {
            arr.push({
                colFrac: rnd(),
                speed: 0.35 + rnd() * 0.65,
                phase: rnd() * 10,
                length: 6 + Math.floor(rnd() * 12)
            });
        }
        return arr;
    }

    function dismiss() {
        win.shellRoot.dismissScreensaver();
    }

    function glyphAt(idx) {
        return win.glyphPool.charAt(Math.abs(Math.floor(idx)) % win.glyphPool.length);
    }

    onVisibleChanged: {
        if (visible) {
            effectIndex = 0;
            effectTime = 0;
            frameCount = 0;
            armed = false;
            armTimer.restart();
            keyCatcher.forceActiveFocus();
            canvas.requestPaint();
        } else {
            armTimer.stop();
            armed = false;
        }
    }

    Timer {
        id: armTimer
        interval: 450
        repeat: false
        onTriggered: win.armed = true
    }

    // ~30 fps animation driver (low CPU, silky smooth on Intel HD 6000 & VMs)
    Timer {
        id: animTimer
        interval: 33
        repeat: true
        running: win.visible
        onTriggered: {
            win.effectTime += 0.033;
            win.frameCount += 1;
            if (win.effectTime >= win.effectDuration) {
                win.effectTime = 0;
                win.effectIndex = (win.effectIndex + 1) % win.effects.length;
            }
            canvas.requestPaint();
        }
    }

    // Subtle fade-in / fade-out envelope for each effect cycle
    function cycleEnvelope(p) {
        if (p < 0.06) return p / 0.06;
        if (p > 0.90) return Math.max(0, (1.0 - p) / 0.10);
        return 1.0;
    }

    Canvas {
        id: canvas
        anchors.fill: parent
        renderStrategy: Canvas.Threaded

        onPaint: {
            var ctx = getContext("2d");
            var W = width;
            var H = height;
            if (W <= 0 || H <= 0) return;

            // Pure dark Taiga canvas (like Omarchy's black terminal)
            ctx.fillStyle = Theme.bg;
            ctx.fillRect(0, 0, W, H);

            var effect = win.effects[win.effectIndex];
            var t = win.effectTime;
            var p = Math.min(1.0, Math.max(0.0, t / win.effectDuration));
            var env = win.cycleEnvelope(p);

            // Scale the 48x5 block logo to fill ~68% of screen width cleanly
            var cellW = Math.max(8, Math.min(26, Math.floor((W * 0.68) / win.logoCols)));
            var cellH = Math.round(cellW * 1.85);
            var logoW = cellW * win.logoCols;
            var logoH = cellH * win.logoRows;
            var originX = Math.floor((W - logoW) / 2);
            var originY = Math.floor((H - logoH) / 2);

            ctx.font = "bold " + Math.max(10, Math.floor(cellH * 0.96)) + "px \"" + Theme.fontMono + "\", monospace";
            ctx.textAlign = "center";
            ctx.textBaseline = "middle";

            // Ambient faint matrix rain during the "rain" effect
            if (effect === "rain") {
                var rAlpha = Math.min(1.0, p * 3.0) * (p > 0.85 ? (1.0 - p) / 0.15 : 1.0);
                for (var d = 0; d < win.rainDrops.length; d++) {
                    var drop = win.rainDrops[d];
                    var dx = Math.floor(drop.colFrac * W);
                    var headY = ((t * drop.speed * H * 0.55) + drop.phase * H * 0.13) % (H + drop.length * cellH);
                    for (var k = 0; k < drop.length; k++) {
                        var gy = headY - k * cellH * 0.8;
                        if (gy < -cellH || gy > H + cellH) continue;
                        var fade = (1.0 - k / drop.length) * 0.24 * rAlpha;
                        ctx.globalAlpha = fade;
                        ctx.fillStyle = k === 0 ? Theme.text : Theme.accent;
                        ctx.fillText(win.glyphAt(d * 7 + k * 3 + Math.floor(win.frameCount * 0.45)), dx, gy);
                    }
                }
                ctx.globalAlpha = 1.0;
            }

            // Sweeping laser beams during the "beams" effect
            if (effect === "beams") {
                var beamProgress = Math.min(1.0, p / 0.62);
                var beamX = originX - cellW * 4 + beamProgress * (logoW + cellW * 8);
                var beamY = originY - cellH * 2 + beamProgress * (logoH + cellH * 4);
                var beamFade = (p < 0.62 ? 1.0 : Math.max(0.0, 1.0 - (p - 0.62) / 0.18)) * env;

                if (beamFade > 0.02) {
                    // Vertical beam glow
                    ctx.globalAlpha = 0.18 * beamFade;
                    ctx.fillStyle = Theme.accent;
                    ctx.fillRect(beamX - cellW * 1.4, 0, cellW * 2.8, H);
                    ctx.globalAlpha = 0.65 * beamFade;
                    ctx.fillStyle = Theme.text;
                    ctx.fillRect(beamX - 1.5, 0, 3, H);

                    // Horizontal beam glow
                    ctx.globalAlpha = 0.14 * beamFade;
                    ctx.fillStyle = Theme.gold;
                    ctx.fillRect(0, beamY - cellH * 0.65, W, cellH * 1.3);
                    ctx.globalAlpha = 0.45 * beamFade;
                    ctx.fillStyle = Theme.text;
                    ctx.fillRect(0, beamY - 1, W, 2);
                    ctx.globalAlpha = 1.0;
                }
            }

            // Render each cell of the 48x5 URSAOS block logo
            for (var r = 0; r < win.logoRows; r++) {
                var rowSeeds = win.cellSeeds[r];
                for (var c = 0; c < win.logoCols; c++) {
                    var cell = rowSeeds[c];
                    if (!cell.ch) continue;

                    var cx = originX + c * cellW;
                    var cy = originY + r * cellH;
                    var drawChar = "█";
                    var color = Theme.accent;
                    var alpha = env;
                    var offsetY = 0;

                    if (effect === "rain") {
                        var dropDelay = cell.r1 * 0.45 + (win.logoRows - 1 - r) * 0.04;
                        var local = (p - dropDelay) / 0.30;
                        if (local <= 0) continue;
                        if (local < 1.0) {
                            var ease = 1.0 - Math.pow(1.0 - local, 3);
                            offsetY = -(1.0 - ease) * (H * 0.55 + r * cellH);
                            drawChar = local < 0.72 ? win.glyphAt(r * 31 + c * 13 + Math.floor(win.frameCount * 0.7)) : "█";
                            color = local < 0.6 ? Theme.textDim : (local < 0.88 ? Theme.gold : Theme.accent);
                            alpha = Math.min(1.0, local * 1.6) * env;
                        } else {
                            // Subtle settled shimmer
                            var pulse = Math.sin(t * 2.2 - c * 0.18) * 0.5 + 0.5;
                            color = pulse > 0.82 ? Theme.text : Theme.accent;
                        }
                    } else if (effect === "decrypt") {
                        var settleAt = 0.20 + (c / win.logoCols) * 0.42 + cell.r2 * 0.10;
                        if (p < settleAt) {
                            drawChar = win.glyphAt(r * 19 + c * 29 + Math.floor(win.frameCount * (0.6 + cell.r1 * 0.9)));
                            color = cell.r3 > 0.75 ? Theme.gold : Theme.textDim;
                            alpha = (0.35 + 0.65 * Math.min(1.0, p / 0.25)) * env;
                        } else if (p < settleAt + 0.07) {
                            drawChar = "█";
                            color = Theme.text;
                            alpha = env;
                        } else {
                            color = Theme.accent;
                            alpha = env;
                        }
                    } else if (effect === "beams") {
                        var colFrac = c / win.logoCols;
                        var hitAt = colFrac * 0.58;
                        if (p < hitAt) continue;
                        var age = p - hitAt;
                        if (age < 0.08) {
                            color = Theme.text;
                        } else if (age < 0.18) {
                            color = Theme.gold;
                        } else {
                            color = Theme.accent;
                        }
                        alpha = env;
                    } else if (effect === "sweep") {
                        var wavePos = (p * 1.75 - 0.25) * win.logoCols;
                        var dist = Math.abs((c + r * 1.2) - wavePos);
                        if (dist < 3.0) {
                            color = Theme.text;
                        } else if (dist < 7.0) {
                            color = Theme.gold;
                        } else {
                            color = Theme.accent;
                        }
                        alpha = env;
                    } else if (effect === "waves") {
                        var wave = Math.sin(t * 3.1 - c * 0.24 - r * 0.55);
                        offsetY = wave * cellH * 0.34 * env;
                        if (wave > 0.72) {
                            color = Theme.text;
                        } else if (wave > 0.35) {
                            color = Theme.gold;
                        } else {
                            color = Theme.accent;
                        }
                        alpha = env;
                    } else if (effect === "middleout") {
                        var mid = win.logoCols / 2.0;
                        var normDist = Math.abs(c - mid) / mid;
                        var openAt = normDist * 0.42;
                        if (p < openAt) continue;
                        var edge = p - openAt;
                        if (edge < 0.07) {
                            drawChar = "▓";
                            color = Theme.text;
                        } else if (edge < 0.16) {
                            color = Theme.gold;
                        } else {
                            color = Theme.accent;
                        }
                        alpha = env;
                    }

                    ctx.globalAlpha = Math.max(0.0, Math.min(1.0, alpha));
                    ctx.fillStyle = color;

                    if (drawChar === "█") {
                        // Crisp pixel-exact solid block (no font metric gaps!)
                        var padX = Math.max(1, Math.floor(cellW * 0.06));
                        var padY = Math.max(1, Math.floor(cellH * 0.06));
                        ctx.fillRect(
                            Math.round(cx + padX),
                            Math.round(cy + offsetY + padY),
                            Math.max(2, cellW - padX * 2),
                            Math.max(2, cellH - padY * 2)
                        );
                    } else {
                        ctx.fillText(drawChar, cx + cellW * 0.5, cy + offsetY + cellH * 0.5);
                    }
                }
            }

            // Minimal subtle effect label far below logo (Omarchy-style quiet hint)
            ctx.globalAlpha = 0.28 * env;
            ctx.fillStyle = Theme.textMuted;
            ctx.font = "500 " + Math.max(10, Math.floor(cellW * 0.65)) + "px \"" + Theme.fontMono + "\", monospace";
            ctx.fillText("ursa os · taiga", W / 2, originY + logoH + cellH * 1.6);
            ctx.globalAlpha = 1.0;
        }
    }

    // Dismiss on any key, click, scroll or real pointer movement
    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: win.visible
        Keys.onPressed: function(event) {
            win.dismiss();
            event.accepted = true;
        }
    }

    MouseArea {
        id: dismissMouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        cursorShape: Qt.BlankCursor
        property real lastX: -1
        property real lastY: -1

        onPressed: win.dismiss()
        onWheel: win.dismiss()
        onPositionChanged: function(mouse) {
            if (!win.armed) {
                lastX = mouse.x;
                lastY = mouse.y;
                return;
            }
            var dx = mouse.x - lastX;
            var dy = mouse.y - lastY;
            if (lastX >= 0 && (dx * dx + dy * dy) > 16) {
                win.dismiss();
            }
            lastX = mouse.x;
            lastY = mouse.y;
        }
    }
}

// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Systemmonitor — linear 2-column task & performance monitor matching Settings/About.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "."

PanelWindow {
    id: win
    required property var shellRoot

    visible: shellRoot.activePopup === "monitor"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusiveZone: -1
    WlrLayershell.keyboardFocus: (visible && activePage === "processes") ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    property real reveal: 0
    property string activePage: "perf" // "perf" | "processes" | "storage" | "network"
    property string procQuery: ""
    property string sortKey: "cpu" // "cpu" | "mem" | "name"
    property string statusMsg: ""
    property bool statusError: false

    // Live metrics
    property real cpuPercent: 0
    property int cpuCores: 0
    property string loadAvg: "—"
    property string uptimeText: "—"
    property int procCount: 0
    property real memPercent: 0
    property string memText: "—"
    property real swapPercent: 0
    property string swapText: ""
    property real netDownKBs: 0
    property real netUpKBs: 0
    property var cpuHistory: []
    property var memHistory: []
    property var netHistory: []
    property var procList: []
    property var mountList: []
    property var ifaceList: []
    property var serviceList: []
    property string serviceFilter: "all" // "all" | "user" | "system"

    // Internal previous deltas (held in JS)
    property real prevCpuTotal: -1
    property real prevCpuIdle: -1
    property real prevNetRx: -1
    property real prevNetTx: -1
    property real prevNetTime: -1

    function pageTitle(id) {
        if (id === "perf") return "Leistung";
        if (id === "processes") return "Prozesse";
        if (id === "services") return "Dienste (systemd)";
        if (id === "storage") return "Speicher & Datenträger";
        if (id === "network") return "Netzwerk";
        return "Systemmonitor";
    }

    function refreshServices() {
        if (!servicesProc.running) servicesProc.running = true;
    }

    function filteredServices() {
        var out = [];
        for (var i = 0; i < win.serviceList.length; i++) {
            var s = win.serviceList[i];
            if (win.serviceFilter === "all" || s.scope === win.serviceFilter) out.push(s);
        }
        return out;
    }

    function restartService(unit, scope) {
        var cmd = (scope === "user")
                  ? ("systemctl --user restart " + unit)
                  : ("pkexec systemctl restart " + unit);
        Quickshell.execDetached(["sh", "-c", cmd]);
        win.setStatus("Neustart gesendet: " + unit, false);
        svcRefreshTimer.restart();
    }

    function fmtRate(kbs) {
        if (kbs >= 1024) return (kbs / 1024.0).toFixed(1) + " MB/s";
        return Math.round(kbs) + " KB/s";
    }

    function setStatus(msg, isErr) {
        win.statusMsg = msg;
        win.statusError = Boolean(isErr);
        statusTimer.restart();
    }

    function filteredProcs() {
        var q = (win.procQuery || "").trim().toLowerCase();
        var arr = [];
        for (var i = 0; i < win.procList.length; i++) {
            var p = win.procList[i];
            if (!q || p.name.toLowerCase().indexOf(q) !== -1 || String(p.pid).indexOf(q) !== -1) {
                arr.push(p);
            }
        }
        arr.sort(function(a, b) {
            if (win.sortKey === "mem") return b.memMB - a.memMB;
            if (win.sortKey === "name") return a.name.toLowerCase().localeCompare(b.name.toLowerCase());
            return b.cpu - a.cpu;
        });
        return arr.slice(0, 60);
    }

    function killPid(pid, name, force) {
        var sig = force ? "-KILL" : "-TERM";
        Quickshell.execDetached(["sh", "-c", "kill " + sig + " " + pid]);
        win.setStatus((force ? "Erzwungen beendet: " : "Beenden gesendet: ") + name + " (" + pid + ")", false);
        sampleProc.running = false;
        pollTimer.restart();
    }

    Timer {
        id: statusTimer
        interval: 3500
        repeat: false
        onTriggered: win.statusMsg = ""
    }

    Timer {
        id: svcRefreshTimer
        interval: 1200
        repeat: false
        onTriggered: win.refreshServices()
    }

    Process {
        id: servicesProc
        command: [
            "python3", "-c",
            "import json, subprocess\n" +
            "units = [\n" +
            "    ('pipewire.service', 'user', 'PipeWire Audio'),\n" +
            "    ('wireplumber.service', 'user', 'WirePlumber'),\n" +
            "    ('omarchy-files.service', 'user', 'UrsaOS Files'),\n" +
            "    ('hyprpolkitagent.service', 'user', 'Polkit-Agent'),\n" +
            "    ('NetworkManager.service', 'system', 'NetworkManager'),\n" +
            "    ('bluetooth.service', 'system', 'Bluetooth'),\n" +
            "    ('sddm.service', 'system', 'SDDM Login'),\n" +
            "    ('sshd.service', 'system', 'OpenSSH')\n" +
            "]\n" +
            "out = []\n" +
            "for unit, scope, label in units:\n" +
            "    cmd = ['systemctl', '--user', 'is-active', unit] if scope == 'user' else ['systemctl', 'is-active', unit]\n" +
            "    st = 'unknown'\n" +
            "    try:\n" +
            "        r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, timeout=2)\n" +
            "        st = (r.stdout or '').strip() or 'inactive'\n" +
            "    except Exception: pass\n" +
            "    out.append({'unit': unit, 'scope': scope, 'label': label, 'state': st})\n" +
            "print(json.dumps(out))\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try { win.serviceList = JSON.parse(line) || []; } catch (e) {}
            }
        }
    }

    Timer {
        id: pollTimer
        interval: 1500
        repeat: true
        running: win.visible
        triggeredOnStart: true
        onTriggered: {
            if (!sampleProc.running) sampleProc.running = true;
        }
    }

    onVisibleChanged: {
        if (visible) {
            reveal = 0;
            statusMsg = "";
            openAnim.restart();
            if (!sampleProc.running) sampleProc.running = true;
            refreshServices();
        }
    }

    NumberAnimation {
        id: openAnim
        target: win
        property: "reveal"
        from: 0
        to: 1
        duration: 150
        easing.type: Easing.OutCubic
    }

    Process {
        id: sampleProc
        command: [
            "python3", "-c",
            "import json, os, shutil, subprocess, time\n" +
            "out = {'ts': time.time()}\n" +
            "try:\n" +
            "    cpu_line = open('/proc/stat').readline().split()[1:]\n" +
            "    vals = [int(x) for x in cpu_line]\n" +
            "    out['cpu_total'] = sum(vals)\n" +
            "    out['cpu_idle'] = vals[3] + (vals[4] if len(vals) > 4 else 0)\n" +
            "except Exception:\n" +
            "    out['cpu_total'] = 0; out['cpu_idle'] = 0\n" +
            "out['cores'] = os.cpu_count() or 1\n" +
            "try: out['load'] = ' · '.join(open('/proc/loadavg').read().split()[:3])\n" +
            "except Exception: out['load'] = '—'\n" +
            "try:\n" +
            "    sec = int(float(open('/proc/uptime').read().split()[0]))\n" +
            "    d, sec = divmod(sec, 86400); h, sec = divmod(sec, 3600); m, _ = divmod(sec, 60)\n" +
            "    parts = []\n" +
            "    if d: parts.append(f'{d} T')\n" +
            "    if h: parts.append(f'{h} Std.')\n" +
            "    parts.append(f'{m} Min.')\n" +
            "    out['uptime'] = ' '.join(parts)\n" +
            "except Exception: out['uptime'] = '—'\n" +
            "mt = ma = st = sf = 0\n" +
            "try:\n" +
            "    for ln in open('/proc/meminfo'):\n" +
            "        if ln.startswith('MemTotal:'): mt = int(ln.split()[1])\n" +
            "        elif ln.startswith('MemAvailable:'): ma = int(ln.split()[1])\n" +
            "        elif ln.startswith('SwapTotal:'): st = int(ln.split()[1])\n" +
            "        elif ln.startswith('SwapFree:'): sf = int(ln.split()[1])\n" +
            "except Exception: pass\n" +
            "if mt > 0:\n" +
            "    u = mt - ma\n" +
            "    out['mem_pct'] = round(u * 100.0 / mt, 1)\n" +
            "    out['mem_text'] = f'{u/1048576.0:.1f} / {mt/1048576.0:.1f} GB'\n" +
            "else:\n" +
            "    out['mem_pct'] = 0; out['mem_text'] = '—'\n" +
            "if st > 0:\n" +
            "    su = st - sf\n" +
            "    out['swap_pct'] = round(su * 100.0 / st, 1)\n" +
            "    out['swap_text'] = f'{su/1048576.0:.1f} / {st/1048576.0:.1f} GB'\n" +
            "else:\n" +
            "    out['swap_pct'] = 0; out['swap_text'] = ''\n" +
            "rx = tx = 0\n" +
            "try:\n" +
            "    for ln in open('/proc/net/dev').readlines()[2:]:\n" +
            "        nm, rest = ln.split(':', 1)\n" +
            "        nm = nm.strip()\n" +
            "        if nm == 'lo' or nm.startswith(('docker', 'veth', 'br-')): continue\n" +
            "        cols = rest.split()\n" +
            "        rx += int(cols[0]); tx += int(cols[8])\n" +
            "except Exception: pass\n" +
            "out['net_rx'] = rx; out['net_tx'] = tx\n" +
            "procs = []\n" +
            "try:\n" +
            "    ps = subprocess.check_output(['ps', '-eo', 'pid,pcpu,rss,comm', '--no-headers', '--sort=-pcpu'], stderr=subprocess.DEVNULL, text=True, timeout=2)\n" +
            "    for ln in ps.splitlines():\n" +
            "        parts = ln.strip().split(None, 3)\n" +
            "        if len(parts) < 4: continue\n" +
            "        try: procs.append({'pid': int(parts[0]), 'cpu': float(parts[1]), 'memMB': round(int(parts[2]) / 1024.0, 1), 'name': parts[3].strip()})\n" +
            "        except Exception: pass\n" +
            "except Exception: pass\n" +
            "out['proc_count'] = len(procs)\n" +
            "out['procs'] = procs[:80]\n" +
            "mounts = []; seen = set()\n" +
            "try:\n" +
            "    for ln in open('/proc/mounts'):\n" +
            "        parts = ln.split()\n" +
            "        if len(parts) < 3: continue\n" +
            "        dev, mp, fs = parts[0], parts[1], parts[2]\n" +
            "        if not dev.startswith('/dev/') or dev.startswith(('/dev/loop', '/dev/zram')): continue\n" +
            "        if fs in ('squashfs', 'iso9660') or (mp.startswith('/boot') and mp != '/boot'): continue\n" +
            "        if dev in seen and mp != '/': continue\n" +
            "        seen.add(dev)\n" +
            "        try:\n" +
            "            du = shutil.disk_usage(mp)\n" +
            "            if du.total < 100 * 1024 * 1024: continue\n" +
            "            mounts.append({'mount': mp, 'fs': fs, 'text': f'{du.used/(1024**3):.0f} / {du.total/(1024**3):.0f} GB', 'pct': round(du.used*100.0/du.total, 1)})\n" +
            "        except Exception: pass\n" +
            "except Exception: pass\n" +
            "mounts.sort(key=lambda x: (0 if x['mount']=='/' else 1, x['mount']))\n" +
            "out['mounts'] = mounts[:4]\n" +
            "ifaces = []\n" +
            "try:\n" +
            "    raw = json.loads(subprocess.check_output(['ip', '-j', 'addr'], stderr=subprocess.DEVNULL, text=True, timeout=2))\n" +
            "    for it in raw:\n" +
            "        nm = it.get('ifname', '')\n" +
            "        if nm == 'lo' or nm.startswith(('docker', 'veth', 'br-', 'virbr')): continue\n" +
            "        kind = 'WLAN' if nm.startswith(('wl', 'wifi')) else ('Ethernet' if nm.startswith(('en', 'eth')) else 'Netzwerk')\n" +
            "        up = it.get('operstate', '').upper() == 'UP'\n" +
            "        ips = [a.get('local') for a in it.get('addr_info', []) if a.get('family') == 'inet']\n" +
            "        ifaces.append({'name': nm, 'kind': kind, 'up': up, 'ip': ips[0] if ips else ''})\n" +
            "except Exception: pass\n" +
            "out['ifaces'] = ifaces[:4]\n" +
            "print(json.dumps(out))\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    if (!d) return;
                    // CPU delta
                    if (win.prevCpuTotal >= 0 && d.cpu_total > win.prevCpuTotal) {
                        var dt = d.cpu_total - win.prevCpuTotal;
                        var di = d.cpu_idle - win.prevCpuIdle;
                        win.cpuPercent = Math.max(0, Math.min(100, (1.0 - di / dt) * 100.0));
                    }
                    win.prevCpuTotal = d.cpu_total;
                    win.prevCpuIdle = d.cpu_idle;
                    // Net delta
                    if (win.prevNetTime > 0 && d.ts > win.prevNetTime) {
                        var secs = d.ts - win.prevNetTime;
                        win.netDownKBs = Math.max(0, (d.net_rx - win.prevNetRx) / 1024.0 / secs);
                        win.netUpKBs = Math.max(0, (d.net_tx - win.prevNetTx) / 1024.0 / secs);
                    }
                    win.prevNetRx = d.net_rx;
                    win.prevNetTx = d.net_tx;
                    win.prevNetTime = d.ts;

                    win.cpuCores = d.cores || 1;
                    win.loadAvg = d.load || "—";
                    win.uptimeText = d.uptime || "—";
                    win.procCount = d.proc_count || 0;
                    win.memPercent = d.mem_pct || 0;
                    win.memText = d.mem_text || "—";
                    win.swapPercent = d.swap_pct || 0;
                    win.swapText = d.swap_text || "";
                    win.procList = d.procs || [];
                    win.mountList = d.mounts || [];
                    win.ifaceList = d.ifaces || [];

                    var ch = win.cpuHistory.slice(-39);
                    ch.push(win.cpuPercent);
                    win.cpuHistory = ch;

                    var mh = win.memHistory.slice(-39);
                    mh.push(win.memPercent);
                    win.memHistory = mh;

                    var nh = win.netHistory.slice(-39);
                    nh.push(win.netDownKBs + win.netUpKBs);
                    win.netHistory = nh;

                    if (cpuCanvas) cpuCanvas.requestPaint();
                    if (memCanvas) memCanvas.requestPaint();
                    if (netCanvas) netCanvas.requestPaint();
                } catch (e) {}
            }
        }
    }

    // Subtle dim backdrop
    Rectangle {
        anchors.fill: parent
        color: "#48000000"
        opacity: win.reveal
        MouseArea { anchors.fill: parent; onClicked: win.shellRoot.activePopup = "" }
    }

    // Main centered 2-column window (exact linear style of Settings.qml & AboutPopup.qml)
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(780, parent.width - 48)
        height: Math.min(540, parent.height - 64)
        radius: Theme.radiusLg
        color: Theme.bgGlass
        border.color: Theme.border
        border.width: 1
        clip: true
        opacity: win.reveal
        scale: 0.97 + 0.03 * win.reveal
        transformOrigin: Item.Center

        MouseArea { anchors.fill: parent }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 1
            spacing: 0

            // Left Sidebar
            Rectangle {
                Layout.preferredWidth: 204
                Layout.fillHeight: true
                radius: Theme.radiusLg
                color: Theme.bg

                Rectangle {
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.right: parent.right
                    width: 18
                    color: parent.color
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.bottomMargin: 6
                        spacing: 8
                        Icon { name: "gauge"; size: 15; color: Theme.accent }
                        Text { text: "Systemmonitor"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 14 + Theme.fontOffset); font.weight: Font.DemiBold }
                    }

                    Text {
                        text: "AKTIVITÄT"
                        color: Theme.textDim
                        font.family: Theme.fontSans
                        font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                        font.weight: Font.Bold
                        font.letterSpacing: 0.9
                        Layout.leftMargin: 10
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3

                        Repeater {
                            model: [
                                { id: "perf", label: "Leistung", icon: "bolt" },
                                { id: "processes", label: "Prozesse", icon: "grid" },
                                { id: "services", label: "Dienste", icon: "refresh" },
                                { id: "storage", label: "Datenträger", icon: "monitor" },
                                { id: "network", label: "Netzwerk", icon: "wifi" }
                            ]

                            Rectangle {
                                id: navItem
                                required property var modelData
                                readonly property bool selected: win.activePage === modelData.id
                                Layout.fillWidth: true
                                Layout.preferredHeight: 32
                                radius: Theme.radiusSm
                                color: selected ? Theme.surfaceActive : (navMa.containsMouse ? Theme.surface : "transparent")
                                border.color: selected ? Theme.border : "transparent"
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 9
                                    Icon { name: navItem.modelData.icon; size: 14; color: navItem.selected ? Theme.accent : Theme.textMuted }
                                    Text { text: navItem.modelData.label; color: navItem.selected ? Theme.text : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: navItem.selected ? Font.DemiBold : Font.Medium; Layout.fillWidth: true }
                                }

                                MouseArea {
                                    id: navMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        win.activePage = navItem.modelData.id;
                                        if (navItem.modelData.id === "services") win.refreshServices();
                                    }
                                }
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }

                    // Live compact summary card
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 54
                        radius: 9
                        color: Theme.surface
                        border.color: Theme.borderSubtle
                        border.width: 1

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 9
                            spacing: 4
                            RowLayout { Layout.fillWidth: true; Text { text: "CPU"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); Layout.fillWidth: true } Text { text: Math.round(win.cpuPercent) + " %"; color: Theme.accent; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.DemiBold } }
                            RowLayout { Layout.fillWidth: true; Text { text: "RAM"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); Layout.fillWidth: true } Text { text: Math.round(win.memPercent) + " %"; color: Theme.gold; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.DemiBold } }
                        }
                    }

                    Text { text: "Ctrl+Shift+Esc"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 9 + Theme.fontOffset); Layout.leftMargin: 4 }
                }
            }

            Rectangle { Layout.preferredWidth: 1; Layout.fillHeight: true; color: Theme.borderSubtle }

            // Right Content Area
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // Top Header Bar
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 52

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 20
                        anchors.rightMargin: 14
                        spacing: 10

                        Text { text: win.pageTitle(win.activePage); color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 16 + Theme.fontOffset); font.weight: Font.DemiBold; Layout.fillWidth: true }

                        Rectangle {
                            width: 26; height: 26; radius: 13
                            color: closeMa.containsMouse ? Theme.surfaceHover : "transparent"
                            Icon { anchors.centerIn: parent; name: "close"; size: 14; color: Theme.textMuted }
                            MouseArea { id: closeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.shellRoot.activePopup = "" }
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                // Status banner
                Rectangle {
                    visible: win.statusMsg.length > 0
                    Layout.fillWidth: true; Layout.leftMargin: 20; Layout.rightMargin: 20; Layout.topMargin: 10; Layout.preferredHeight: 30; radius: Theme.radiusSm
                    color: win.statusError ? Theme.dangerSoft : Theme.accentSoft
                    border.color: win.statusError ? Theme.danger : Theme.accent; border.width: 1
                    Text { anchors.verticalCenter: parent.verticalCenter; x: 12; text: win.statusMsg; color: win.statusError ? Theme.danger : Theme.accent; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.Medium }
                }

                Flickable {
                    id: bodyFlick
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentWidth: width
                    contentHeight: pageStack.implicitHeight + 32
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: pageStack
                        width: bodyFlick.width - 40
                        x: 20
                        y: 16
                        spacing: 12

                        // ==========================
                        // PAGE 1: LEISTUNG (live sparkline graphs!)
                        // ==========================
                        ColumnLayout {
                            visible: win.activePage === "perf"
                            Layout.fillWidth: true
                            spacing: 10

                            // CPU Graph Card
                            Rectangle {
                                Layout.fillWidth: true; implicitHeight: 118; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                ColumnLayout {
                                    anchors.fill: parent; anchors.margins: 12; spacing: 6
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: "Prozessor (CPU)"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.DemiBold; Layout.fillWidth: true }
                                        Text { text: win.cpuCores + " Kerne · " + win.cpuPercent.toFixed(1) + " %"; color: Theme.accent; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold }
                                    }
                                    Canvas {
                                        id: cpuCanvas
                                        Layout.fillWidth: true; Layout.fillHeight: true
                                        onPaint: {
                                            var ctx = getContext("2d");
                                            ctx.clearRect(0, 0, width, height);
                                            var data = win.cpuHistory;
                                            if (data.length < 2) return;
                                            var step = width / Math.max(1, 39);
                                            ctx.beginPath();
                                            ctx.moveTo(0, height);
                                            for (var i = 0; i < data.length; i++) {
                                                var x = i * step + (width - (data.length - 1) * step);
                                                var y = height - (Math.min(100, data[i]) / 100.0) * (height - 4) - 2;
                                                ctx.lineTo(x, y);
                                            }
                                            ctx.lineTo(width, height);
                                            ctx.closePath();
                                            ctx.fillStyle = Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16);
                                            ctx.fill();
                                            ctx.beginPath();
                                            for (var j = 0; j < data.length; j++) {
                                                var lx = j * step + (width - (data.length - 1) * step);
                                                var ly = height - (Math.min(100, data[j]) / 100.0) * (height - 4) - 2;
                                                if (j === 0) ctx.moveTo(lx, ly); else ctx.lineTo(lx, ly);
                                            }
                                            ctx.strokeStyle = Theme.accent.toString();
                                            ctx.lineWidth = 2;
                                            ctx.stroke();
                                        }
                                    }
                                }
                            }

                            // RAM Graph Card
                            Rectangle {
                                Layout.fillWidth: true; implicitHeight: 112; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                ColumnLayout {
                                    anchors.fill: parent; anchors.margins: 12; spacing: 6
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: "Arbeitsspeicher (RAM)"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.DemiBold; Layout.fillWidth: true }
                                        Text { text: win.memText + " (" + Math.round(win.memPercent) + " %)"; color: Theme.gold; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold }
                                    }
                                    Canvas {
                                        id: memCanvas
                                        Layout.fillWidth: true; Layout.fillHeight: true
                                        onPaint: {
                                            var ctx = getContext("2d");
                                            ctx.clearRect(0, 0, width, height);
                                            var data = win.memHistory;
                                            if (data.length < 2) return;
                                            var step = width / Math.max(1, 39);
                                            ctx.beginPath();
                                            ctx.moveTo(0, height);
                                            for (var i = 0; i < data.length; i++) {
                                                var x = i * step + (width - (data.length - 1) * step);
                                                var y = height - (Math.min(100, data[i]) / 100.0) * (height - 4) - 2;
                                                ctx.lineTo(x, y);
                                            }
                                            ctx.lineTo(width, height);
                                            ctx.closePath();
                                            ctx.fillStyle = Qt.rgba(Theme.gold.r, Theme.gold.g, Theme.gold.b, 0.16);
                                            ctx.fill();
                                            ctx.beginPath();
                                            for (var j = 0; j < data.length; j++) {
                                                var lx = j * step + (width - (data.length - 1) * step);
                                                var ly = height - (Math.min(100, data[j]) / 100.0) * (height - 4) - 2;
                                                if (j === 0) ctx.moveTo(lx, ly); else ctx.lineTo(lx, ly);
                                            }
                                            ctx.strokeStyle = Theme.gold.toString();
                                            ctx.lineWidth = 2;
                                            ctx.stroke();
                                        }
                                    }
                                }
                            }

                            // Network Graph Card
                            Rectangle {
                                Layout.fillWidth: true; implicitHeight: 100; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                ColumnLayout {
                                    anchors.fill: parent; anchors.margins: 12; spacing: 6
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: "Netzwerk"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.DemiBold; Layout.fillWidth: true }
                                        Text { text: "↓ " + win.fmtRate(win.netDownKBs) + "   ↑ " + win.fmtRate(win.netUpKBs); color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                    }
                                    Canvas {
                                        id: netCanvas
                                        Layout.fillWidth: true; Layout.fillHeight: true
                                        onPaint: {
                                            var ctx = getContext("2d");
                                            ctx.clearRect(0, 0, width, height);
                                            var data = win.netHistory;
                                            if (data.length < 2) return;
                                            var maxv = 64;
                                            for (var k = 0; k < data.length; k++) if (data[k] > maxv) maxv = data[k];
                                            var step = width / Math.max(1, 39);
                                            ctx.beginPath();
                                            for (var j = 0; j < data.length; j++) {
                                                var lx = j * step + (width - (data.length - 1) * step);
                                                var ly = height - (data[j] / maxv) * (height - 4) - 2;
                                                if (j === 0) ctx.moveTo(lx, ly); else ctx.lineTo(lx, ly);
                                            }
                                            ctx.strokeStyle = Theme.accent.toString();
                                            ctx.lineWidth = 1.8;
                                            ctx.stroke();
                                        }
                                    }
                                }
                            }

                            // Compact summary strip
                            RowLayout {
                                Layout.fillWidth: true; spacing: 8
                                Rectangle { Layout.fillWidth: true; implicitHeight: 44; radius: 9; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1; ColumnLayout { anchors.centerIn: parent; spacing: 1; Text { Layout.alignment: Qt.AlignHCenter; text: "Load"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 9 + Theme.fontOffset) } Text { Layout.alignment: Qt.AlignHCenter; text: win.loadAvg; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) } } }
                                Rectangle { Layout.fillWidth: true; implicitHeight: 44; radius: 9; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1; ColumnLayout { anchors.centerIn: parent; spacing: 1; Text { Layout.alignment: Qt.AlignHCenter; text: "Prozesse"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 9 + Theme.fontOffset) } Text { Layout.alignment: Qt.AlignHCenter; text: String(win.procCount); color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) } } }
                                Rectangle { Layout.fillWidth: true; implicitHeight: 44; radius: 9; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1; ColumnLayout { anchors.centerIn: parent; spacing: 1; Text { Layout.alignment: Qt.AlignHCenter; text: "Laufzeit"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 9 + Theme.fontOffset) } Text { Layout.alignment: Qt.AlignHCenter; text: win.uptimeText; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) } } }
                            }
                        }

                        // ==========================
                        // PAGE 2: PROZESSE
                        // ==========================
                        ColumnLayout {
                            visible: win.activePage === "processes"
                            Layout.fillWidth: true
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true; spacing: 8
                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: 32; radius: Theme.radiusSm; color: Theme.surface; border.color: pSearch.activeFocus ? Theme.accent : Theme.borderSubtle; border.width: 1
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 6
                                        Icon { name: "search"; size: 12; color: Theme.textDim }
                                        Item {
                                            Layout.fillWidth: true; Layout.fillHeight: true
                                            Text { anchors.verticalCenter: parent.verticalCenter; text: "Prozess oder PID filtern …"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); visible: pSearch.text.length === 0 }
                                            TextInput { id: pSearch; anchors.fill: parent; verticalAlignment: TextInput.AlignVCenter; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); clip: true; onTextChanged: win.procQuery = text }
                                        }
                                    }
                                }

                                Repeater {
                                    model: [
                                        { id: "cpu", label: "CPU" },
                                        { id: "mem", label: "RAM" },
                                        { id: "name", label: "Name" }
                                    ]
                                    Rectangle {
                                        id: sChip; required property var modelData
                                        readonly property bool active: win.sortKey === modelData.id
                                        Layout.preferredHeight: 32; Layout.preferredWidth: 52; radius: Theme.radiusSm
                                        color: active ? Theme.accentSoft : Theme.surface
                                        border.color: active ? Theme.accent : Theme.borderSubtle; border.width: 1
                                        Text { anchors.centerIn: parent; text: sChip.modelData.label; color: sChip.active ? Theme.accent : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.Medium }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.sortKey = sChip.modelData.id }
                                    }
                                }
                            }

                            Repeater {
                                model: win.filteredProcs()
                                Rectangle {
                                    id: pRow; required property var modelData
                                    Layout.fillWidth: true; implicitHeight: 36; radius: Theme.radiusSm; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 8; spacing: 8
                                        Text { text: pRow.modelData.name; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.Medium; elide: Text.ElideRight; Layout.fillWidth: true }
                                        Text { text: String(pRow.modelData.pid); color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); Layout.preferredWidth: 54; horizontalAlignment: Text.AlignRight }
                                        Text { text: pRow.modelData.cpu.toFixed(1) + "%"; color: pRow.modelData.cpu > 25 ? Theme.gold : Theme.accent; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); Layout.preferredWidth: 46; horizontalAlignment: Text.AlignRight }
                                        Text { text: pRow.modelData.memMB.toFixed(0) + " MB"; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); Layout.preferredWidth: 58; horizontalAlignment: Text.AlignRight }
                                        Rectangle {
                                            Layout.preferredHeight: 22; Layout.preferredWidth: 56; radius: Theme.radiusSm
                                            color: kMa.containsMouse ? Theme.dangerSoft : Theme.bg
                                            border.color: kMa.containsMouse ? Theme.danger : Theme.borderSubtle; border.width: 1
                                            Text { anchors.centerIn: parent; text: "Beenden"; color: kMa.containsMouse ? Theme.danger : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 9 + Theme.fontOffset) }
                                            MouseArea { id: kMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.killPid(pRow.modelData.pid, pRow.modelData.name, false) }
                                        }
                                        Rectangle {
                                            Layout.preferredHeight: 22; Layout.preferredWidth: 36; radius: Theme.radiusSm
                                            color: fMa.containsMouse ? Theme.danger : Theme.bg
                                            border.color: fMa.containsMouse ? Theme.danger : Theme.borderSubtle; border.width: 1
                                            Text { anchors.centerIn: parent; text: "Kill"; color: fMa.containsMouse ? Theme.accentText : Theme.danger; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 9 + Theme.fontOffset); font.weight: Font.DemiBold }
                                            MouseArea { id: fMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.killPid(pRow.modelData.pid, pRow.modelData.name, true) }
                                        }
                                    }
                                }
                            }
                        }

                        // ==========================
                        // PAGE: DIENSTE (systemd)
                        // ==========================
                        ColumnLayout {
                            visible: win.activePage === "services"
                            Layout.fillWidth: true
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true; spacing: 6
                                Repeater {
                                    model: [
                                        { id: "all", label: "Alle" },
                                        { id: "user", label: "User" },
                                        { id: "system", label: "System" }
                                    ]
                                    Rectangle {
                                        id: sfChip; required property var modelData
                                        readonly property bool active: win.serviceFilter === modelData.id
                                        Layout.preferredHeight: 28; Layout.preferredWidth: 64; radius: Theme.radiusSm
                                        color: active ? Theme.accentSoft : Theme.surface
                                        border.color: active ? Theme.accent : Theme.borderSubtle; border.width: 1
                                        Text { anchors.centerIn: parent; text: sfChip.modelData.label; color: sfChip.active ? Theme.accent : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.Medium }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.serviceFilter = sfChip.modelData.id }
                                    }
                                }
                                Item { Layout.fillWidth: true }
                                Rectangle {
                                    Layout.preferredHeight: 28; Layout.preferredWidth: 28; radius: Theme.radiusSm; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                    Icon { anchors.centerIn: parent; name: "refresh"; size: 12; color: Theme.textMuted }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.refreshServices() }
                                }
                            }

                            Repeater {
                                model: win.filteredServices()
                                Rectangle {
                                    id: svcRow; required property var modelData
                                    readonly property bool active: modelData.state === "active"
                                    readonly property bool failed: modelData.state === "failed"
                                    Layout.fillWidth: true; implicitHeight: 46; radius: 9; color: Theme.surface; border.color: active ? Theme.border : Theme.borderSubtle; border.width: 1

                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 10; spacing: 10
                                        Rectangle { width: 8; height: 8; radius: 4; color: svcRow.active ? Theme.accent : (svcRow.failed ? Theme.danger : Theme.textDim) }
                                        ColumnLayout {
                                            Layout.fillWidth: true; spacing: 1
                                            Text { text: svcRow.modelData.label; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.Medium }
                                            Text { text: svcRow.modelData.unit + " · " + svcRow.modelData.scope; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 9 + Theme.fontOffset) }
                                        }
                                        Text { text: svcRow.active ? "Aktiv" : (svcRow.failed ? "Fehler" : "Inaktiv"); color: svcRow.active ? Theme.accent : (svcRow.failed ? Theme.danger : Theme.textDim); font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.DemiBold }
                                        Rectangle {
                                            Layout.preferredHeight: 24; Layout.preferredWidth: 70; radius: Theme.radiusSm
                                            color: rsMa.containsMouse ? Theme.surfaceHover : Theme.bg
                                            border.color: rsMa.containsMouse ? Theme.accent : Theme.borderSubtle; border.width: 1
                                            Text { anchors.centerIn: parent; text: "Neustart"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                            MouseArea { id: rsMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.restartService(svcRow.modelData.unit, svcRow.modelData.scope) }
                                        }
                                    }
                                }
                            }
                        }

                        // ==========================
                        // PAGE 3: DATENTRÄGER
                        // ==========================
                        ColumnLayout {
                            visible: win.activePage === "storage"
                            Layout.fillWidth: true
                            spacing: 12

                            Rectangle {
                                Layout.fillWidth: true; implicitHeight: rCol.implicitHeight + 24; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                ColumnLayout {
                                    id: rCol; anchors.fill: parent; anchors.margins: 12; spacing: 10
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 5
                                        RowLayout { Layout.fillWidth: true; Text { text: "Arbeitsspeicher (RAM)"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.Medium; Layout.fillWidth: true } Text { text: win.memText; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) } }
                                        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 6; radius: 3; color: Theme.bg; Rectangle { height: parent.height; width: Math.max(6, parent.width * Math.min(1, win.memPercent / 100.0)); radius: 3; color: Theme.accent } }
                                    }
                                    ColumnLayout {
                                        visible: win.swapText.length > 0; Layout.fillWidth: true; spacing: 5
                                        RowLayout { Layout.fillWidth: true; Text { text: "Auslagerung (Swap)"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.Medium; Layout.fillWidth: true } Text { text: win.swapText; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) } }
                                        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 6; radius: 3; color: Theme.bg; Rectangle { height: parent.height; width: Math.max(6, parent.width * Math.min(1, win.swapPercent / 100.0)); radius: 3; color: Theme.textMuted } }
                                    }
                                }
                            }

                            Repeater {
                                model: win.mountList
                                Rectangle {
                                    id: mCard; required property var modelData
                                    Layout.fillWidth: true; implicitHeight: 60; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                    ColumnLayout {
                                        anchors.fill: parent; anchors.margins: 12; spacing: 6
                                        RowLayout { Layout.fillWidth: true; Text { text: mCard.modelData.mount; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.DemiBold } Text { text: mCard.modelData.fs; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) } Item { Layout.fillWidth: true } Text { text: mCard.modelData.text; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) } }
                                        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 6; radius: 3; color: Theme.bg; Rectangle { height: parent.height; width: Math.max(6, parent.width * Math.min(1, mCard.modelData.pct / 100.0)); radius: 3; color: Theme.gold } }
                                    }
                                }
                            }
                        }

                        // ==========================
                        // PAGE 4: NETZWERK
                        // ==========================
                        ColumnLayout {
                            visible: win.activePage === "network"
                            Layout.fillWidth: true
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true; spacing: 8
                                Rectangle { Layout.fillWidth: true; implicitHeight: 54; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1; ColumnLayout { anchors.centerIn: parent; spacing: 2; Text { Layout.alignment: Qt.AlignHCenter; text: "Empfang (Down)"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) } Text { Layout.alignment: Qt.AlignHCenter; text: win.fmtRate(win.netDownKBs); color: Theme.accent; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 13 + Theme.fontOffset); font.weight: Font.DemiBold } } }
                                Rectangle { Layout.fillWidth: true; implicitHeight: 54; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1; ColumnLayout { anchors.centerIn: parent; spacing: 2; Text { Layout.alignment: Qt.AlignHCenter; text: "Senden (Up)"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) } Text { Layout.alignment: Qt.AlignHCenter; text: win.fmtRate(win.netUpKBs); color: Theme.gold; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 13 + Theme.fontOffset); font.weight: Font.DemiBold } } }
                            }

                            Repeater {
                                model: win.ifaceList
                                Rectangle {
                                    id: niCard; required property var modelData
                                    Layout.fillWidth: true; implicitHeight: 48; radius: Theme.radiusMd; color: Theme.surface; border.color: modelData.up ? Theme.border : Theme.borderSubtle; border.width: 1
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 10
                                        Icon { name: niCard.modelData.kind === "WLAN" ? (niCard.modelData.up ? "wifi" : "wifi-off") : "ethernet"; size: 15; color: niCard.modelData.up ? Theme.accent : Theme.textDim }
                                        ColumnLayout { Layout.fillWidth: true; spacing: 1; Text { text: niCard.modelData.kind; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.DemiBold } Text { text: niCard.modelData.name; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) } }
                                        Text { text: niCard.modelData.ip.length > 0 ? niCard.modelData.ip : (niCard.modelData.up ? "Verbunden" : "Getrennt"); color: niCard.modelData.up ? Theme.accent : Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

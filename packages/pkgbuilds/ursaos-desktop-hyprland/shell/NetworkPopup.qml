// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga NetworkPopup — compact topbar dropdown for active connection,
// live throughput/ping stats, IPv4+IPv6 DNS switcher, optional VPN & Wi-Fi list.
// Polls ONLY while visible (zero background load).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "."

PanelWindow {
    id: popup
    required property var shellRoot

    visible: shellRoot.activePopup === "networkPopup"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusiveZone: -1
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    property real reveal: 0

    // Live connection state
    property string activeIface: ""
    property string activeConnName: ""
    property string activeType: "none"   // "ethernet" | "wifi" | "none"
    property string linkSpeed: ""
    property string ipAddr: "—"
    property string gateway: "—"
    property string pingText: "—"
    property string lossText: "—"
    property string rxRateText: "0 B/s"
    property string txRateText: "0 B/s"
    property string rxTotalText: "0 B"
    property string txTotalText: "0 B"
    property real prevRx: -1
    property real prevTx: -1
    property real prevTs: 0

    // DNS state: "dhcp" | "cloudflare" | "google" | "manual"
    property string dnsMode: "dhcp"
    property string currentDns: ""
    property bool showManualDns: false
    property string statusMsg: ""
    property bool statusError: false

    // Optional VPN connections (shown only when >= 1 profile exists)
    property var vpnList: []

    // Wi-Fi list & inline connect
    property var wifiNetworks: []
    property bool wifiScanning: false
    property string connectSsid: ""
    property bool connectBusy: false
    // Wi-Fi share (QR + password)
    property bool showWifiShare: false
    property string wifiPassword: ""
    property string wifiQrPath: ""

    function loadWifiShare() {
        if (!popup.activeConn || popup.activeType !== "wifi") return;
        if (wifiShareProc.running) return;
        popup.wifiPassword = "";
        popup.wifiQrPath = "";
        popup.showWifiShare = true;
        wifiShareProc.command = [
            "python3", "-c",
            "import json, os, shutil, subprocess, sys, tempfile\n" +
            "conn = sys.argv[1]\n" +
            "r = subprocess.run(['nmcli', '-s', '-g', '802-11-wireless-security.psk', 'connection', 'show', conn], capture_output=True, text=True)\n" +
            "psk = (r.stdout or '').strip()\n" +
            "qr = ''\n" +
            "if psk and shutil.which('qrencode'):\n" +
            "    os.umask(0o077)\n" +
            "    runtime = os.environ.get('XDG_RUNTIME_DIR', '')\n" +
            "    if runtime and os.path.isdir(runtime):\n" +
            "        out = os.path.join(runtime, 'ursaos-wifi-qr.png')\n" +
            "        try:\n" +
            "            if os.path.islink(out): os.unlink(out)\n" +
            "        except OSError: pass\n" +
            "    else:\n" +
            "        fd, out = tempfile.mkstemp(prefix='ursaos-wifi-qr-', suffix='.png')\n" +
            "        os.close(fd)\n" +
            "    esc_s = conn.replace('\\\\', '\\\\\\\\').replace(';', '\\\\;').replace(',', '\\\\,').replace(':', '\\\\:')\n" +
            "    esc_p = psk.replace('\\\\', '\\\\\\\\').replace(';', '\\\\;').replace(',', '\\\\,').replace(':', '\\\\:')\n" +
            "    payload = f'WIFI:T:WPA;S:{esc_s};P:{esc_p};;'\n" +
            "    q = subprocess.run(['qrencode', '-t', 'PNG', '-s', '6', '-m', '2', '-o', out, payload], stderr=subprocess.DEVNULL)\n" +
            "    if q.returncode == 0 and os.path.isfile(out):\n" +
            "        try: os.chmod(out, 0o600)\n" +
            "        except OSError: pass\n" +
            "        qr = out\n" +
            "print(json.dumps({'ok': bool(psk), 'psk': psk, 'qr': qr}))\n",
            popup.activeConn
        ];
        wifiShareProc.running = true;
    }

    function clearWifiShare() {
        var qrToRemove = popup.wifiQrPath;
        popup.showWifiShare = false;
        popup.wifiPassword = "";
        popup.wifiQrPath = "";
        if (qrToRemove) Quickshell.execDetached(["rm", "-f", qrToRemove]);
    }

    Process {
        id: wifiShareProc
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    popup.wifiPassword = String((d && d.psk) || "");
                    popup.wifiQrPath = String((d && d.qr) || "");
                    if (!popup.wifiPassword) popup.setStatus("Kein WLAN-Passwort gefunden.", true);
                } catch (e) {}
            }
        }
    }

    function formatRate(bytesPerSec) {
        if (bytesPerSec < 0) bytesPerSec = 0;
        if (bytesPerSec < 1024) return Math.round(bytesPerSec) + " B/s";
        if (bytesPerSec < 1048576) return (bytesPerSec / 1024).toFixed(1).replace(".", ",") + " KB/s";
        return (bytesPerSec / 1048576).toFixed(1).replace(".", ",") + " MB/s";
    }

    function formatBytes(bytes) {
        if (bytes < 0) bytes = 0;
        if (bytes < 1024) return Math.round(bytes) + " B";
        if (bytes < 1048576) return (bytes / 1024).toFixed(1).replace(".", ",") + " KB";
        if (bytes < 1073741824) return (bytes / 1048576).toFixed(1).replace(".", ",") + " MB";
        return (bytes / 1073741824).toFixed(2).replace(".", ",") + " GB";
    }

    function setStatus(msg, isErr) {
        popup.statusMsg = msg;
        popup.statusError = Boolean(isErr);
        statusClearTimer.restart();
    }

    function copyText(value, label) {
        if (!value || value === "—") return;
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy", "_", value]);
        popup.setStatus(label + " kopiert: " + value, false);
    }

    function refreshStats() {
        if (!statsProc.running) statsProc.running = true;
    }

    function refreshPing() {
        if (!pingProc.running) pingProc.running = true;
    }

    function refreshVpn() {
        if (!vpnProc.running) vpnProc.running = true;
    }

    function refreshWifi(rescan) {
        if (wifiProc.running) return;
        popup.wifiScanning = true;
        wifiProc.command = [
            "python3", "-c",
            "import subprocess, json\n" +
            "cmd = ['nmcli', '-t', '-f', 'ACTIVE,SIGNAL,SECURITY,SSID', 'dev', 'wifi', 'list', '--rescan', '" + (rescan ? "yes" : "no") + "']\n" +
            "out = subprocess.run(cmd, capture_output=True, text=True).stdout\n" +
            "seen = {}; items = []\n" +
            "for line in out.splitlines():\n" +
            "    parts = line.split(':', 3)\n" +
            "    if len(parts) < 4: continue\n" +
            "    active, sig, sec, ssid = parts\n" +
            "    ssid = ssid.strip()\n" +
            "    if not ssid: continue\n" +
            "    try: sig_i = int(sig)\n" +
            "    except ValueError: sig_i = 0\n" +
            "    if ssid in seen:\n" +
            "        if active == 'yes' or sig_i > seen[ssid]['signal']:\n" +
            "            seen[ssid]['active'] = seen[ssid]['active'] or (active == 'yes')\n" +
            "            seen[ssid]['signal'] = max(seen[ssid]['signal'], sig_i)\n" +
            "        continue\n" +
            "    obj = {'ssid': ssid, 'signal': sig_i, 'secure': bool(sec and sec != '--'), 'active': active == 'yes'}\n" +
            "    seen[ssid] = obj; items.append(obj)\n" +
            "items.sort(key=lambda x: (0 if x['active'] else 1, -x['signal'], x['ssid'].lower()))\n" +
            "print(json.dumps(items[:14]))\n"
        ];
        wifiProc.running = true;
    }

    function applyDns(mode, customServers) {
        if (!popup.activeConnName) {
            popup.setStatus("Keine aktive Verbindung.", true);
            return;
        }
        var args;
        if (mode === "dhcp") {
            args = [
                "sh", "-c",
                "nmcli connection modify \"$1\" ipv4.ignore-auto-dns no ipv4.dns \"\" ipv6.ignore-auto-dns no ipv6.dns \"\" && (nmcli device reapply \"$2\" 2>/dev/null || nmcli connection up \"$1\" >/dev/null)",
                "_", popup.activeConnName, popup.activeIface
            ];
        } else {
            var v4 = mode === "cloudflare" ? "1.1.1.1 1.0.0.1"
                   : (mode === "google" ? "8.8.8.8 8.8.4.4" : String(customServers || "").replace(/,/g, " ").trim());
            var v6 = mode === "cloudflare" ? "2606:4700:4700::1111 2606:4700:4700::1001"
                   : (mode === "google" ? "2001:4860:4860::8888 2001:4860:4860::8844" : "");
            if (!v4) {
                popup.setStatus("DNS-Server eingeben (z. B. 1.1.1.1).", true);
                return;
            }
            if (v6) {
                args = [
                    "sh", "-c",
                    "nmcli connection modify \"$1\" ipv4.ignore-auto-dns yes ipv4.dns \"$2\" ipv6.ignore-auto-dns yes ipv6.dns \"$3\" && (nmcli device reapply \"$4\" 2>/dev/null || nmcli connection up \"$1\" >/dev/null)",
                    "_", popup.activeConnName, v4, v6, popup.activeIface
                ];
            } else {
                args = [
                    "sh", "-c",
                    "nmcli connection modify \"$1\" ipv4.ignore-auto-dns yes ipv4.dns \"$2\" ipv6.ignore-auto-dns no ipv6.dns \"\" && (nmcli device reapply \"$3\" 2>/dev/null || nmcli connection up \"$1\" >/dev/null)",
                    "_", popup.activeConnName, v4, popup.activeIface
                ];
            }
        }
        dnsApplyProc.targetMode = mode;
        dnsApplyProc.command = args;
        dnsApplyProc.running = true;
    }

    function connectWifi(ssid, password) {
        if (!ssid || popup.connectBusy) return;
        popup.connectBusy = true;
        popup.setStatus("Verbinde mit " + ssid + " …", false);
        var cmd = ["nmcli", "dev", "wifi", "connect", ssid];
        if (password && password.length > 0) {
            cmd.push("password");
            cmd.push(password);
        }
        wifiConnectProc.command = cmd;
        wifiConnectProc.running = true;
    }

    function disconnectActiveWifi() {
        if (!popup.activeIface || popup.activeType !== "wifi") return;
        popup.setStatus("Trenne WLAN …", false);
        wifiDisconnectProc.command = ["nmcli", "dev", "disconnect", popup.activeIface];
        wifiDisconnectProc.running = true;
    }

    function toggleVpn(name, isActive) {
        popup.setStatus((isActive ? "Trenne " : "Verbinde ") + name + " …", false);
        vpnToggleProc.command = ["nmcli", "connection", isActive ? "down" : "up", name];
        vpnToggleProc.running = true;
    }

    function toggleWifiRadio() {
        var next = popup.shellRoot.wifiEnabled ? "off" : "on";
        Quickshell.execDetached(["nmcli", "radio", "wifi", next]);
        popup.setStatus(next === "on" ? "WLAN aktiviert." : "WLAN deaktiviert.", false);
    }

    onVisibleChanged: {
        if (visible) {
            reveal = 0;
            prevRx = -1;
            prevTx = -1;
            prevTs = 0;
            showManualDns = false;
            connectSsid = "";
            statusMsg = "";
            openAnim.restart();
            refreshStats();
            refreshPing();
            refreshVpn();
            refreshWifi(false);
        }
    }

    NumberAnimation {
        id: openAnim
        target: popup
        property: "reveal"
        from: 0
        to: 1
        duration: Theme.animNormal
        easing.type: Easing.OutCubic
    }

    Timer {
        id: statsTimer
        interval: 2000
        repeat: true
        running: popup.visible
        onTriggered: popup.refreshStats()
    }

    Timer {
        id: pingTimer
        interval: 4000
        repeat: true
        running: popup.visible
        onTriggered: popup.refreshPing()
    }

    Timer {
        id: statusClearTimer
        interval: 3500
        repeat: false
        onTriggered: popup.statusMsg = ""
    }

    // Active interface, IP, gateway, /proc/net/dev counters & DNS mode
    Process {
        id: statsProc
        command: [
            "python3", "-c",
            "import json, os, subprocess, time\n" +
            "res = {'iface': '', 'conn': '', 'type': 'none', 'speed': '', 'ip': '—', 'gw': '—', 'rx': 0, 'tx': 0, 'ts': time.time(), 'dnsMode': 'dhcp', 'dns': ''}\n" +
            "rt = subprocess.run(['ip', '-j', 'route', 'show', 'default'], capture_output=True, text=True).stdout\n" +
            "try:\n" +
            "    routes = json.loads(rt)\n" +
            "    if routes:\n" +
            "        res['iface'] = routes[0].get('dev', '')\n" +
            "        res['gw'] = routes[0].get('gateway', '—')\n" +
            "except Exception: pass\n" +
            "if res['iface']:\n" +
            "    iface = res['iface']\n" +
            "    ip_out = subprocess.run(['ip', '-4', '-j', 'addr', 'show', iface], capture_output=True, text=True).stdout\n" +
            "    try:\n" +
            "        arr = json.loads(ip_out)\n" +
            "        for info in arr[0].get('addr_info', []):\n" +
            "            if info.get('family') == 'inet':\n" +
            "                res['ip'] = info.get('local', '—'); break\n" +
            "    except Exception: pass\n" +
            "    if os.path.isdir(f'/sys/class/net/{iface}/wireless'):\n" +
            "        res['type'] = 'wifi'\n" +
            "    else:\n" +
            "        res['type'] = 'ethernet'\n" +
            "        try:\n" +
            "            sp = int(open(f'/sys/class/net/{iface}/speed').read().strip())\n" +
            "            if sp >= 1000: res['speed'] = f'{sp // 1000} Gbit'\n" +
            "            elif sp > 0: res['speed'] = f'{sp} Mbit'\n" +
            "        except Exception: pass\n" +
            "    try:\n" +
            "        for line in open('/proc/net/dev'):\n" +
            "            if line.strip().startswith(iface + ':'):\n" +
            "                cols = line.split(':', 1)[1].split()\n" +
            "                res['rx'] = int(cols[0]); res['tx'] = int(cols[8]); break\n" +
            "    except Exception: pass\n" +
            "    dev_out = subprocess.run(['nmcli', '-t', '-f', 'GENERAL.CONNECTION', 'device', 'show', iface], capture_output=True, text=True).stdout\n" +
            "    for line in dev_out.splitlines():\n" +
            "        if line.startswith('GENERAL.CONNECTION:'):\n" +
            "            res['conn'] = line.split(':', 1)[1].strip(); break\n" +
            "    if res['conn'] and res['conn'] != '--':\n" +
            "        dns_out = subprocess.run(['nmcli', '-t', '-f', 'ipv4.ignore-auto-dns,ipv4.dns', 'connection', 'show', res['conn']], capture_output=True, text=True).stdout\n" +
            "        ign = False; dns = ''\n" +
            "        for line in dns_out.splitlines():\n" +
            "            if line.startswith('ipv4.ignore-auto-dns:'): ign = line.split(':', 1)[1].strip() == 'yes'\n" +
            "            elif line.startswith('ipv4.dns:'): dns = line.split(':', 1)[1].strip()\n" +
            "        res['dns'] = dns\n" +
            "        if not ign or not dns: res['dnsMode'] = 'dhcp'\n" +
            "        elif '1.1.1.1' in dns: res['dnsMode'] = 'cloudflare'\n" +
            "        elif '8.8.8.8' in dns: res['dnsMode'] = 'google'\n" +
            "        else: res['dnsMode'] = 'manual'\n" +
            "print(json.dumps(res))\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    popup.activeIface = d.iface || "";
                    popup.activeConnName = d.conn || "";
                    popup.activeType = d.type || "none";
                    popup.linkSpeed = d.speed || "";
                    popup.ipAddr = d.ip || "—";
                    popup.gateway = d.gw || "—";
                    popup.rxTotalText = popup.formatBytes(Number(d.rx) || 0);
                    popup.txTotalText = popup.formatBytes(Number(d.tx) || 0);
                    var now = Number(d.ts) || 0;
                    if (popup.prevRx >= 0 && now > popup.prevTs) {
                        var dt = now - popup.prevTs;
                        popup.rxRateText = popup.formatRate((Number(d.rx) - popup.prevRx) / dt);
                        popup.txRateText = popup.formatRate((Number(d.tx) - popup.prevTx) / dt);
                    }
                    popup.prevRx = Number(d.rx) || 0;
                    popup.prevTx = Number(d.tx) || 0;
                    popup.prevTs = now;
                    popup.currentDns = d.dns || "";
                    if (!popup.showManualDns) popup.dnsMode = d.dnsMode || "dhcp";
                } catch (e) {}
            }
        }
    }

    // Locale-safe ping & packet loss against gateway (fallback 1.1.1.1)
    Process {
        id: pingProc
        command: [
            "python3", "-c",
            "import json, os, subprocess\n" +
            "env = dict(os.environ); env['LC_ALL'] = 'C'\n" +
            "gw = ''\n" +
            "try:\n" +
            "    routes = json.loads(subprocess.run(['ip', '-j', 'route', 'show', 'default'], capture_output=True, text=True).stdout)\n" +
            "    if routes: gw = routes[0].get('gateway', '')\n" +
            "except Exception: pass\n" +
            "target = gw or '1.1.1.1'\n" +
            "p = subprocess.run(['ping', '-n', '-c', '1', '-W', '1', target], capture_output=True, text=True, env=env)\n" +
            "rtt = '—'; loss = '100%'\n" +
            "for line in p.stdout.splitlines():\n" +
            "    if 'packet loss' in line:\n" +
            "        for tok in line.split(','):\n" +
            "            tok = tok.strip()\n" +
            "            if 'packet loss' in tok:\n" +
            "                loss = tok.split()[0]\n" +
            "    if 'time=' in line:\n" +
            "        val = line.split('time=', 1)[1].split()[0]\n" +
            "        try:\n" +
            "            ms = float(val)\n" +
            "            rtt = ('<1 ms' if ms < 1.0 else f'{ms:.1f} ms'.replace('.', ','))\n" +
            "        except Exception: rtt = val + ' ms'\n" +
            "print(json.dumps({'rtt': rtt, 'loss': loss}))\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    popup.pingText = d.rtt || "—";
                    popup.lossText = d.loss || "—";
                } catch (e) {}
            }
        }
    }

    // Optional VPN profiles from NetworkManager
    Process {
        id: vpnProc
        command: [
            "python3", "-c",
            "import json, subprocess\n" +
            "out = subprocess.run(['nmcli', '-t', '-f', 'NAME,TYPE,ACTIVE', 'connection', 'show'], capture_output=True, text=True).stdout\n" +
            "items = []\n" +
            "for line in out.splitlines():\n" +
            "    parts = line.split(':')\n" +
            "    if len(parts) >= 3 and parts[1] in ('vpn', 'wireguard'):\n" +
            "        items.append({'name': parts[0], 'type': parts[1], 'active': parts[2] == 'yes'})\n" +
            "print(json.dumps(items))\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try { popup.vpnList = JSON.parse(line); } catch (e) {}
            }
        }
    }

    Process {
        id: wifiProc
        stdout: SplitParser {
            onRead: function(line) {
                try { popup.wifiNetworks = JSON.parse(line); } catch (e) {}
            }
        }
        onExited: popup.wifiScanning = false
    }

    Process {
        id: dnsApplyProc
        property string targetMode: "dhcp"
        onExited: function(code) {
            if (code === 0) {
                popup.dnsMode = targetMode;
                popup.showManualDns = false;
                var label = targetMode === "dhcp" ? "DHCP"
                          : (targetMode === "cloudflare" ? "Cloudflare (IPv4+IPv6)"
                          : (targetMode === "google" ? "Google (IPv4+IPv6)" : "Manuell"));
                popup.setStatus("DNS gesetzt: " + label, false);
                popup.refreshStats();
            } else {
                popup.setStatus("DNS konnte nicht geändert werden.", true);
            }
        }
    }

    Process {
        id: wifiConnectProc
        onExited: function(code) {
            popup.connectBusy = false;
            if (code === 0) {
                popup.connectSsid = "";
                wifiPwInput.text = "";
                popup.setStatus("Verbunden.", false);
                popup.refreshStats();
                popup.refreshPing();
                popup.refreshWifi(false);
            } else {
                popup.setStatus("Verbindung fehlgeschlagen.", true);
            }
        }
    }

    Process {
        id: wifiDisconnectProc
        onExited: function(code) {
            if (code === 0) {
                popup.setStatus("WLAN getrennt.", false);
                popup.refreshStats();
                popup.refreshWifi(false);
            } else {
                popup.setStatus("Trennen fehlgeschlagen.", true);
            }
        }
    }

    Process {
        id: vpnToggleProc
        onExited: function(code) {
            if (code === 0) {
                popup.refreshVpn();
                popup.refreshStats();
            } else {
                popup.setStatus("VPN-Aktion fehlgeschlagen.", true);
            }
        }
    }

    // Click outside to close
    MouseArea {
        anchors.fill: parent
        onClicked: popup.shellRoot.activePopup = ""
    }

    // Main popup card (Taiga §3.14 — aligned cleanly inside right topbar margin)
    Rectangle {
        id: card
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: Theme.barHeight + 6
        anchors.rightMargin: 14
        width: 376
        height: Math.min(contentCol.implicitHeight + 32, popup.height - Theme.barHeight - 24)
        radius: Theme.radiusLg
        color: Theme.bgGlass
        border.color: Theme.border
        border.width: 1
        opacity: popup.reveal
        transform: Translate { y: (1 - popup.reveal) * -8 }

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            id: contentCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 16
            spacing: 14

            // Header: Icon + active link + subtitle + Settings/Network shortcut + Wi-Fi toggle
            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Rectangle {
                    Layout.preferredWidth: 38
                    Layout.preferredHeight: 38
                    radius: Theme.radiusMd
                    color: (popup.activeType !== "none") ? Theme.accent : Theme.surface
                    border.color: (popup.activeType !== "none") ? Theme.accent : Theme.border
                    border.width: 1
                    Icon {
                        anchors.centerIn: parent
                        name: popup.activeType === "wifi" ? "wifi"
                              : (popup.activeType === "ethernet" ? "ethernet" : "wifi-off")
                        size: 18
                        color: (popup.activeType !== "none") ? Theme.accentText : Theme.textDim
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        text: popup.activeType === "ethernet"
                              ? ("Ethernet" + (popup.linkSpeed ? " (" + popup.linkSpeed + ")" : ""))
                              : (popup.activeType === "wifi"
                                 ? (popup.activeConnName || "WLAN")
                                 : "Nicht verbunden")
                        color: Theme.text
                        font.family: Theme.fontSans
                        font.pixelSize: Math.max(8, 13 + Theme.fontOffset)
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    Text {
                        text: popup.activeIface
                              ? (popup.activeIface.toUpperCase() + " · VERBUNDEN")
                              : (popup.shellRoot.wifiEnabled ? "OFFLINE · SUCHE" : "WLAN AUS")
                        color: Theme.textDim
                        font.family: Theme.fontMono
                        font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                    }
                }

                // Jump directly to Settings -> Netzwerk
                Rectangle {
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    radius: Theme.radiusSm
                    color: setMa.containsMouse ? Theme.surfaceHover : Theme.surface
                    border.color: Theme.borderSubtle
                    border.width: 1
                    Icon { anchors.centerIn: parent; name: "gauge"; size: 13; color: Theme.textMuted }
                    MouseArea {
                        id: setMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: popup.shellRoot.activePopup = "settings"
                    }
                }

                // Wi-Fi radio toggle switch
                Rectangle {
                    Layout.preferredWidth: 42
                    Layout.preferredHeight: 24
                    radius: Theme.radiusMd
                    color: popup.shellRoot.wifiEnabled ? Theme.accentSoft : Theme.surface
                    border.color: popup.shellRoot.wifiEnabled ? Theme.accent : Theme.border
                    border.width: 1
                    Behavior on color { ColorAnimation { duration: 150 } }

                    Rectangle {
                        width: 16; height: 16; radius: 8
                        anchors.verticalCenter: parent.verticalCenter
                        x: popup.shellRoot.wifiEnabled ? 21 : 4
                        color: popup.shellRoot.wifiEnabled ? Theme.accent : Theme.textDim
                        Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: popup.toggleWifiRadio()
                    }
                }
            }

            // 2-column live stats grid (click IP or Gateway to copy)
            GridLayout {
                Layout.fillWidth: true
                columns: 4
                columnSpacing: 10
                rowSpacing: 7

                Text { text: "Ping"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                Text { text: popup.pingText; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); horizontalAlignment: Text.AlignRight; Layout.fillWidth: true }
                Text { text: "Paketverlust"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); Layout.leftMargin: 10 }
                Text { text: popup.lossText; color: popup.lossText === "0%" ? Theme.accent : Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); horizontalAlignment: Text.AlignRight; Layout.fillWidth: true }

                Text { text: "Empfangen"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                Text { text: popup.rxRateText; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); horizontalAlignment: Text.AlignRight; Layout.fillWidth: true }
                Text { text: "Senden"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); Layout.leftMargin: 10 }
                Text { text: popup.txRateText; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); horizontalAlignment: Text.AlignRight; Layout.fillWidth: true }

                Text { text: "Geladen"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                Text { text: popup.rxTotalText; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); horizontalAlignment: Text.AlignRight; Layout.fillWidth: true }
                Text { text: "Gesendet"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); Layout.leftMargin: 10 }
                Text { text: popup.txTotalText; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); horizontalAlignment: Text.AlignRight; Layout.fillWidth: true }

                Text { text: "IP-Adresse"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                Text {
                    text: popup.ipAddr
                    color: ipCopyMa.containsMouse ? Theme.accent : Theme.text
                    font.family: Theme.fontMono
                    font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                    horizontalAlignment: Text.AlignRight
                    Layout.fillWidth: true
                    MouseArea {
                        id: ipCopyMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: popup.copyText(popup.ipAddr, "IP-Adresse")
                    }
                }
                Text { text: "Gateway"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); Layout.leftMargin: 10 }
                Text {
                    text: popup.gateway
                    color: gwCopyMa.containsMouse ? Theme.accent : Theme.text
                    font.family: Theme.fontMono
                    font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                    horizontalAlignment: Text.AlignRight
                    Layout.fillWidth: true
                    MouseArea {
                        id: gwCopyMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: popup.copyText(popup.gateway, "Gateway")
                    }
                }
            }

            // Wi-Fi share (QR + Password) for active Wi-Fi connection
            ColumnLayout {
                visible: popup.activeType === "wifi" && popup.activeConn.length > 0
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    radius: Theme.radiusSm
                    color: shareBtnMa.containsMouse ? Theme.surfaceHover : Theme.surface
                    border.color: popup.showWifiShare ? Theme.accent : Theme.borderSubtle
                    border.width: 1
                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6
                        Icon { name: "wifi"; size: 12; color: Theme.accent }
                        Text {
                            text: popup.showWifiShare ? "WLAN-Teilen ausblenden" : "WLAN-Passwort & QR-Code"
                            color: Theme.text
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                            font.weight: Font.Medium
                        }
                    }
                    MouseArea {
                        id: shareBtnMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (popup.showWifiShare) popup.clearWifiShare();
                            else popup.loadWifiShare();
                        }
                    }
                }

                Rectangle {
                    visible: popup.showWifiShare && popup.wifiPassword.length > 0
                    Layout.fillWidth: true
                    implicitHeight: shareInner.implicitHeight + 20
                    radius: Theme.radiusMd
                    color: Theme.surface
                    border.color: Theme.borderSubtle
                    border.width: 1

                    ColumnLayout {
                        id: shareInner
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 8

                        Rectangle {
                            visible: popup.wifiQrPath.length > 0
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 148
                            Layout.preferredHeight: 148
                            radius: Theme.radiusSm
                            color: "#ffffff"
                            Image {
                                anchors.fill: parent
                                anchors.margins: 6
                                source: popup.wifiQrPath.length > 0 ? ("file://" + popup.wifiQrPath) : ""
                                cache: false
                                fillMode: Image.PreserveAspectFit
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text {
                                Layout.fillWidth: true
                                text: popup.wifiPassword
                                color: Theme.text
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                elide: Text.ElideMiddle
                            }
                            Rectangle {
                                Layout.preferredWidth: 74
                                Layout.preferredHeight: 24
                                radius: Theme.radiusSm
                                color: Theme.bg
                                border.color: Theme.border
                                border.width: 1
                                Text { anchors.centerIn: parent; text: "Kopieren"; color: Theme.accent; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: popup.copyText(popup.wifiPassword, "WLAN-Passwort") }
                            }
                        }
                    }
                }
            }

            // Optional VPN section (zero space when no VPN profiles exist)
            Rectangle { visible: popup.vpnList.length > 0; Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }
            ColumnLayout {
                visible: popup.vpnList.length > 0
                Layout.fillWidth: true
                spacing: 6

                Text {
                    text: "VPN"
                    color: Theme.textDim
                    font.family: Theme.fontMono
                    font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                    font.weight: Font.DemiBold
                }

                Repeater {
                    model: popup.vpnList
                    Rectangle {
                        id: vpnRow
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 30
                        radius: Theme.radiusSm
                        color: modelData.active ? Theme.accentSoft : (vpnMa.containsMouse ? Theme.surfaceHover : Theme.surface)
                        border.color: modelData.active ? Theme.accent : Theme.borderSubtle
                        border.width: 1
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 8
                            Icon { name: "lock"; size: 12; color: vpnRow.modelData.active ? Theme.accent : Theme.textMuted }
                            Text {
                                text: vpnRow.modelData.name
                                color: vpnRow.modelData.active ? Theme.accent : Theme.text
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                font.weight: vpnRow.modelData.active ? Font.DemiBold : Font.Normal
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }
                            Text {
                                text: vpnRow.modelData.active ? "Aktiv" : "Verbinden"
                                color: vpnRow.modelData.active ? Theme.accent : Theme.textDim
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                            }
                        }
                        MouseArea {
                            id: vpnMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: popup.toggleVpn(vpnRow.modelData.name, vpnRow.modelData.active)
                        }
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

            // DNS provider segmented selector (IPv4 + IPv6)
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "DNS-ANBIETER"
                    color: Theme.textDim
                    font.family: Theme.fontMono
                    font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                    font.weight: Font.DemiBold
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: [
                            { id: "dhcp", label: "DHCP" },
                            { id: "cloudflare", label: "Cloudflare" },
                            { id: "google", label: "Google" },
                            { id: "manual", label: "Manuell" }
                        ]

                        Rectangle {
                            id: dnsBtn
                            required property var modelData
                            readonly property bool active: popup.dnsMode === modelData.id || (modelData.id === "manual" && popup.showManualDns)
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            radius: Theme.radiusSm
                            color: active ? Theme.accentSoft : (dnsMa.containsMouse ? Theme.surfaceHover : Theme.surface)
                            border.color: active ? Theme.accent : Theme.border
                            border.width: 1
                            Text {
                                anchors.centerIn: parent
                                text: dnsBtn.modelData.label
                                color: dnsBtn.active ? Theme.accent : Theme.textMuted
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                font.weight: dnsBtn.active ? Font.DemiBold : Font.Normal
                            }
                            MouseArea {
                                id: dnsMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (dnsBtn.modelData.id === "manual") {
                                        popup.showManualDns = !popup.showManualDns;
                                        if (popup.showManualDns) manualDnsInput.forceActiveFocus();
                                    } else {
                                        popup.showManualDns = false;
                                        popup.applyDns(dnsBtn.modelData.id, "");
                                    }
                                }
                            }
                        }
                    }
                }

                // Inline manual DNS row
                RowLayout {
                    visible: popup.showManualDns
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 30
                        radius: Theme.radiusSm
                        color: Theme.bg
                        border.color: manualDnsInput.activeFocus ? Theme.accent : Theme.border
                        border.width: 1
                        TextInput {
                            id: manualDnsInput
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.text
                            font.family: Theme.fontMono
                            font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                            text: popup.currentDns
                            clip: true
                            onAccepted: popup.applyDns("manual", manualDnsInput.text)
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: manualDnsInput.text.length === 0
                                text: "z. B. 1.1.1.1 9.9.9.9"
                                color: Theme.textDim
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 62
                        Layout.preferredHeight: 30
                        radius: Theme.radiusSm
                        color: Theme.accent
                        Text { anchors.centerIn: parent; text: "Setzen"; color: Theme.accentText; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: popup.applyDns("manual", manualDnsInput.text)
                        }
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

            // Available Wi-Fi networks
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "WEITERE NETZWERKE"
                        color: Theme.textDim
                        font.family: Theme.fontMono
                        font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                        font.weight: Font.DemiBold
                        Layout.fillWidth: true
                    }
                    Rectangle {
                        width: 22; height: 22; radius: Theme.radiusSm
                        color: scanMa.containsMouse ? Theme.surfaceHover : "transparent"
                        Icon { anchors.centerIn: parent; name: "refresh"; size: 11; color: popup.wifiScanning ? Theme.accent : Theme.textDim }
                        MouseArea {
                            id: scanMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: popup.refreshWifi(true)
                        }
                    }
                }

                // Inline Wi-Fi password row
                RowLayout {
                    visible: popup.connectSsid.length > 0
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 30
                        radius: Theme.radiusSm
                        color: Theme.bg
                        border.color: wifiPwInput.activeFocus ? Theme.accent : Theme.border
                        border.width: 1
                        TextInput {
                            id: wifiPwInput
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            verticalAlignment: TextInput.AlignVCenter
                            echoMode: TextInput.Password
                            color: Theme.text
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                            clip: true
                            onAccepted: popup.connectWifi(popup.connectSsid, wifiPwInput.text)
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: wifiPwInput.text.length === 0
                                text: "Passwort für " + popup.connectSsid
                                color: Theme.textDim
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 74
                        Layout.preferredHeight: 30
                        radius: Theme.radiusSm
                        color: Theme.accent
                        Text { anchors.centerIn: parent; text: "Verbinden"; color: Theme.accentText; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: popup.connectWifi(popup.connectSsid, wifiPwInput.text)
                        }
                    }
                }

                Flickable {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(wifiCol.implicitHeight, 224)
                    contentHeight: wifiCol.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: wifiCol
                        width: parent.width
                        spacing: 2

                        Text {
                            visible: popup.wifiNetworks.length === 0
                            text: popup.wifiScanning ? "Suche Netzwerke …" : "Keine WLAN-Netzwerke gefunden"
                            color: Theme.textDim
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                            Layout.topMargin: 4
                            Layout.bottomMargin: 4
                        }

                        Repeater {
                            model: popup.wifiNetworks
                            Rectangle {
                                id: wRow
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.preferredHeight: 32
                                radius: Theme.radiusSm
                                color: modelData.active ? Theme.accentSoft : (wMa.containsMouse ? Theme.surfaceHover : "transparent")

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 8

                                    Icon {
                                        name: "wifi"
                                        size: 13
                                        color: wRow.modelData.active ? Theme.accent : (wRow.modelData.signal >= 60 ? Theme.text : Theme.textMuted)
                                    }
                                    Text {
                                        text: wRow.modelData.ssid
                                        color: wRow.modelData.active ? Theme.accent : Theme.text
                                        font.family: Theme.fontSans
                                        font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                        font.weight: wRow.modelData.active ? Font.DemiBold : Font.Normal
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                    // Disconnect button on active Wi-Fi
                                    Rectangle {
                                        visible: wRow.modelData.active
                                        width: 60; height: 20; radius: Theme.radiusSm
                                        color: discMa.containsMouse ? Theme.danger : Theme.surface
                                        border.color: discMa.containsMouse ? Theme.danger : Theme.borderSubtle
                                        border.width: 1
                                        Text {
                                            anchors.centerIn: parent
                                            text: "Trennen"
                                            color: discMa.containsMouse ? Theme.text : Theme.textMuted
                                            font.family: Theme.fontSans
                                            font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                        }
                                        MouseArea {
                                            id: discMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: popup.disconnectActiveWifi()
                                        }
                                    }
                                    Icon {
                                        visible: !wRow.modelData.active && wRow.modelData.secure
                                        name: "lock"
                                        size: 11
                                        color: Theme.textDim
                                    }
                                }

                                MouseArea {
                                    id: wMa
                                    anchors.fill: parent
                                    enabled: !wRow.modelData.active
                                    hoverEnabled: true
                                    cursorShape: wRow.modelData.active ? Qt.ArrowCursor : Qt.PointingHandCursor
                                    onClicked: {
                                        if (wRow.modelData.secure) {
                                            popup.connectSsid = wRow.modelData.ssid;
                                            wifiPwInput.text = "";
                                            wifiPwInput.forceActiveFocus();
                                        } else {
                                            popup.connectWifi(wRow.modelData.ssid, "");
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Status line (only when needed)
            Text {
                visible: popup.statusMsg.length > 0
                Layout.fillWidth: true
                text: popup.statusMsg
                color: popup.statusError ? Theme.danger : Theme.accent
                font.family: Theme.fontSans
                font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                elide: Text.ElideRight
            }
        }
    }
}

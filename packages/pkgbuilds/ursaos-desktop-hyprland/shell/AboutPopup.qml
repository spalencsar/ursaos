// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga About — centered linear 2-column system overview matching Settings.qml.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "."

PanelWindow {
    id: popup
    required property var shellRoot

    visible: shellRoot.activePopup === "about"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusiveZone: -1

    property real reveal: 0
    property bool copied: false
    property string activeTab: "overview" // "overview" | "storage" | "network"

    property string sysHost: "—"
    property string sysModel: ""
    property string sysCpu: "—"
    property string sysGpu: "—"
    property string sysMemText: "—"
    property real sysMemRatio: 0
    property string sysSwapText: ""
    property real sysSwapRatio: 0
    property string sysDiskText: "—"
    property real sysDiskRatio: 0
    property string sysDiskFs: ""
    property var sysMounts: []
    property string sysDisplay: "—"
    property string sysKernel: "—"
    property string sysHypr: "—"
    property string sysUptime: "—"
    property string sysUser: "—"
    property bool sysHasBattery: false
    property string sysBatteryText: ""
    property var sysNetIfaces: []
    property string sysGateway: "—"
    property string sysDns: "—"

    function refreshInfo() {
        if (!infoProc.running) {
            infoProc.running = true;
        }
    }

    function pageTitle(id) {
        if (id === "overview") return "Übersicht";
        if (id === "storage") return "Speicher";
        if (id === "network") return "Netzwerk";
        return "Über UrsaOS";
    }

    function copySummary() {
        var lines = [
            "UrsaOS (Taiga)",
            "Gerät: " + (sysModel.length > 0 ? sysModel + " (" + sysHost + ")" : sysHost),
            "Kernel: " + sysKernel,
            "WM: Hyprland " + sysHypr + " · Quickshell",
            "Display: " + sysDisplay,
            "CPU: " + sysCpu,
            "GPU: " + sysGpu,
            "Speicher: " + sysMemText,
            "Festplatte: " + sysDiskText,
            "Laufzeit: " + sysUptime
        ];
        if (sysHasBattery && sysBatteryText.length > 0) {
            lines.push("Akku: " + sysBatteryText);
        }
        if (sysGateway !== "—") {
            lines.push("Gateway: " + sysGateway);
        }
        for (var i = 0; i < sysNetIfaces.length; i++) {
            var iface = sysNetIfaces[i];
            if (iface.ip && iface.ip.length > 0) {
                lines.push(iface.name + " (" + iface.kind + "): " + iface.ip);
            }
        }
        var payload = lines.join("\n").replace(/'/g, "'\\''");
        Quickshell.execDetached(["sh", "-c", "printf '%s' '" + payload + "' | wl-copy"]);
        copied = true;
        copiedTimer.restart();
    }

    onVisibleChanged: {
        if (visible) {
            reveal = 0;
            copied = false;
            openAnim.restart();
            refreshInfo();
        }
    }

    Timer {
        id: copiedTimer
        interval: 1600
        repeat: false
        onTriggered: popup.copied = false
    }

    NumberAnimation {
        id: openAnim
        target: popup
        property: "reveal"
        from: 0
        to: 1
        duration: 150
        easing.type: Easing.OutCubic
    }

    Process {
        id: infoProc
        command: [
            "python3", "-c",
            "import glob, json, os, platform, re, shutil, subprocess, getpass\n" +
            "def run(cmd):\n" +
            "    try: return subprocess.check_output(cmd, stderr=subprocess.DEVNULL, text=True, timeout=2).strip()\n" +
            "    except Exception: return ''\n" +
            "def read_first(path):\n" +
            "    try: return open(path).read().strip()\n" +
            "    except Exception: return ''\n" +
            "out = {}\n" +
            "out['host'] = platform.node() or '—'\n" +
            "out['user'] = getpass.getuser() or '—'\n" +
            "out['kernel'] = platform.release() or '—'\n" +
            "model = read_first('/sys/class/dmi/id/product_name')\n" +
            "if model.lower() in ('', 'to be filled by o.e.m.', 'system product name', 'default string', 'none'):\n" +
            "    model = read_first('/sys/class/dmi/id/product_version')\n" +
            "out['model'] = model if model.lower() not in ('to be filled by o.e.m.', 'default string', 'none') else ''\n" +
            "cpu = '—'\n" +
            "try:\n" +
            "    for line in open('/proc/cpuinfo'):\n" +
            "        if 'model name' in line:\n" +
            "            cpu = line.split(':', 1)[1].strip()\n" +
            "            cpu = re.sub(r'\\(R\\)|\\(TM\\)|CPU|@.*', '', cpu)\n" +
            "            cpu = re.sub(r'\\s+', ' ', cpu).strip()\n" +
            "            break\n" +
            "except Exception: pass\n" +
            "out['cpu'] = cpu\n" +
            "mem_total = mem_avail = swap_total = swap_free = 0\n" +
            "try:\n" +
            "    for line in open('/proc/meminfo'):\n" +
            "        if line.startswith('MemTotal:'): mem_total = int(line.split()[1])\n" +
            "        elif line.startswith('MemAvailable:'): mem_avail = int(line.split()[1])\n" +
            "        elif line.startswith('SwapTotal:'): swap_total = int(line.split()[1])\n" +
            "        elif line.startswith('SwapFree:'): swap_free = int(line.split()[1])\n" +
            "except Exception: pass\n" +
            "if mem_total > 0:\n" +
            "    used = (mem_total - mem_avail) / 1048576.0\n" +
            "    tot = mem_total / 1048576.0\n" +
            "    out['mem_text'] = f'{used:.1f} / {tot:.1f} GB'\n" +
            "    out['mem_ratio'] = max(0.0, min(1.0, (mem_total - mem_avail) / float(mem_total)))\n" +
            "else:\n" +
            "    out['mem_text'] = '—'; out['mem_ratio'] = 0.0\n" +
            "if swap_total > 0:\n" +
            "    sused = (swap_total - swap_free) / 1048576.0\n" +
            "    stot = swap_total / 1048576.0\n" +
            "    out['swap_text'] = f'{sused:.1f} / {stot:.1f} GB'\n" +
            "    out['swap_ratio'] = max(0.0, min(1.0, (swap_total - swap_free) / float(swap_total)))\n" +
            "else:\n" +
            "    out['swap_text'] = ''; out['swap_ratio'] = 0.0\n" +
            "mounts = []; seen_dev = set(); root_fs = ''\n" +
            "try:\n" +
            "    for line in open('/proc/mounts'):\n" +
            "        parts = line.split()\n" +
            "        if len(parts) < 3: continue\n" +
            "        dev, mp, fs = parts[0], parts[1], parts[2]\n" +
            "        if not dev.startswith('/dev/') or dev.startswith('/dev/loop') or dev.startswith('/dev/zram'): continue\n" +
            "        if mp == '/': root_fs = fs\n" +
            "        if fs in ('squashfs', 'iso9660'): continue\n" +
            "        if mp.startswith('/boot') and mp != '/boot': continue\n" +
            "        if dev in seen_dev and mp != '/': continue\n" +
            "        seen_dev.add(dev)\n" +
            "        try:\n" +
            "            du = shutil.disk_usage(mp)\n" +
            "            if du.total < 100 * 1024 * 1024: continue\n" +
            "            mounts.append({'mount': mp, 'fs': fs, 'text': f'{du.used/(1024**3):.0f} / {du.total/(1024**3):.0f} GB', 'ratio': max(0.0, min(1.0, du.used/float(du.total)))})\n" +
            "        except Exception: pass\n" +
            "except Exception: pass\n" +
            "mounts.sort(key=lambda x: (0 if x['mount']=='/' else 1, x['mount']))\n" +
            "out['mounts'] = mounts[:4]; out['disk_fs'] = root_fs\n" +
            "try:\n" +
            "    du = shutil.disk_usage('/')\n" +
            "    out['disk_text'] = f'{du.used/(1024**3):.0f} / {du.total/(1024**3):.0f} GB'\n" +
            "    out['disk_ratio'] = max(0.0, min(1.0, du.used / float(du.total))) if du.total else 0.0\n" +
            "except Exception:\n" +
            "    out['disk_text'] = '—'; out['disk_ratio'] = 0.0\n" +
            "gpu = '—'\n" +
            "for line in run(['lspci']).splitlines():\n" +
            "    if re.search(r'VGA|3D|Display', line):\n" +
            "        g = re.sub(r'\\(rev .*?\\)', '', line.split(':', 2)[-1].strip()).strip()\n" +
            "        vendor = next((v for v in ('Intel', 'AMD', 'NVIDIA') if v.lower() in g.lower()), '')\n" +
            "        bm = re.search(r'\\[([^\\]]+)\\]', g)\n" +
            "        if bm:\n" +
            "            short = bm.group(1).strip()\n" +
            "            gpu = f'{vendor} {short}'.strip() if vendor and vendor.lower() not in short.lower() else short\n" +
            "        else:\n" +
            "            gpu = re.sub(r'\\s+', ' ', g.replace('Corporation', '').replace('Integrated Graphics Controller', '')).strip() or '—'\n" +
            "        break\n" +
            "out['gpu'] = gpu\n" +
            "disp = '—'\n" +
            "try:\n" +
            "    mons = json.loads(run(['hyprctl', 'monitors', '-j']))\n" +
            "    if mons:\n" +
            "        m = next((x for x in mons if x.get('focused')), mons[0])\n" +
            "        rr = int(round(m.get('refreshRate', 0)))\n" +
            "        disp = f\"{m.get('width')} × {m.get('height')}\" + (f' @ {rr} Hz' if rr else '')\n" +
            "except Exception: pass\n" +
            "out['display'] = disp\n" +
            "hv = ''\n" +
            "try:\n" +
            "    hj = json.loads(run(['hyprctl', 'version', '-j']))\n" +
            "    hv = hj.get('tag') or hj.get('version') or ''\n" +
            "except Exception: pass\n" +
            "if not hv:\n" +
            "    m = re.search(r'Hyprland\\s+([0-9.]+)', run(['hyprctl', 'version']))\n" +
            "    if m: hv = m.group(1)\n" +
            "out['hypr'] = hv.lstrip('v') or '—'\n" +
            "try:\n" +
            "    sec = int(float(open('/proc/uptime').read().split()[0]))\n" +
            "    d, sec = divmod(sec, 86400); h, sec = divmod(sec, 3600); m, _ = divmod(sec, 60)\n" +
            "    parts = []\n" +
            "    if d: parts.append(f'{d} T')\n" +
            "    if h: parts.append(f'{h} Std.')\n" +
            "    parts.append(f'{m} Min.')\n" +
            "    out['uptime'] = ' '.join(parts)\n" +
            "except Exception: out['uptime'] = '—'\n" +
            "bats = sorted(glob.glob('/sys/class/power_supply/BAT*'))\n" +
            "if bats:\n" +
            "    b = bats[0]\n" +
            "    full = read_first(b + '/charge_full') or read_first(b + '/energy_full')\n" +
            "    design = read_first(b + '/charge_full_design') or read_first(b + '/energy_full_design')\n" +
            "    cyc = read_first(b + '/cycle_count')\n" +
            "    parts = []\n" +
            "    if full and design and int(design) > 0: parts.append(f'Gesundheit {min(100, int(round(int(full)*100.0/int(design))))}%')\n" +
            "    if cyc and cyc.isdigit() and int(cyc) > 0: parts.append(f'{int(cyc)} Zyklen')\n" +
            "    out['has_battery'] = bool(parts); out['battery_text'] = ' · '.join(parts)\n" +
            "else:\n" +
            "    out['has_battery'] = False; out['battery_text'] = ''\n" +
            "ifaces = []\n" +
            "try:\n" +
            "    for it in json.loads(run(['ip', '-j', 'addr'])):\n" +
            "        nm = it.get('ifname', '')\n" +
            "        if nm == 'lo' or nm.startswith(('docker', 'veth', 'br-', 'virbr')): continue\n" +
            "        kind = 'WLAN' if nm.startswith(('wl', 'wifi')) else ('Ethernet' if nm.startswith(('en', 'eth')) else 'Netzwerk')\n" +
            "        up = it.get('operstate', '').upper() == 'UP'\n" +
            "        ips = [a.get('local') for a in it.get('addr_info', []) if a.get('family') == 'inet']\n" +
            "        ifaces.append({'name': nm, 'kind': kind, 'up': up, 'ip': ips[0] if ips else ''})\n" +
            "except Exception: pass\n" +
            "out['ifaces'] = ifaces[:4]\n" +
            "gw = '—'\n" +
            "try:\n" +
            "    rt = json.loads(run(['ip', '-j', 'route', 'show', 'default']))\n" +
            "    if rt and rt[0].get('gateway'): gw = rt[0]['gateway']\n" +
            "except Exception: pass\n" +
            "out['gateway'] = gw\n" +
            "dns_list = []\n" +
            "try:\n" +
            "    for line in open('/etc/resolv.conf'):\n" +
            "        if line.startswith('nameserver '): dns_list.append(line.split()[1])\n" +
            "except Exception: pass\n" +
            "out['dns'] = ', '.join(dns_list[:2]) if dns_list else '—'\n" +
            "print(json.dumps(out))\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    if (!d) return;
                    popup.sysHost = d.host || "—";
                    popup.sysModel = d.model || "";
                    popup.sysUser = d.user || "—";
                    popup.sysCpu = d.cpu || "—";
                    popup.sysGpu = d.gpu || "—";
                    popup.sysMemText = d.mem_text || "—";
                    popup.sysMemRatio = d.mem_ratio || 0;
                    popup.sysSwapText = d.swap_text || "";
                    popup.sysSwapRatio = d.swap_ratio || 0;
                    popup.sysDiskText = d.disk_text || "—";
                    popup.sysDiskRatio = d.disk_ratio || 0;
                    popup.sysDiskFs = d.disk_fs || "";
                    popup.sysMounts = d.mounts || [];
                    popup.sysDisplay = d.display || "—";
                    popup.sysKernel = d.kernel || "—";
                    popup.sysHypr = d.hypr || "—";
                    popup.sysUptime = d.uptime || "—";
                    popup.sysHasBattery = Boolean(d.has_battery);
                    popup.sysBatteryText = d.battery_text || "";
                    popup.sysNetIfaces = d.ifaces || [];
                    popup.sysGateway = d.gateway || "—";
                    popup.sysDns = d.dns || "—";
                } catch (e) {}
            }
        }
    }

    // Subtle dim backdrop (matches Settings.qml)
    Rectangle {
        anchors.fill: parent
        color: "#48000000"
        opacity: popup.reveal
        MouseArea {
            anchors.fill: parent
            onClicked: popup.shellRoot.activePopup = ""
        }
    }

    // Main centered 2-column window (exact linear style of Settings.qml)
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(720, parent.width - 48)
        height: Math.min(470, parent.height - 64)
        radius: 18
        color: Theme.bgGlass
        border.color: Theme.border
        border.width: 1
        clip: true
        opacity: popup.reveal
        scale: 0.97 + 0.03 * popup.reveal
        transformOrigin: Item.Center

        MouseArea { anchors.fill: parent }

        component SpecRow: Rectangle {
            id: specRow
            property string label: ""
            property string value: ""
            Layout.fillWidth: true
            implicitHeight: 38
            radius: 9
            color: Theme.surface
            border.color: Theme.borderSubtle
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                spacing: 10

                Text {
                    text: specRow.label
                    color: Theme.textDim
                    font.family: Theme.fontSans
                    font.pixelSize: 11
                    Layout.preferredWidth: 92
                }

                Text {
                    text: specRow.value
                    color: Theme.text
                    font.family: Theme.fontSans
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }
        }

        component BarMetric: ColumnLayout {
            id: metric
            property string label: ""
            property string detail: ""
            property string valueText: ""
            property real ratio: 0
            property color barColor: Theme.accent
            Layout.fillWidth: true
            spacing: 5

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Text { text: metric.label; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: 11; font.weight: Font.Medium }
                Text { visible: metric.detail.length > 0; text: metric.detail; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 9 }
                Item { Layout.fillWidth: true }
                Text { text: metric.valueText; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 10 }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 6
                radius: 3
                color: Theme.bg
                Rectangle {
                    height: parent.height
                    width: Math.max(6, parent.width * metric.ratio)
                    radius: 3
                    color: metric.barColor
                    Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                }
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 1
            spacing: 0

            // Left Sidebar (exact match to Settings.qml)
            Rectangle {
                Layout.preferredWidth: 204
                Layout.fillHeight: true
                radius: 17
                color: Theme.bg

                // Square off only right edge next to divider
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

                    // Compact brand identity
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.bottomMargin: 8
                        spacing: 10

                        Rectangle {
                            Layout.preferredWidth: 38
                            Layout.preferredHeight: 38
                            radius: 10
                            color: Theme.surface
                            border.color: Theme.border
                            border.width: 1
                            clip: true

                            Image {
                                anchors.fill: parent
                                anchors.margins: 4
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                mipmap: true
                                source: "file:///usr/share/ursaos/branding/ursaos-logo.png"
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1
                            Text {
                                text: "UrsaOS"
                                color: Theme.text
                                font.family: Theme.fontSans
                                font.pixelSize: 15
                                font.weight: Font.DemiBold
                            }
                            Text {
                                text: "Taiga · " + popup.sysHypr
                                color: Theme.accent
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                            }
                        }
                    }

                    Text {
                        text: "SYSTEMINFO"
                        color: Theme.textDim
                        font.family: Theme.fontSans
                        font.pixelSize: 9
                        font.weight: Font.Bold
                        font.letterSpacing: 0.9
                        Layout.leftMargin: 10
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3

                        Repeater {
                            model: [
                                { id: "overview", label: "Übersicht", icon: "monitor" },
                                { id: "storage", label: "Speicher", icon: "gauge" },
                                { id: "network", label: "Netzwerk", icon: "wifi" }
                            ]

                            Rectangle {
                                id: navItem
                                required property var modelData
                                readonly property bool selected: popup.activeTab === modelData.id
                                Layout.fillWidth: true
                                Layout.preferredHeight: 32
                                radius: 8
                                color: selected ? Theme.surfaceActive : (navMa.containsMouse ? Theme.surface : "transparent")
                                border.color: selected ? Theme.border : "transparent"
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 9

                                    Icon {
                                        name: navItem.modelData.icon
                                        size: 14
                                        color: navItem.selected ? Theme.accent : Theme.textMuted
                                    }

                                    Text {
                                        text: navItem.modelData.label
                                        color: navItem.selected ? Theme.text : Theme.textMuted
                                        font.family: Theme.fontSans
                                        font.pixelSize: 12
                                        font.weight: navItem.selected ? Font.DemiBold : Font.Medium
                                        Layout.fillWidth: true
                                    }
                                }

                                MouseArea {
                                    id: navMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: popup.activeTab = navItem.modelData.id
                                }
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }

                    // Copy action button pinned to sidebar bottom
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 32
                        radius: 8
                        color: popup.copied ? Theme.accentSoft : (copyMa.containsMouse ? Theme.surfaceHover : Theme.surface)
                        border.color: popup.copied ? Theme.accent : Theme.borderSubtle
                        border.width: 1

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 6
                            Icon { name: popup.copied ? "check" : "copy"; size: 12; color: popup.copied ? Theme.accent : Theme.textMuted }
                            Text {
                                text: popup.copied ? "Kopiert" : "Info kopieren"
                                color: popup.copied ? Theme.accent : Theme.text
                                font.family: Theme.fontSans
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }
                        }

                        MouseArea {
                            id: copyMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: popup.copySummary()
                        }
                    }

                    Text {
                        text: popup.sysUser + "@" + popup.sysHost
                        color: Theme.textDim
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        Layout.leftMargin: 4
                    }
                }
            }

            Rectangle { Layout.preferredWidth: 1; Layout.fillHeight: true; color: Theme.borderSubtle }

            // Right Content Area (exact match to Settings.qml)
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

                        Text {
                            text: popup.pageTitle(popup.activeTab)
                            color: Theme.text
                            font.family: Theme.fontSans
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            Layout.fillWidth: true
                        }

                        Rectangle {
                            width: 26; height: 26; radius: 13
                            color: refMa.containsMouse ? Theme.surfaceHover : "transparent"
                            Icon { anchors.centerIn: parent; name: "refresh"; size: 13; color: Theme.textMuted }
                            MouseArea {
                                id: refMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: popup.refreshInfo()
                            }
                        }

                        Rectangle {
                            width: 26; height: 26; radius: 13
                            color: closeMa.containsMouse ? Theme.surfaceHover : "transparent"
                            Icon { anchors.centerIn: parent; name: "close"; size: 14; color: Theme.textMuted }
                            MouseArea {
                                id: closeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: popup.shellRoot.activePopup = ""
                            }
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                // Scrollable Body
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
                        spacing: 8

                        // TAB 1: Übersicht
                        ColumnLayout {
                            visible: popup.activeTab === "overview"
                            Layout.fillWidth: true
                            spacing: 6

                            SpecRow { visible: popup.sysModel.length > 0; label: "Modell"; value: popup.sysModel }
                            SpecRow { label: "Prozessor"; value: popup.sysCpu }
                            SpecRow { label: "Grafik"; value: popup.sysGpu }
                            SpecRow { label: "Display"; value: popup.sysDisplay }
                            SpecRow { label: "Kernel"; value: popup.sysKernel }
                            SpecRow { label: "Laufzeit"; value: popup.sysUptime }
                            SpecRow { visible: popup.sysHasBattery; label: "Akku"; value: popup.sysBatteryText }
                        }

                        // TAB 2: Speicher
                        ColumnLayout {
                            visible: popup.activeTab === "storage"
                            Layout.fillWidth: true
                            spacing: 12

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: ramCol.implicitHeight + 24
                                radius: 11
                                color: Theme.surface
                                border.color: Theme.borderSubtle
                                border.width: 1

                                ColumnLayout {
                                    id: ramCol
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 10

                                    BarMetric { label: "Arbeitsspeicher"; detail: "RAM"; valueText: popup.sysMemText; ratio: popup.sysMemRatio; barColor: Theme.accent }
                                    BarMetric { visible: popup.sysSwapText.length > 0; label: "Auslagerung"; detail: "Swap"; valueText: popup.sysSwapText; ratio: popup.sysSwapRatio; barColor: Theme.textMuted }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: diskCol.implicitHeight + 24
                                radius: 11
                                color: Theme.surface
                                border.color: Theme.borderSubtle
                                border.width: 1

                                ColumnLayout {
                                    id: diskCol
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 10

                                    Repeater {
                                        model: popup.sysMounts
                                        BarMetric {
                                            required property var modelData
                                            label: modelData.mount
                                            detail: modelData.fs
                                            valueText: modelData.text
                                            ratio: modelData.ratio
                                            barColor: Theme.gold
                                        }
                                    }
                                }
                            }
                        }

                        // TAB 3: Netzwerk
                        ColumnLayout {
                            visible: popup.activeTab === "network"
                            Layout.fillWidth: true
                            spacing: 6

                            Repeater {
                                model: popup.sysNetIfaces
                                Rectangle {
                                    id: ifCard
                                    required property var modelData
                                    Layout.fillWidth: true
                                    implicitHeight: 48
                                    radius: 10
                                    color: Theme.surface
                                    border.color: modelData.up ? Theme.border : Theme.borderSubtle
                                    border.width: 1

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 14
                                        anchors.rightMargin: 14
                                        spacing: 10

                                        Icon {
                                            name: ifCard.modelData.kind === "WLAN" ? (ifCard.modelData.up ? "wifi" : "wifi-off") : "ethernet"
                                            size: 15
                                            color: ifCard.modelData.up ? Theme.accent : Theme.textDim
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            Text { text: ifCard.modelData.kind; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: 12; font.weight: Font.DemiBold }
                                            Text { text: ifCard.modelData.name; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 10 }
                                        }

                                        Text {
                                            text: ifCard.modelData.ip.length > 0 ? ifCard.modelData.ip : (ifCard.modelData.up ? "Verbunden" : "Getrennt")
                                            color: ifCard.modelData.up ? Theme.accent : Theme.textDim
                                            font.family: Theme.fontMono
                                            font.pixelSize: 11
                                        }
                                    }
                                }
                            }

                            SpecRow { label: "Hostname"; value: popup.sysHost }
                            SpecRow { label: "Gateway"; value: popup.sysGateway }
                            SpecRow { label: "DNS"; value: popup.sysDns }
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                // Linear bottom action strip
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 48

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 20
                        anchors.rightMargin: 16
                        spacing: 8

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            radius: 8
                            color: setMa.containsMouse ? Theme.surfaceHover : Theme.surface
                            border.color: setMa.containsMouse ? Theme.accent : Theme.borderSubtle
                            border.width: 1

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 6
                                Icon { name: "settings"; size: 12; color: Theme.accent }
                                Text { text: "Einstellungen"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: 11; font.weight: Font.Medium }
                            }
                            MouseArea {
                                id: setMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: popup.shellRoot.togglePopup("settings")
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            radius: 8
                            color: lchMa.containsMouse ? Theme.surfaceHover : Theme.surface
                            border.color: lchMa.containsMouse ? Theme.border : Theme.borderSubtle
                            border.width: 1

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 6
                                Icon { name: "search"; size: 12; color: Theme.textMuted }
                                Text { text: "Launcher"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: 11; font.weight: Font.Medium }
                            }
                            MouseArea {
                                id: lchMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: popup.shellRoot.togglePopup("launcher")
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            radius: 8
                            color: pwrMa.containsMouse ? Theme.dangerSoft : Theme.surface
                            border.color: pwrMa.containsMouse ? Theme.danger : Theme.borderSubtle
                            border.width: 1

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 6
                                Icon { name: "power"; size: 12; color: pwrMa.containsMouse ? Theme.danger : Theme.textMuted }
                                Text { text: "Power"; color: pwrMa.containsMouse ? Theme.danger : Theme.text; font.family: Theme.fontSans; font.pixelSize: 11; font.weight: Font.Medium }
                            }
                            MouseArea {
                                id: pwrMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: popup.shellRoot.togglePopup("power")
                            }
                        }
                    }
                }
            }
        }
    }
}

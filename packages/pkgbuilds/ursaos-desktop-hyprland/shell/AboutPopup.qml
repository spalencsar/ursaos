// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga About — centered linear 2-column OS info window (§3.14):
// Overview, OS & Links, live rendered GitHub Changelog, Licenses & Credits.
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
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    property real reveal: 0
    property bool copied: false
    property string activeTab: "overview" // "overview" | "os" | "changelog" | "credits"

    // System facts
    property string sysOsPretty: "UrsaOS Taiga"
    property string sysOsVersion: "Rolling"
    property string sysHost: "—"
    property string sysModel: ""
    property string sysCpu: "—"
    property string sysGpu: "—"
    property string sysMemText: "—"
    property string sysDisplay: "—"
    property string sysKernel: "—"
    property string sysHypr: "—"
    property string sysQuickshell: "—"
    property string sysQt: "—"
    property string sysTaigaPkg: "—"
    property string sysUptime: "—"
    property string sysUser: "—"
    property bool sysHasBattery: false
    property string sysBatteryText: ""
    property string sysFs: "btrfs"
    property string changelogText: "Lade Changelog von GitHub …"
    property string changelogSource: ""
    property bool changelogLoading: false
    property bool changelogLoadedOnce: false

    readonly property var thirdPartyCredits: [
        { name: "Arch Linux", role: "Basisdistribution & Paketarchiv", license: "GPL / div.", url: "https://archlinux.org" },
        { name: "Hyprland", role: "Wayland-Compositor (Lua-Konfiguration)", license: "BSD-3-Clause", url: "https://hyprland.org" },
        { name: "Quickshell", role: "Reines QML-Desktop-Shell-Framework", license: "LGPL-3.0", url: "https://quickshell.outfoxxed.me" },
        { name: "Qt 6", role: "UI- & Grafik-Toolkit", license: "LGPL-3.0 / GPL-3.0", url: "https://www.qt.io" },
        { name: "Limine", role: "UEFI-Bootloader mit Snapshot-Integration", license: "BSD-2-Clause", url: "https://limine-bootloader.org" },
        { name: "Btrfs & Snapper", role: "Dateisystem, Snapshots & snap-pac", license: "GPL-2.0", url: "http://snapper.io" },
        { name: "paru", role: "Optionaler AUR-Helper", license: "GPL-3.0", url: "https://github.com/Morganamilo/paru" },
        { name: "gum (Charmbracelet)", role: "Interaktive Offline-Installer-TUI", license: "MIT", url: "https://github.com/charmbracelet/gum" },
        { name: "Papirus-Dark", role: "Standard-Icon-Theme (folder-teal)", license: "GPL-3.0", url: "https://github.com/PapirusDevelopmentTeam/papirus-icon-theme" },
        { name: "Open-Meteo", role: "Wetter-, Radar- & Luftqualitätsdaten", license: "CC BY 4.0", url: "https://open-meteo.com" },
        { name: "NetworkManager", role: "Netzwerk-, WLAN- & VPN-Verwaltung", license: "GPL-2.0", url: "https://networkmanager.dev" },
        { name: "PipeWire", role: "Audio- & Medien-Routing", license: "MIT", url: "https://pipewire.org" },
        { name: "SDDM", role: "Display- & Login-Manager", license: "GPL-2.0", url: "https://github.com/sddm/sddm" },
        { name: "Inter / Fira Code / Noto", role: "System- & Monospace-Typografie", license: "SIL OFL 1.1", url: "https://github.com/tonsky/FiraCode" },
        { name: "Wayland / grim / wl-clipboard", role: "Protokoll, Screenshots & Zwischenablage", license: "MIT / BSD", url: "https://wayland.freedesktop.org" }
    ]

    function escapeHtml(s) {
        return String(s || "")
            .replace(/&/g, "&amp;")
            .replace(/</g, "&lt;")
            .replace(/>/g, "&gt;")
            .replace(/"/g, "&quot;");
    }

    function inlineMdToHtml(s) {
        var out = escapeHtml(s);
        // Inline links [label](url)
        out = out.replace(/\[([^\]]+)\]\((https?:\/\/[^)]+)\)/g,
            '<a href="$2" style="color:' + Theme.accent + ';text-decoration:none;">$1</a>');
        // Bold **text**
        out = out.replace(/\*\*([^*]+)\*\*/g, '<b style="color:' + Theme.text + ';">$1</b>');
        // Inline code `code`
        out = out.replace(/`([^`]+)`/g,
            '<span style="font-family:\'' + Theme.fontMono + '\';color:' + Theme.accent + ';">$1</span>');
        return out;
    }

    function formatChangelogHtml(md) {
        if (!md) return "";
        var lines = String(md).split(/\r?\n/);
        var html = [];
        for (var i = 0; i < lines.length; i++) {
            var line = lines[i];
            var trimmed = line.trim();
            if (trimmed.length === 0) {
                html.push('<div style="height:6px;"></div>');
                continue;
            }
            if (trimmed.indexOf("### ") === 0) {
                html.push('<div style="margin-top:8px;margin-bottom:3px;font-size:11px;font-weight:600;color:' + Theme.accent + ';letter-spacing:0.4px;">' +
                          inlineMdToHtml(trimmed.slice(4)) + '</div>');
            } else if (trimmed.indexOf("## ") === 0) {
                html.push('<div style="margin-top:14px;margin-bottom:4px;font-size:13px;font-weight:600;color:' + Theme.text + ';">' +
                          inlineMdToHtml(trimmed.slice(3)) + '</div>');
            } else if (trimmed.indexOf("# ") === 0) {
                html.push('<div style="margin-bottom:4px;font-size:14px;font-weight:600;color:' + Theme.text + ';">' +
                          inlineMdToHtml(trimmed.slice(2)) + '</div>');
            } else if (trimmed.indexOf("> ") === 0) {
                html.push('<div style="margin:4px 0;color:' + Theme.textDim + ';font-size:10px;font-style:italic;">' +
                          inlineMdToHtml(trimmed.slice(2)) + '</div>');
            } else if (trimmed.indexOf("- ") === 0 || trimmed.indexOf("* ") === 0) {
                // Collect wrapped continuation lines
                var itemText = trimmed.slice(2);
                while (i + 1 < lines.length && lines[i + 1].match(/^\s{2,}\S/)) {
                    i++;
                    itemText += " " + lines[i].trim();
                }
                html.push('<div style="margin:3px 0;padding-left:2px;font-size:11px;line-height:1.45;color:' + Theme.textMuted + ';">' +
                          '<span style="color:' + Theme.accent + ';">•</span>&nbsp;&nbsp;' + inlineMdToHtml(itemText) + '</div>');
            } else {
                html.push('<div style="margin:3px 0;font-size:11px;line-height:1.45;color:' + Theme.textMuted + ';">' +
                          inlineMdToHtml(trimmed) + '</div>');
            }
        }
        return html.join("");
    }

    function refreshInfo() {
        if (!infoProc.running) infoProc.running = true;
    }

    function refreshChangelog() {
        if (changelogProc.running) return;
        changelogLoading = true;
        changelogProc.running = true;
    }

    onActiveTabChanged: {
        if (activeTab === "changelog" && !changelogLoadedOnce) {
            refreshChangelog();
        }
    }

    function pageTitle(id) {
        if (id === "overview") return "Übersicht";
        if (id === "os") return "Betriebssystem";
        if (id === "changelog") return "Changelog";
        if (id === "credits") return "Lizenzen & Credits";
        return "Über UrsaOS";
    }

    function openUrl(url) {
        if (!url) return;
        Quickshell.execDetached(["xdg-open", url]);
    }

    function copySummary() {
        var lines = [
            "OS: " + sysOsPretty + " (" + sysOsVersion + ")",
            "Creator: Sebastian Palencsar (spalencsar)",
            "Taiga-Shell: ursaos-desktop-hyprland " + sysTaigaPkg,
            "Desktop: Hyprland " + sysHypr + " · Quickshell " + sysQuickshell + " · Qt " + sysQt,
            "Gerät: " + (sysModel.length > 0 ? sysModel + " (" + sysHost + ")" : sysHost),
            "Kernel: " + sysKernel,
            "Display: " + sysDisplay,
            "CPU: " + sysCpu,
            "GPU: " + sysGpu,
            "Speicher: " + sysMemText,
            "Dateisystem: " + sysFs.toUpperCase(),
            "Laufzeit: " + sysUptime
        ];
        if (sysHasBattery && sysBatteryText.length > 0) {
            lines.push("Akku: " + sysBatteryText);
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
            Qt.callLater(function() { keyScope.forceActiveFocus(); });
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
            "import glob, json, os, platform, re, subprocess, getpass\n" +
            "def run(cmd):\n" +
            "    try: return subprocess.check_output(cmd, stderr=subprocess.DEVNULL, text=True, timeout=2).strip()\n" +
            "    except Exception: return ''\n" +
            "def read_first(path):\n" +
            "    try: return open(path, encoding='utf-8').read().strip()\n" +
            "    except Exception: return ''\n" +
            "out = {}\n" +
            "osr = {}\n" +
            "for p in ('/etc/os-release', '/usr/lib/os-release'):\n" +
            "    if os.path.exists(p):\n" +
            "        for line in open(p, encoding='utf-8'):\n" +
            "            line = line.strip()\n" +
            "            if '=' in line and not line.startswith('#'):\n" +
            "                k, v = line.split('=', 1)\n" +
            "                osr[k] = v.strip().strip('\"')\n" +
            "        break\n" +
            "out['os_pretty'] = osr.get('PRETTY_NAME') or 'UrsaOS Taiga'\n" +
            "out['os_version'] = osr.get('VERSION_ID') or osr.get('BUILD_ID') or 'Rolling'\n" +
            "out['host'] = platform.node() or '—'\n" +
            "out['user'] = getpass.getuser() or '—'\n" +
            "out['kernel'] = platform.release() or '—'\n" +
            "pkgs = {}\n" +
            "for line in run(['pacman', '-Q', 'ursaos-desktop-hyprland', 'quickshell', 'qt6-base']).splitlines():\n" +
            "    parts = line.split()\n" +
            "    if len(parts) >= 2: pkgs[parts[0]] = parts[1]\n" +
            "out['taiga_pkg'] = pkgs.get('ursaos-desktop-hyprland', '—')\n" +
            "out['quickshell'] = pkgs.get('quickshell', '—')\n" +
            "out['qt'] = pkgs.get('qt6-base', '—')\n" +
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
            "mem_total = mem_avail = 0\n" +
            "try:\n" +
            "    for line in open('/proc/meminfo'):\n" +
            "        if line.startswith('MemTotal:'): mem_total = int(line.split()[1])\n" +
            "        elif line.startswith('MemAvailable:'): mem_avail = int(line.split()[1])\n" +
            "except Exception: pass\n" +
            "if mem_total > 0:\n" +
            "    used = (mem_total - mem_avail) / 1048576.0\n" +
            "    tot = mem_total / 1048576.0\n" +
            "    out['mem_text'] = f'{used:.1f} / {tot:.1f} GB'\n" +
            "else:\n" +
            "    out['mem_text'] = '—'\n" +
            "root_fs = 'btrfs'\n" +
            "try:\n" +
            "    for line in open('/proc/mounts'):\n" +
            "        parts = line.split()\n" +
            "        if len(parts) >= 3 and parts[1] == '/':\n" +
            "            root_fs = parts[2]; break\n" +
            "except Exception: pass\n" +
            "out['fs'] = root_fs\n" +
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
            "print(json.dumps(out))\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    if (!d) return;
                    popup.sysOsPretty = d.os_pretty || "UrsaOS Taiga";
                    popup.sysOsVersion = d.os_version || "Rolling";
                    popup.sysHost = d.host || "—";
                    popup.sysModel = d.model || "";
                    popup.sysUser = d.user || "—";
                    popup.sysCpu = d.cpu || "—";
                    popup.sysGpu = d.gpu || "—";
                    popup.sysMemText = d.mem_text || "—";
                    popup.sysFs = d.fs || "btrfs";
                    popup.sysDisplay = d.display || "—";
                    popup.sysKernel = d.kernel || "—";
                    popup.sysHypr = d.hypr || "—";
                    popup.sysQuickshell = d.quickshell || "—";
                    popup.sysQt = d.qt || "—";
                    popup.sysTaigaPkg = d.taiga_pkg || "—";
                    popup.sysUptime = d.uptime || "—";
                    popup.sysHasBattery = Boolean(d.has_battery);
                    popup.sysBatteryText = d.battery_text || "";
                } catch (e) {}
            }
        }
    }

    Process {
        id: changelogProc
        command: [
            "python3", "-c",
            "import json, os, urllib.request\n" +
            "url = 'https://raw.githubusercontent.com/spalencsar/ursaos/main/CHANGELOG.md'\n" +
            "cache = os.path.expanduser('~/.local/state/ursaos/changelog.md')\n" +
            "src = ''\n" +
            "txt = ''\n" +
            "try:\n" +
            "    req = urllib.request.Request(url, headers={'User-Agent': 'UrsaOS-Taiga/0.1'})\n" +
            "    txt = urllib.request.urlopen(req, timeout=6).read().decode('utf-8').strip()\n" +
            "    if txt:\n" +
            "        os.makedirs(os.path.dirname(cache), exist_ok=True)\n" +
            "        tmp = cache + '.tmp'\n" +
            "        open(tmp, 'w', encoding='utf-8').write(txt)\n" +
            "        os.replace(tmp, cache)\n" +
            "        src = 'GitHub (live)'\n" +
            "except Exception:\n" +
            "    pass\n" +
            "if not txt and os.path.exists(cache):\n" +
            "    try:\n" +
            "        txt = open(cache, encoding='utf-8').read().strip()\n" +
            "        if txt: src = 'Cache (offline)'\n" +
            "    except Exception:\n" +
            "        pass\n" +
            "if not txt:\n" +
            "    txt = 'Changelog konnte gerade nicht von GitHub geladen werden.\\n\\n[Auf GitHub öffnen](https://github.com/spalencsar/ursaos/blob/main/CHANGELOG.md)'\n" +
            "    src = 'Offline'\n" +
            "print(json.dumps({'source': src, 'text': txt}))\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    if (!d) return;
                    popup.changelogSource = d.source || "";
                    popup.changelogText = d.text || "";
                    popup.changelogLoadedOnce = true;
                } catch (e) {}
            }
        }
        onExited: popup.changelogLoading = false
    }

    // Subtle dim backdrop
    Rectangle {
        anchors.fill: parent
        color: "#48000000"
        opacity: popup.reveal
        MouseArea {
            anchors.fill: parent
            onClicked: popup.shellRoot.activePopup = ""
        }
    }

    Item {
        id: keyScope
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: popup.shellRoot.activePopup = ""
    }

    // Main centered 2-column window (§3.14)
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(732, parent.width - 48)
        height: Math.min(508, parent.height - 64)
        radius: Theme.radiusLg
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
            implicitHeight: 34
            radius: 9
            color: Theme.surface
            border.color: Theme.borderSubtle
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 13
                anchors.rightMargin: 13
                spacing: 10

                Text {
                    text: specRow.label
                    color: Theme.textDim
                    font.family: Theme.fontSans
                    font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                    Layout.preferredWidth: 112
                }

                Text {
                    text: specRow.value
                    color: Theme.text
                    font.family: Theme.fontSans
                    font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                    font.weight: Font.Medium
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }
        }

        component LinkBtn: Rectangle {
            id: linkBtn
            property string iconName: "globe"
            property string label: ""
            property string url: ""
            signal triggered()
            Layout.fillWidth: true
            Layout.preferredHeight: 32
            radius: 9
            color: linkMa.containsMouse ? Theme.surfaceHover : Theme.surface
            border.color: linkMa.containsMouse ? Theme.accent : Theme.borderSubtle
            border.width: 1

            RowLayout {
                anchors.centerIn: parent
                spacing: 6
                Icon { name: linkBtn.iconName; size: 12; color: linkMa.containsMouse ? Theme.accent : Theme.textMuted }
                Text {
                    text: linkBtn.label
                    color: Theme.text
                    font.family: Theme.fontSans
                    font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                    font.weight: Font.Medium
                }
            }

            MouseArea {
                id: linkMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (linkBtn.url.length > 0) popup.openUrl(linkBtn.url);
                    else linkBtn.triggered();
                }
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 1
            spacing: 0

            // Left Sidebar (§3.14)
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
                    spacing: 6

                    // Brand identity
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.bottomMargin: 8
                        spacing: 10

                        Rectangle {
                            Layout.preferredWidth: 38
                            Layout.preferredHeight: 38
                            radius: Theme.radiusMd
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
                                font.pixelSize: Math.max(8, 14 + Theme.fontOffset)
                                font.weight: Font.DemiBold
                            }
                            Text {
                                text: "Taiga · " + (popup.sysHypr !== "—" ? popup.sysHypr : "Rolling")
                                color: Theme.accent
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                            }
                        }
                    }

                    Text {
                        text: "ÜBER URSAOS"
                        color: Theme.textDim
                        font.family: Theme.fontSans
                        font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                        font.weight: Font.DemiBold
                        font.letterSpacing: 1.0
                        Layout.leftMargin: 8
                        Layout.bottomMargin: 2
                    }

                    Repeater {
                        model: [
                            { id: "overview",  label: "Übersicht",          icon: "monitor" },
                            { id: "os",        label: "Betriebssystem",     icon: "command" },
                            { id: "changelog", label: "Changelog",          icon: "clock"   },
                            { id: "credits",   label: "Lizenzen & Credits", icon: "shield"  }
                        ]

                        Rectangle {
                            id: navItem
                            required property var modelData
                            readonly property bool active: popup.activeTab === navItem.modelData.id
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            radius: 9
                            color: active ? Theme.surfaceActive : (navMa.containsMouse ? Theme.surfaceHover : "transparent")

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 9
                                Icon {
                                    name: navItem.modelData.icon
                                    size: 14
                                    color: navItem.active ? Theme.accent : Theme.textMuted
                                }
                                Text {
                                    text: navItem.modelData.label
                                    color: navItem.active ? Theme.text : Theme.textMuted
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                    font.weight: navItem.active ? Font.DemiBold : Font.Normal
                                    elide: Text.ElideRight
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

                    Item { Layout.fillHeight: true }

                    // Copy Summary button (for GitHub bug reports)
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 32
                        radius: Theme.radiusSm
                        color: copyMa.containsMouse ? Theme.surfaceHover : Theme.surface
                        border.color: popup.copied ? Theme.accent : Theme.borderSubtle
                        border.width: 1

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 6
                            Icon {
                                name: popup.copied ? "check" : "copy"
                                size: 12
                                color: popup.copied ? Theme.accent : Theme.textMuted
                            }
                            Text {
                                text: popup.copied ? "Kopiert" : "Info kopieren"
                                color: popup.copied ? Theme.accent : Theme.textMuted
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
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
                        text: "von Sebastian Palencsar"
                        color: Theme.textDim
                        font.family: Theme.fontSans
                        font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                        Layout.leftMargin: 4
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }
            }

            // 1px vertical divider (§3.14)
            Rectangle {
                Layout.preferredWidth: 1
                Layout.fillHeight: true
                color: Theme.borderSubtle
            }

            // Right Content Area
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // 52px header with flush-right circular close button
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 52

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 20
                        anchors.rightMargin: 16
                        spacing: 8

                        Text {
                            text: popup.pageTitle(popup.activeTab)
                            color: Theme.text
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 15 + Theme.fontOffset)
                            font.weight: Font.DemiBold
                            Layout.fillWidth: true
                        }

                        Text {
                            visible: popup.activeTab === "changelog" && popup.changelogSource.length > 0
                            text: popup.changelogLoading ? "Aktualisiere …" : popup.changelogSource
                            color: Theme.textDim
                            font.family: Theme.fontMono
                            font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                        }

                        Rectangle {
                            visible: popup.activeTab === "changelog"
                            width: 26; height: 26; radius: 13
                            color: clRefMa.containsMouse ? Theme.surfaceHover : "transparent"
                            Icon { anchors.centerIn: parent; name: "refresh"; size: 13; color: popup.changelogLoading ? Theme.accent : Theme.textMuted }
                            MouseArea {
                                id: clRefMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: popup.refreshChangelog()
                            }
                        }

                        Rectangle {
                            width: 26; height: 26; radius: 13
                            color: closeMa.containsMouse ? Theme.surfaceHover : "transparent"
                            Icon { anchors.centerIn: parent; name: "close"; size: 13; color: Theme.textMuted }
                            MouseArea {
                                id: closeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: popup.shellRoot.activePopup = ""
                            }
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                // Body pages
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    // === TAB 1: Übersicht ===
                    ColumnLayout {
                        visible: popup.activeTab === "overview"
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 6

                        SpecRow { label: "Gerät"; value: popup.sysModel.length > 0 ? popup.sysModel : popup.sysHost }
                        SpecRow { label: "Prozessor"; value: popup.sysCpu }
                        SpecRow { label: "Grafik"; value: popup.sysGpu }
                        SpecRow { label: "Arbeitsspeicher"; value: popup.sysMemText }
                        SpecRow { label: "Display"; value: popup.sysDisplay }
                        SpecRow { label: "Kernel"; value: popup.sysKernel }
                        SpecRow {
                            label: "Desktop"
                            value: "Hyprland " + popup.sysHypr + " · QS " + popup.sysQuickshell + " · Qt " + popup.sysQt
                        }
                        SpecRow { label: "Laufzeit"; value: popup.sysUptime }
                        SpecRow { visible: popup.sysHasBattery; label: "Akku"; value: popup.sysBatteryText }

                        Item { Layout.fillHeight: true; Layout.minimumHeight: 8 }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.topMargin: 4
                            spacing: 8

                            LinkBtn {
                                iconName: "refresh"
                                label: "Updates"
                                onTriggered: { popup.shellRoot.packagesSource = "updates"; popup.shellRoot.activePopup = "packages"; }
                            }
                            LinkBtn {
                                iconName: "settings"
                                label: "Einstellungen"
                                onTriggered: popup.shellRoot.activePopup = "settings"
                            }
                            LinkBtn {
                                iconName: "search"
                                label: "Launcher"
                                onTriggered: popup.shellRoot.activePopup = "launcher"
                            }
                            LinkBtn {
                                iconName: "power"
                                label: "Power"
                                onTriggered: popup.shellRoot.activePopup = "power"
                            }
                        }
                    }

                    // === TAB 2: Betriebssystem ===
                    ColumnLayout {
                        visible: popup.activeTab === "os"
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 6

                        SpecRow { label: "Edition"; value: popup.sysOsPretty }
                        SpecRow { label: "Version / Stand"; value: popup.sysOsVersion + " (Rolling Release)" }
                        SpecRow { label: "Taiga-Shell"; value: "ursaos-desktop-hyprland " + popup.sysTaigaPkg }
                        SpecRow { label: "Creator / Autor"; value: "Sebastian Palencsar (spalencsar)" }
                        SpecRow { label: "Basis"; value: "Arch Linux · x86_64 · UEFI" }
                        SpecRow { label: "Bootloader"; value: "Limine (Snapshots im Bootmenü)" }
                        SpecRow { label: "Dateisystem"; value: popup.sysFs.toUpperCase() + " · Snapper + snap-pac" }
                        SpecRow { label: "Pakete"; value: "pacman · paru (AUR optional)" }
                        SpecRow { label: "Lizenz"; value: "GPL-3.0-or-later" }

                        Item { Layout.fillHeight: true; Layout.minimumHeight: 8 }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.topMargin: 4
                            spacing: 8
                            LinkBtn { iconName: "globe"; label: "ursaos.dev"; url: "https://ursaos.dev" }
                            LinkBtn { iconName: "command"; label: "Doku"; url: "https://ursaos.dev/docs" }
                            LinkBtn { iconName: "terminal"; label: "GitHub"; url: "https://github.com/spalencsar/ursaos" }
                            LinkBtn { iconName: "shield"; label: "Issue"; url: "https://github.com/spalencsar/ursaos/issues" }
                        }
                    }

                    // === TAB 3: Changelog (live rendered Markdown from GitHub) ===
                    Flickable {
                        visible: popup.activeTab === "changelog"
                        anchors.fill: parent
                        anchors.margins: 18
                        clip: true
                        interactive: true
                        flickableDirection: Flickable.VerticalFlick
                        boundsBehavior: Flickable.StopAtBounds
                        contentWidth: width
                        contentHeight: clText.implicitHeight + 16

                        Text {
                            id: clText
                            width: parent.width
                            textFormat: Text.RichText
                            text: popup.formatChangelogHtml(popup.changelogText)
                            color: Theme.textMuted
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                            wrapMode: Text.WordWrap
                            onLinkActivated: function(link) { popup.openUrl(link); }
                        }
                    }

                    // === TAB 4: Lizenzen & Credits (clickable links) ===
                    Flickable {
                        visible: popup.activeTab === "credits"
                        anchors.fill: parent
                        anchors.margins: 18
                        clip: true
                        interactive: true
                        flickableDirection: Flickable.VerticalFlick
                        boundsBehavior: Flickable.StopAtBounds
                        contentWidth: width
                        contentHeight: creditsCol.implicitHeight + 16

                        ColumnLayout {
                            id: creditsCol
                            width: parent.width
                            spacing: 6

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: ownerCol.implicitHeight + 20
                                radius: Theme.radiusMd
                                color: Theme.surface
                                border.color: Theme.accent
                                border.width: 1

                                ColumnLayout {
                                    id: ownerCol
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    spacing: 3

                                    Text {
                                        text: "UrsaOS Taiga · Lizenz GPL-3.0-or-later"
                                        color: Theme.text
                                        font.family: Theme.fontSans
                                        font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                        font.weight: Font.DemiBold
                                    }
                                    Text {
                                        text: "Erstellt und gepflegt von Sebastian Palencsar (spalencsar). Alle eigenen Shell-, Installer- und Konfigurationsteile stehen unter GPL-3.0-or-later."
                                        color: Theme.textMuted
                                        font.family: Theme.fontSans
                                        font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                        wrapMode: Text.WordWrap
                                        Layout.fillWidth: true
                                    }
                                }
                            }

                            Text {
                                text: "VERWENDETE OPEN-SOURCE-PROJEKTE & DATENQUELLEN"
                                color: Theme.textDim
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                font.letterSpacing: 0.6
                                Layout.topMargin: 6
                                Layout.bottomMargin: 2
                            }

                            Repeater {
                                model: popup.thirdPartyCredits

                                Rectangle {
                                    id: credRow
                                    required property var modelData
                                    Layout.fillWidth: true
                                    implicitHeight: 38
                                    radius: Theme.radiusSm
                                    color: credMa.containsMouse ? Theme.surfaceHover : Theme.surface
                                    border.color: credMa.containsMouse ? Theme.accent : Theme.borderSubtle
                                    border.width: 1

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 10
                                        spacing: 10

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            Text {
                                                text: credRow.modelData.name
                                                color: Theme.text
                                                font.family: Theme.fontSans
                                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                                font.weight: Font.Medium
                                            }
                                            Text {
                                                text: credRow.modelData.role
                                                color: Theme.textDim
                                                font.family: Theme.fontSans
                                                font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                            }
                                        }

                                        Text {
                                            text: credRow.modelData.license
                                            color: Theme.accent
                                            font.family: Theme.fontMono
                                            font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                        }

                                        Icon {
                                            name: "chevron-right"
                                            size: 11
                                            color: credMa.containsMouse ? Theme.accent : Theme.textDim
                                        }
                                    }

                                    MouseArea {
                                        id: credMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: popup.openUrl(credRow.modelData.url)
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

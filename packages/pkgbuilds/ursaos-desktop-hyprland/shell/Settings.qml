// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Settings — tileable 2-column system settings FloatingWindow.
import QtQuick
import QtQuick.Dialogs
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "."

FloatingWindow {
    id: win
    required property var shellRoot

    title: "Einstellungen"
    implicitWidth: 820
    implicitHeight: 580
    minimumSize: Qt.size(620, 440)
    visible: shellRoot.settingsOpen
    color: Theme.bgGlass

    onClosed: win.shellRoot.settingsOpen = false

    property real reveal: 0
    property string activePage: "network" // "network" | "users" | "audio"
    property string statusMsg: ""
    property bool statusError: false

    // --- Network state ---
    property var netIfaces: []
    property var netProfiles: []
    property var wifiNetworks: []
    property string selectedProfile: ""
    property string editMethod: "auto" // "auto" | "manual"
    property string editIp: ""
    property string editGateway: ""
    property string editDns: ""
    property bool editAutoconnect: true
    property string wifiConnectSsid: ""
    property bool wifiScanning: false
    property string pendingVpnType: ""

    // --- Users state ---
    property var userList: []
    property string currentUser: ""
    property bool hasPolkitAgent: false
    property string selectedUser: ""
    property bool showNewUserForm: false
    property string avatarTargetUser: ""
    property int avatarVersion: 0

    // --- Audio state ---
    property var audioSinks: []
    property var audioSources: []

    // --- Bluetooth state ---
    property bool btPowered: false
    property bool btScanning: false
    property var btPaired: []
    property var btFound: []

    // --- Displays state ---
    property var displayList: []

    // --- Input state ---
    property string inputLayout: "de"
    property bool inputNaturalScroll: true
    property bool inputTapToClick: true
    property real inputSensitivity: 0.0

    // --- Power & System state ---
    property string pwrProfile: "balanced"
    property bool pwrHasBattery: false
    property int pwrPercent: 0
    property string pwrState: ""
    property string pwrHealth: ""
    property string sysPkgCount: "—"
    property string sysKernel: "—"
    property string sysHost: "—"
    property string sysUpdatesText: "Noch nicht geprüft"
    property bool sysCheckingUpdates: false
    property var wallpaperList: [
        "/usr/share/ursaos/shell/wallpaper/taiga.png",
        "/usr/share/ursaos/shell/wallpaper/polar.png",
        "/usr/share/ursaos/shell/wallpaper/obsidian.png",
        "/usr/share/ursaos/shell/wallpaper/nordic.png"
    ]
    property string navQuery: ""
    property int hyprGaps: 6
    property string tzName: "Europe/Berlin"
    property bool ntpEnabled: true
    property var defaultApps: []

    readonly property var allNavItems: [
        { section: "VERBINDUNG" },
        { id: "network", label: "Netzwerk & VPN", icon: "wifi" },
        { id: "bluetooth", label: "Bluetooth", icon: "bluetooth" },
        { section: "GERÄTE" },
        { id: "displays", label: "Displays", icon: "monitor" },
        { id: "audio", label: "Audio", icon: "volume" },
        { id: "input", label: "Eingabe", icon: "keyboard" },
        { id: "power", label: "Energie", icon: "bolt" },
        { id: "screensaver", label: "Bildschirmschoner", icon: "moon" },
        { section: "SYSTEM" },
        { id: "appearance", label: "Erscheinungsbild", icon: "palette" },
        { id: "region", label: "Sprache & Zeit", icon: "clock" },
        { id: "apps", label: "Standard-Apps", icon: "grid" },
        { id: "launcher", label: "Launcher", icon: "search" },
        { id: "notifs", label: "Benachrichtigungen", icon: "bell" },
        { id: "users", label: "Benutzer", icon: "user" },
        { id: "shortcuts", label: "Tastenkürzel", icon: "command" },
        { id: "system", label: "System & Updates", icon: "settings" }
    ]

    function filteredNavItems() {
        var q = (win.navQuery || "").trim().toLowerCase();
        if (!q) return win.allNavItems;
        var out = [];
        for (var i = 0; i < win.allNavItems.length; i++) {
            var it = win.allNavItems[i];
            if (!it.section && it.label.toLowerCase().indexOf(q) !== -1) out.push(it);
        }
        return out;
    }

    function persistHypr(patchObj) {
        win.shellRoot.applyHyprSettings(patchObj);
    }

    readonly property var shortcutList: [
        { keys: "Super + Space", desc: "Launcher öffnen" },
        { keys: "Super + ,", desc: "Einstellungen öffnen" },
        { keys: "Super + Return", desc: "Terminal (Kitty)" },
        { keys: "Super + E", desc: "Dateien (UrsaOS Files)" },
        { keys: "Super + W", desc: "Aktives Fenster schließen" },
        { keys: "Super + F", desc: "Vollbild umschalten" },
        { keys: "Super + V", desc: "Floating umschalten" },
        { keys: "Super + M", desc: "Fenstermodus wechseln (Tiling / Scrolling / Floating)" },
        { keys: "Super + J", desc: "Split-Ausrichtung drehen" },
        { keys: "Super + 1–5", desc: "Arbeitsbereich wechseln" },
        { keys: "Super + Shift + 1–5", desc: "Fenster auf Arbeitsbereich verschieben" },
        { keys: "Super + L", desc: "Bildschirm sperren" },
        { keys: "Super + X", desc: "Power-Menü öffnen" },
        { keys: "Super + Shift + S", desc: "Screenshot (Bereich → Zwischenablage)" }
    ]

    function pageTitle(id) {
        if (id === "network") return "Netzwerk & VPN";
        if (id === "bluetooth") return "Bluetooth";
        if (id === "displays") return "Displays";
        if (id === "audio") return "Audio";
        if (id === "input") return "Eingabe & Tastatur";
        if (id === "power") return "Energie & Akku";
        if (id === "screensaver") return "Bildschirmschoner";
        if (id === "users") return "Benutzer & Konto";
        if (id === "appearance") return "Erscheinungsbild";
        if (id === "region") return "Sprache & Zeit";
        if (id === "apps") return "Standard-Apps";
        if (id === "launcher") return "Launcher";
        if (id === "notifs") return "Benachrichtigungen";
        if (id === "shortcuts") return "Tastenkürzel";
        if (id === "system") return "System & Updates";
        return "Einstellungen";
    }

    function setStatus(msg, isErr) {
        win.statusMsg = msg;
        win.statusError = Boolean(isErr);
        statusClearTimer.restart();
    }

    Timer {
        id: statusClearTimer
        interval: 5000
        repeat: false
        onTriggered: win.statusMsg = ""
    }

    function refreshAll() {
        refreshNetwork();
        refreshBluetooth();
        refreshDisplays();
        refreshAudio();
        refreshInput();
        refreshPower();
        refreshSystem();
        refreshWallpapers();
        refreshRegion();
        refreshDefaultApps();
        refreshUsers();
    }

    function refreshRegion() {
        if (!regionProc.running) regionProc.running = true;
    }

    function refreshDefaultApps() {
        if (!appsProc.running) appsProc.running = true;
    }

    function refreshWallpapers() {
        if (!wpScanProc.running) wpScanProc.running = true;
    }

    function refreshPower() {
        if (!powerProc.running) powerProc.running = true;
    }

    function refreshSystem() {
        if (!sysProc.running) sysProc.running = true;
    }

    function checkUpdates() {
        win.sysCheckingUpdates = true;
        win.sysUpdatesText = "Prüfe verfügbare Updates …";
        if (!updatesProc.running) updatesProc.running = true;
    }

    function refreshBluetooth() {
        if (!btProc.running) btProc.running = true;
    }

    function scanBluetooth() {
        win.btScanning = true;
        win.btFound = [];
        if (!btScanProc.running) btScanProc.running = true;
    }

    function refreshDisplays() {
        if (!displaysProc.running) displaysProc.running = true;
    }

    function refreshInput() {
        if (!inputProc.running) inputProc.running = true;
    }

    function refreshNetwork() {
        if (!netProc.running) netProc.running = true;
    }

    function scanWifi() {
        win.wifiScanning = true;
        if (!wifiScanProc.running) wifiScanProc.running = true;
    }

    function refreshUsers() {
        if (!usersProc.running) usersProc.running = true;
    }

    function refreshAudio() {
        if (!audioProc.running) audioProc.running = true;
    }

    function openProfile(prof) {
        if (win.selectedProfile === prof.name) {
            win.selectedProfile = "";
            return;
        }
        win.selectedProfile = prof.name;
        win.editMethod = (prof.method === "manual") ? "manual" : "auto";
        win.editIp = prof.address || "";
        win.editGateway = prof.gateway || "";
        win.editDns = prof.dns || "";
        win.editAutoconnect = Boolean(prof.autoconnect);
    }

    function shEscape(s) {
        return "'" + String(s || "").replace(/'/g, "'\\''") + "'";
    }

    function fileUrlToPath(u) {
        var s = String(u || "");
        if (s.indexOf("file://") === 0) s = decodeURIComponent(s.substring(7));
        return s;
    }

    property string pendingActionCmd: ""
    property string pendingActionOk: ""
    property string pendingActionFail: ""
    property string pendingActionRefresh: "network"

    function runAction(cmd, okMsg, failMsg, refreshKind) {
        win.pendingActionCmd = cmd;
        win.pendingActionOk = okMsg;
        win.pendingActionFail = failMsg;
        win.pendingActionRefresh = refreshKind || "network";
        if (!actionProc.running) {
            actionProc.running = true;
        }
    }

    FileDialog {
        id: avatarDialog
        title: "Benutzerbild wählen"
        nameFilters: ["Bilder (*.png *.jpg *.jpeg *.webp)"]
        onAccepted: {
            var p = win.fileUrlToPath(selectedFile);
            var u = win.avatarTargetUser;
            if (!p || !u) return;
            if (u === win.currentUser) {
                win.runAction("cp -f " + win.shEscape(p) + " \"$HOME/.face\" && chmod 644 \"$HOME/.face\"",
                              "Benutzerbild gespeichert.", "Bild konnte nicht gespeichert werden", "users");
            } else {
                var target = "/home/" + u + "/.face";
                win.runAction("pkexec sh -c " + win.shEscape("cp -f " + win.shEscape(p) + " " + win.shEscape(target) + " && chown " + u + ":" + u + " " + win.shEscape(target) + " && chmod 644 " + win.shEscape(target)),
                              "Benutzerbild für " + u + " gespeichert.", "Bild konnte nicht gespeichert werden", "users");
            }
            win.avatarVersion += 1;
        }
    }

    FileDialog {
        id: vpnDialog
        title: win.pendingVpnType === "openvpn" ? "OpenVPN-Konfiguration (.ovpn) wählen" : "WireGuard-Konfiguration (.conf) wählen"
        nameFilters: win.pendingVpnType === "openvpn"
                     ? ["OpenVPN (*.ovpn *.conf)", "Alle Dateien (*)"]
                     : ["WireGuard (*.conf)", "Alle Dateien (*)"]
        onAccepted: {
            var p = win.fileUrlToPath(selectedFile);
            if (!p || !win.pendingVpnType) return;
            var t = win.pendingVpnType;
            var hint = t === "openvpn" ? " (prüfe networkmanager-openvpn)" : "";
            win.runAction("nmcli connection import type " + t + " file " + win.shEscape(p),
                          "VPN-Profil importiert.", "VPN-Import fehlgeschlagen" + hint, "network");
        }
    }

    Process {
        id: actionProc
        command: ["sh", "-c", "export LC_ALL=C; " + win.pendingActionCmd]
        stdout: SplitParser { onRead: function(_) {} }
        stderr: SplitParser { onRead: function(_) {} }
        onExited: function(code) {
            if (code === 0) {
                win.setStatus(win.pendingActionOk, false);
            } else {
                win.setStatus(win.pendingActionFail + " (Code " + code + ")", true);
            }
            if (win.pendingActionRefresh === "network") {
                win.refreshNetwork();
                win.shellRoot.refreshStatus();
            } else if (win.pendingActionRefresh === "bluetooth") {
                win.refreshBluetooth();
                win.shellRoot.refreshStatus();
            } else if (win.pendingActionRefresh === "displays") {
                win.refreshDisplays();
            } else if (win.pendingActionRefresh === "input") {
                win.refreshInput();
            } else if (win.pendingActionRefresh === "power") {
                win.refreshPower();
                win.shellRoot.refreshStatus();
            } else if (win.pendingActionRefresh === "users") {
                win.avatarVersion += 1;
                win.refreshUsers();
            } else if (win.pendingActionRefresh === "audio") {
                win.refreshAudio();
                win.shellRoot.refreshStatus();
            }
        }
    }

    // Network loader (interfaces + saved profiles with IPv4/DNS/VPN)
    Process {
        id: netProc
        command: [
            "python3", "-c",
            "import json, os, subprocess\n" +
            "def run(cmd):\n" +
            "    try: return subprocess.check_output(cmd, stderr=subprocess.DEVNULL, text=True, timeout=4, env={**os.environ, 'LC_ALL':'C'}).strip()\n" +
            "    except Exception: return ''\n" +
            "ifaces = []\n" +
            "try:\n" +
            "    raw = json.loads(run(['ip', '-j', 'addr']))\n" +
            "    for it in raw:\n" +
            "        nm = it.get('ifname', '')\n" +
            "        if nm == 'lo' or nm.startswith(('docker', 'veth', 'br-', 'virbr')): continue\n" +
            "        kind = 'WLAN' if nm.startswith(('wl', 'wifi')) else ('Ethernet' if nm.startswith(('en', 'eth')) else ('VPN' if nm.startswith(('wg', 'tun', 'tap')) else 'Netzwerk'))\n" +
            "        up = it.get('operstate', '').upper() == 'UP' or (kind == 'VPN' and 'UP' in (it.get('flags') or []))\n" +
            "        ips = [a.get('local') for a in it.get('addr_info', []) if a.get('family') == 'inet']\n" +
            "        ifaces.append({'name': nm, 'kind': kind, 'up': up, 'ip': ips[0] if ips else '', 'mac': it.get('address', '')})\n" +
            "except Exception: pass\n" +
            "profiles = []\n" +
            "con_lines = run(['nmcli', '-t', '-f', 'NAME,TYPE,DEVICE,AUTOCONNECT', 'con', 'show']).splitlines()\n" +
            "for ln in con_lines:\n" +
            "    parts = ln.split(':')\n" +
            "    if len(parts) < 4: continue\n" +
            "    name, typ, dev, auto = parts[0], parts[1], parts[2], parts[3] == 'yes'\n" +
            "    if typ == 'loopback': continue\n" +
            "    kind = 'WLAN' if 'wireless' in typ else ('Ethernet' if 'ethernet' in typ else ('WireGuard' if 'wireguard' in typ else ('OpenVPN' if 'vpn' in typ else typ)))\n" +
            "    det = run(['nmcli', '-t', '-f', 'ipv4.method,ipv4.addresses,ipv4.gateway,ipv4.dns,ipv4.ignore-auto-dns', 'con', 'show', name])\n" +
            "    kv = {}\n" +
            "    for d in det.splitlines():\n" +
            "        if ':' in d:\n" +
            "            k, v = d.split(':', 1)\n" +
            "            kv[k.strip()] = v.strip().replace('\\\\:', ':')\n" +
            "    profiles.append({'name': name, 'kind': kind, 'type': typ, 'device': dev, 'active': bool(dev), 'autoconnect': auto, 'method': kv.get('ipv4.method', 'auto'), 'address': kv.get('ipv4.addresses', ''), 'gateway': kv.get('ipv4.gateway', ''), 'dns': kv.get('ipv4.dns', ''), 'ignoreAutoDns': kv.get('ipv4.ignore-auto-dns', 'no') == 'yes'})\n" +
            "print(json.dumps({'ifaces': ifaces, 'profiles': profiles}))\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    if (!d) return;
                    win.netIfaces = d.ifaces || [];
                    win.netProfiles = d.profiles || [];
                } catch (e) {}
            }
        }
    }

    // Wi-Fi scan loader
    Process {
        id: wifiScanProc
        command: [
            "python3", "-c",
            "import json, os, subprocess\n" +
            "try:\n" +
            "    out = subprocess.check_output(['nmcli', '-t', '-f', 'ACTIVE,SSID,SIGNAL,SECURITY', 'dev', 'wifi', 'list', '--rescan', 'yes'], stderr=subprocess.DEVNULL, text=True, timeout=8, env={**os.environ, 'LC_ALL':'C'})\n" +
            "except Exception:\n" +
            "    out = ''\n" +
            "seen = set(); nets = []\n" +
            "for ln in out.splitlines():\n" +
            "    parts = ln.split(':')\n" +
            "    if len(parts) < 4: continue\n" +
            "    act, ssid, sig, sec = parts[0] == 'yes', parts[1], int(parts[2] or 0), parts[3]\n" +
            "    if not ssid or ssid in seen: continue\n" +
            "    seen.add(ssid)\n" +
            "    nets.append({'ssid': ssid, 'active': act, 'signal': sig, 'secure': bool(sec and sec != '--')})\n" +
            "nets.sort(key=lambda x: (0 if x['active'] else 1, -x['signal']))\n" +
            "print(json.dumps(nets[:12]))\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    win.wifiNetworks = d || [];
                } catch (e) {}
            }
        }
        onExited: win.wifiScanning = false
    }

    // Users loader (includes avatar ~/.face check)
    Process {
        id: usersProc
        command: [
            "python3", "-c",
            "import getpass, grp, json, os, pwd, subprocess\n" +
            "cur = getpass.getuser()\n" +
            "wheel = set()\n" +
            "try: wheel = set(grp.getgrnam('wheel').gr_mem)\n" +
            "except Exception: pass\n" +
            "users = []\n" +
            "for p in pwd.getpwall():\n" +
            "    if 1000 <= p.pw_uid < 65534:\n" +
            "        face = os.path.join(p.pw_dir, '.face')\n" +
            "        users.append({'user': p.pw_name, 'uid': p.pw_uid, 'name': (p.pw_gecos.split(',')[0] or p.pw_name), 'shell': p.pw_shell, 'admin': p.pw_name in wheel, 'current': p.pw_name == cur, 'avatar': face if os.path.isfile(face) else ''})\n" +
            "has_agent = False\n" +
            "try:\n" +
            "    ps = subprocess.check_output(['pgrep', '-af', 'polkit.*agent|lxpolkit|polkit-gnome|polkit-kde'], stderr=subprocess.DEVNULL, text=True)\n" +
            "    has_agent = bool(ps.strip())\n" +
            "except Exception: pass\n" +
            "print(json.dumps({'current': cur, 'users': users, 'has_agent': has_agent}))\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    if (!d) return;
                    win.currentUser = d.current || "";
                    win.userList = d.users || [];
                    win.hasPolkitAgent = Boolean(d.has_agent);
                } catch (e) {}
            }
        }
    }

    // Bluetooth loader (bluetoothctl)
    Process {
        id: btProc
        command: [
            "python3", "-c",
            "import json, os, re, subprocess\n" +
            "def run(cmd):\n" +
            "    try: return subprocess.check_output(cmd, stderr=subprocess.DEVNULL, text=True, timeout=4, env={**os.environ, 'LC_ALL':'C'})\n" +
            "    except Exception: return ''\n" +
            "powered = 'Powered: yes' in run(['bluetoothctl', 'show'])\n" +
            "paired = []\n" +
            "for ln in run(['bluetoothctl', 'devices', 'Paired']).splitlines():\n" +
            "    m = re.match(r'Device\\s+([0-9A-F:]{17})\\s+(.+)', ln.strip())\n" +
            "    if not m: continue\n" +
            "    mac, name = m.group(1), m.group(2).strip()\n" +
            "    info = run(['bluetoothctl', 'info', mac])\n" +
            "    bm = re.search(r'Battery Percentage:.*?\\((\\d+)\\)', info)\n" +
            "    batt = int(bm.group(1)) if bm else -1\n" +
            "    paired.append({'mac': mac, 'name': name, 'connected': 'Connected: yes' in info, 'battery': batt})\n" +
            "print(json.dumps({'powered': powered, 'paired': paired}))\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    if (!d) return;
                    win.btPowered = Boolean(d.powered);
                    win.btPaired = d.paired || [];
                } catch (e) {}
            }
        }
    }

    // Bluetooth scan (6s)
    Process {
        id: btScanProc
        command: [
            "python3", "-c",
            "import json, os, re, subprocess\n" +
            "env = {**os.environ, 'LC_ALL':'C'}\n" +
            "try: subprocess.run(['bluetoothctl', '--timeout', '6', 'scan', 'on'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=9, env=env)\n" +
            "except Exception: pass\n" +
            "def run(cmd):\n" +
            "    try: return subprocess.check_output(cmd, stderr=subprocess.DEVNULL, text=True, timeout=4, env=env)\n" +
            "    except Exception: return ''\n" +
            "paired_macs = set(re.findall(r'([0-9A-F:]{17})', run(['bluetoothctl', 'devices', 'Paired'])))\n" +
            "found = []\n" +
            "for ln in run(['bluetoothctl', 'devices']).splitlines():\n" +
            "    m = re.match(r'Device\\s+([0-9A-F:]{17})\\s+(.+)', ln.strip())\n" +
            "    if not m: continue\n" +
            "    mac, name = m.group(1), m.group(2).strip()\n" +
            "    if mac in paired_macs: continue\n" +
            "    if re.match(r'^[0-9A-F]{2}(-[0-9A-F]{2}){5}$', name): continue\n" +
            "    found.append({'mac': mac, 'name': name})\n" +
            "print(json.dumps(found[:12]))\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    win.btFound = JSON.parse(line) || [];
                } catch (e) {}
            }
        }
        onExited: {
            win.btScanning = false;
            win.refreshBluetooth();
        }
    }

    // Displays loader (hyprctl monitors all -j)
    Process {
        id: displaysProc
        command: [
            "python3", "-c",
            "import json, os, re, subprocess\n" +
            "try:\n" +
            "    raw = json.loads(subprocess.check_output(['hyprctl', 'monitors', 'all', '-j'], stderr=subprocess.DEVNULL, text=True, timeout=3, env={**os.environ, 'LC_ALL':'C'}))\n" +
            "    out = []\n" +
            "    for m in raw:\n" +
            "        rr = int(round(m.get('refreshRate', 60)))\n" +
            "        res_map = {}\n" +
            "        for md in (m.get('availableModes') or []):\n" +
            "            mm = re.match(r'^(\\d+x\\d+)@([0-9.]+)Hz$', md.strip())\n" +
            "            if mm:\n" +
            "                res, hz = mm.group(1), int(round(float(mm.group(2))))\n" +
            "                res_map.setdefault(res, set()).add(hz)\n" +
            "        resolutions = sorted(res_map.keys(), key=lambda r: tuple(int(x) for x in r.split('x')), reverse=True)\n" +
            "        rates = sorted(res_map.get(f\"{m.get('width', 0)}x{m.get('height', 0)}\", {rr}), reverse=True)\n" +
            "        native_res = resolutions[0] if resolutions else f\"{m.get('width', 0)}x{m.get('height', 0)}\"\n" +
            "        native_hz = max(res_map.get(native_res, {rr}))\n" +
            "        cur_res = f\"{m.get('width', 0)}x{m.get('height', 0)}\"\n" +
            "        is_native = (cur_res == native_res and rr == native_hz)\n" +
            "        out.append({\n" +
            "            'name': m.get('name', ''), 'desc': m.get('description', ''),\n" +
            "            'width': m.get('width', 0), 'height': m.get('height', 0), 'res': cur_res,\n" +
            "            'hz': rr, 'scale': float(m.get('scale', 1.0)), 'x': m.get('x', 0), 'y': m.get('y', 0),\n" +
            "            'transform': int(m.get('transform', 0)), 'disabled': bool(m.get('disabled', False)),\n" +
            "            'resolutions': resolutions, 'rates': rates, 'allModes': {k: sorted(v, reverse=True) for k, v in res_map.items()},\n" +
            "            'nativeRes': native_res, 'nativeHz': native_hz, 'isNative': is_native,\n" +
            "            'modeCount': sum(len(v) for v in res_map.values()), 'vrrCapable': bool((m.get('hardwareDetails') or {}).get('vrrCapable', False)),\n" +
            "            'hdrCapable': bool((m.get('hardwareDetails') or {}).get('hdr', False)),\n" +
            "            'hdrEnabled': str(m.get('colorManagementPreset') or '').lower() in ('hdr', 'hdredid'),\n" +
            "            'colorMode': 'hdr' if str(m.get('colorManagementPreset') or '').lower() in ('hdr', 'hdredid') else ('sdr10' if '2101010' in str(m.get('currentFormat') or '') else 'sdr'),\n" +
            "            'sdrBrightness': float(m.get('sdrBrightness', 1.0))\n" +
            "        })\n" +
            "    print(json.dumps(out))\n" +
            "except Exception:\n" +
            "    print('[]')\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try { win.displayList = JSON.parse(line) || []; } catch (e) {}
            }
        }
    }

    // Input loader (hyprctl getoption -j)
    Process {
        id: inputProc
        command: [
            "python3", "-c",
            "import json, os, subprocess\n" +
            "def opt(k):\n" +
            "    try: return json.loads(subprocess.check_output(['hyprctl', 'getoption', k, '-j'], stderr=subprocess.DEVNULL, text=True, timeout=2, env={**os.environ, 'LC_ALL':'C'}))\n" +
            "    except Exception: return {}\n" +
            "kb = opt('input:kb_layout').get('str', 'de')\n" +
            "ns = bool(opt('input:touchpad:natural_scroll').get('int', 1))\n" +
            "tc = bool(opt('input:touchpad:tap_to_click').get('int', 1))\n" +
            "sens = float(opt('input:sensitivity').get('float', 0.0))\n" +
            "print(json.dumps({'layout': kb, 'natural': ns, 'tap': tc, 'sens': sens}))\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    if (!d) return;
                    win.inputLayout = d.layout || "de";
                    win.inputNaturalScroll = Boolean(d.natural);
                    win.inputTapToClick = Boolean(d.tap);
                    win.inputSensitivity = Number(d.sens || 0);
                } catch (e) {}
            }
        }
    }

    FileDialog {
        id: wpDialog
        title: "Hintergrundbild wählen"
        nameFilters: ["Bilder (*.png *.jpg *.jpeg *.webp)"]
        onAccepted: {
            var p = win.fileUrlToPath(selectedFile);
            if (!p) return;
            win.shellRoot.setWallpaper(p);
            win.setStatus("Hintergrundbild aktualisiert.", false);
            win.refreshWallpapers();
        }
    }

    property var fontSansList: ["Inter", "Noto Sans", "Cantarell", "DejaVu Sans", "Liberation Sans"]
    property var fontMonoList: ["Fira Code", "JetBrains Mono", "Hack", "DejaVu Sans Mono", "Liberation Mono"]

    Process {
        id: fontScanProc
        running: true
        command: [
            "python3", "-c",
            "import json, subprocess\n" +
            "def fams(pat):\n" +
            "    try:\n" +
            "        out = subprocess.check_output(['fc-list', pat, 'family'], text=True, stderr=subprocess.DEVNULL, timeout=4)\n" +
            "        s = set()\n" +
            "        for ln in out.splitlines():\n" +
            "            for p in ln.split(','):\n" +
            "                p = p.strip()\n" +
            "                if p and len(p) <= 32 and not p.startswith('.'): s.add(p)\n" +
            "        return sorted(s)\n" +
            "    except Exception:\n" +
            "        return []\n" +
            "all_f = fams(':')\n" +
            "mono_f = fams(':spacing=100')\n" +
            "pref_sans = ['Inter', 'SF Pro Display', 'SF Pro Text', 'Noto Sans', 'Cantarell', 'Adwaita Sans', 'DejaVu Sans', 'Liberation Sans']\n" +
            "pref_mono = ['Fira Code', 'JetBrains Mono', 'SF Mono', 'Hack', 'DejaVu Sans Mono', 'Liberation Mono']\n" +
            "def order(pref, pool):\n" +
            "    out = [x for x in pref if x in pool]\n" +
            "    for x in pool:\n" +
            "        if x not in out and len(out) < 28: out.append(x)\n" +
            "    return out or pref[:5]\n" +
            "print(json.dumps({'sans': order(pref_sans, all_f), 'mono': order(pref_mono, mono_f)}))\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    if (d && d.sans && d.sans.length > 0) win.fontSansList = d.sans;
                    if (d && d.mono && d.mono.length > 0) win.fontMonoList = d.mono;
                } catch (e) {}
            }
        }
    }

    Process {
        id: wpScanProc
        command: [
            "python3", "-c",
            "import glob, json, os\n" +
            "bundled = '/usr/share/ursaos/shell/wallpaper'\n" +
            "res = []\n" +
            "seen = set()\n" +
            "preferred = os.path.join(bundled, 'taiga.png')\n" +
            "if os.path.isfile(preferred):\n" +
            "    res.append(preferred); seen.add(preferred)\n" +
            "if os.path.isdir(bundled):\n" +
            "    for ext in ('*.png', '*.jpg', '*.jpeg', '*.webp'):\n" +
            "        for f in sorted(glob.glob(os.path.join(bundled, ext))):\n" +
            "            if f not in seen:\n" +
            "                seen.add(f); res.append(f)\n" +
            "for d in (os.path.expanduser('~/.local/share/wallpapers'), os.path.expanduser('~/Bilder'), os.path.expanduser('~/Pictures'), '/usr/share/ursaos/wallpapers'):\n" +
            "    if not os.path.isdir(d): continue\n" +
            "    for ext in ('*.png', '*.jpg', '*.jpeg', '*.webp'):\n" +
            "        for f in sorted(glob.glob(os.path.join(d, ext))):\n" +
            "            if f not in seen:\n" +
            "                seen.add(f); res.append(f)\n" +
            "print(json.dumps(res[:12]))\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    if (d && d.length > 0) win.wallpaperList = d;
                } catch (e) {}
            }
        }
    }

    // Region / Timezone / NTP loader
    Process {
        id: regionProc
        command: [
            "python3", "-c",
            "import json, subprocess\n" +
            "tz = 'Europe/Berlin'; ntp = True\n" +
            "try:\n" +
            "    out = subprocess.check_output(['timedatectl', 'show', '-p', 'Timezone', '-p', 'NTP'], stderr=subprocess.DEVNULL, text=True, timeout=3)\n" +
            "    for ln in out.splitlines():\n" +
            "        if ln.startswith('Timezone='): tz = ln.split('=', 1)[1].strip() or tz\n" +
            "        elif ln.startswith('NTP='): ntp = ln.split('=', 1)[1].strip() == 'yes'\n" +
            "except Exception: pass\n" +
            "print(json.dumps({'tz': tz, 'ntp': ntp}))\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    if (!d) return;
                    win.tzName = d.tz || "Europe/Berlin";
                    win.ntpEnabled = Boolean(d.ntp);
                } catch (e) {}
            }
        }
    }

    // Default apps loader (xdg-mime)
    Process {
        id: appsProc
        command: [
            "python3", "-c",
            "import json, subprocess\n" +
            "cats = [\n" +
            "    ('Browser', 'x-scheme-handler/https'),\n" +
            "    ('Dateimanager', 'inode/directory'),\n" +
            "    ('Texteditor', 'text/plain'),\n" +
            "    ('PDF-Betrachter', 'application/pdf'),\n" +
            "    ('Bildbetrachter', 'image/png')\n" +
            "]\n" +
            "out = []\n" +
            "for label, mime in cats:\n" +
            "    val = '—'\n" +
            "    try: val = subprocess.check_output(['xdg-mime', 'query', 'default', mime], stderr=subprocess.DEVNULL, text=True, timeout=2).strip() or '—'\n" +
            "    except Exception: pass\n" +
            "    out.append({'label': label, 'mime': mime, 'desktop': val.replace('.desktop', '')})\n" +
            "print(json.dumps(out))\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try { win.defaultApps = JSON.parse(line) || []; } catch (e) {}
            }
        }
    }

    // Power & Battery loader
    Process {
        id: powerProc
        command: [
            "python3", "-c",
            "import glob, json, os, subprocess\n" +
            "def rf(p):\n" +
            "    try: return open(p).read().strip()\n" +
            "    except Exception: return ''\n" +
            "prof = 'balanced'\n" +
            "try: prof = subprocess.check_output(['powerprofilesctl', 'get'], stderr=subprocess.DEVNULL, text=True, timeout=2).strip() or 'balanced'\n" +
            "except Exception: pass\n" +
            "bats = sorted(glob.glob('/sys/class/power_supply/BAT*'))\n" +
            "if bats:\n" +
            "    b = bats[0]\n" +
            "    pct = int(rf(b + '/capacity') or 0)\n" +
            "    st = rf(b + '/status')\n" +
            "    full = rf(b + '/charge_full') or rf(b + '/energy_full')\n" +
            "    design = rf(b + '/charge_full_design') or rf(b + '/energy_full_design')\n" +
            "    cyc = rf(b + '/cycle_count')\n" +
            "    hp = []\n" +
            "    if full and design and int(design) > 0: hp.append(f'Gesundheit {min(100, int(round(int(full)*100.0/int(design))))}%')\n" +
            "    if cyc and cyc.isdigit() and int(cyc) > 0: hp.append(f'{int(cyc)} Zyklen')\n" +
            "    print(json.dumps({'profile': prof, 'hasBat': True, 'pct': pct, 'state': st, 'health': ' · '.join(hp)}))\n" +
            "else:\n" +
            "    print(json.dumps({'profile': prof, 'hasBat': False, 'pct': 0, 'state': '', 'health': ''}))\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    if (!d) return;
                    win.pwrProfile = d.profile || "balanced";
                    win.pwrHasBattery = Boolean(d.hasBat);
                    win.pwrPercent = Number(d.pct || 0);
                    win.pwrState = d.state || "";
                    win.pwrHealth = d.health || "";
                } catch (e) {}
            }
        }
    }

    // System overview loader
    Process {
        id: sysProc
        command: [
            "python3", "-c",
            "import json, platform, subprocess\n" +
            "pkgs = '—'\n" +
            "try: pkgs = str(len(subprocess.check_output(['pacman', '-Qq'], stderr=subprocess.DEVNULL, text=True, timeout=4).splitlines()))\n" +
            "except Exception: pass\n" +
            "print(json.dumps({'host': platform.node(), 'kernel': platform.release(), 'pkgs': pkgs}))\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    if (!d) return;
                    win.sysHost = d.host || "—";
                    win.sysKernel = d.kernel || "—";
                    win.sysPkgCount = d.pkgs || "—";
                } catch (e) {}
            }
        }
    }

    // Non-invasive update check (never installs automatically!)
    Process {
        id: updatesProc
        command: [
            "sh", "-c",
            "if command -v checkupdates >/dev/null 2>&1; then checkupdates 2>/dev/null | wc -l; else pacman -Qu 2>/dev/null | wc -l; fi"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                var n = parseInt(line.trim(), 10);
                if (isNaN(n)) win.sysUpdatesText = "Status unbekannt";
                else if (n === 0) win.sysUpdatesText = "System ist aktuell (0 Updates)";
                else win.sysUpdatesText = n + " Update(s) verfügbar";
            }
        }
        onExited: win.sysCheckingUpdates = false
    }

    // Audio loader (PipeWire / wpctl — handles box-drawing prefixes cleanly!)
    Process {
        id: audioProc
        command: [
            "python3", "-c",
            "import json, os, re, subprocess\n" +
            "try: out = subprocess.check_output(['wpctl', 'status'], stderr=subprocess.DEVNULL, text=True, timeout=3, env={**os.environ, 'LC_ALL':'C'})\n" +
            "except Exception: out = ''\n" +
            "section = ''; sinks = []; sources = []\n" +
            "for ln in out.splitlines():\n" +
            "    clean = re.sub(r'^[\\s│├└─]+', '', ln).strip()\n" +
            "    if clean.startswith('Sinks:'): section = 'sinks'; continue\n" +
            "    if clean.startswith('Sources:'): section = 'sources'; continue\n" +
            "    if clean.startswith(('Filters:', 'Streams:', 'Sink endpoints:', 'Source endpoints:', 'Video', 'Settings', 'Devices:')): section = ''; continue\n" +
            "    if section in ('sinks', 'sources'):\n" +
            "        m = re.match(r'^(\\*?)\\s*(\\d+)\\.\\s+(.+?)(?:\\s+\\[vol:\\s*([0-9.]+)(\\s+MUTED)?\\])?$', clean)\n" +
            "        if m:\n" +
            "            item = {'id': int(m.group(2)), 'active': m.group(1) == '*', 'name': m.group(3).strip(), 'vol': int(round(float(m.group(4) or 0) * 100)), 'muted': bool(m.group(5))}\n" +
            "            (sinks if section == 'sinks' else sources).append(item)\n" +
            "print(json.dumps({'sinks': sinks, 'sources': sources}))\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    if (!d) return;
                    win.audioSinks = d.sinks || [];
                    win.audioSources = d.sources || [];
                } catch (e) {}
            }
        }
    }

    onVisibleChanged: {
        if (visible) {
            reveal = 0;
            statusMsg = "";
            openAnim.restart();
            refreshAll();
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

    // Main 2-column app window (fills FloatingWindow for Hyprland tiling/floating)
    Rectangle {
        id: card
        anchors.fill: parent
        radius: 0
        color: Theme.bgGlass
        border.color: Theme.border
        border.width: (win.shellRoot.windowMode === "floating" && win.shellRoot.hyprbarsInstalled) ? 0 : 1
        clip: true
        opacity: win.reveal

        MouseArea { anchors.fill: parent }
        Keys.onEscapePressed: win.shellRoot.settingsOpen = false

        RowLayout {
            anchors.fill: parent
            anchors.margins: 1
            spacing: 0

            // Left Sidebar (scrollable nav, pinned header & footer)
            Rectangle {
                Layout.preferredWidth: 204
                Layout.fillHeight: true
                radius: Theme.radiusLg
                color: Theme.bg

                // Square off only the right side next to the divider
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
                        Layout.bottomMargin: 4
                        spacing: 8

                        Icon { name: "settings"; size: 15; color: Theme.accent }
                        Text {
                            text: "Einstellungen"
                            color: Theme.text
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 14 + Theme.fontOffset)
                            font.weight: Font.DemiBold
                        }
                    }

                    // Sidebar Search Input
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 30
                        radius: Theme.radiusSm
                        color: Theme.surface
                        border.color: navSearchIn.activeFocus ? Theme.accent : Theme.borderSubtle
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 9
                            anchors.rightMargin: 9
                            spacing: 6

                            Icon { name: "search"; size: 12; color: Theme.textDim }

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Suchen …"
                                    color: Theme.textDim
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                    visible: navSearchIn.text.length === 0
                                }
                                TextInput {
                                    id: navSearchIn
                                    anchors.fill: parent
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: Theme.text
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                    clip: true
                                    onTextChanged: win.navQuery = text
                                }
                            }
                        }
                    }

                    Flickable {
                        id: navFlick
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        contentWidth: width
                        contentHeight: navCol.implicitHeight + 8
                        boundsBehavior: Flickable.StopAtBounds

                        ColumnLayout {
                            id: navCol
                            width: navFlick.width
                            spacing: 3

                            Repeater {
                                model: win.filteredNavItems()

                                Item {
                                    id: navSlot
                                    required property var modelData
                                    readonly property bool isSection: Boolean(modelData.section)
                                    readonly property bool selected: !isSection && win.activePage === modelData.id
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: isSection ? 20 : 32
                                    Layout.topMargin: isSection ? 6 : 0

                                    Text {
                                        visible: navSlot.isSection
                                        anchors.left: parent.left
                                        anchors.leftMargin: 10
                                        anchors.bottom: parent.bottom
                                        anchors.bottomMargin: 2
                                        text: navSlot.modelData.section || ""
                                        color: Theme.textDim
                                        font.family: Theme.fontSans
                                        font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                        font.weight: Font.Bold
                                        font.letterSpacing: 0.9
                                    }

                                    Rectangle {
                                        visible: !navSlot.isSection
                                        anchors.fill: parent
                                        radius: Theme.radiusSm
                                        color: navSlot.selected ? Theme.surfaceActive : (navMa.containsMouse ? Theme.surface : "transparent")
                                        border.color: navSlot.selected ? Theme.border : "transparent"
                                        border.width: 1

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 10
                                            anchors.rightMargin: 10
                                            spacing: 9

                                            Icon {
                                                name: navSlot.modelData.icon || "settings"
                                                size: 14
                                                color: navSlot.selected ? Theme.accent : Theme.textMuted
                                            }

                                            Text {
                                                text: navSlot.modelData.label || ""
                                                color: navSlot.selected ? Theme.text : Theme.textMuted
                                                font.family: Theme.fontSans
                                                font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                                font.weight: navSlot.selected ? Font.DemiBold : Font.Medium
                                                Layout.fillWidth: true
                                                elide: Text.ElideRight
                                            }
                                        }

                                        MouseArea {
                                            id: navMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                var pid = navSlot.modelData.id;
                                                win.activePage = pid;
                                                if (pid === "network") win.refreshNetwork();
                                                else if (pid === "bluetooth") win.refreshBluetooth();
                                                else if (pid === "displays") win.refreshDisplays();
                                                else if (pid === "audio") win.refreshAudio();
                                                else if (pid === "input") win.refreshInput();
                                                else if (pid === "power") win.refreshPower();
                                                else if (pid === "appearance") win.refreshWallpapers();
                                                else if (pid === "region") win.refreshRegion();
                                                else if (pid === "apps") win.refreshDefaultApps();
                                                else if (pid === "users") win.refreshUsers();
                                                else if (pid === "system") win.refreshSystem();
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        text: "UrsaOS Taiga · Super+,"
                        color: Theme.textDim
                        font.family: Theme.fontMono
                        font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                        Layout.leftMargin: 6
                    }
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

                        Text {
                            text: win.pageTitle(win.activePage)
                            color: Theme.text
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 16 + Theme.fontOffset)
                            font.weight: Font.DemiBold
                            Layout.fillWidth: true
                        }

                        Rectangle {
                            width: 26; height: 26; radius: 13
                            color: refMa.containsMouse ? Theme.surfaceHover : "transparent"
                            Icon { anchors.centerIn: parent; name: "refresh"; size: 13; color: Theme.textMuted }
                            MouseArea {
                                id: refMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: win.refreshAll()
                            }
                        }

                        Rectangle {
                            visible: !(win.shellRoot.windowMode === "floating" && win.shellRoot.hyprbarsInstalled)
                            width: 26; height: 26; radius: 13
                            color: closeMa.containsMouse ? Theme.surfaceHover : "transparent"
                            Icon { anchors.centerIn: parent; name: "close"; size: 14; color: Theme.textMuted }
                            MouseArea {
                                id: closeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: win.shellRoot.settingsOpen = false
                            }
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                // Status feedback banner
                Rectangle {
                    visible: win.statusMsg.length > 0
                    Layout.fillWidth: true
                    Layout.leftMargin: 20
                    Layout.rightMargin: 20
                    Layout.topMargin: 12
                    Layout.preferredHeight: 32
                    radius: Theme.radiusSm
                    color: win.statusError ? Theme.dangerSoft : Theme.accentSoft
                    border.color: win.statusError ? Theme.danger : Theme.accent
                    border.width: 1

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        text: win.statusMsg
                        color: win.statusError ? Theme.danger : Theme.accent
                        font.family: Theme.fontSans
                        font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }
                }

                // Scrollable Page Body
                Flickable {
                    id: bodyFlick
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentWidth: width
                    contentHeight: pageStack.implicitHeight + 36
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: pageStack
                        width: bodyFlick.width - 40
                        x: 20
                        y: 16
                        spacing: 14

                        // ==========================
                        // PAGE 1: NETZWERK & VPN
                        // ==========================
                        ColumnLayout {
                            visible: win.activePage === "network"
                            Layout.fillWidth: true
                            spacing: 14

                            Text { text: "Schnittstellen"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Repeater {
                                    model: win.netIfaces

                                    Rectangle {
                                        id: ifRow
                                        required property var modelData
                                        Layout.fillWidth: true
                                        implicitHeight: 50
                                        radius: Theme.radiusMd
                                        color: Theme.surface
                                        border.color: modelData.up ? Theme.border : Theme.borderSubtle
                                        border.width: 1

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 14
                                            anchors.rightMargin: 14
                                            spacing: 12

                                            Icon {
                                                name: ifRow.modelData.kind === "WLAN" ? (ifRow.modelData.up ? "wifi" : "wifi-off") : (ifRow.modelData.kind === "VPN" ? "shield" : "ethernet")
                                                size: 16
                                                color: ifRow.modelData.up ? Theme.accent : Theme.textDim
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 1
                                                Text { text: ifRow.modelData.kind + " · " + ifRow.modelData.name; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.DemiBold }
                                                Text { text: ifRow.modelData.mac; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 9 + Theme.fontOffset) }
                                            }

                                            Text {
                                                text: ifRow.modelData.ip.length > 0 ? ifRow.modelData.ip : (ifRow.modelData.up ? "Verbunden" : "Getrennt")
                                                color: ifRow.modelData.up ? Theme.accent : Theme.textDim
                                                font.family: Theme.fontMono
                                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                            }
                                        }
                                    }
                                }
                            }

                            Text { text: "Profile (klicken für Statische IP, DNS & Auto-Connect)"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Repeater {
                                    model: win.netProfiles

                                    ColumnLayout {
                                        id: profWrap
                                        required property var modelData
                                        readonly property bool expanded: win.selectedProfile === modelData.name
                                        Layout.fillWidth: true
                                        spacing: 4

                                        Rectangle {
                                            Layout.fillWidth: true
                                            implicitHeight: 46
                                            radius: Theme.radiusMd
                                            color: profWrap.expanded ? Theme.surfaceActive : (profMa.containsMouse ? Theme.surfaceHover : Theme.surface)
                                            border.color: profWrap.expanded ? Theme.accent : (profWrap.modelData.active ? Theme.border : Theme.borderSubtle)
                                            border.width: 1

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 14
                                                anchors.rightMargin: 12
                                                spacing: 10

                                                Icon {
                                                    name: profWrap.modelData.kind === "WLAN" ? "wifi" : ((profWrap.modelData.kind === "WireGuard" || profWrap.modelData.kind === "OpenVPN") ? "shield" : "ethernet")
                                                    size: 14
                                                    color: profWrap.modelData.active ? Theme.accent : Theme.textDim
                                                }

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 1
                                                    Text { text: profWrap.modelData.name; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.Medium; elide: Text.ElideRight; Layout.fillWidth: true }
                                                    Text {
                                                        text: profWrap.modelData.kind
                                                              + " · " + (profWrap.modelData.method === "manual" ? "Statisch" : "DHCP")
                                                              + (profWrap.modelData.dns.length > 0 ? (" · DNS " + profWrap.modelData.dns) : "")
                                                              + (profWrap.modelData.autoconnect ? " · Auto" : "")
                                                        color: Theme.textDim
                                                        font.family: Theme.fontMono
                                                        font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                                        elide: Text.ElideRight
                                                        Layout.fillWidth: true
                                                    }
                                                }

                                                Text {
                                                    text: profWrap.modelData.active ? "Aktiv" : "Inaktiv"
                                                    color: profWrap.modelData.active ? Theme.accent : Theme.textDim
                                                    font.family: Theme.fontSans
                                                    font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                                    font.weight: Font.DemiBold
                                                }

                                                Icon { name: "chevron-right"; size: 12; color: Theme.textDim }
                                            }

                                            MouseArea {
                                                id: profMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: win.openProfile(profWrap.modelData)
                                            }
                                        }

                                        // Inline IPv4 / DNS / Autoconnect editor
                                        Rectangle {
                                            visible: profWrap.expanded
                                            Layout.fillWidth: true
                                            implicitHeight: edCol.implicitHeight + 24
                                            radius: Theme.radiusMd
                                            color: Theme.bg
                                            border.color: Theme.border
                                            border.width: 1

                                            ColumnLayout {
                                                id: edCol
                                                anchors.fill: parent
                                                anchors.margins: 12
                                                spacing: 10

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 8

                                                    Rectangle {
                                                        Layout.preferredHeight: 28; Layout.preferredWidth: 82; radius: Theme.radiusSm
                                                        color: win.editMethod === "auto" ? Theme.accentSoft : Theme.surface
                                                        border.color: win.editMethod === "auto" ? Theme.accent : Theme.border; border.width: 1
                                                        Text { anchors.centerIn: parent; text: "DHCP"; color: win.editMethod === "auto" ? Theme.accent : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.Medium }
                                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.editMethod = "auto" }
                                                    }

                                                    Rectangle {
                                                        Layout.preferredHeight: 28; Layout.preferredWidth: 106; radius: Theme.radiusSm
                                                        color: win.editMethod === "manual" ? Theme.accentSoft : Theme.surface
                                                        border.color: win.editMethod === "manual" ? Theme.accent : Theme.border; border.width: 1
                                                        Text { anchors.centerIn: parent; text: "Statische IP"; color: win.editMethod === "manual" ? Theme.accent : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.Medium }
                                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.editMethod = "manual" }
                                                    }

                                                    Item { Layout.fillWidth: true }

                                                    Rectangle {
                                                        Layout.preferredHeight: 28; Layout.preferredWidth: autoLbl.implicitWidth + 20; radius: Theme.radiusSm
                                                        color: win.editAutoconnect ? Theme.surfaceActive : Theme.surface
                                                        border.color: win.editAutoconnect ? Theme.accent : Theme.border; border.width: 1
                                                        Text { id: autoLbl; anchors.centerIn: parent; text: win.editAutoconnect ? "Auto-Connect: An" : "Auto-Connect: Aus"; color: win.editAutoconnect ? Theme.text : Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.editAutoconnect = !win.editAutoconnect }
                                                    }
                                                }

                                                GridLayout {
                                                    Layout.fillWidth: true
                                                    columns: 2
                                                    columnSpacing: 10
                                                    rowSpacing: 8

                                                    Text { visible: win.editMethod === "manual"; text: "IP / Präfix"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                                    Rectangle {
                                                        visible: win.editMethod === "manual"
                                                        Layout.fillWidth: true; Layout.preferredHeight: 30; radius: Theme.radiusSm; color: Theme.surface; border.color: Theme.border; border.width: 1
                                                        Text { anchors.verticalCenter: parent.verticalCenter; x: 9; text: "z. B. 192.168.1.50/24"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); visible: ipIn.text.length === 0 }
                                                        TextInput { id: ipIn; anchors.fill: parent; anchors.leftMargin: 9; anchors.rightMargin: 9; verticalAlignment: TextInput.AlignVCenter; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); clip: true; text: win.editIp; onTextEdited: win.editIp = text }
                                                    }

                                                    Text { visible: win.editMethod === "manual"; text: "Gateway"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                                    Rectangle {
                                                        visible: win.editMethod === "manual"
                                                        Layout.fillWidth: true; Layout.preferredHeight: 30; radius: Theme.radiusSm; color: Theme.surface; border.color: Theme.border; border.width: 1
                                                        Text { anchors.verticalCenter: parent.verticalCenter; x: 9; text: "z. B. 192.168.1.1"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); visible: gwIn.text.length === 0 }
                                                        TextInput { id: gwIn; anchors.fill: parent; anchors.leftMargin: 9; anchors.rightMargin: 9; verticalAlignment: TextInput.AlignVCenter; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); clip: true; text: win.editGateway; onTextEdited: win.editGateway = text }
                                                    }

                                                    // DNS is ALWAYS editable (both DHCP override & static IP)
                                                    Text { text: "DNS-Server"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                                    Rectangle {
                                                        Layout.fillWidth: true; Layout.preferredHeight: 30; radius: Theme.radiusSm; color: Theme.surface; border.color: Theme.border; border.width: 1
                                                        Text { anchors.verticalCenter: parent.verticalCenter; x: 9; text: win.editMethod === "auto" ? "leer = automatisch (sonst z. B. 1.1.1.1,9.9.9.9)" : "z. B. 1.1.1.1,9.9.9.9"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); visible: dnsIn.text.length === 0 }
                                                        TextInput { id: dnsIn; anchors.fill: parent; anchors.leftMargin: 9; anchors.rightMargin: 9; verticalAlignment: TextInput.AlignVCenter; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); clip: true; text: win.editDns; onTextEdited: win.editDns = text }
                                                    }
                                                }

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 8

                                                    Rectangle {
                                                        Layout.preferredHeight: 30; Layout.preferredWidth: 146; radius: Theme.radiusSm; color: Theme.accent
                                                        Text { anchors.centerIn: parent; text: "Speichern & anwenden"; color: Theme.accentText; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold }
                                                        MouseArea {
                                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                            onClicked: {
                                                                var nm = win.shEscape(profWrap.modelData.name);
                                                                var dnsVal = win.editDns.trim();
                                                                var cmd = "nmcli con mod " + nm + " connection.autoconnect " + (win.editAutoconnect ? "yes" : "no");
                                                                if (win.editMethod === "auto") {
                                                                    cmd += " ipv4.method auto ipv4.addresses '' ipv4.gateway ''";
                                                                    if (dnsVal.length > 0) {
                                                                        cmd += " ipv4.ignore-auto-dns yes ipv4.dns " + win.shEscape(dnsVal);
                                                                    } else {
                                                                        cmd += " ipv4.ignore-auto-dns no ipv4.dns ''";
                                                                    }
                                                                } else {
                                                                    cmd += " ipv4.method manual ipv4.addresses " + win.shEscape(win.editIp.trim());
                                                                    cmd += " ipv4.gateway " + win.shEscape(win.editGateway.trim());
                                                                    cmd += " ipv4.ignore-auto-dns yes ipv4.dns " + win.shEscape(dnsVal);
                                                                }
                                                                cmd += " && nmcli con up " + nm;
                                                                win.runAction(cmd, "Profil gespeichert und aktiviert.", "Konnte Profil nicht speichern", "network");
                                                            }
                                                        }
                                                    }

                                                    Rectangle {
                                                        Layout.preferredHeight: 30; Layout.preferredWidth: 94; radius: Theme.radiusSm; color: Theme.surface; border.color: Theme.border; border.width: 1
                                                        Text { anchors.centerIn: parent; text: profWrap.modelData.active ? "Trennen" : "Verbinden"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                                        MouseArea {
                                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                            onClicked: {
                                                                var nm = win.shEscape(profWrap.modelData.name);
                                                                var act = profWrap.modelData.active ? "down" : "up";
                                                                win.runAction("nmcli con " + act + " " + nm, profWrap.modelData.active ? "Verbindung getrennt." : "Verbunden.", "Aktion fehlgeschlagen", "network");
                                                            }
                                                        }
                                                    }

                                                    Item { Layout.fillWidth: true }

                                                    Rectangle {
                                                        visible: profWrap.modelData.kind === "WLAN" || profWrap.modelData.kind === "WireGuard" || profWrap.modelData.kind === "OpenVPN"
                                                        Layout.preferredHeight: 30; Layout.preferredWidth: 30; radius: Theme.radiusSm; color: Theme.dangerSoft; border.color: Theme.danger; border.width: 1
                                                        Icon { anchors.centerIn: parent; name: "trash"; size: 13; color: Theme.danger }
                                                        MouseArea {
                                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                            onClicked: {
                                                                win.selectedProfile = "";
                                                                win.runAction("nmcli con delete " + win.shEscape(profWrap.modelData.name), "Profil entfernt.", "Löschen fehlgeschlagen", "network");
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // VPN Import (OpenVPN / WireGuard)
                            Text { text: "VPN hinzufügen"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: 36; radius: 9; color: Theme.surface; border.color: Theme.border; border.width: 1
                                    RowLayout {
                                        anchors.centerIn: parent; spacing: 7
                                        Icon { name: "shield"; size: 13; color: Theme.accent }
                                        Text { text: "OpenVPN (.ovpn) importieren"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.Medium }
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: { win.pendingVpnType = "openvpn"; vpnDialog.open(); }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: 36; radius: 9; color: Theme.surface; border.color: Theme.border; border.width: 1
                                    RowLayout {
                                        anchors.centerIn: parent; spacing: 7
                                        Icon { name: "shield"; size: 13; color: Theme.gold }
                                        Text { text: "WireGuard (.conf) importieren"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.Medium }
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: { win.pendingVpnType = "wireguard"; vpnDialog.open(); }
                                    }
                                }
                            }

                            // Wi-Fi Radio & Scan
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Text { text: "WLAN-Netzwerke"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold; Layout.fillWidth: true }

                                Rectangle {
                                    Layout.preferredHeight: 26; Layout.preferredWidth: scanLbl.implicitWidth + 18; radius: Theme.radiusSm; color: Theme.surface; border.color: Theme.border; border.width: 1
                                    Text { id: scanLbl; anchors.centerIn: parent; text: win.wifiScanning ? "Scanne …" : "Scannen"; color: Theme.accent; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.scanWifi() }
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 5

                                Repeater {
                                    model: win.wifiNetworks

                                    ColumnLayout {
                                        id: wItem
                                        required property var modelData
                                        Layout.fillWidth: true
                                        spacing: 4

                                        Rectangle {
                                            Layout.fillWidth: true; implicitHeight: 40; radius: 9; color: Theme.surface
                                            border.color: wItem.modelData.active ? Theme.accent : Theme.borderSubtle; border.width: 1

                                            RowLayout {
                                                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 8
                                                Icon { name: "wifi"; size: 13; color: wItem.modelData.active ? Theme.accent : Theme.textMuted }
                                                Text { text: wItem.modelData.ssid; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); Layout.fillWidth: true; elide: Text.ElideRight }
                                                Text { text: wItem.modelData.signal + "%"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                                Icon { visible: wItem.modelData.secure; name: "lock"; size: 11; color: Theme.textDim }
                                            }

                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (wItem.modelData.secure && !wItem.modelData.active) {
                                                        win.wifiConnectSsid = (win.wifiConnectSsid === wItem.modelData.ssid) ? "" : wItem.modelData.ssid;
                                                    } else if (!wItem.modelData.active) {
                                                        win.runAction("nmcli dev wifi connect " + win.shEscape(wItem.modelData.ssid), "Mit WLAN verbunden.", "WLAN-Verbindung fehlgeschlagen", "network");
                                                    }
                                                }
                                            }
                                        }

                                        RowLayout {
                                            visible: win.wifiConnectSsid === wItem.modelData.ssid
                                            Layout.fillWidth: true; spacing: 6

                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 30; radius: Theme.radiusSm; color: Theme.bg; border.color: Theme.accent; border.width: 1
                                                TextInput {
                                                    id: wifiPwInput
                                                    anchors.fill: parent; anchors.leftMargin: 9; anchors.rightMargin: 9; verticalAlignment: TextInput.AlignVCenter
                                                    echoMode: TextInput.Password; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); clip: true
                                                    onAccepted: {
                                                        var ssid = wItem.modelData.ssid;
                                                        win.wifiConnectSsid = "";
                                                        win.runAction("nmcli dev wifi connect " + win.shEscape(ssid) + " password " + win.shEscape(text), "Mit " + ssid + " verbunden.", "WLAN-Verbindung fehlgeschlagen", "network");
                                                    }
                                                }
                                            }

                                            Rectangle {
                                                Layout.preferredHeight: 30; Layout.preferredWidth: 82; radius: Theme.radiusSm; color: Theme.accent
                                                Text { anchors.centerIn: parent; text: "Verbinden"; color: Theme.accentText; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold }
                                                MouseArea {
                                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        var ssid = wItem.modelData.ssid;
                                                        var pw = wifiPwInput.text;
                                                        win.wifiConnectSsid = "";
                                                        win.runAction("nmcli dev wifi connect " + win.shEscape(ssid) + " password " + win.shEscape(pw), "Mit " + ssid + " verbunden.", "WLAN-Verbindung fehlgeschlagen", "network");
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ==========================
                        // PAGE 2: BENUTZER & AVATAR
                        // ==========================
                        ColumnLayout {
                            visible: win.activePage === "users"
                            Layout.fillWidth: true
                            spacing: 12

                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "Vorhandene Konten"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold; Layout.fillWidth: true }
                                Rectangle {
                                    Layout.preferredHeight: 28; Layout.preferredWidth: 124; radius: Theme.radiusSm
                                    color: win.showNewUserForm ? Theme.accentSoft : Theme.surface
                                    border.color: win.showNewUserForm ? Theme.accent : Theme.border; border.width: 1
                                    RowLayout {
                                        anchors.centerIn: parent; spacing: 5
                                        Icon { name: "plus"; size: 12; color: Theme.accent }
                                        Text { text: "Neuer Benutzer"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.Medium }
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.showNewUserForm = !win.showNewUserForm }
                                }
                            }

                            Rectangle {
                                visible: win.showNewUserForm
                                Layout.fillWidth: true
                                implicitHeight: newUserCol.implicitHeight + 24
                                radius: Theme.radiusMd; color: Theme.bg; border.color: Theme.border; border.width: 1

                                ColumnLayout {
                                    id: newUserCol
                                    anchors.fill: parent; anchors.margins: 12; spacing: 8
                                    property bool makeAdmin: false

                                    GridLayout {
                                        Layout.fillWidth: true; columns: 2; columnSpacing: 10; rowSpacing: 8
                                        Text { text: "Benutzername"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                        Rectangle {
                                            Layout.fillWidth: true; Layout.preferredHeight: 30; radius: Theme.radiusSm; color: Theme.surface; border.color: Theme.border; border.width: 1
                                            TextInput { id: nuUser; anchors.fill: parent; anchors.leftMargin: 9; anchors.rightMargin: 9; verticalAlignment: TextInput.AlignVCenter; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); clip: true }
                                        }
                                        Text { text: "Anzeigename"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                        Rectangle {
                                            Layout.fillWidth: true; Layout.preferredHeight: 30; radius: Theme.radiusSm; color: Theme.surface; border.color: Theme.border; border.width: 1
                                            TextInput { id: nuName; anchors.fill: parent; anchors.leftMargin: 9; anchors.rightMargin: 9; verticalAlignment: TextInput.AlignVCenter; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); clip: true }
                                        }
                                        Text { text: "Passwort"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                        Rectangle {
                                            Layout.fillWidth: true; Layout.preferredHeight: 30; radius: Theme.radiusSm; color: Theme.surface; border.color: Theme.border; border.width: 1
                                            TextInput { id: nuPw; echoMode: TextInput.Password; anchors.fill: parent; anchors.leftMargin: 9; anchors.rightMargin: 9; verticalAlignment: TextInput.AlignVCenter; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); clip: true }
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 8
                                        Rectangle {
                                            Layout.preferredHeight: 28; Layout.preferredWidth: 116; radius: Theme.radiusSm
                                            color: newUserCol.makeAdmin ? Theme.surfaceActive : Theme.surface
                                            border.color: newUserCol.makeAdmin ? Theme.accent : Theme.border; border.width: 1
                                            Text { anchors.centerIn: parent; text: newUserCol.makeAdmin ? "Admin (wheel): Ja" : "Admin: Nein"; color: newUserCol.makeAdmin ? Theme.accent : Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: newUserCol.makeAdmin = !newUserCol.makeAdmin }
                                        }
                                        Item { Layout.fillWidth: true }
                                        Rectangle {
                                            Layout.preferredHeight: 28; Layout.preferredWidth: 96; radius: Theme.radiusSm; color: Theme.accent
                                            Text { anchors.centerIn: parent; text: "Erstellen"; color: Theme.accentText; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    var u = nuUser.text.trim().toLowerCase();
                                                    var n = nuName.text.trim();
                                                    var p = nuPw.text;
                                                    if (!/^[a-z_][a-z0-9_-]*$/.test(u)) { win.setStatus("Ungültiger Benutzername (nur Kleinbuchstaben, Zahlen, _/-).", true); return; }
                                                    if (p.length < 8) { win.setStatus("Passwort muss mindestens 8 Zeichen lang sein.", true); return; }
                                                    var grpFlag = newUserCol.makeAdmin ? " -G wheel" : "";
                                                    var cmd = "pkexec sh -c " + win.shEscape("useradd -m -s /usr/bin/fish -c " + win.shEscape(n || u) + grpFlag + " " + u + " && printf '%s:%s\\n' " + win.shEscape(u) + " " + win.shEscape(p) + " | chpasswd");
                                                    win.showNewUserForm = false;
                                                    nuUser.text = ""; nuName.text = ""; nuPw.text = "";
                                                    win.runAction(cmd, "Benutzer " + u + " erstellt.", "Benutzeranlage fehlgeschlagen", "users");
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Repeater {
                                model: win.userList

                                ColumnLayout {
                                    id: uWrap
                                    required property var modelData
                                    readonly property bool expanded: win.selectedUser === modelData.user
                                    Layout.fillWidth: true
                                    spacing: 4

                                    Rectangle {
                                        Layout.fillWidth: true; implicitHeight: 56; radius: Theme.radiusMd
                                        color: uWrap.expanded ? Theme.surfaceActive : Theme.surface
                                        border.color: uWrap.expanded ? Theme.accent : (uWrap.modelData.current ? Theme.border : Theme.borderSubtle); border.width: 1

                                        RowLayout {
                                            anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 12

                                            Rectangle {
                                                Layout.preferredWidth: 34; Layout.preferredHeight: 34; radius: Theme.radiusLg
                                                color: Theme.surfaceActive; border.color: Theme.border; border.width: 1; clip: true
                                                Image {
                                                    anchors.fill: parent
                                                    visible: uWrap.modelData.avatar.length > 0
                                                    source: uWrap.modelData.avatar.length > 0 ? ("file://" + uWrap.modelData.avatar + "?v=" + win.avatarVersion) : ""
                                                    fillMode: Image.PreserveAspectCrop
                                                    cache: false
                                                }
                                                Text {
                                                    anchors.centerIn: parent
                                                    visible: uWrap.modelData.avatar.length === 0
                                                    text: (uWrap.modelData.name || uWrap.modelData.user).slice(0, 1).toUpperCase()
                                                    color: Theme.accent; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 13 + Theme.fontOffset); font.weight: Font.Bold
                                                }
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true; spacing: 1
                                                Text { text: uWrap.modelData.name + (uWrap.modelData.current ? "  (du)" : ""); color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.DemiBold }
                                                Text { text: uWrap.modelData.user + " · " + uWrap.modelData.shell; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                            }

                                            Rectangle {
                                                visible: uWrap.modelData.admin
                                                Layout.preferredHeight: 20; Layout.preferredWidth: 52; radius: Theme.radiusMd
                                                color: Theme.goldSoft; border.color: Theme.gold; border.width: 1
                                                Text { anchors.centerIn: parent; text: "Admin"; color: Theme.gold; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 9 + Theme.fontOffset); font.weight: Font.DemiBold }
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: win.selectedUser = (win.selectedUser === uWrap.modelData.user) ? "" : uWrap.modelData.user
                                        }
                                    }

                                    Rectangle {
                                        visible: uWrap.expanded
                                        Layout.fillWidth: true
                                        implicitHeight: uEdCol.implicitHeight + 24
                                        radius: Theme.radiusMd; color: Theme.bg; border.color: Theme.border; border.width: 1

                                        ColumnLayout {
                                            id: uEdCol
                                            anchors.fill: parent; anchors.margins: 12; spacing: 10

                                            // Avatar row
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 8
                                                Text { text: "Benutzerbild"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); Layout.fillWidth: true }
                                                Rectangle {
                                                    Layout.preferredHeight: 28; Layout.preferredWidth: 100; radius: Theme.radiusSm; color: Theme.surface; border.color: Theme.border; border.width: 1
                                                    Text { anchors.centerIn: parent; text: "Bild wählen"; color: Theme.accent; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.Medium }
                                                    MouseArea {
                                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                        onClicked: { win.avatarTargetUser = uWrap.modelData.user; avatarDialog.open(); }
                                                    }
                                                }
                                                Rectangle {
                                                    visible: uWrap.modelData.avatar.length > 0
                                                    Layout.preferredHeight: 28; Layout.preferredWidth: 82; radius: Theme.radiusSm; color: Theme.dangerSoft; border.color: Theme.danger; border.width: 1
                                                    Text { anchors.centerIn: parent; text: "Entfernen"; color: Theme.danger; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                                    MouseArea {
                                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            var u = uWrap.modelData.user;
                                                            if (u === win.currentUser) {
                                                                win.runAction("rm -f \"$HOME/.face\"", "Benutzerbild entfernt.", "Entfernen fehlgeschlagen", "users");
                                                            } else {
                                                                win.runAction("pkexec rm -f " + win.shEscape("/home/" + u + "/.face"), "Benutzerbild entfernt.", "Entfernen fehlgeschlagen", "users");
                                                            }
                                                        }
                                                    }
                                                }
                                            }

                                            GridLayout {
                                                Layout.fillWidth: true; columns: 2; columnSpacing: 10; rowSpacing: 8
                                                Text { text: "Anzeigename"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 30; radius: Theme.radiusSm; color: Theme.surface; border.color: Theme.border; border.width: 1
                                                    TextInput { id: edRealName; text: uWrap.modelData.name; anchors.fill: parent; anchors.leftMargin: 9; anchors.rightMargin: 9; verticalAlignment: TextInput.AlignVCenter; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); clip: true }
                                                }
                                                Text { text: "Neues Passwort"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 30; radius: Theme.radiusSm; color: Theme.surface; border.color: Theme.border; border.width: 1
                                                    TextInput { id: edPw; echoMode: TextInput.Password; anchors.fill: parent; anchors.leftMargin: 9; anchors.rightMargin: 9; verticalAlignment: TextInput.AlignVCenter; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); clip: true }
                                                }
                                            }

                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 8
                                                Rectangle {
                                                    Layout.preferredHeight: 28; Layout.preferredWidth: 116; radius: Theme.radiusSm; color: Theme.accent
                                                    Text { anchors.centerIn: parent; text: "Name speichern"; color: Theme.accentText; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold }
                                                    MouseArea {
                                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                        onClicked: win.runAction("pkexec usermod -c " + win.shEscape(edRealName.text.trim()) + " " + win.shEscape(uWrap.modelData.user), "Anzeigename aktualisiert.", "Speichern fehlgeschlagen", "users")
                                                    }
                                                }
                                                Rectangle {
                                                    Layout.preferredHeight: 28; Layout.preferredWidth: 122; radius: Theme.radiusSm; color: Theme.surface; border.color: Theme.border; border.width: 1
                                                    Text { anchors.centerIn: parent; text: "Passwort setzen"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                                    MouseArea {
                                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            if (edPw.text.length < 8) { win.setStatus("Passwort muss mindestens 8 Zeichen lang sein.", true); return; }
                                                            var pw = edPw.text; edPw.text = "";
                                                            win.runAction("pkexec sh -c " + win.shEscape("printf '%s:%s\\n' " + win.shEscape(uWrap.modelData.user) + " " + win.shEscape(pw) + " | chpasswd"), "Passwort aktualisiert.", "Passwortänderung fehlgeschlagen", "users");
                                                        }
                                                    }
                                                }
                                                Item { Layout.fillWidth: true }
                                                Rectangle {
                                                    visible: !uWrap.modelData.current
                                                    Layout.preferredHeight: 28; Layout.preferredWidth: 28; radius: Theme.radiusSm; color: Theme.dangerSoft; border.color: Theme.danger; border.width: 1
                                                    Icon { anchors.centerIn: parent; name: "trash"; size: 12; color: Theme.danger }
                                                    MouseArea {
                                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            var u = uWrap.modelData.user;
                                                            win.selectedUser = "";
                                                            win.runAction("pkexec userdel -r " + win.shEscape(u), "Benutzer entfernt.", "Löschen fehlgeschlagen", "users");
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Text {
                                visible: !win.hasPolkitAgent
                                Layout.fillWidth: true; wrapMode: Text.WordWrap
                                text: "Hinweis: Es läuft aktuell kein grafischer Polkit-Agent. Admin-Aktionen per pkexec benötigen sonst eine Bestätigung über das Terminal."
                                color: Theme.gold; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                            }
                        }

                        // ==========================
                        // PAGE 3: AUDIO (fixed parser + mute + sliders!)
                        // ==========================
                        ColumnLayout {
                            visible: win.activePage === "audio"
                            Layout.fillWidth: true
                            spacing: 12

                            Text { text: "Ausgabegeräte (Lautsprecher / Kopfhörer)"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold }

                            Text {
                                visible: win.audioSinks.length === 0
                                text: "Keine Ausgabegeräte gefunden."
                                color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                            }

                            Repeater {
                                model: win.audioSinks

                                Rectangle {
                                    id: sinkRow
                                    required property var modelData
                                    Layout.fillWidth: true; implicitHeight: 68; radius: Theme.radiusMd
                                    color: modelData.active ? Theme.surfaceActive : Theme.surface
                                    border.color: modelData.active ? Theme.accent : Theme.borderSubtle; border.width: 1

                                    ColumnLayout {
                                        anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; anchors.topMargin: 10; anchors.bottomMargin: 10; spacing: 8

                                        RowLayout {
                                            Layout.fillWidth: true; spacing: 10
                                            Rectangle {
                                                width: 24; height: 24; radius: 12; color: sinkRow.modelData.muted ? Theme.dangerSoft : "transparent"
                                                Icon { anchors.centerIn: parent; name: sinkRow.modelData.muted ? "volume-off" : "volume"; size: 15; color: sinkRow.modelData.muted ? Theme.danger : (sinkRow.modelData.active ? Theme.accent : Theme.textDim) }
                                                MouseArea {
                                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                    onClicked: win.runAction("wpctl set-mute " + sinkRow.modelData.id + " toggle", sinkRow.modelData.muted ? "Ton aktiviert." : "Stummgeschaltet.", "Mute fehlgeschlagen", "audio")
                                                }
                                            }
                                            Text {
                                                text: sinkRow.modelData.name
                                                color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: sinkRow.modelData.active ? Font.DemiBold : Font.Normal
                                                elide: Text.ElideRight; Layout.fillWidth: true
                                                MouseArea {
                                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                    onClicked: win.runAction("ursaos-audio-default " + sinkRow.modelData.id, "Ausgabegerät gewechselt.", "Wechsel fehlgeschlagen", "audio")
                                                }
                                            }
                                            Text { text: sinkRow.modelData.muted ? "Stumm" : (sinkRow.modelData.vol + "%"); color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                        }

                                        Rectangle {
                                            id: sinkTrack
                                            Layout.fillWidth: true; Layout.preferredHeight: 6; radius: 3; color: Theme.bg
                                            Rectangle { height: parent.height; width: Math.max(6, parent.width * Math.min(1, sinkRow.modelData.vol / 100.0)); radius: 3; color: sinkRow.modelData.muted ? Theme.textDim : Theme.accent }
                                            MouseArea {
                                                anchors.fill: parent; anchors.topMargin: -6; anchors.bottomMargin: -6; cursorShape: Qt.PointingHandCursor
                                                onClicked: function(m) {
                                                    var pct = Math.max(0, Math.min(100, Math.round(m.x * 100 / width)));
                                                    win.runAction("wpctl set-volume " + sinkRow.modelData.id + " " + (pct / 100.0).toFixed(2), "Lautstärke: " + pct + "%", "Lautstärke fehlgeschlagen", "audio");
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Text { text: "Eingabegeräte (Mikrofon)"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold; Layout.topMargin: 6 }

                            Text {
                                visible: win.audioSources.length === 0
                                text: "Keine Eingabegeräte gefunden."
                                color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                            }

                            Repeater {
                                model: win.audioSources

                                Rectangle {
                                    id: srcRow
                                    required property var modelData
                                    Layout.fillWidth: true; implicitHeight: 68; radius: Theme.radiusMd
                                    color: modelData.active ? Theme.surfaceActive : Theme.surface
                                    border.color: modelData.active ? Theme.accent : Theme.borderSubtle; border.width: 1

                                    ColumnLayout {
                                        anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; anchors.topMargin: 10; anchors.bottomMargin: 10; spacing: 8

                                        RowLayout {
                                            Layout.fillWidth: true; spacing: 10
                                            Rectangle {
                                                width: 24; height: 24; radius: 12; color: srcRow.modelData.muted ? Theme.dangerSoft : "transparent"
                                                Icon { anchors.centerIn: parent; name: srcRow.modelData.muted ? "mic-off" : "mic"; size: 15; color: srcRow.modelData.muted ? Theme.danger : (srcRow.modelData.active ? Theme.accent : Theme.textDim) }
                                                MouseArea {
                                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                    onClicked: win.runAction("wpctl set-mute " + srcRow.modelData.id + " toggle", srcRow.modelData.muted ? "Mikrofon aktiviert." : "Mikrofon stumm.", "Mute fehlgeschlagen", "audio")
                                                }
                                            }
                                            Text {
                                                text: srcRow.modelData.name
                                                color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: srcRow.modelData.active ? Font.DemiBold : Font.Normal
                                                elide: Text.ElideRight; Layout.fillWidth: true
                                                MouseArea {
                                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                    onClicked: win.runAction("wpctl set-default " + srcRow.modelData.id, "Mikrofon gewechselt.", "Wechsel fehlgeschlagen", "audio")
                                                }
                                            }
                                            Text { text: srcRow.modelData.muted ? "Stumm" : (srcRow.modelData.vol + "%"); color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                        }

                                        Rectangle {
                                            id: srcTrack
                                            Layout.fillWidth: true; Layout.preferredHeight: 6; radius: 3; color: Theme.bg
                                            Rectangle { height: parent.height; width: Math.max(6, parent.width * Math.min(1, srcRow.modelData.vol / 100.0)); radius: 3; color: srcRow.modelData.muted ? Theme.textDim : Theme.gold }
                                            MouseArea {
                                                anchors.fill: parent; anchors.topMargin: -6; anchors.bottomMargin: -6; cursorShape: Qt.PointingHandCursor
                                                onClicked: function(m) {
                                                    var pct = Math.max(0, Math.min(100, Math.round(m.x * 100 / width)));
                                                    win.runAction("wpctl set-volume " + srcRow.modelData.id + " " + (pct / 100.0).toFixed(2), "Mikrofon: " + pct + "%", "Pegel fehlgeschlagen", "audio");
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ==========================
                        // PAGE 4: BLUETOOTH
                        // ==========================
                        ColumnLayout {
                            visible: win.activePage === "bluetooth"
                            Layout.fillWidth: true
                            spacing: 12

                            Rectangle {
                                Layout.fillWidth: true; implicitHeight: 54; radius: Theme.radiusMd; color: Theme.surface
                                border.color: win.btPowered ? Theme.border : Theme.borderSubtle; border.width: 1
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 12
                                    Icon { name: "bluetooth"; size: 17; color: win.btPowered ? Theme.accent : Theme.textDim }
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 1
                                        Text { text: "Bluetooth"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 13 + Theme.fontOffset); font.weight: Font.DemiBold }
                                        Text { text: win.btPowered ? "Eingeschaltet" : "Ausgeschaltet"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                    }
                                    Rectangle {
                                        Layout.preferredHeight: 28; Layout.preferredWidth: 74; radius: Theme.radiusSm
                                        color: win.btPowered ? Theme.accent : Theme.bg
                                        border.color: win.btPowered ? Theme.accent : Theme.border; border.width: 1
                                        Text { anchors.centerIn: parent; text: win.btPowered ? "An" : "Aus"; color: win.btPowered ? Theme.accentText : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.runAction("bluetoothctl power " + (win.btPowered ? "off" : "on"), win.btPowered ? "Bluetooth ausgeschaltet." : "Bluetooth eingeschaltet.", "Bluetooth-Fehler", "bluetooth") }
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "Gekoppelte Geräte"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold; Layout.fillWidth: true }
                                Rectangle {
                                    visible: win.btPowered
                                    Layout.preferredHeight: 26; Layout.preferredWidth: btScanLbl.implicitWidth + 20; radius: Theme.radiusSm; color: Theme.surface; border.color: Theme.border; border.width: 1
                                    Text { id: btScanLbl; anchors.centerIn: parent; text: win.btScanning ? "Suche …" : "Gerät hinzufügen"; color: Theme.accent; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.scanBluetooth() }
                                }
                            }

                            Text { visible: win.btPaired.length === 0; text: "Keine gekoppelten Geräte."; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }

                            Repeater {
                                model: win.btPaired
                                Rectangle {
                                    id: btpRow
                                    required property var modelData
                                    Layout.fillWidth: true; implicitHeight: 48; radius: Theme.radiusMd
                                    color: modelData.connected ? Theme.surfaceActive : Theme.surface
                                    border.color: modelData.connected ? Theme.accent : Theme.borderSubtle; border.width: 1
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 12; spacing: 10
                                        Icon { name: "bluetooth"; size: 14; color: btpRow.modelData.connected ? Theme.accent : Theme.textDim }
                                        ColumnLayout {
                                            Layout.fillWidth: true; spacing: 1
                                            Text { text: btpRow.modelData.name; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); elide: Text.ElideRight; Layout.fillWidth: true }
                                            Text { text: btpRow.modelData.connected ? "Verbunden" : "Getrennt"; color: btpRow.modelData.connected ? Theme.accent : Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                        }
                                        Rectangle {
                                            visible: btpRow.modelData.connected && Number(btpRow.modelData.battery) >= 0
                                            Layout.preferredHeight: 22
                                            Layout.preferredWidth: btSetBattTxt.implicitWidth + 14
                                            radius: 11
                                            color: Theme.bg
                                            border.color: Number(btpRow.modelData.battery) < 20 ? Theme.danger : (Number(btpRow.modelData.battery) < 40 ? Theme.gold : Theme.borderSubtle)
                                            border.width: 1
                                            Text {
                                                id: btSetBattTxt
                                                anchors.centerIn: parent
                                                text: Number(btpRow.modelData.battery) + "%"
                                                color: Number(btpRow.modelData.battery) < 20 ? Theme.danger : (Number(btpRow.modelData.battery) < 40 ? Theme.gold : Theme.textMuted)
                                                font.family: Theme.fontMono
                                                font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                            }
                                        }
                                        Rectangle {
                                            Layout.preferredHeight: 26; Layout.preferredWidth: 82; radius: Theme.radiusSm; color: Theme.bg; border.color: Theme.border; border.width: 1
                                            Text { anchors.centerIn: parent; text: btpRow.modelData.connected ? "Trennen" : "Verbinden"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.runAction("bluetoothctl " + (btpRow.modelData.connected ? "disconnect " : "connect ") + btpRow.modelData.mac, btpRow.modelData.connected ? "Getrennt." : "Verbunden.", "Bluetooth-Fehler", "bluetooth") }
                                        }
                                        Rectangle {
                                            Layout.preferredHeight: 26; Layout.preferredWidth: 26; radius: Theme.radiusSm; color: Theme.dangerSoft; border.color: Theme.danger; border.width: 1
                                            Icon { anchors.centerIn: parent; name: "trash"; size: 12; color: Theme.danger }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.runAction("bluetoothctl remove " + btpRow.modelData.mac, "Gerät entfernt.", "Entfernen fehlgeschlagen", "bluetooth") }
                                        }
                                    }
                                }
                            }

                            Text { visible: win.btFound.length > 0; text: "Gefundene Geräte"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold; Layout.topMargin: 4 }

                            Repeater {
                                model: win.btFound
                                Rectangle {
                                    id: btfRow
                                    required property var modelData
                                    Layout.fillWidth: true; implicitHeight: 44; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 12; spacing: 10
                                        Icon { name: "bluetooth"; size: 13; color: Theme.textMuted }
                                        Text { text: btfRow.modelData.name; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); elide: Text.ElideRight; Layout.fillWidth: true }
                                        Rectangle {
                                            Layout.preferredHeight: 26; Layout.preferredWidth: 82; radius: Theme.radiusSm; color: Theme.accent
                                            Text { anchors.centerIn: parent; text: "Koppeln"; color: Theme.accentText; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.DemiBold }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.runAction("/usr/bin/ursaos-bt-pair " + btfRow.modelData.mac, "Gekoppelt & verbunden.", "Koppeln fehlgeschlagen", "bluetooth") }
                                        }
                                    }
                                }
                            }
                        }

                        // ==========================
                        // PAGE 5: DISPLAYS (visual canvas + native badge + res/Hz/scale/rotation/brightness)
                        // ==========================
                        ColumnLayout {
                            visible: win.activePage === "displays"
                            Layout.fillWidth: true
                            spacing: 12

                            // Visual Arrangement Canvas
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 132
                                radius: Theme.radiusMd
                                color: Theme.bg
                                border.color: Theme.borderSubtle
                                border.width: 1

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 10

                                    Repeater {
                                        model: win.displayList
                                        Rectangle {
                                            id: arrTile
                                            required property var modelData
                                            readonly property real aspect: modelData.height > 0 ? Math.min(2.2, Math.max(1.2, modelData.width / modelData.height)) : 1.6
                                            Layout.preferredHeight: 82
                                            Layout.preferredWidth: Math.round(82 * aspect)
                                            radius: 9
                                            color: modelData.disabled ? "#151b19" : Theme.surfaceActive
                                            border.color: modelData.disabled ? Theme.borderSubtle : Theme.accent
                                            border.width: modelData.disabled ? 1 : 1.5

                                            ColumnLayout {
                                                anchors.centerIn: parent
                                                spacing: 2
                                                Text {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    text: arrTile.modelData.name
                                                    color: arrTile.modelData.disabled ? Theme.textDim : Theme.text
                                                    font.family: Theme.fontSans
                                                    font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                                    font.weight: Font.DemiBold
                                                }
                                                Text {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    text: arrTile.modelData.res.replace("x", " × ") + " · " + arrTile.modelData.hz + " Hz"
                                                    color: arrTile.modelData.disabled ? Theme.textDim : Theme.accent
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                                }
                                            }
                                        }
                                    }
                                }

                                Text {
                                    visible: win.displayList.length === 1
                                    anchors.bottom: parent.bottom
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.bottomMargin: 8
                                    text: "Schließe einen zweiten Monitor an, um Bildschirme anzuordnen oder zu spiegeln."
                                    color: Theme.textDim
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                }
                            }

                            Repeater {
                                model: win.displayList
                                Rectangle {
                                    id: dispCard
                                    required property var modelData
                                    Layout.fillWidth: true
                                    implicitHeight: dispCol.implicitHeight + 28
                                    radius: Theme.radiusMd; color: Theme.surface
                                    border.color: modelData.disabled ? Theme.borderSubtle : Theme.border; border.width: 1

                                    function validScales(res) {
                                        var parts = String(res || "").split("x");
                                        var w = parseInt(parts[0], 10);
                                        var h = parseInt(parts[1], 10);
                                        if (!w || !h) return [1.0, 1.25, 1.5, 2.0];
                                        var out = [];
                                        for (var n = 120; n <= 240; n++) {
                                            if ((w * 120) % n === 0 && (h * 120) % n === 0) {
                                                out.push(n / 120);
                                            }
                                        }
                                        return out.length > 0 ? out : [1.0, 1.25, 1.5, 2.0];
                                    }

                                    function formatScale(s) {
                                        if (Math.abs(s - Math.round(s)) < 0.001) return Math.round(s).toFixed(1) + "×";
                                        return Number(Number(s).toFixed(2)) + "×";
                                    }

                                    function applyMonitor(res, hz, scale, transform, colorMode, sdrBrightness) {
                                        var mode = (colorMode !== undefined) ? String(colorMode) : String(modelData.colorMode || "sdr");
                                        var useHdr = (mode === "hdr");
                                        var sdrB = (sdrBrightness !== undefined) ? Number(sdrBrightness) : Number(modelData.sdrBrightness || 1.0);
                                        if (!useHdr) sdrB = 1.0;
                                        var modeLabel = (mode === "hdr") ? ", HDR" : ((mode === "sdr10") ? ", 10-Bit sRGB" : "");
                                        win.persistHypr({ monitor: { name: modelData.name, res: res, hz: hz, x: modelData.x, y: modelData.y, scale: scale, transform: transform, hdr: useHdr, colorMode: mode, sdrBrightness: sdrB } });
                                        win.runAction("sleep 0.25",
                                                      modelData.name + " gespeichert & aktiv (" + res.replace("x", "×") + " @ " + hz + " Hz, " + dispCard.formatScale(scale) + modeLabel + ").",
                                                      "Monitor-Einstellung fehlgeschlagen", "displays");
                                    }

                                    ColumnLayout {
                                        id: dispCol
                                        anchors.fill: parent; anchors.margins: 14; spacing: 12

                                        // Monitor Header
                                        RowLayout {
                                            Layout.fillWidth: true; spacing: 10
                                            Icon { name: "monitor"; size: 17; color: dispCard.modelData.disabled ? Theme.textDim : Theme.accent }
                                            ColumnLayout {
                                                Layout.fillWidth: true; spacing: 1
                                                Text { text: dispCard.modelData.desc || dispCard.modelData.name; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 13 + Theme.fontOffset); font.weight: Font.DemiBold; elide: Text.ElideRight; Layout.fillWidth: true }
                                                Text { text: dispCard.modelData.name + " · nativ " + dispCard.modelData.nativeRes.replace("x", "×") + " @ " + dispCard.modelData.nativeHz + " Hz"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                            }
                                            Rectangle {
                                                visible: win.displayList.length > 1
                                                Layout.preferredHeight: 24; Layout.preferredWidth: 52; radius: Theme.radiusSm
                                                color: dispCard.modelData.disabled ? Theme.bg : Theme.accentSoft
                                                border.color: dispCard.modelData.disabled ? Theme.border : Theme.accent; border.width: 1
                                                Text { anchors.centerIn: parent; text: dispCard.modelData.disabled ? "Aus" : "An"; color: dispCard.modelData.disabled ? Theme.textMuted : Theme.accent; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.DemiBold }
                                                MouseArea {
                                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (dispCard.modelData.disabled) {
                                                            win.runAction("hyprctl keyword monitor " + win.shEscape(dispCard.modelData.name + ",preferred,auto,1"), dispCard.modelData.name + " aktiviert.", "Aktivieren fehlgeschlagen", "displays");
                                                        } else {
                                                            win.runAction("hyprctl keyword monitor " + win.shEscape(dispCard.modelData.name + ",disable"), dispCard.modelData.name + " deaktiviert.", "Deaktivieren fehlgeschlagen", "displays");
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        // Native resolution status card
                                        Rectangle {
                                            visible: !dispCard.modelData.disabled
                                            Layout.fillWidth: true
                                            implicitHeight: natCol.implicitHeight + 16
                                            radius: 9
                                            color: dispCard.modelData.isNative ? Theme.surface : "#1f1d17"
                                            border.color: dispCard.modelData.isNative ? Theme.border : "#4a3f28"
                                            border.width: 1

                                            ColumnLayout {
                                                id: natCol
                                                anchors.fill: parent; anchors.margins: 10; spacing: 2
                                                RowLayout {
                                                    spacing: 6
                                                    Icon { name: dispCard.modelData.isNative ? "check" : "monitor"; size: 12; color: dispCard.modelData.isNative ? Theme.accent : Theme.gold }
                                                    Text {
                                                        text: dispCard.modelData.isNative ? "Native Auflösung" : "Abweichende Auflösung"
                                                        color: dispCard.modelData.isNative ? Theme.accent : Theme.gold
                                                        font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold
                                                    }
                                                }
                                                Text {
                                                    text: dispCard.modelData.modeCount <= 1
                                                          ? "Läuft nativ. Dieses Display meldet per EDID nur einen festen Hardware-Modus (" + dispCard.modelData.nativeRes.replace("x", "×") + " @ " + dispCard.modelData.nativeHz + " Hz)."
                                                          : (dispCard.modelData.isNative ? "Läuft mit der nativen Auflösung und höchsten Bildwiederholrate." : "Nativ empfohlen: " + dispCard.modelData.nativeRes.replace("x", "×") + " @ " + dispCard.modelData.nativeHz + " Hz.")
                                                    color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); wrapMode: Text.WordWrap; Layout.fillWidth: true
                                                }
                                            }
                                        }

                                        // Auflösung
                                        RowLayout {
                                            visible: !dispCard.modelData.disabled
                                            Layout.fillWidth: true; spacing: 8
                                            Text { text: "Auflösung"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); Layout.preferredWidth: 106 }
                                            Flow {
                                                Layout.fillWidth: true; spacing: 6
                                                Repeater {
                                                    model: dispCard.modelData.resolutions
                                                    Rectangle {
                                                        id: resChip
                                                        required property string modelData
                                                        readonly property bool active: dispCard.modelData.res === modelData
                                                        width: resLbl.implicitWidth + 16; height: 26; radius: Theme.radiusSm
                                                        color: active ? Theme.accentSoft : Theme.bg
                                                        border.color: active ? Theme.accent : Theme.border; border.width: 1
                                                        Text { id: resLbl; anchors.centerIn: parent; text: resChip.modelData.replace("x", "×") + (resChip.modelData === dispCard.modelData.nativeRes ? " · nativ" : ""); color: resChip.active ? Theme.accent : Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                                        MouseArea {
                                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                            onClicked: {
                                                                var avail = dispCard.modelData.allModes[resChip.modelData] || [dispCard.modelData.hz];
                                                                dispCard.applyMonitor(resChip.modelData, avail[0], dispCard.modelData.scale, dispCard.modelData.transform);
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        // Bildwiederholrate
                                        RowLayout {
                                            visible: !dispCard.modelData.disabled
                                            Layout.fillWidth: true; spacing: 8
                                            Text { text: "Bildwiederholrate"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); Layout.preferredWidth: 106 }
                                            Flow {
                                                Layout.fillWidth: true; spacing: 6
                                                Repeater {
                                                    model: dispCard.modelData.rates
                                                    Rectangle {
                                                        id: hzChip
                                                        required property int modelData
                                                        readonly property bool active: dispCard.modelData.hz === modelData
                                                        width: hzLbl.implicitWidth + 18; height: 26; radius: Theme.radiusSm
                                                        color: active ? Theme.accentSoft : Theme.bg
                                                        border.color: active ? Theme.accent : Theme.border; border.width: 1
                                                        Text { id: hzLbl; anchors.centerIn: parent; text: hzChip.modelData + " Hz"; color: hzChip.active ? Theme.accent : Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                                        MouseArea {
                                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                            onClicked: dispCard.applyMonitor(dispCard.modelData.res, hzChip.modelData, dispCard.modelData.scale, dispCard.modelData.transform)
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        // Skalierung
                                        RowLayout {
                                            visible: !dispCard.modelData.disabled
                                            Layout.fillWidth: true; spacing: 8
                                            Text { text: "Skalierung"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); Layout.preferredWidth: 106 }
                                            Flow {
                                                Layout.fillWidth: true
                                                spacing: 6
                                                Repeater {
                                                    model: dispCard.validScales(dispCard.modelData.res)
                                                    Rectangle {
                                                        id: scChip
                                                        required property real modelData
                                                        readonly property bool active: Math.abs(dispCard.modelData.scale - modelData) < 0.015
                                                        width: 52; height: 26; radius: Theme.radiusSm
                                                        color: active ? Theme.accentSoft : Theme.bg
                                                        border.color: active ? Theme.accent : Theme.border; border.width: 1
                                                        Text { anchors.centerIn: parent; text: dispCard.formatScale(scChip.modelData); color: scChip.active ? Theme.accent : Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                                        MouseArea {
                                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                            onClicked: dispCard.applyMonitor(dispCard.modelData.res, dispCard.modelData.hz, scChip.modelData, dispCard.modelData.transform)
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        // Farbmodus (8-Bit sRGB / 10-Bit sRGB / HDR)
                                        RowLayout {
                                            visible: !dispCard.modelData.disabled && Boolean(dispCard.modelData.hdrCapable)
                                            Layout.fillWidth: true; spacing: 8
                                            Text { text: "Farbmodus"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); Layout.preferredWidth: 106 }
                                            Flow {
                                                Layout.fillWidth: true
                                                spacing: 6
                                                Repeater {
                                                    model: [
                                                        { label: "8-Bit sRGB", mode: "sdr" },
                                                        { label: "10-Bit sRGB", mode: "sdr10" },
                                                        { label: "HDR (10-Bit)", mode: "hdr" }
                                                    ]
                                                    Rectangle {
                                                        id: hdrChip
                                                        required property var modelData
                                                        readonly property bool active: String(dispCard.modelData.colorMode || "sdr") === hdrChip.modelData.mode
                                                        width: hdrLbl.implicitWidth + 18; height: 26; radius: Theme.radiusSm
                                                        color: active ? Theme.accentSoft : Theme.bg
                                                        border.color: active ? Theme.accent : Theme.border; border.width: 1
                                                        Text { id: hdrLbl; anchors.centerIn: parent; text: hdrChip.modelData.label; color: hdrChip.active ? Theme.accent : Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                                        MouseArea {
                                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                            onClicked: dispCard.applyMonitor(dispCard.modelData.res, dispCard.modelData.hz, dispCard.modelData.scale, dispCard.modelData.transform, hdrChip.modelData.mode, hdrChip.modelData.mode === "hdr" ? (dispCard.modelData.sdrBrightness > 0.4 ? dispCard.modelData.sdrBrightness : 1.0) : 1.0)
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        // SDR-Helligkeit (nur bei aktivem HDR)
                                        RowLayout {
                                            visible: !dispCard.modelData.disabled && Boolean(dispCard.modelData.hdrCapable) && String(dispCard.modelData.colorMode || "sdr") === "hdr"
                                            Layout.fillWidth: true; spacing: 8
                                            Text { text: "SDR-Helligkeit"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); Layout.preferredWidth: 106 }
                                            Flow {
                                                Layout.fillWidth: true
                                                spacing: 6
                                                Repeater {
                                                    model: [0.5, 0.7, 0.85, 1.0, 1.2]
                                                    Rectangle {
                                                        id: sdrChip
                                                        required property real modelData
                                                        readonly property bool active: Math.abs(Number(dispCard.modelData.sdrBrightness || 1.0) - sdrChip.modelData) < 0.06
                                                        width: 52; height: 26; radius: Theme.radiusSm
                                                        color: active ? Theme.accentSoft : Theme.bg
                                                        border.color: active ? Theme.accent : Theme.border; border.width: 1
                                                        Text { anchors.centerIn: parent; text: Math.round(sdrChip.modelData * 100) + " %"; color: sdrChip.active ? Theme.accent : Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                                        MouseArea {
                                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                            onClicked: dispCard.applyMonitor(dispCard.modelData.res, dispCard.modelData.hz, dispCard.modelData.scale, dispCard.modelData.transform, "hdr", sdrChip.modelData)
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        // Ausrichtung (Drehung)
                                        RowLayout {
                                            visible: !dispCard.modelData.disabled
                                            Layout.fillWidth: true; spacing: 8
                                            Text { text: "Drehung"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); Layout.preferredWidth: 106 }
                                            RowLayout {
                                                spacing: 6
                                                Repeater {
                                                    model: [
                                                        { t: 0, label: "0°" },
                                                        { t: 1, label: "90°" },
                                                        { t: 2, label: "180°" },
                                                        { t: 3, label: "270°" }
                                                    ]
                                                    Rectangle {
                                                        id: rotChip
                                                        required property var modelData
                                                        readonly property bool active: dispCard.modelData.transform === modelData.t
                                                        Layout.preferredHeight: 26; Layout.preferredWidth: 50; radius: Theme.radiusSm
                                                        color: active ? Theme.accentSoft : Theme.bg
                                                        border.color: active ? Theme.accent : Theme.border; border.width: 1
                                                        Text { anchors.centerIn: parent; text: rotChip.modelData.label; color: rotChip.active ? Theme.accent : Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                                        MouseArea {
                                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                            onClicked: dispCard.applyMonitor(dispCard.modelData.res, dispCard.modelData.hz, dispCard.modelData.scale, rotChip.modelData.t)
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Brightness control (for laptops / backlight displays)
                            Rectangle {
                                Layout.fillWidth: true; implicitHeight: 62; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                ColumnLayout {
                                    anchors.fill: parent; anchors.margins: 14; spacing: 8
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Icon { name: "sun"; size: 13; color: Theme.gold }
                                        Text { text: "Helligkeit"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.Medium; Layout.fillWidth: true }
                                        Text { text: win.shellRoot.brightnessPercent + "%"; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                    }
                                    Rectangle {
                                        id: dispBriTrack
                                        Layout.fillWidth: true; Layout.preferredHeight: 6; radius: 3; color: Theme.bg
                                        Rectangle { height: parent.height; width: Math.max(6, parent.width * Math.min(1, win.shellRoot.brightnessPercent / 100.0)); radius: 3; color: Theme.gold }
                                        MouseArea {
                                            anchors.fill: parent; anchors.topMargin: -6; anchors.bottomMargin: -6; cursorShape: Qt.PointingHandCursor
                                            onClicked: function(m) {
                                                var pct = Math.max(5, Math.min(100, Math.round(m.x * 100 / width)));
                                                win.shellRoot.brightnessPercent = pct;
                                                win.shellRoot.runCmd("/usr/bin/ursaos-brightness set " + pct);
                                            }
                                        }
                                    }
                                }
                            }

                            // Nachtlicht (hyprsunset)
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: nlSettingsCol.implicitHeight + 28
                                radius: Theme.radiusMd
                                color: Theme.surface
                                border.color: Theme.borderSubtle
                                border.width: 1
                                ColumnLayout {
                                    id: nlSettingsCol
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    spacing: 10
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Icon { name: "moon"; size: 13; color: win.shellRoot.nightlightEnabled ? Theme.gold : Theme.textMuted }
                                        Text { text: "Nachtlicht (Blaulichtfilter)"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.Medium; Layout.fillWidth: true }
                                        Repeater {
                                            model: [{ label: "Aus", on: false }, { label: "An", on: true }]
                                            Rectangle {
                                                id: nlToggleChip
                                                required property var modelData
                                                readonly property bool active: Boolean(win.shellRoot.nightlightEnabled) === nlToggleChip.modelData.on
                                                Layout.preferredWidth: 52
                                                Layout.preferredHeight: 26
                                                radius: Theme.radiusSm
                                                color: active ? Theme.accentSoft : Theme.bg
                                                border.color: active ? Theme.accent : Theme.border
                                                border.width: 1
                                                Text { anchors.centerIn: parent; text: nlToggleChip.modelData.label; color: nlToggleChip.active ? Theme.accent : Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        win.shellRoot.nightlightEnabled = nlToggleChip.modelData.on;
                                                        win.shellRoot.runCmd("/usr/bin/ursaos-nightlight " + (nlToggleChip.modelData.on ? ("on " + win.shellRoot.nightlightTemp) : "off"));
                                                    }
                                                }
                                            }
                                        }
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8
                                        Text { text: "Farbtemperatur"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); Layout.preferredWidth: 106 }
                                        Flow {
                                            Layout.fillWidth: true
                                            spacing: 6
                                            Repeater {
                                                model: [3000, 3500, 4000, 4500, 5000]
                                                Rectangle {
                                                    id: nlTempChip
                                                    required property int modelData
                                                    readonly property bool active: win.shellRoot.nightlightTemp === nlTempChip.modelData
                                                    width: 62
                                                    height: 26
                                                    radius: Theme.radiusSm
                                                    color: active ? Theme.accentSoft : Theme.bg
                                                    border.color: active ? Theme.accent : Theme.border
                                                    border.width: 1
                                                    Text { anchors.centerIn: parent; text: nlTempChip.modelData + " K"; color: nlTempChip.active ? Theme.accent : Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            win.shellRoot.nightlightTemp = nlTempChip.modelData;
                                                            win.shellRoot.runCmd("/usr/bin/ursaos-nightlight set " + nlTempChip.modelData);
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ==========================
                        // PAGE 6: EINGABE & TASTATUR
                        // ==========================
                        ColumnLayout {
                            visible: win.activePage === "input"
                            Layout.fillWidth: true
                            spacing: 12

                            Text { text: "Tastaturlayout"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold }

                            RowLayout {
                                Layout.fillWidth: true; spacing: 8
                                Repeater {
                                    model: [
                                        { code: "de", label: "Deutsch (de)" },
                                        { code: "us", label: "English (us)" },
                                        { code: "at", label: "Österreich (at)" },
                                        { code: "ch", label: "Schweiz (ch)" }
                                    ]
                                    Rectangle {
                                        id: kbChip
                                        required property var modelData
                                        readonly property bool active: win.inputLayout === modelData.code
                                        Layout.fillWidth: true; Layout.preferredHeight: 34; radius: 9
                                        color: active ? Theme.accentSoft : Theme.surface
                                        border.color: active ? Theme.accent : Theme.borderSubtle; border.width: 1
                                        Text { anchors.centerIn: parent; text: kbChip.modelData.label; color: kbChip.active ? Theme.accent : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.Medium }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { win.persistHypr({ kb_layout: kbChip.modelData.code }); win.runAction("hyprctl keyword input:kb_layout " + kbChip.modelData.code, "Layout gespeichert: " + kbChip.modelData.label, "Fehler beim Umstellen", "input"); } }
                                    }
                                }
                            }

                            Text { text: "Touchpad & Maus"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold; Layout.topMargin: 6 }

                            Rectangle {
                                Layout.fillWidth: true; implicitHeight: 48; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14
                                    Text { text: "Natürliches Scrollen"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); Layout.fillWidth: true }
                                    Rectangle {
                                        Layout.preferredHeight: 26; Layout.preferredWidth: 56; radius: Theme.radiusSm
                                        color: win.inputNaturalScroll ? Theme.accent : Theme.bg
                                        Text { anchors.centerIn: parent; text: win.inputNaturalScroll ? "An" : "Aus"; color: win.inputNaturalScroll ? Theme.accentText : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.DemiBold }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { win.persistHypr({ natural_scroll: !win.inputNaturalScroll }); win.runAction("hyprctl keyword input:touchpad:natural_scroll " + (win.inputNaturalScroll ? "false" : "true"), "Scrollrichtung gespeichert.", "Fehler", "input"); } }
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true; implicitHeight: 48; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14
                                    Text { text: "Tippen zum Klicken"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); Layout.fillWidth: true }
                                    Rectangle {
                                        Layout.preferredHeight: 26; Layout.preferredWidth: 56; radius: Theme.radiusSm
                                        color: win.inputTapToClick ? Theme.accent : Theme.bg
                                        Text { anchors.centerIn: parent; text: win.inputTapToClick ? "An" : "Aus"; color: win.inputTapToClick ? Theme.accentText : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.DemiBold }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { win.persistHypr({ tap_to_click: !win.inputTapToClick }); win.runAction("hyprctl keyword input:touchpad:tap_to_click " + (win.inputTapToClick ? "false" : "true"), "Tippen zum Klicken gespeichert.", "Fehler", "input"); } }
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true; implicitHeight: 54; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 6
                                    Text { text: "Zeiger-Tempo"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); Layout.fillWidth: true }
                                    Repeater {
                                        model: [-0.5, -0.25, 0.0, 0.25, 0.5]
                                        Rectangle {
                                            id: sensChip
                                            required property real modelData
                                            readonly property bool active: Math.abs(win.inputSensitivity - modelData) < 0.05
                                            Layout.preferredHeight: 26; Layout.preferredWidth: 46; radius: Theme.radiusSm
                                            color: active ? Theme.accentSoft : Theme.bg
                                            border.color: active ? Theme.accent : Theme.border; border.width: 1
                                            Text { anchors.centerIn: parent; text: (sensChip.modelData > 0 ? "+" : "") + sensChip.modelData; color: sensChip.active ? Theme.accent : Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { win.persistHypr({ sensitivity: sensChip.modelData }); win.runAction("hyprctl keyword input:sensitivity " + sensChip.modelData, "Zeiger-Tempo gespeichert: " + sensChip.modelData, "Fehler", "input"); } }
                                        }
                                    }
                                }
                            }
                        }

                        // ==========================
                        // PAGE: ENERGIE & AKKU
                        // ==========================
                        ColumnLayout {
                            visible: win.activePage === "power"
                            Layout.fillWidth: true
                            spacing: 12

                            Text { text: "Energieprofil"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold }

                            RowLayout {
                                Layout.fillWidth: true; spacing: 8
                                Repeater {
                                    model: [
                                        { id: "power-saver", label: "Energiesparen", icon: "leaf" },
                                        { id: "balanced", label: "Ausgewogen", icon: "gauge" },
                                        { id: "performance", label: "Leistung", icon: "bolt" }
                                    ]
                                    Rectangle {
                                        id: pChip
                                        required property var modelData
                                        readonly property bool active: win.pwrProfile === modelData.id
                                        Layout.fillWidth: true; Layout.preferredHeight: 54; radius: Theme.radiusMd
                                        color: active ? Theme.surfaceActive : Theme.surface
                                        border.color: active ? Theme.accent : Theme.borderSubtle; border.width: 1
                                        ColumnLayout {
                                            anchors.centerIn: parent; spacing: 4
                                            Icon { Layout.alignment: Qt.AlignHCenter; name: pChip.modelData.icon; size: 15; color: pChip.active ? Theme.accent : Theme.textMuted }
                                            Text { Layout.alignment: Qt.AlignHCenter; text: pChip.modelData.label; color: pChip.active ? Theme.text : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: pChip.active ? Font.DemiBold : Font.Medium }
                                        }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.runAction("powerprofilesctl set " + pChip.modelData.id, "Profil: " + pChip.modelData.label, "Profilwechsel fehlgeschlagen", "power") }
                                    }
                                }
                            }

                            Rectangle {
                                visible: win.pwrHasBattery
                                Layout.fillWidth: true; implicitHeight: 72; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.border; border.width: 1
                                ColumnLayout {
                                    anchors.fill: parent; anchors.margins: 14; spacing: 8
                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 8
                                        Icon { name: win.pwrState === "Charging" ? "battery-charging" : "battery"; size: 16; color: win.pwrState === "Charging" ? Theme.gold : Theme.accent }
                                        Text { text: "Akku · " + (win.pwrState === "Charging" ? "Lädt" : (win.pwrState === "Full" ? "Voll" : "Entlädt")); color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.DemiBold; Layout.fillWidth: true }
                                        Text { text: win.pwrPercent + "%"; color: Theme.accent; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 12 + Theme.fontOffset) }
                                    }
                                    Rectangle {
                                        Layout.fillWidth: true; Layout.preferredHeight: 6; radius: 3; color: Theme.bg
                                        Rectangle { height: parent.height; width: Math.max(6, parent.width * Math.min(1, win.pwrPercent / 100.0)); radius: 3; color: win.pwrState === "Charging" ? Theme.gold : Theme.accent }
                                    }
                                    Text { visible: win.pwrHealth.length > 0; text: win.pwrHealth; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                }
                            }
                        }

                        // ==========================
                        // PAGE: BILDSCHIRMSCHONER
                        // ==========================
                        ColumnLayout {
                            visible: win.activePage === "screensaver"
                            Layout.fillWidth: true
                            spacing: 12

                            Text { text: "Leerlauf"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold }

                            Rectangle {
                                Layout.fillWidth: true; implicitHeight: 54; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 8
                                    Icon { name: "moon"; size: 15; color: win.shellRoot.screensaverEnabled ? Theme.accent : Theme.textMuted }
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 1
                                        Text { text: "Bildschirmschoner"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.DemiBold }
                                        Text { text: "Animiertes URSAOS-Logo (Omarchy-Stil) ohne Sperren"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); elide: Text.ElideRight; Layout.fillWidth: true }
                                    }
                                    Repeater {
                                        model: [{ label: "An", value: true }, { label: "Aus", value: false }]
                                        Rectangle {
                                            id: ssToggle
                                            required property var modelData
                                            readonly property bool active: win.shellRoot.screensaverEnabled === modelData.value
                                            Layout.preferredHeight: 26; Layout.preferredWidth: 52; radius: Theme.radiusSm
                                            color: active ? Theme.accentSoft : Theme.bg
                                            border.color: active ? Theme.accent : Theme.border; border.width: 1
                                            Text { anchors.centerIn: parent; text: ssToggle.modelData.label; color: ssToggle.active ? Theme.accent : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.Medium }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    win.shellRoot.setIdleOptions(ssToggle.modelData.value, win.shellRoot.screensaverTimeout, win.shellRoot.lockTimeout);
                                                    win.setStatus(ssToggle.modelData.value ? "Bildschirmschoner aktiviert." : "Bildschirmschoner deaktiviert.", false);
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true; implicitHeight: 54; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                opacity: win.shellRoot.screensaverEnabled ? 1 : 0.5
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 4
                                    Text { text: "Start nach"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); Layout.fillWidth: true }
                                    Repeater {
                                        model: [1, 2, 3, 5, 10, 15]
                                        Rectangle {
                                            id: ssChip
                                            required property int modelData
                                            readonly property bool active: win.shellRoot.screensaverTimeout === modelData * 60
                                            Layout.preferredHeight: 26; Layout.preferredWidth: 52; radius: Theme.radiusSm
                                            color: active ? Theme.accentSoft : Theme.bg
                                            border.color: active ? Theme.accent : Theme.border; border.width: 1
                                            Text { anchors.centerIn: parent; text: ssChip.modelData + " min"; color: ssChip.active ? Theme.accent : Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    win.shellRoot.setIdleOptions(win.shellRoot.screensaverEnabled, ssChip.modelData * 60, win.shellRoot.lockTimeout);
                                                    win.setStatus("Bildschirmschoner nach " + ssChip.modelData + " min Inaktivität.", false);
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true; implicitHeight: 54; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 4
                                    Text { text: "Sperren nach"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); Layout.fillWidth: true }
                                    Repeater {
                                        model: [
                                            { label: "Aus", value: 0 },
                                            { label: "1", value: 60 },
                                            { label: "3", value: 180 },
                                            { label: "5", value: 300 },
                                            { label: "10", value: 600 },
                                            { label: "15", value: 900 },
                                            { label: "30", value: 1800 }
                                        ]
                                        Rectangle {
                                            id: lkChip
                                            required property var modelData
                                            readonly property bool active: win.shellRoot.lockTimeout === modelData.value
                                            Layout.preferredHeight: 26; Layout.preferredWidth: lkChip.modelData.value === 0 ? 42 : 46; radius: Theme.radiusSm
                                            color: active ? Theme.accentSoft : Theme.bg
                                            border.color: active ? Theme.accent : Theme.border; border.width: 1
                                            Text { anchors.centerIn: parent; text: lkChip.modelData.value === 0 ? lkChip.modelData.label : (lkChip.modelData.label + " min"); color: lkChip.active ? Theme.accent : Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 9 + Theme.fontOffset) }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    win.shellRoot.setIdleOptions(win.shellRoot.screensaverEnabled, win.shellRoot.screensaverTimeout, lkChip.modelData.value, win.shellRoot.screenOffTimeout);
                                                    win.setStatus(lkChip.modelData.value === 0 ? "Automatisches Sperren aus." : ("Sperren nach " + lkChip.modelData.label + " min Inaktivität."), false);
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true; implicitHeight: 54; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 4
                                    Text { text: "Bildschirm aus"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); Layout.fillWidth: true }
                                    Repeater {
                                        model: [
                                            { label: "Aus", value: 0 },
                                            { label: "5", value: 300 },
                                            { label: "7", value: 420 },
                                            { label: "10", value: 600 },
                                            { label: "15", value: 900 },
                                            { label: "30", value: 1800 }
                                        ]
                                        Rectangle {
                                            id: soChip
                                            required property var modelData
                                            readonly property bool active: win.shellRoot.screenOffTimeout === soChip.modelData.value
                                            Layout.preferredHeight: 26; Layout.preferredWidth: soChip.modelData.value === 0 ? 42 : 46; radius: Theme.radiusSm
                                            color: active ? Theme.accentSoft : Theme.bg
                                            border.color: active ? Theme.accent : Theme.border; border.width: 1
                                            Text { anchors.centerIn: parent; text: soChip.modelData.value === 0 ? soChip.modelData.label : (soChip.modelData.label + " min"); color: soChip.active ? Theme.accent : Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 9 + Theme.fontOffset) }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    win.shellRoot.setIdleOptions(win.shellRoot.screensaverEnabled, win.shellRoot.screensaverTimeout, win.shellRoot.lockTimeout, soChip.modelData.value);
                                                    win.setStatus(soChip.modelData.value === 0 ? "Bildschirm-Abschaltung aus." : ("Bildschirm aus nach " + soChip.modelData.label + " min (sperrt immer zuerst)."), false);
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Text { text: "Standard: Bildschirmschoner nach 3 min, Sperren nach 5 min, Bildschirm aus nach 7 min. Beim Abschalten des Bildschirms wird der PC aus Sicherheitsgründen immer zuerst gesperrt."; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); wrapMode: Text.WordWrap; Layout.fillWidth: true }

                            Rectangle {
                                Layout.fillWidth: true; implicitHeight: 40; radius: Theme.radiusMd
                                color: ssPrevMa.containsMouse ? Theme.surfaceHover : Theme.surface
                                border.color: ssPrevMa.containsMouse ? Theme.accent : Theme.borderSubtle; border.width: 1
                                RowLayout {
                                    anchors.centerIn: parent; spacing: 7
                                    Icon { name: "moon"; size: 13; color: Theme.accent }
                                    Text { text: "Vorschau starten"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.Medium }
                                }
                                MouseArea {
                                    id: ssPrevMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: win.shellRoot.previewScreensaver()
                                }
                            }
                        }

                        // ==========================
                        // PAGE: ERSCHEINUNGSBILD
                        // ==========================
                        ColumnLayout {
                            visible: win.activePage === "appearance"
                            Layout.fillWidth: true
                            spacing: 14

                            Text { text: "Farbschema (wirkt live auf Shell, Hyprland & UrsaOS Files)"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold }

                            GridLayout {
                                Layout.fillWidth: true
                                columns: 2
                                columnSpacing: 8
                                rowSpacing: 8

                                Repeater {
                                    model: ["taiga", "polar", "obsidian", "nordic"]
                                    Rectangle {
                                        id: thCard
                                        required property string modelData
                                        readonly property var pal: Theme.palettes[modelData]
                                        readonly property bool active: Theme.themeId === modelData
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 68
                                        radius: Theme.radiusMd
                                        color: pal.surface
                                        border.color: active ? pal.accent : pal.border
                                        border.width: active ? 2 : 1

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 12
                                            anchors.rightMargin: 12
                                            spacing: 10

                                            Row {
                                                spacing: 4
                                                Rectangle { width: 12; height: 12; radius: 6; color: thCard.pal.bg; border.color: thCard.pal.border; border.width: 1 }
                                                Rectangle { width: 12; height: 12; radius: 6; color: thCard.pal.accent }
                                                Rectangle { width: 12; height: 12; radius: 6; color: thCard.pal.gold }
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 1
                                                Text { text: thCard.pal.label; color: thCard.pal.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.DemiBold }
                                                Text { text: thCard.pal.desc; color: thCard.pal.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 9 + Theme.fontOffset); elide: Text.ElideRight; Layout.fillWidth: true }
                                            }

                                            Icon { visible: thCard.active; name: "check"; size: 13; color: thCard.pal.accent }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                win.shellRoot.setTheme(thCard.modelData);
                                                win.setStatus("Theme gewechselt: " + thCard.pal.label, false);
                                            }
                                        }
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.topMargin: 4
                                spacing: 8
                                Text { text: "Hintergrundbild"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold; Layout.fillWidth: true }
                                Rectangle {
                                    Layout.preferredHeight: 26; Layout.preferredWidth: syncWpLbl.implicitWidth + 18; radius: Theme.radiusSm
                                    color: win.shellRoot.syncWallpaperWithTheme ? Theme.accentSoft : Theme.surface
                                    border.color: win.shellRoot.syncWallpaperWithTheme ? Theme.accent : Theme.border
                                    border.width: 1
                                    Text {
                                        id: syncWpLbl
                                        anchors.centerIn: parent
                                        text: win.shellRoot.syncWallpaperWithTheme ? "Mit Theme wechseln: An" : "Mit Theme wechseln: Aus"
                                        color: win.shellRoot.syncWallpaperWithTheme ? Theme.accent : Theme.textMuted
                                        font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.Medium
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            win.shellRoot.setSyncWallpaperWithTheme(!win.shellRoot.syncWallpaperWithTheme);
                                            win.setStatus(win.shellRoot.syncWallpaperWithTheme ? "Wallpaper wechselt mit dem Theme." : "Wallpaper bleibt beim Theme-Wechsel.", false);
                                        }
                                    }
                                }
                                Rectangle {
                                    Layout.preferredHeight: 26; Layout.preferredWidth: 96; radius: Theme.radiusSm; color: Theme.surface; border.color: Theme.border; border.width: 1
                                    Text { anchors.centerIn: parent; text: "Bild wählen"; color: Theme.accent; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: wpDialog.open() }
                                }
                            }

                            Flow {
                                Layout.fillWidth: true
                                spacing: 8

                                Repeater {
                                    model: win.wallpaperList
                                    Item {
                                        id: wpThumb
                                        required property string modelData
                                        readonly property bool active: win.shellRoot.wallpaperPath === modelData
                                        width: 158
                                        height: 92

                                        Item {
                                            id: wpMask
                                            anchors.fill: parent
                                            layer.enabled: true
                                            visible: false
                                            Rectangle {
                                                anchors.fill: parent
                                                radius: Theme.radiusMd
                                                color: "black"
                                            }
                                        }

                                        Image {
                                            id: wpImg
                                            anchors.fill: parent
                                            source: "file://" + wpThumb.modelData
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                            sourceSize.width: 320
                                            sourceSize.height: 180
                                            visible: false
                                        }

                                        MultiEffect {
                                            source: wpImg
                                            anchors.fill: parent
                                            maskEnabled: true
                                            maskSource: wpMask
                                            maskThresholdMin: 0.5
                                            maskSpreadAtMin: 1.0
                                        }

                                        Rectangle {
                                            visible: wpThumb.active
                                            anchors.fill: parent
                                            radius: Theme.radiusMd
                                            color: "transparent"
                                            border.color: Theme.accent
                                            border.width: 2
                                        }

                                        Rectangle {
                                            visible: wpThumb.active
                                            anchors.right: parent.right
                                            anchors.bottom: parent.bottom
                                            anchors.margins: 6
                                            width: 18; height: 18; radius: 9
                                            color: Theme.accent
                                            Icon { anchors.centerIn: parent; name: "check"; size: 11; color: Theme.accentText }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                win.shellRoot.setWallpaper(wpThumb.modelData);
                                                win.setStatus("Hintergrundbild gesetzt.", false);
                                            }
                                        }
                                    }
                                }

                                // Explicit "pick custom image" tile right in the grid
                                Rectangle {
                                    width: 158
                                    height: 92
                                    radius: Theme.radiusMd
                                    color: wpAddMa.containsMouse ? Theme.surfaceHover : Theme.surface
                                    border.color: wpAddMa.containsMouse ? Theme.accent : Theme.borderSubtle
                                    border.width: 1

                                    ColumnLayout {
                                        anchors.centerIn: parent
                                        spacing: 6
                                        Icon { Layout.alignment: Qt.AlignHCenter; name: "plus"; size: 18; color: Theme.accent }
                                        Text { Layout.alignment: Qt.AlignHCenter; text: "Eigenes Bild wählen"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.Medium }
                                    }

                                    MouseArea {
                                        id: wpAddMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: wpDialog.open()
                                    }
                                }
                            }

                            // Fenstermodus (Hyprland layout: Tiling / Scrolling / Floating)
                            Text {
                                Layout.topMargin: 8
                                text: "Fenstermodus (Hyprland)"
                                color: Theme.textDim
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                font.weight: Font.DemiBold
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Repeater {
                                    model: [
                                        { id: "tiling", label: "Tiling", sub: "Dwindle 50/50" },
                                        { id: "scrolling", label: "Scrolling", sub: "Band (Niri-Stil)" },
                                        { id: "floating", label: "Floating", sub: "Frei schwebend" }
                                    ]

                                    Rectangle {
                                        id: wmBtn
                                        required property var modelData
                                        readonly property bool active: win.shellRoot.windowMode === modelData.id
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 46
                                        radius: Theme.radiusSm
                                        color: active ? Theme.accentSoft : Theme.surface
                                        border.color: active ? Theme.accent : Theme.border
                                        border.width: active ? 2 : 1
                                        ColumnLayout {
                                            anchors.centerIn: parent
                                            spacing: 1
                                            Text {
                                                Layout.alignment: Qt.AlignHCenter
                                                text: wmBtn.modelData.label
                                                color: wmBtn.active ? Theme.accent : Theme.text
                                                font.family: Theme.fontSans
                                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                                font.weight: Font.DemiBold
                                            }
                                            Text {
                                                Layout.alignment: Qt.AlignHCenter
                                                text: wmBtn.modelData.sub
                                                color: Theme.textDim
                                                font.family: Theme.fontSans
                                                font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                            }
                                        }
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                win.shellRoot.setWindowMode(wmBtn.modelData.id);
                                                win.setStatus("Fenstermodus: " + wmBtn.modelData.label, false);
                                            }
                                        }
                                    }
                                }
                            }

                            // Rundungen (Shell + Hyprland decoration:rounding)
                            Text {
                                Layout.topMargin: 8
                                text: "Rundungen (Shell & Fenster)"
                                color: Theme.textDim
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                font.weight: Font.DemiBold
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Repeater {
                                    model: [
                                        { label: "Eckig (0 px)", value: 0 },
                                        { label: "Dezent (8 px)", value: 8 },
                                        { label: "Taiga (16 px)", value: 16 }
                                    ]

                                    Rectangle {
                                        id: radBtn
                                        required property var modelData
                                        readonly property bool active: Theme.cornerRadius === modelData.value
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 34
                                        radius: Math.min(10, radBtn.modelData.value)
                                        color: active ? Theme.accentSoft : Theme.surface
                                        border.color: active ? Theme.accent : Theme.border
                                        border.width: active ? 2 : 1
                                        Text {
                                            anchors.centerIn: parent
                                            text: radBtn.modelData.label
                                            color: radBtn.active ? Theme.accent : Theme.textMuted
                                            font.family: Theme.fontSans
                                            font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                            font.weight: radBtn.active ? Font.DemiBold : Font.Normal
                                        }
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                win.shellRoot.setCornerRadius(radBtn.modelData.value);
                                                win.persistHypr({ rounding: radBtn.modelData.value });
                                                win.setStatus("Rundungen: " + radBtn.modelData.value + " px", false);
                                            }
                                        }
                                    }
                                }
                            }

                            // Schriften (UI & Monospace + Basisgröße)
                            Text {
                                Layout.topMargin: 8
                                text: "Schriften (wirkt live in der Shell)"
                                color: Theme.textDim
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                font.weight: Font.DemiBold
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: fontCol.implicitHeight + 24
                                radius: Theme.radiusMd
                                color: Theme.surface
                                border.color: Theme.border
                                border.width: 1

                                ColumnLayout {
                                    id: fontCol
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 10

                                    // UI Font row
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8
                                        Text { text: "UI-Schrift"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); Layout.preferredWidth: 84 }

                                        Rectangle {
                                            Layout.preferredWidth: 26; Layout.preferredHeight: 26; radius: Theme.radiusSm; color: Theme.bg; border.color: Theme.border; border.width: 1
                                            Text { anchors.centerIn: parent; text: "‹"; color: Theme.text; font.pixelSize: Math.max(8, 14 + Theme.fontOffset) }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    var list = win.fontSansList;
                                                    var idx = list.indexOf(Theme.fontSans);
                                                    var next = list[(idx <= 0 ? list.length : idx) - 1];
                                                    win.shellRoot.setFonts(next, Theme.fontMono, Theme.fontOffset);
                                                    win.setStatus("UI-Schrift: " + next, false);
                                                }
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            horizontalAlignment: Text.AlignHCenter
                                            text: Theme.fontSans
                                            color: Theme.text
                                            font.family: Theme.fontSans
                                            font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                            font.weight: Font.DemiBold
                                            elide: Text.ElideRight
                                        }

                                        Rectangle {
                                            Layout.preferredWidth: 26; Layout.preferredHeight: 26; radius: Theme.radiusSm; color: Theme.bg; border.color: Theme.border; border.width: 1
                                            Text { anchors.centerIn: parent; text: "›"; color: Theme.text; font.pixelSize: Math.max(8, 14 + Theme.fontOffset) }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    var list = win.fontSansList;
                                                    var idx = list.indexOf(Theme.fontSans);
                                                    var next = list[(idx + 1) % list.length];
                                                    win.shellRoot.setFonts(next, Theme.fontMono, Theme.fontOffset);
                                                    win.setStatus("UI-Schrift: " + next, false);
                                                }
                                            }
                                        }
                                    }

                                    // Mono Font row
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8
                                        Text { text: "Monospace"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); Layout.preferredWidth: 84 }

                                        Rectangle {
                                            Layout.preferredWidth: 26; Layout.preferredHeight: 26; radius: Theme.radiusSm; color: Theme.bg; border.color: Theme.border; border.width: 1
                                            Text { anchors.centerIn: parent; text: "‹"; color: Theme.text; font.pixelSize: Math.max(8, 14 + Theme.fontOffset) }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    var list = win.fontMonoList;
                                                    var idx = list.indexOf(Theme.fontMono);
                                                    var next = list[(idx <= 0 ? list.length : idx) - 1];
                                                    win.shellRoot.setFonts(Theme.fontSans, next, Theme.fontOffset);
                                                    win.setStatus("Monospace: " + next, false);
                                                }
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            horizontalAlignment: Text.AlignHCenter
                                            text: Theme.fontMono
                                            color: Theme.text
                                            font.family: Theme.fontMono
                                            font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                            font.weight: Font.DemiBold
                                            elide: Text.ElideRight
                                        }

                                        Rectangle {
                                            Layout.preferredWidth: 26; Layout.preferredHeight: 26; radius: Theme.radiusSm; color: Theme.bg; border.color: Theme.border; border.width: 1
                                            Text { anchors.centerIn: parent; text: "›"; color: Theme.text; font.pixelSize: Math.max(8, 14 + Theme.fontOffset) }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    var list = win.fontMonoList;
                                                    var idx = list.indexOf(Theme.fontMono);
                                                    var next = list[(idx + 1) % list.length];
                                                    win.shellRoot.setFonts(Theme.fontSans, next, Theme.fontOffset);
                                                    win.setStatus("Monospace: " + next, false);
                                                }
                                            }
                                        }
                                    }

                                    // Size offset row
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8
                                        Text { text: "Schriftgröße"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); Layout.preferredWidth: 84 }

                                        Repeater {
                                            model: [
                                                { label: "Klein (-1)", value: -1 },
                                                { label: "Standard", value: 0 },
                                                { label: "Groß (+1)", value: 1 },
                                                { label: "Sehr groß (+2)", value: 2 }
                                            ]

                                            Rectangle {
                                                id: fszBtn
                                                required property var modelData
                                                readonly property bool active: Theme.fontOffset === modelData.value
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: 26
                                                radius: Theme.radiusSm
                                                color: active ? Theme.accentSoft : Theme.bg
                                                border.color: active ? Theme.accent : Theme.borderSubtle
                                                border.width: 1
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: fszBtn.modelData.label
                                                    color: fszBtn.active ? Theme.accent : Theme.textMuted
                                                    font.family: Theme.fontSans
                                                    font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                                    font.weight: fszBtn.active ? Font.DemiBold : Font.Normal
                                                }
                                                MouseArea {
                                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        win.shellRoot.setFonts(Theme.fontSans, Theme.fontMono, fszBtn.modelData.value);
                                                        win.setStatus("Schriftgröße angepasst.", false);
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 14
                                        Text { text: "Aa Bb Cc 123 · UrsaOS Taiga"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Theme.fontBase }
                                        Text { text: "0123 → 10.10.0.2"; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Theme.fontSm; Layout.fillWidth: true; horizontalAlignment: Text.AlignRight; elide: Text.ElideRight }
                                    }
                                }
                            }

                            // Fensterabstände (live + persistent)
                            Rectangle {
                                Layout.fillWidth: true; implicitHeight: 54; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 6
                                    Text { text: "Fensterabstände"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); Layout.fillWidth: true }
                                    Repeater {
                                        model: [0, 6, 10, 14, 20]
                                        Rectangle {
                                            id: gapChip
                                            required property int modelData
                                            readonly property bool active: win.hyprGaps === modelData
                                            Layout.preferredHeight: 26; Layout.preferredWidth: 44; radius: Theme.radiusSm
                                            color: active ? Theme.accentSoft : Theme.bg
                                            border.color: active ? Theme.accent : Theme.border; border.width: 1
                                            Text { anchors.centerIn: parent; text: gapChip.modelData + "px"; color: gapChip.active ? Theme.accent : Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    var g = gapChip.modelData;
                                                    win.hyprGaps = g;
                                                    win.persistHypr({ gaps: g });
                                                    win.runAction("hyprctl keyword general:gaps_in " + g + " && hyprctl keyword general:gaps_out " + Math.round(g * 1.6), "Abstände gespeichert: " + g + " px", "Fehler", "displays");
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ==========================
                        // PAGE: SPRACHE & ZEIT
                        // ==========================
                        ColumnLayout {
                            visible: win.activePage === "region"
                            Layout.fillWidth: true
                            spacing: 12

                            Rectangle {
                                Layout.fillWidth: true; implicitHeight: 54; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 10
                                    Icon { name: "clock"; size: 16; color: Theme.accent }
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 1
                                        Text { text: "Automatische Uhrzeit (NTP)"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.DemiBold }
                                        Text { text: "Aktuelle Zeitzone: " + win.tzName; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                    }
                                    Rectangle {
                                        Layout.preferredHeight: 26; Layout.preferredWidth: 56; radius: Theme.radiusSm
                                        color: win.ntpEnabled ? Theme.accent : Theme.bg
                                        Text { anchors.centerIn: parent; text: win.ntpEnabled ? "An" : "Aus"; color: win.ntpEnabled ? Theme.accentText : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.DemiBold }
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                win.runAction("pkexec timedatectl set-ntp " + (win.ntpEnabled ? "false" : "true"), "NTP umgeschaltet.", "NTP-Fehler", "network");
                                                win.ntpEnabled = !win.ntpEnabled;
                                            }
                                        }
                                    }
                                }
                            }

                            Text { text: "Zeitzone wählen"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold }

                            Flow {
                                Layout.fillWidth: true; spacing: 8
                                Repeater {
                                    model: ["Europe/Berlin", "Europe/Vienna", "Europe/Zurich", "Europe/London", "UTC"]
                                    Rectangle {
                                        id: tzChip
                                        required property string modelData
                                        readonly property bool active: win.tzName === modelData
                                        width: tzLbl.implicitWidth + 20; height: 32; radius: Theme.radiusSm
                                        color: active ? Theme.accentSoft : Theme.surface
                                        border.color: active ? Theme.accent : Theme.borderSubtle; border.width: 1
                                        Text { id: tzLbl; anchors.centerIn: parent; text: tzChip.modelData; color: tzChip.active ? Theme.accent : Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                win.tzName = tzChip.modelData;
                                                win.runAction("pkexec timedatectl set-timezone " + tzChip.modelData, "Zeitzone: " + tzChip.modelData, "Zeitzone fehlgeschlagen", "network");
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ==========================
                        // PAGE: LAUNCHER
                        // ==========================
                        ColumnLayout {
                            visible: win.activePage === "launcher"
                            Layout.fillWidth: true
                            spacing: 12

                            Text { text: "Websuche & Verhalten"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold }

                            Rectangle {
                                Layout.fillWidth: true; implicitHeight: lEngCol.implicitHeight + 24; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                ColumnLayout {
                                    id: lEngCol; anchors.fill: parent; anchors.margins: 14; spacing: 10
                                    Text { text: "Suchmaschine"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.Medium }
                                    Flow {
                                        Layout.fillWidth: true; spacing: 6
                                        Repeater {
                                            model: [
                                                { id: "duckduckgo", label: "DuckDuckGo" },
                                                { id: "startpage", label: "Startpage" },
                                                { id: "google", label: "Google" },
                                                { id: "brave", label: "Brave" },
                                                { id: "kagi", label: "Kagi" },
                                                { id: "wikipedia", label: "Wikipedia" }
                                            ]
                                            Rectangle {
                                                id: sePill
                                                required property var modelData
                                                readonly property bool active: (win.shellRoot.launcherConfig.searchEngine || "duckduckgo") === modelData.id
                                                implicitWidth: seLbl.implicitWidth + 20; implicitHeight: 28
                                                width: implicitWidth; height: implicitHeight
                                                radius: Theme.radiusSm
                                                color: active ? Theme.accentSoft : Theme.bg
                                                border.color: active ? Theme.accent : Theme.borderSubtle; border.width: 1
                                                Text { id: seLbl; anchors.centerIn: parent; text: sePill.modelData.label; color: sePill.active ? Theme.accent : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.shellRoot.saveLauncherConfig({ searchEngine: sePill.modelData.id }) }
                                            }
                                        }
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: "Websuche als Fallback anbieten"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); Layout.fillWidth: true }
                                        Rectangle {
                                            readonly property bool on: win.shellRoot.launcherConfig.webFallback !== false
                                            Layout.preferredWidth: 42; Layout.preferredHeight: 22; radius: 11
                                            color: on ? Theme.accent : Theme.surfaceHover
                                            border.color: on ? Theme.accent : Theme.border; border.width: 1
                                            Rectangle { width: 16; height: 16; radius: 8; y: 3; x: parent.on ? 23 : 3; color: parent.on ? Theme.accentText : Theme.textMuted; Behavior on x { NumberAnimation { duration: 120 } } }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.shellRoot.saveLauncherConfig({ webFallback: !(win.shellRoot.launcherConfig.webFallback !== false) }) }
                                        }
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 8
                                        Text { text: "Max. App-Treffer"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); Layout.fillWidth: true }
                                        Repeater {
                                            model: [10, 20, 35]
                                            Rectangle {
                                                required property int modelData
                                                readonly property bool active: Number(win.shellRoot.launcherConfig.maxResults || 20) === modelData
                                                Layout.preferredWidth: 44; Layout.preferredHeight: 26; radius: Theme.radiusSm
                                                color: active ? Theme.accentSoft : Theme.bg
                                                border.color: active ? Theme.accent : Theme.borderSubtle; border.width: 1
                                                Text { anchors.centerIn: parent; text: String(parent.modelData); color: parent.active ? Theme.accent : Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.shellRoot.saveLauncherConfig({ maxResults: parent.modelData }) }
                                            }
                                        }
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 8
                                        Text { text: "Befehle im Start-Menü"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); Layout.fillWidth: true }
                                        Repeater {
                                            model: [4, 8, 12]
                                            Rectangle {
                                                required property int modelData
                                                readonly property bool active: Number(win.shellRoot.launcherConfig.emptyCmdCount || 8) === modelData
                                                Layout.preferredWidth: 44; Layout.preferredHeight: 26; radius: Theme.radiusSm
                                                color: active ? Theme.accentSoft : Theme.bg
                                                border.color: active ? Theme.accent : Theme.borderSubtle; border.width: 1
                                                Text { anchors.centerIn: parent; text: String(parent.modelData); color: parent.active ? Theme.accent : Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.shellRoot.saveLauncherConfig({ emptyCmdCount: parent.modelData }) }
                                            }
                                        }
                                    }
                                }
                            }

                            Text { text: "Favoriten & Ausgeblendete"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold }

                            Rectangle {
                                Layout.fillWidth: true; implicitHeight: lFiltCol.implicitHeight + 24; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                ColumnLayout {
                                    id: lFiltCol; anchors.fill: parent; anchors.margins: 14; spacing: 8
                                    Text { text: "Eigene Favoriten (kommagetrennt, z. B. chromium, kitty, dateien)"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                    Rectangle {
                                        Layout.fillWidth: true; Layout.preferredHeight: 32; radius: Theme.radiusSm; color: Theme.bg; border.color: Theme.border; border.width: 1
                                        TextInput {
                                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; verticalAlignment: TextInput.AlignVCenter
                                            color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                            text: (win.shellRoot.launcherConfig.favorites || []).join(", ")
                                            onEditingFinished: {
                                                var arr = text.split(",").map(function(s) { return s.trim(); }).filter(function(s) { return s.length > 0; });
                                                win.shellRoot.saveLauncherConfig({ favorites: arr });
                                            }
                                        }
                                    }
                                    Text { text: "Ausgeblendete Apps (kommagetrennt, trotzdem per Suche findbar)"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                    Rectangle {
                                        Layout.fillWidth: true; Layout.preferredHeight: 32; radius: Theme.radiusSm; color: Theme.bg; border.color: Theme.border; border.width: 1
                                        TextInput {
                                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; verticalAlignment: TextInput.AlignVCenter
                                            color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                            text: (win.shellRoot.launcherConfig.hidden || []).join(", ")
                                            onEditingFinished: {
                                                var arr = text.split(",").map(function(s) { return s.trim(); }).filter(function(s) { return s.length > 0; });
                                                win.shellRoot.saveLauncherConfig({ hidden: arr });
                                            }
                                        }
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true; Layout.topMargin: 4
                                        Text {
                                            text: "Tipp im Launcher:  > alle Befehle  ·  ? Websuche  ·  = Rechner"
                                            color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                            Layout.fillWidth: true
                                        }
                                        Rectangle {
                                            Layout.preferredHeight: 28; Layout.preferredWidth: clrHLbl.implicitWidth + 18; radius: Theme.radiusSm
                                            color: Theme.bg; border.color: Theme.border; border.width: 1
                                            Text { id: clrHLbl; anchors.centerIn: parent; text: "Verlauf leeren"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.shellRoot.clearLauncherHistory() }
                                        }
                                    }
                                }
                            }
                        }

                        // ==========================
                        // PAGE: STANDARD-APPS
                        // ==========================
                        ColumnLayout {
                            visible: win.activePage === "apps"
                            Layout.fillWidth: true
                            spacing: 8

                            Text { text: "Aktuelle Standard-Anwendungen (xdg-mime)"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold }

                            Repeater {
                                model: win.defaultApps
                                Rectangle {
                                    id: appRow
                                    required property var modelData
                                    Layout.fillWidth: true; implicitHeight: 48; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 10
                                        Text { text: appRow.modelData.label; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.Medium; Layout.fillWidth: true }
                                        Text { text: appRow.modelData.desktop; color: Theme.accent; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                    }
                                }
                            }
                        }

                        // ==========================
                        // PAGE: BENACHRICHTIGUNGEN
                        // ==========================
                        ColumnLayout {
                            visible: win.activePage === "notifs"
                            Layout.fillWidth: true
                            spacing: 12

                            Rectangle {
                                Layout.fillWidth: true; implicitHeight: 54; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 10
                                    Icon { name: win.shellRoot.dndEnabled ? "bell-off" : "bell"; size: 16; color: win.shellRoot.dndEnabled ? Theme.gold : Theme.accent }
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 1
                                        Text { text: "Nicht stören (DND)"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.DemiBold }
                                        Text { text: win.shellRoot.dndEnabled ? "Benachrichtigungen werden stumm geschaltet" : "Alle Benachrichtigungen werden angezeigt"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                    }
                                    Rectangle {
                                        Layout.preferredHeight: 26; Layout.preferredWidth: 56; radius: Theme.radiusSm
                                        color: win.shellRoot.dndEnabled ? Theme.gold : Theme.bg
                                        Text { anchors.centerIn: parent; text: win.shellRoot.dndEnabled ? "An" : "Aus"; color: win.shellRoot.dndEnabled ? Theme.accentText : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.DemiBold }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.shellRoot.dndEnabled = !win.shellRoot.dndEnabled }
                                    }
                                }
                            }

                            Rectangle {
                                Layout.preferredHeight: 34; Layout.preferredWidth: 196; radius: 9; color: Theme.accentSoft; border.color: Theme.accent; border.width: 1
                                Text { anchors.centerIn: parent; text: "Test-Benachrichtigung senden"; color: Theme.accent; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.Medium }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        Quickshell.execDetached(["notify-send", "UrsaOS Taiga", "So sehen deine Benachrichtigungen aus."]);
                                        win.setStatus("Test-Benachrichtigung gesendet.", false);
                                    }
                                }
                            }
                        }

                        // ==========================
                        // PAGE: SYSTEM & UPDATES
                        // ==========================
                        ColumnLayout {
                            visible: win.activePage === "system"
                            Layout.fillWidth: true
                            spacing: 12

                            Rectangle {
                                Layout.fillWidth: true; implicitHeight: 112; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                ColumnLayout {
                                    anchors.fill: parent; anchors.margins: 14; spacing: 8
                                    RowLayout { Layout.fillWidth: true; Text { text: "System"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); Layout.fillWidth: true } Text { text: "UrsaOS Taiga"; color: Theme.accent; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold } }
                                    RowLayout { Layout.fillWidth: true; Text { text: "Hostname"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); Layout.fillWidth: true } Text { text: win.sysHost; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) } }
                                    RowLayout { Layout.fillWidth: true; Text { text: "Kernel"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); Layout.fillWidth: true } Text { text: win.sysKernel; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) } }
                                    RowLayout { Layout.fillWidth: true; Text { text: "Pakete"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); Layout.fillWidth: true } Text { text: win.sysPkgCount; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) } }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true; implicitHeight: 62; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 10
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 2
                                        Text { text: "System-Updates"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.DemiBold }
                                        Text { text: win.sysUpdatesText; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                    }
                                    Rectangle {
                                        Layout.preferredHeight: 30; Layout.preferredWidth: 116; radius: Theme.radiusSm; color: Theme.accentSoft; border.color: Theme.accent; border.width: 1
                                        Text { anchors.centerIn: parent; text: win.sysCheckingUpdates ? "Prüfe …" : "Updates prüfen"; color: Theme.accent; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.Medium }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.checkUpdates() }
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true; spacing: 8
                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: 34; radius: 9; color: Theme.surface; border.color: Theme.border; border.width: 1
                                    Text { anchors.centerIn: parent; text: "Pakete verwalten"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.Medium }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.shellRoot.packagesOpen = true }
                                }
                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: 34; radius: 9; color: Theme.surface; border.color: Theme.border; border.width: 1
                                    Text { anchors.centerIn: parent; text: "Snapshots verwalten"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.Medium }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.shellRoot.snapshotsOpen = true }
                                }
                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: 34; radius: 9; color: Theme.surface; border.color: Theme.border; border.width: 1
                                    Text { anchors.centerIn: parent; text: "Wetter-Ort ändern"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.Medium }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.shellRoot.activePopup = "weather" }
                                }
                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: 34; radius: 9; color: Theme.surface; border.color: Theme.border; border.width: 1
                                    Text { anchors.centerIn: parent; text: "Über UrsaOS"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.Medium }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.shellRoot.aboutOpen = true }
                                }
                            }
                        }

                        // ==========================
                        // PAGE 7: TASTENKÜRZEL
                        // ==========================
                        ColumnLayout {
                            visible: win.activePage === "shortcuts"
                            Layout.fillWidth: true
                            spacing: 6

                            Repeater {
                                model: win.shortcutList
                                Rectangle {
                                    id: scRow
                                    required property var modelData
                                    Layout.fillWidth: true; implicitHeight: 38; radius: 9; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 10
                                        Text { text: scRow.modelData.desc; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); Layout.fillWidth: true }
                                        Rectangle {
                                            Layout.preferredHeight: 22; Layout.preferredWidth: keyLbl.implicitWidth + 14; radius: Theme.radiusSm; color: Theme.bg; border.color: Theme.border; border.width: 1
                                            Text { id: keyLbl; anchors.centerIn: parent; text: scRow.modelData.keys; color: Theme.accent; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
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
}

// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Backup — Taiga §3.14 2-column Borg backup manager (Quickshell FloatingWindow).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "."

ShellRoot {
    id: root

    property string activeTab: "overview" // overview | target | paths | schedule | archives
    property string windowMode: "tiling"
    property bool hyprbarsInstalled: false
    readonly property bool hideInnerClose: root.windowMode === "floating" && root.hyprbarsInstalled

    // Live backend state
    property bool loading: false
    property bool busy: false
    property bool configured: false
    property bool repoExists: false
    property bool envExists: false
    property string primaryHome: "/home"
    property var detectedMounts: []
    property var userNetworkMounts: ({})
    property string timerEnabled: "disabled"
    property string timerActive: "inactive"
    property var lastBackup: ({})
    property var archives: []
    property var logLines: []
    property string logOutput: ""
    property string statusMsg: ""
    property bool statusIsError: false
    property string pendingDeleteArchive: ""
    property bool pendingRemoveTarget: false
    property int wizardStep: 1 // 1..4
    property bool wizardEnableTimer: true

    // Editable config fields
    property string targetKind: "local" // local | mount | ssh
    property string editRepoPath: ""
    property string editMountPath: ""
    property string editPrefix: ""
    property string editCompression: "lz4"
    property string editSchedule: "*-*-* 21:30:00"
    property int editKeepDaily: 7
    property int editKeepWeekly: 4
    property int editKeepMonthly: 12
    property string editPassphrase: ""
    property bool showPassphrase: false
    property var editIncludeSystem: []
    property var editIncludeUser: []
    property string editExtraPaths: ""

    readonly property var sysCatalog: [
        { path: "/etc", label: "Systemkonfiguration", desc: "Nutzer, Dienste, fstab & OS-Einstellungen" },
        { path: "/boot", label: "Bootloader & Kernel", desc: "Limine, Initramfs und Kernel-Dateien" },
        { path: "/root", label: "Root-Home", desc: "Konfigurationen des Root-Benutzers" },
        { path: "/usr/local/bin", label: "Lokale Programme", desc: "Eigene Skripte und Binaries" },
        { path: "/usr/local/sbin", label: "Lokale Admin-Skripte", desc: "Systemweite Wartungsskripte" },
        { path: "/var/lib/ursaos", label: "UrsaOS-Zustand", desc: "Systemzustand von UrsaOS" },
        { path: "/var/lib/bluetooth", label: "Bluetooth-Kopplungen", desc: "Dauerhaft gekoppelte Geräte" },
        { path: "/var/lib/NetworkManager", label: "Netzwerkprofile", desc: "WLAN- und VPN-Profile" },
        { path: "/var/lib/ursaos-backup/pkglist", label: "Paketlisten", desc: "Installierte Pacman- & AUR-Pakete" }
    ]

    readonly property var userCatalog: [
        { id: "config", label: "App-Konfiguration", desc: "Desktop, Themes, Browser & Einstellungen", paths: [".config"] },
        { id: "local", label: "Benutzerdaten & State", desc: "Lokale App-Daten unter ~/.local", paths: [".local"] },
        { id: "keys", label: "SSH, GPG & Git-Keys", desc: "Schlüssel & Anmeldedaten", paths: [".ssh", ".gnupg", ".pki", ".gitconfig", ".git-credentials"] },
        { id: "shell", label: "Shell-Dateien", desc: "Bash/Fish/Zsh-Profile & History", paths: [".bashrc", ".bash_history", ".bash_profile", ".profile", ".zshrc", ".npmrc"] },
        { id: "ai", label: "KI-Tools & Sessions", desc: "Codex, Hermes, Gemini, Claude, Grok, Antigravity", paths: [".codex", ".hermes", ".gemini", ".grok", ".claude", ".claude.json", ".agents", ".antigravity", ".antigravity-ide"] },
        { id: "pictures", label: "Bilder & Wallpapers", desc: "Lokale Bilder- und Hintergrundordner", paths: ["Bilder", "Pictures", "Wallpapers"] },
        { id: "docs", label: "Dokumente", desc: "Lokale Dokumente-Ordner", paths: ["Documents", "Dokumente"] },
        { id: "projects", label: "Projekte", desc: "Lokale Projekt-Ordner", paths: ["Projekte", "Projects"] },
        { id: "downloads", label: "Downloads", desc: "Meist groß — optional mitsichern", paths: ["Downloads"] }
    ]

    function netMountLabel(paths) {
        var map = root.userNetworkMounts || {};
        for (var i = 0; i < paths.length; i++) {
            if (map[paths[i]]) return map[paths[i]];
        }
        return "";
    }

    function setStatus(msg, isErr) {
        root.statusMsg = msg;
        root.statusIsError = Boolean(isErr);
    }

    function hasSysPath(p) {
        return root.editIncludeSystem.indexOf(p) !== -1;
    }

    function toggleSysPath(p) {
        var next = root.editIncludeSystem.slice();
        var idx = next.indexOf(p);
        if (idx === -1) next.push(p);
        else next.splice(idx, 1);
        root.editIncludeSystem = next;
    }

    function hasUserGroup(paths) {
        for (var i = 0; i < paths.length; i++) {
            if (root.editIncludeUser.indexOf(paths[i]) !== -1) return true;
        }
        return false;
    }

    function toggleUserGroup(paths) {
        var next = root.editIncludeUser.slice();
        var on = root.hasUserGroup(paths);
        for (var i = 0; i < paths.length; i++) {
            var idx = next.indexOf(paths[i]);
            if (on && idx !== -1) next.splice(idx, 1);
            else if (!on && idx === -1) next.push(paths[i]);
        }
        root.editIncludeUser = next;
    }

    function refreshStatus() {
        if (statusProc.running) return;
        root.loading = true;
        statusProc.running = true;
    }

    function refreshArchives() {
        if (listProc.running) return;
        listProc.running = true;
    }

    function refreshLog() {
        if (logProc.running) return;
        logProc.running = true;
    }

    function runAdminJson(payload, doneMsg) {
        if (root.busy) return;
        root.busy = true;
        root.logOutput = "";
        root.setStatus("Warte auf Bestätigung …", false);
        adminProc.doneMsg = doneMsg || "Gespeichert.";
        adminProc.command = [
            "python3", "-c",
            "import subprocess, sys\n" +
            "p = subprocess.run(['pkexec', '/usr/bin/ursaos-backup', 'apply-json'], input=sys.argv[1], text=True, capture_output=True)\n" +
            "sys.stdout.write(p.stdout or '')\n" +
            "if p.stderr: sys.stderr.write(p.stderr)\n" +
            "sys.exit(p.returncode)\n",
            JSON.stringify(payload)
        ];
        adminProc.running = true;
    }

    function saveAllConfig() {
        var extra = root.editExtraPaths.split(",").map(function(s) { return s.trim(); }).filter(function(s) { return s.length > 0; });
        var sysPaths = root.editIncludeSystem.slice();
        for (var i = 0; i < extra.length; i++) {
            if (sysPaths.indexOf(extra[i]) === -1) sysPaths.push(extra[i]);
        }
        var defaultExcl = [".cache", ".local/share/Trash", ".local/share/flatpak", ".local/share/mise/installs", ".npm", ".codex/cache", ".codex/tmp", ".codex/.tmp", ".codex/packages", "Videos", "Downloads", "Projekte", "Projects", "Documents", "Dokumente"];
        var excl = defaultExcl.filter(function(p) { return root.editIncludeUser.indexOf(p) === -1; });
        var payload = {
            action: "save-config",
            config: {
                repo_path: root.editRepoPath.trim(),
                mount_path: root.targetKind === "mount" ? root.editMountPath.trim() : "",
                archive_prefix: root.editPrefix.trim(),
                compression: root.editCompression,
                schedule: root.editSchedule.trim() || "*-*-* 21:30:00",
                keep_daily: root.editKeepDaily,
                keep_weekly: root.editKeepWeekly,
                keep_monthly: root.editKeepMonthly,
                include_system: sysPaths,
                include_user: root.editIncludeUser,
                exclude_user: excl
            }
        };
        if (root.editPassphrase.length > 0) {
            payload.passphrase = root.editPassphrase;
        }
        root.runAdminJson(payload, "Konfiguration gespeichert.");
    }

    function runActionInTerminal(args, title) {
        Quickshell.execDetached([
            "kitty", "-T", title, "-e", "sh", "-c",
            "pkexec /usr/bin/ursaos-backup " + args + "; echo; printf 'Fertig. Enter zum Schliessen... '; read _"
        ]);
    }

    // Theme sync
    Process {
        id: themeProc
        command: [
            "python3", "-c",
            "import json, os\n" +
            "home = os.path.expanduser('~')\n" +
            "out = {}\n" +
            "for k, p in [('theme', '/.config/ursaos/theme.json'), ('hypr', '/.config/ursaos/hypr-settings.json')]:\n" +
            "    try:\n" +
            "        with open(home + p) as f: out[k] = json.load(f)\n" +
            "    except Exception: out[k] = {}\n" +
            "out['hyprbars'] = os.path.exists('/usr/lib/libhyprbars.so')\n" +
            "print(json.dumps(out))\n"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var d = JSON.parse((this.text || "").trim() || "{}");
                    var t = d.theme || {};
                    if (t.theme) Theme.applyPalette(t.theme);
                    if (t.fontSans) Theme.fontSans = t.fontSans;
                    if (t.fontMono) Theme.fontMono = t.fontMono;
                    if (typeof t.fontOffset === "number") Theme.fontOffset = t.fontOffset;
                    if (typeof t.cornerRadius === "number") Theme.cornerRadius = t.cornerRadius;
                    var h = d.hypr || {};
                    if (h.windowMode) root.windowMode = h.windowMode;
                    root.hyprbarsInstalled = Boolean(d.hyprbars);
                } catch (e) {}
            }
        }
    }

    Process {
        id: statusProc
        command: ["/usr/bin/ursaos-backup", "status", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                try {
                    var d = JSON.parse((this.text || "").trim() || "{}");
                    root.configured = Boolean(d.configured);
                    root.repoExists = Boolean(d.repo_exists);
                    root.envExists = Boolean(d.env_exists);
                    root.primaryHome = d.primary_home || "/home";
                    root.detectedMounts = d.mounts || [];
                    root.userNetworkMounts = d.user_network_mounts || {};
                    root.timerEnabled = (d.timer && d.timer.enabled) ? d.timer.enabled : "disabled";
                    root.timerActive = (d.timer && d.timer.active) ? d.timer.active : "inactive";
                    root.lastBackup = d.last || {};
                    var c = d.config || {};
                    root.editRepoPath = c.repo_path || "";
                    root.editMountPath = c.mount_path || "";
                    if (root.editRepoPath.indexOf("ssh://") === 0) root.targetKind = "ssh";
                    else if (root.editMountPath) root.targetKind = "mount";
                    else root.targetKind = "local";
                    root.editPrefix = c.archive_prefix || d.hostname || "";
                    root.editCompression = c.compression || "lz4";
                    root.editSchedule = c.schedule || "*-*-* 21:30:00";
                    root.editKeepDaily = Number(c.keep_daily || 7);
                    root.editKeepWeekly = Number(c.keep_weekly || 4);
                    root.editKeepMonthly = Number(c.keep_monthly || 12);
                    var sysIn = (c.include_system || []).slice();
                    var known = root.sysCatalog.map(function(x) { return x.path; });
                    root.editIncludeSystem = sysIn.filter(function(p) { return known.indexOf(p) !== -1; });
                    root.editExtraPaths = sysIn.filter(function(p) { return known.indexOf(p) === -1; }).join(", ");
                    root.editIncludeUser = (c.include_user || []).slice();
                    if (root.configured && root.envExists) root.refreshArchives();
                } catch (e) {}
            }
        }
        onExited: root.loading = false
    }

    Process {
        id: listProc
        command: ["pkexec", "/usr/bin/ursaos-backup", "list", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var d = JSON.parse((this.text || "").trim() || "{}");
                    if (d.ok) root.archives = d.archives || [];
                } catch (e) {}
            }
        }
    }

    Process {
        id: logProc
        command: ["/usr/bin/ursaos-backup", "log", "--lines", "200"]
        stdout: StdioCollector {
            onStreamFinished: {
                var raw = (this.text || "").trim();
                root.logLines = raw ? raw.split("\n").reverse() : [];
            }
        }
    }

    Process {
        id: adminProc
        property string doneMsg: ""
        stdout: StdioCollector {
            onStreamFinished: {
                root.busy = false;
                try {
                    var d = JSON.parse((this.text || "").trim() || "{}");
                    if (d.ok) {
                        root.editPassphrase = "";
                        root.setStatus(adminProc.doneMsg, false);
                        root.refreshStatus();
                    } else {
                        root.setStatus(d.error || "Aktion fehlgeschlagen.", true);
                    }
                } catch (e) {
                    root.setStatus("Aktion fehlgeschlagen oder abgebrochen.", true);
                }
            }
        }
        onExited: function(code) {
            if (root.busy) {
                root.busy = false;
                if (code !== 0) root.setStatus("Aktion abgebrochen (Exit " + code + ").", true);
            }
        }
    }

    // Inline icons (§3.14)
    component VIcon: Canvas {
        property string name: ""
        property color color: Theme.textMuted
        property real size: 15
        width: size
        height: size
        onNameChanged: requestPaint()
        onColorChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            ctx.strokeStyle = color;
            ctx.lineWidth = 1.6;
            ctx.lineCap = "round";
            ctx.lineJoin = "round";
            var u = width / 16;
            ctx.beginPath();
            if (name === "shield") {
                ctx.moveTo(8 * u, 2 * u); ctx.lineTo(13.5 * u, 4.2 * u);
                ctx.lineTo(13.5 * u, 8.6 * u); ctx.quadraticCurveTo(13.5 * u, 12.2 * u, 8 * u, 14.2 * u);
                ctx.quadraticCurveTo(2.5 * u, 12.2 * u, 2.5 * u, 8.6 * u); ctx.lineTo(2.5 * u, 4.2 * u); ctx.closePath();
            } else if (name === "disk") {
                ctx.roundedRect(2 * u, 4 * u, 12 * u, 8 * u, 1.8 * u, 1.8 * u);
                ctx.moveTo(2 * u, 9 * u); ctx.lineTo(14 * u, 9 * u);
                ctx.moveTo(11.5 * u, 10.6 * u); ctx.lineTo(11.6 * u, 10.6 * u);
            } else if (name === "folder") {
                ctx.moveTo(2 * u, 4.5 * u); ctx.lineTo(6.2 * u, 4.5 * u); ctx.lineTo(7.8 * u, 6.4 * u);
                ctx.lineTo(14 * u, 6.4 * u); ctx.lineTo(13.4 * u, 12.6 * u); ctx.lineTo(2.6 * u, 12.6 * u); ctx.closePath();
            } else if (name === "clock") {
                ctx.arc(8 * u, 8 * u, 5.5 * u, 0, Math.PI * 2);
                ctx.moveTo(8 * u, 4.8 * u); ctx.lineTo(8 * u, 8 * u); ctx.lineTo(10.5 * u, 9.6 * u);
            } else if (name === "archive") {
                ctx.roundedRect(2.2 * u, 3 * u, 11.6 * u, 3.2 * u, 1 * u, 1 * u);
                ctx.moveTo(3.4 * u, 6.2 * u); ctx.lineTo(3.4 * u, 13 * u); ctx.lineTo(12.6 * u, 13 * u); ctx.lineTo(12.6 * u, 6.2 * u);
                ctx.moveTo(6.2 * u, 9.2 * u); ctx.lineTo(9.8 * u, 9.2 * u);
            } else if (name === "log") {
                ctx.roundedRect(3 * u, 2 * u, 10 * u, 12 * u, 1.4 * u, 1.4 * u);
                ctx.moveTo(5.5 * u, 5.5 * u); ctx.lineTo(10.5 * u, 5.5 * u);
                ctx.moveTo(5.5 * u, 8.2 * u); ctx.lineTo(10.5 * u, 8.2 * u);
                ctx.moveTo(5.5 * u, 10.9 * u); ctx.lineTo(8.5 * u, 10.9 * u);
            } else if (name === "refresh") {
                ctx.arc(8 * u, 8 * u, 4.8 * u, -0.3, Math.PI * 1.45);
                ctx.moveTo(12.2 * u, 3.2 * u); ctx.lineTo(12.8 * u, 6.2 * u); ctx.lineTo(9.8 * u, 5.8 * u);
            } else if (name === "close") {
                ctx.moveTo(4 * u, 4 * u); ctx.lineTo(12 * u, 12 * u);
                ctx.moveTo(12 * u, 4 * u); ctx.lineTo(4 * u, 12 * u);
            }
            ctx.stroke();
        }
    }

    component PillBtn: Rectangle {
        id: pb
        property string label: ""
        property bool primary: false
        property bool danger: false
        property bool enabledBtn: true
        signal clicked()
        Layout.preferredHeight: 32
        Layout.preferredWidth: pbLbl.implicitWidth + 24
        radius: Theme.radiusSm
        opacity: enabledBtn ? 1.0 : 0.45
        color: primary ? (pbMa.containsMouse && enabledBtn ? Theme.accentSoft : Theme.accentSoft)
             : danger ? (pbMa.containsMouse && enabledBtn ? Theme.dangerSoft : Theme.surface)
             : (pbMa.containsMouse && enabledBtn ? Theme.surfaceHover : Theme.surface)
        border.color: primary ? Theme.accent : (danger ? Theme.danger : Theme.border)
        border.width: 1
        Text {
            id: pbLbl
            anchors.centerIn: parent
            text: pb.label
            color: pb.primary ? Theme.accent : (pb.danger ? Theme.danger : Theme.text)
            font.family: Theme.fontSans
            font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
            font.weight: pb.primary ? Font.DemiBold : Font.Medium
        }
        MouseArea {
            id: pbMa
            anchors.fill: parent
            hoverEnabled: true
            enabled: pb.enabledBtn
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: pb.clicked()
        }
    }

    Component.onCompleted: {
        themeProc.running = true;
        root.refreshStatus();
    }

    FloatingWindow {
        id: win
        title: "Datensicherung"
        implicitWidth: 820
        implicitHeight: 580
        minimumSize: Qt.size(620, 440)
        color: Theme.bgGlass
        onClosed: Qt.quit()

        Rectangle {
            anchors.fill: parent
            radius: 0
            color: Theme.bgGlass
            border.color: Theme.border
            border.width: root.hideInnerClose ? 0 : 1
            clip: true

            RowLayout {
                anchors.fill: parent
                anchors.margins: root.hideInnerClose ? 0 : 1
                spacing: 0

                // Left Sidebar (matches Settings.qml exactly)
                Rectangle {
                    Layout.preferredWidth: 204
                    Layout.fillHeight: true
                    radius: 0
                    color: Theme.bg

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.topMargin: 14
                        anchors.bottomMargin: 12
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 2

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: 6
                            Layout.rightMargin: 6
                            Layout.bottomMargin: 12
                            spacing: 8
                            VIcon { name: "shield"; size: 15; color: Theme.text }
                            Text {
                                text: "Datensicherung"
                                color: Theme.text
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(10, 14 + Theme.fontOffset)
                                font.weight: Font.DemiBold
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }
                        }

                        Text {
                            text: "SICHERUNG"
                            color: Theme.textDim
                            font.family: Theme.fontMono
                            font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                            font.letterSpacing: 0.6
                            Layout.leftMargin: 10
                            Layout.topMargin: 4
                            Layout.bottomMargin: 4
                        }

                        Repeater {
                            model: [
                                { id: "overview", label: "Übersicht",   icon: "shield" },
                                { id: "target",   label: "Ziel",        icon: "disk" },
                                { id: "paths",    label: "Was sichern", icon: "folder" },
                                { id: "schedule", label: "Zeitplan",    icon: "clock" },
                                { id: "archives", label: "Archive",     icon: "archive" },
                                { id: "log",      label: "Protokoll",   icon: "log" }
                            ]
                            Rectangle {
                                id: navItem
                                required property var modelData
                                readonly property bool active: root.activeTab === modelData.id
                                Layout.fillWidth: true
                                Layout.preferredHeight: 32
                                radius: Theme.radiusSm
                                color: active ? Theme.surfaceActive : (nMa.containsMouse ? Theme.surfaceHover : "transparent")

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 10
                                    VIcon {
                                        Layout.preferredWidth: 14
                                        Layout.preferredHeight: 14
                                        name: navItem.modelData.icon
                                        size: 13
                                        color: navItem.active ? Theme.accent : Theme.textMuted
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: navItem.modelData.label
                                        color: navItem.active ? Theme.text : Theme.textMuted
                                        font.family: Theme.fontSans
                                        font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                        font.weight: navItem.active ? Font.DemiBold : Font.Normal
                                        horizontalAlignment: Text.AlignLeft
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    id: nMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.activeTab = navItem.modelData.id;
                                        if (root.activeTab === "archives" && root.configured && root.envExists) root.refreshArchives();
                                        if (root.activeTab === "log") root.refreshLog();
                                    }
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }

                        Text {
                            text: "UrsaOS Taiga · " + (root.timerActive === "active" ? "Timer aktiv" : "Timer aus")
                            color: Theme.textDim
                            font.family: Theme.fontMono
                            font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                            Layout.leftMargin: 10
                            Layout.bottomMargin: 2
                        }
                    }
                }

                // 1px vertical divider
                Rectangle { Layout.preferredWidth: 1; Layout.fillHeight: true; color: Theme.borderSubtle }

                // Right Content Column
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 0

                    // Right Header (§3.14, 52px)
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 52
                        color: "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 22
                            anchors.rightMargin: 16
                            spacing: 12

                            Text {
                                text: root.activeTab === "overview" ? "Übersicht"
                                    : root.activeTab === "wizard" ? "Einrichtungs-Assistent"
                                    : root.activeTab === "target" ? "Backup-Ziel"
                                    : root.activeTab === "paths" ? "Was sichern?"
                                    : root.activeTab === "schedule" ? "Zeitplan & Aufbewahrung"
                                    : root.activeTab === "log" ? "Protokoll"
                                    : "Archive & Wiederherstellung"
                                color: Theme.text
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(10, 15 + Theme.fontOffset)
                                font.weight: Font.DemiBold
                                Layout.fillWidth: true
                            }

                            Rectangle {
                                Layout.preferredWidth: 26; Layout.preferredHeight: 26; radius: 13
                                color: rfMa.containsMouse ? Theme.surfaceHover : "transparent"
                                VIcon { anchors.centerIn: parent; name: "refresh"; size: 13; color: Theme.textMuted }
                                MouseArea { id: rfMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.refreshStatus(); if (root.activeTab === "log") root.refreshLog(); } }
                            }

                            Rectangle {
                                visible: !root.hideInnerClose
                                Layout.preferredWidth: 26; Layout.preferredHeight: 26; radius: 13
                                color: clMa.containsMouse ? Theme.surfaceHover : "transparent"
                                VIcon { anchors.centerIn: parent; name: "close"; size: 12; color: Theme.textMuted }
                                MouseArea { id: clMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Qt.quit() }
                            }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                    // Scrollable Main View
                    Flickable {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentHeight: viewCol.implicitHeight + 36
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        ColumnLayout {
                            id: viewCol
                            width: parent.width - 44
                            x: 22
                            y: 18
                            spacing: 14

                            // Status banner
                            Rectangle {
                                visible: root.statusMsg !== ""
                                Layout.fillWidth: true
                                implicitHeight: stLbl.implicitHeight + 16
                                radius: Theme.radiusSm
                                color: root.statusIsError ? Theme.dangerSoft : Theme.accentSoft
                                border.color: root.statusIsError ? Theme.danger : Theme.accent
                                border.width: 1
                                Text {
                                    id: stLbl
                                    anchors.fill: parent; anchors.margins: 8
                                    text: root.statusMsg
                                    color: root.statusIsError ? Theme.danger : Theme.accent
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                    wrapMode: Text.WordWrap
                                }
                            }

                            // ---------------- TAB: OVERVIEW ----------------
                            ColumnLayout {
                                visible: root.activeTab === "overview"
                                Layout.fillWidth: true
                                spacing: 10

                                // Guided empty state when no backup destination is configured yet
                                Rectangle {
                                    visible: !root.configured
                                    Layout.fillWidth: true
                                    implicitHeight: emptyCol.implicitHeight + 36
                                    radius: Theme.radiusMd
                                    color: Theme.surface
                                    border.color: Theme.borderSubtle
                                    border.width: 1

                                    ColumnLayout {
                                        id: emptyCol
                                        anchors.fill: parent
                                        anchors.margins: 18
                                        spacing: 10

                                        Text {
                                            text: "Noch keine Datensicherung eingerichtet"
                                            color: Theme.text
                                            font.family: Theme.fontSans
                                            font.pixelSize: Math.max(10, 14 + Theme.fontOffset)
                                            font.weight: Font.DemiBold
                                        }

                                        Text {
                                            text: "Richte in 4 kurzen Schritten ein verschlüsseltes Borg-Backup ein: Ziel wählen (Ordner, USB-Laufwerk, Mount oder SSH), Inhalte anhaken, Zeitplan festlegen und Passphrase sichern."
                                            color: Theme.textMuted
                                            font.family: Theme.fontSans
                                            font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                            wrapMode: Text.WordWrap
                                            Layout.fillWidth: true
                                        }

                                        RowLayout {
                                            Layout.topMargin: 6
                                            spacing: 10
                                            PillBtn {
                                                label: "Assistent starten"
                                                primary: true
                                                onClicked: {
                                                    root.wizardStep = 1;
                                                    root.activeTab = "wizard";
                                                }
                                            }
                                            PillBtn {
                                                label: "Direkt zu Ziel"
                                                onClicked: root.activeTab = "target"
                                            }
                                        }
                                    }
                                }

                                // Configured status view
                                Text { visible: root.configured; text: "Status"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }

                                Rectangle {
                                    visible: root.configured
                                    Layout.fillWidth: true; implicitHeight: 54; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 12
                                        VIcon { name: "disk"; size: 15; color: Theme.accent }
                                        ColumnLayout {
                                            Layout.fillWidth: true; spacing: 1
                                            Text { text: root.editRepoPath || "—"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(9, 12 + Theme.fontOffset); font.weight: Font.Medium; elide: Text.ElideMiddle; Layout.fillWidth: true }
                                            Text { text: root.envExists ? "Passphrase hinterlegt (0600)" : "Passphrase fehlt"; color: root.envExists ? Theme.textDim : Theme.gold; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                        }
                                        Text { text: root.envExists ? "Bereit" : "Offen"; color: root.envExists ? Theme.accent : Theme.gold; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                        PillBtn {
                                            label: root.pendingRemoveTarget ? "Sicher?" : "Entfernen"
                                            danger: true
                                            onClicked: {
                                                if (root.pendingRemoveTarget) {
                                                    root.pendingRemoveTarget = false;
                                                    root.runAdminJson({ action: "remove-config", remove_passphrase: true }, "Backup-Ziel entfernt (Daten auf dem Ziel bleiben erhalten).");
                                                } else {
                                                    root.pendingRemoveTarget = true;
                                                }
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    visible: root.configured
                                    Layout.fillWidth: true; implicitHeight: 54; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 12
                                        VIcon { name: "clock"; size: 15; color: Theme.textMuted }
                                        ColumnLayout {
                                            Layout.fillWidth: true; spacing: 1
                                            Text { text: "Letzter Lauf"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(9, 12 + Theme.fontOffset); font.weight: Font.Medium }
                                            Text { text: root.lastBackup.time ? (root.lastBackup.time + " · " + (root.lastBackup.message || "")) : "Noch kein Lauf ausgeführt"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); elide: Text.ElideRight; Layout.fillWidth: true }
                                        }
                                        Text { text: root.lastBackup.status || "—"; color: root.lastBackup.status === "success" ? Theme.accent : Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                    }
                                }

                                Text { visible: root.configured; text: "Aktionen"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); Layout.topMargin: 8 }

                                RowLayout {
                                    visible: root.configured
                                    Layout.fillWidth: true; spacing: 10
                                    PillBtn { label: "Backup jetzt starten"; primary: true; enabledBtn: root.envExists; onClicked: root.runActionInTerminal("run", "UrsaOS Backup") }
                                    PillBtn { label: "Dry-Run"; enabledBtn: root.envExists; onClicked: root.runActionInTerminal("dry-run", "UrsaOS Backup (Dry-Run)") }
                                    PillBtn { label: "Repository prüfen"; enabledBtn: root.envExists; onClicked: root.runActionInTerminal("check", "UrsaOS Backup (Prüfung)") }
                                    Item { Layout.fillWidth: true }
                                }
                            }

                            // ---------------- TAB: WIZARD ----------------
                            ColumnLayout {
                                visible: root.activeTab === "wizard"
                                Layout.fillWidth: true
                                spacing: 12

                                // Step indicator
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8
                                    Repeater {
                                        model: [
                                            { step: 1, label: "1 Ziel" },
                                            { step: 2, label: "2 Inhalt" },
                                            { step: 3, label: "3 Zeitplan" },
                                            { step: 4, label: "4 Passphrase" }
                                        ]
                                        Rectangle {
                                            required property var modelData
                                            readonly property bool act: root.wizardStep === modelData.step
                                            readonly property bool done: root.wizardStep > modelData.step
                                            Layout.preferredHeight: 28; Layout.preferredWidth: wsLbl.implicitWidth + 18; radius: Theme.radiusSm
                                            color: act ? Theme.surfaceActive : (done ? Theme.surface : "transparent")
                                            border.color: act ? Theme.border : Theme.borderSubtle; border.width: 1
                                            Text { id: wsLbl; anchors.centerIn: parent; text: parent.modelData.label; color: parent.act ? Theme.text : (parent.done ? Theme.accent : Theme.textDim); font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.wizardStep = parent.modelData.step }
                                        }
                                    }
                                    Item { Layout.fillWidth: true }
                                }

                                // Step 1: Destination
                                ColumnLayout {
                                    visible: root.wizardStep === 1
                                    Layout.fillWidth: true; spacing: 10
                                    Text { text: "Wohin sollen die verschlüsselten Backups gespeichert werden?"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); wrapMode: Text.WordWrap; Layout.fillWidth: true }
                                    RowLayout {
                                        spacing: 8
                                        Repeater {
                                            model: [
                                                { id: "local", label: "Lokaler Ordner / USB" },
                                                { id: "mount", label: "Erkannter Mount" },
                                                { id: "ssh",   label: "SSH / Remote-Server" }
                                            ]
                                            Rectangle {
                                                required property var modelData
                                                readonly property bool act: root.targetKind === modelData.id
                                                Layout.preferredHeight: 32; Layout.preferredWidth: wtkLbl.implicitWidth + 20; radius: Theme.radiusSm
                                                color: act ? Theme.accentSoft : Theme.surface; border.color: act ? Theme.accent : Theme.border; border.width: 1
                                                Text { id: wtkLbl; anchors.centerIn: parent; text: parent.modelData.label; color: parent.act ? Theme.accent : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.targetKind = parent.modelData.id }
                                            }
                                        }
                                    }
                                    ColumnLayout {
                                        visible: root.targetKind === "mount" && root.detectedMounts.length > 0
                                        Layout.fillWidth: true; spacing: 6
                                        Text { text: "Erkannte Mounts:"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                        RowLayout {
                                            spacing: 6
                                            Repeater {
                                                model: root.detectedMounts
                                                Rectangle {
                                                    required property string modelData
                                                    Layout.preferredHeight: 28; Layout.preferredWidth: wmLbl.implicitWidth + 16; radius: Theme.radiusSm
                                                    color: root.editMountPath === modelData ? Theme.accentSoft : Theme.bg; border.color: root.editMountPath === modelData ? Theme.accent : Theme.border; border.width: 1
                                                    Text { id: wmLbl; anchors.centerIn: parent; text: parent.modelData; color: root.editMountPath === parent.modelData ? Theme.accent : Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.editMountPath = parent.modelData; root.editRepoPath = parent.modelData; } }
                                                }
                                            }
                                        }
                                    }
                                    Text { text: root.targetKind === "ssh" ? "SSH-Repository-URL (z. B. ssh://user@host:22/pfad)" : "Repository-Pfad (beliebiger Ordner oder Unterordner)"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                    Rectangle {
                                        Layout.fillWidth: true; Layout.preferredHeight: 36; radius: Theme.radiusSm; color: Theme.surface; border.color: wRepoIn.activeFocus ? Theme.accent : Theme.border; border.width: 1
                                        TextInput {
                                            id: wRepoIn
                                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; verticalAlignment: TextInput.AlignVCenter
                                            color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); clip: true
                                            text: root.editRepoPath; onTextEdited: root.editRepoPath = text
                                        }
                                    }
                                }

                                // Step 2: What to back up
                                ColumnLayout {
                                    visible: root.wizardStep === 2
                                    Layout.fillWidth: true; spacing: 8
                                    Text { text: "Welche Bereiche sollen gesichert werden?"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                    Repeater {
                                        model: root.userCatalog
                                        Rectangle {
                                            id: wuCard
                                            required property var modelData
                                            readonly property string netKind: root.netMountLabel(modelData.paths)
                                            readonly property bool isNet: netKind !== ""
                                            readonly property bool checked: !isNet && root.hasUserGroup(modelData.paths)
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 50
                                            radius: Theme.radiusMd
                                            opacity: isNet ? 0.65 : 1.0
                                            color: !isNet && wuMa.containsMouse ? Theme.surfaceHover : Theme.surface
                                            border.color: Theme.borderSubtle
                                            border.width: 1
                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 14
                                                anchors.rightMargin: 14
                                                spacing: 12
                                                Rectangle {
                                                    Layout.preferredWidth: 18
                                                    Layout.preferredHeight: 18
                                                    Layout.minimumWidth: 18
                                                    Layout.maximumWidth: 18
                                                    Layout.alignment: Qt.AlignVCenter
                                                    radius: 5
                                                    color: wuCard.checked ? Theme.accent : Theme.bg
                                                    border.color: wuCard.checked ? Theme.accent : Theme.border
                                                    border.width: 1
                                                    Text {
                                                        visible: wuCard.checked
                                                        anchors.centerIn: parent
                                                        text: "✓"
                                                        color: Theme.accentText
                                                        font.pixelSize: 11
                                                        font.weight: Font.Bold
                                                    }
                                                }
                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    Layout.alignment: Qt.AlignVCenter
                                                    spacing: 1
                                                    Text {
                                                        Layout.fillWidth: true
                                                        horizontalAlignment: Text.AlignLeft
                                                        elide: Text.ElideRight
                                                        text: wuCard.modelData.label
                                                        color: Theme.text
                                                        font.family: Theme.fontSans
                                                        font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                                        font.weight: Font.Medium
                                                    }
                                                    Text {
                                                        Layout.fillWidth: true
                                                        horizontalAlignment: Text.AlignLeft
                                                        elide: Text.ElideRight
                                                        text: wuCard.isNet ? ("Netzwerk-Mount (" + wuCard.netKind + ") erkannt — wird nicht mitgesichert") : wuCard.modelData.desc
                                                        color: wuCard.isNet ? Theme.gold : Theme.textDim
                                                        font.family: Theme.fontSans
                                                        font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                                    }
                                                }
                                                Text {
                                                    visible: wuCard.isNet
                                                    text: wuCard.netKind
                                                    color: Theme.gold
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                                }
                                            }
                                            MouseArea {
                                                id: wuMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                enabled: !wuCard.isNet
                                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                                onClicked: root.toggleUserGroup(wuCard.modelData.paths)
                                            }
                                        }
                                    }
                                    Text { text: "System-Pfade (/etc, /boot, /var/lib/ursaos, Paketlisten …) kannst du jederzeit im Tab 'Was sichern' anpassen."; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); wrapMode: Text.WordWrap; Layout.fillWidth: true }
                                }

                                // Step 3: Schedule & retention
                                ColumnLayout {
                                    visible: root.wizardStep === 3
                                    Layout.fillWidth: true; spacing: 10
                                    Text { text: "Automatischer Zeitplan"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                    RowLayout {
                                        spacing: 8
                                        Repeater {
                                            model: [ { label: "Täglich 21:30", val: "*-*-* 21:30:00" }, { label: "Täglich 03:00", val: "*-*-* 03:00:00" }, { label: "Täglich 12:00", val: "*-*-* 12:00:00" }, { label: "So 20:00", val: "Sun *-*-* 20:00:00" } ]
                                            Rectangle {
                                                required property var modelData
                                                readonly property bool act: root.editSchedule === modelData.val
                                                Layout.preferredHeight: 30; Layout.preferredWidth: wscLbl.implicitWidth + 16; radius: Theme.radiusSm; color: act ? Theme.accentSoft : Theme.surface; border.color: act ? Theme.accent : Theme.border; border.width: 1
                                                Text { id: wscLbl; anchors.centerIn: parent; text: parent.modelData.label; color: parent.act ? Theme.accent : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.editSchedule = parent.modelData.val }
                                            }
                                        }
                                    }
                                    Text { text: "Aufbewahrung"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); Layout.topMargin: 4 }
                                    RowLayout {
                                        spacing: 8
                                        Repeater {
                                            model: [ { label: "7d / 4w / 12m", d: 7, w: 4, m: 12 }, { label: "14d / 4w / 6m", d: 14, w: 4, m: 6 }, { label: "30d / 12w / 12m", d: 30, w: 12, m: 12 } ]
                                            Rectangle {
                                                required property var modelData
                                                readonly property bool act: root.editKeepDaily === modelData.d && root.editKeepWeekly === modelData.w && root.editKeepMonthly === modelData.m
                                                Layout.preferredHeight: 30; Layout.preferredWidth: wrtLbl.implicitWidth + 16; radius: Theme.radiusSm; color: act ? Theme.accentSoft : Theme.surface; border.color: act ? Theme.accent : Theme.border; border.width: 1
                                                Text { id: wrtLbl; anchors.centerIn: parent; text: parent.modelData.label; color: parent.act ? Theme.accent : Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.editKeepDaily = parent.modelData.d; root.editKeepWeekly = parent.modelData.w; root.editKeepMonthly = parent.modelData.m; } }
                                            }
                                        }
                                    }
                                }

                                // Step 4: Passphrase & save
                                ColumnLayout {
                                    visible: root.wizardStep === 4
                                    Layout.fillWidth: true; spacing: 10
                                    Rectangle {
                                        Layout.fillWidth: true; implicitHeight: sumCol.implicitHeight + 20; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                        ColumnLayout {
                                            id: sumCol
                                            anchors.fill: parent; anchors.margins: 10; spacing: 3
                                            Text { text: "Ziel: " + (root.editRepoPath || "—"); color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); elide: Text.ElideMiddle; Layout.fillWidth: true }
                                            Text { text: "Zeitplan: " + root.editSchedule + " · Retention: " + root.editKeepDaily + "d/" + root.editKeepWeekly + "w/" + root.editKeepMonthly + "m"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                        }
                                    }
                                    Text { text: "Passphrase für die Verschlüsselung (wird geschützt unter 0600 gespeichert):"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                    Rectangle {
                                        Layout.fillWidth: true; Layout.preferredHeight: 36; radius: Theme.radiusSm; color: Theme.surface; border.color: wPwIn.activeFocus ? Theme.accent : Theme.border; border.width: 1
                                        RowLayout {
                                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 8; spacing: 6
                                            TextInput {
                                                id: wPwIn
                                                Layout.fillWidth: true; Layout.fillHeight: true; verticalAlignment: TextInput.AlignVCenter
                                                echoMode: root.showPassphrase ? TextInput.Normal : TextInput.Password
                                                color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); clip: true
                                                text: root.editPassphrase; onTextEdited: root.editPassphrase = text
                                            }
                                            Text { text: root.showPassphrase ? "Verbergen" : "Zeigen"; color: Theme.accent; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.showPassphrase = !root.showPassphrase } }
                                        }
                                    }
                                }

                                // Wizard navigation footer
                                RowLayout {
                                    Layout.fillWidth: true; Layout.topMargin: 8; spacing: 10
                                    PillBtn {
                                        label: root.wizardStep === 1 ? "Abbrechen" : "Zurück"
                                        onClicked: {
                                            if (root.wizardStep === 1) root.activeTab = "overview";
                                            else root.wizardStep -= 1;
                                        }
                                    }
                                    Item { Layout.fillWidth: true }
                                    PillBtn {
                                        visible: root.wizardStep < 4
                                        label: "Weiter"
                                        primary: true
                                        enabledBtn: root.wizardStep !== 1 || root.editRepoPath.trim().length > 0
                                        onClicked: root.wizardStep += 1
                                    }
                                    PillBtn {
                                        visible: root.wizardStep === 4
                                        label: "Einrichten & speichern"
                                        primary: true
                                        enabledBtn: root.editRepoPath.trim().length > 0 && (root.editPassphrase.length > 0 || root.envExists)
                                        onClicked: {
                                            root.saveAllConfig();
                                            root.activeTab = "overview";
                                        }
                                    }
                                }
                            }

                            // ---------------- TAB: TARGET ----------------
                            ColumnLayout {
                                visible: root.activeTab === "target"
                                Layout.fillWidth: true
                                spacing: 12

                                Text { text: "Ziel-Typ (kein /mnt-Zwang — jeder Ordner, USB-Laufwerk, Mount oder SSH-Server möglich):"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); wrapMode: Text.WordWrap; Layout.fillWidth: true }

                                RowLayout {
                                    spacing: 8
                                    Repeater {
                                        model: [
                                            { id: "local", label: "Lokaler Ordner / USB" },
                                            { id: "mount", label: "Erkannter Mount" },
                                            { id: "ssh",   label: "SSH / Remote-Server" }
                                        ]
                                        Rectangle {
                                            required property var modelData
                                            readonly property bool act: root.targetKind === modelData.id
                                            Layout.preferredHeight: 32; Layout.preferredWidth: tkLbl.implicitWidth + 24; radius: Theme.radiusSm
                                            color: act ? Theme.accentSoft : Theme.surface
                                            border.color: act ? Theme.accent : Theme.border; border.width: 1
                                            Text { id: tkLbl; anchors.centerIn: parent; text: parent.modelData.label; color: parent.act ? Theme.accent : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.targetKind = parent.modelData.id }
                                        }
                                    }
                                }

                                // Detected mounts quick picker
                                ColumnLayout {
                                    visible: root.targetKind === "mount" && root.detectedMounts.length > 0
                                    Layout.fillWidth: true; spacing: 6
                                    Text { text: "Erkannte Mounts:"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                    RowLayout {
                                        spacing: 6
                                        Repeater {
                                            model: root.detectedMounts
                                            Rectangle {
                                                required property string modelData
                                                Layout.preferredHeight: 28; Layout.preferredWidth: mLbl.implicitWidth + 18; radius: Theme.radiusSm
                                                color: root.editMountPath === modelData ? Theme.accentSoft : Theme.bg
                                                border.color: root.editMountPath === modelData ? Theme.accent : Theme.border; border.width: 1
                                                Text { id: mLbl; anchors.centerIn: parent; text: parent.modelData; color: root.editMountPath === parent.modelData ? Theme.accent : Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                                MouseArea {
                                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        root.editMountPath = parent.modelData;
                                                        if (!root.editRepoPath || root.editRepoPath.indexOf("ssh://") === 0) root.editRepoPath = parent.modelData;
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 4
                                    Text { text: root.targetKind === "ssh" ? "SSH-Repository-URL" : "Repository-Pfad"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                    Rectangle {
                                        Layout.fillWidth: true; Layout.preferredHeight: 36; radius: Theme.radiusSm; color: Theme.bg; border.color: repoIn.activeFocus ? Theme.accent : Theme.border; border.width: 1
                                        TextInput {
                                            id: repoIn
                                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; verticalAlignment: TextInput.AlignVCenter
                                            color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); clip: true
                                            text: root.editRepoPath
                                            onTextEdited: root.editRepoPath = text
                                        }
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 4
                                    Text { text: root.envExists ? "Borg-Passphrase ändern (leer lassen = behalten)" : "Borg-Passphrase festlegen (wird 0600 gespeichert)"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                    Rectangle {
                                        Layout.fillWidth: true; Layout.preferredHeight: 36; radius: Theme.radiusSm; color: Theme.bg; border.color: pwIn.activeFocus ? Theme.accent : Theme.border; border.width: 1
                                        RowLayout {
                                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 8; spacing: 6
                                            TextInput {
                                                id: pwIn
                                                Layout.fillWidth: true; Layout.fillHeight: true; verticalAlignment: TextInput.AlignVCenter
                                                echoMode: root.showPassphrase ? TextInput.Normal : TextInput.Password
                                                color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); clip: true
                                                text: root.editPassphrase
                                                onTextEdited: root.editPassphrase = text
                                            }
                                            Text {
                                                text: root.showPassphrase ? "Verbergen" : "Zeigen"
                                                color: Theme.accent; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.showPassphrase = !root.showPassphrase }
                                            }
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true; spacing: 10
                                    PillBtn { label: "Ziel & Passphrase speichern"; primary: true; onClicked: root.saveAllConfig() }
                                    PillBtn {
                                        label: root.repoExists ? "Repo existiert bereits" : "Neues Repo initialisieren"
                                        enabledBtn: root.configured && root.envExists && !root.repoExists
                                        onClicked: root.runAdminJson({ action: "init-repo" }, "Borg-Repository initialisiert.")
                                    }
                                    Item { Layout.fillWidth: true }
                                    PillBtn {
                                        visible: root.configured
                                        label: root.pendingRemoveTarget ? "Sicher entfernen?" : "Ziel entfernen"
                                        danger: true
                                        onClicked: {
                                            if (root.pendingRemoveTarget) {
                                                root.pendingRemoveTarget = false;
                                                root.runAdminJson({ action: "remove-config", remove_passphrase: true }, "Backup-Ziel entfernt (Daten auf dem Ziel bleiben erhalten).");
                                            } else {
                                                root.pendingRemoveTarget = true;
                                            }
                                        }
                                    }
                                }
                            }

                            // ---------------- TAB: PATHS ----------------
                            ColumnLayout {
                                visible: root.activeTab === "paths"
                                Layout.fillWidth: true
                                spacing: 10

                                Text { text: "System-Bereiche"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }

                                Repeater {
                                    model: root.sysCatalog
                                    Rectangle {
                                        id: sCard
                                        required property var modelData
                                        readonly property bool checked: root.hasSysPath(modelData.path)
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 50
                                        radius: Theme.radiusMd
                                        color: sMa.containsMouse ? Theme.surfaceHover : Theme.surface
                                        border.color: Theme.borderSubtle
                                        border.width: 1
                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 14
                                            anchors.rightMargin: 14
                                            spacing: 12
                                            Rectangle {
                                                Layout.preferredWidth: 18
                                                Layout.preferredHeight: 18
                                                Layout.minimumWidth: 18
                                                Layout.maximumWidth: 18
                                                Layout.alignment: Qt.AlignVCenter
                                                radius: 5
                                                color: sCard.checked ? Theme.accent : Theme.bg
                                                border.color: sCard.checked ? Theme.accent : Theme.border
                                                border.width: 1
                                                Text {
                                                    visible: sCard.checked
                                                    anchors.centerIn: parent
                                                    text: "✓"
                                                    color: Theme.accentText
                                                    font.pixelSize: 11
                                                    font.weight: Font.Bold
                                                }
                                            }
                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                Layout.alignment: Qt.AlignVCenter
                                                spacing: 1
                                                Text {
                                                    Layout.fillWidth: true
                                                    horizontalAlignment: Text.AlignLeft
                                                    elide: Text.ElideRight
                                                    text: sCard.modelData.label
                                                    color: Theme.text
                                                    font.family: Theme.fontSans
                                                    font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                                    font.weight: Font.Medium
                                                }
                                                Text {
                                                    Layout.fillWidth: true
                                                    horizontalAlignment: Text.AlignLeft
                                                    elide: Text.ElideRight
                                                    text: sCard.modelData.desc + " · " + sCard.modelData.path
                                                    color: Theme.textDim
                                                    font.family: Theme.fontSans
                                                    font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                                }
                                            }
                                        }
                                        MouseArea {
                                            id: sMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.toggleSysPath(sCard.modelData.path)
                                        }
                                    }
                                }

                                Text { text: "Benutzer-Bereiche (" + root.primaryHome + ")"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); Layout.topMargin: 8 }

                                Repeater {
                                    model: root.userCatalog
                                    Rectangle {
                                        id: uCard
                                        required property var modelData
                                        readonly property string netKind: root.netMountLabel(modelData.paths)
                                        readonly property bool isNet: netKind !== ""
                                        readonly property bool checked: !isNet && root.hasUserGroup(modelData.paths)
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 50
                                        radius: Theme.radiusMd
                                        opacity: isNet ? 0.65 : 1.0
                                        color: !isNet && uMa.containsMouse ? Theme.surfaceHover : Theme.surface
                                        border.color: Theme.borderSubtle
                                        border.width: 1
                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 14
                                            anchors.rightMargin: 14
                                            spacing: 12
                                            Rectangle {
                                                Layout.preferredWidth: 18
                                                Layout.preferredHeight: 18
                                                Layout.minimumWidth: 18
                                                Layout.maximumWidth: 18
                                                Layout.alignment: Qt.AlignVCenter
                                                radius: 5
                                                color: uCard.checked ? Theme.accent : Theme.bg
                                                border.color: uCard.checked ? Theme.accent : Theme.border
                                                border.width: 1
                                                Text {
                                                    visible: uCard.checked
                                                    anchors.centerIn: parent
                                                    text: "✓"
                                                    color: Theme.accentText
                                                    font.pixelSize: 11
                                                    font.weight: Font.Bold
                                                }
                                            }
                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                Layout.alignment: Qt.AlignVCenter
                                                spacing: 1
                                                Text {
                                                    Layout.fillWidth: true
                                                    horizontalAlignment: Text.AlignLeft
                                                    elide: Text.ElideRight
                                                    text: uCard.modelData.label
                                                    color: Theme.text
                                                    font.family: Theme.fontSans
                                                    font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                                    font.weight: Font.Medium
                                                }
                                                Text {
                                                    Layout.fillWidth: true
                                                    horizontalAlignment: Text.AlignLeft
                                                    elide: Text.ElideRight
                                                    text: uCard.isNet ? ("Netzwerk-Mount (" + uCard.netKind + ") erkannt — wird nicht mitgesichert") : uCard.modelData.desc
                                                    color: uCard.isNet ? Theme.gold : Theme.textDim
                                                    font.family: Theme.fontSans
                                                    font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                                }
                                            }
                                            Text {
                                                visible: uCard.isNet
                                                text: uCard.netKind
                                                color: Theme.gold
                                                font.family: Theme.fontMono
                                                font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                            }
                                        }
                                        MouseArea {
                                            id: uMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            enabled: !uCard.isNet
                                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                            onClicked: root.toggleUserGroup(uCard.modelData.paths)
                                        }
                                    }
                                }

                                Text { text: "Zusätzliche Pfade (kommagetrennt)"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); Layout.topMargin: 6 }
                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: 34; radius: Theme.radiusSm; color: Theme.bg; border.color: exIn.activeFocus ? Theme.accent : Theme.border; border.width: 1
                                    TextInput {
                                        id: exIn
                                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; verticalAlignment: TextInput.AlignVCenter
                                        color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); clip: true
                                        text: root.editExtraPaths
                                        onTextEdited: root.editExtraPaths = text
                                    }
                                }

                                PillBtn { label: "Auswahl speichern"; primary: true; onClicked: root.saveAllConfig() }
                            }

                            // ---------------- TAB: SCHEDULE ----------------
                            ColumnLayout {
                                visible: root.activeTab === "schedule"
                                Layout.fillWidth: true
                                spacing: 12

                                Text { text: "Automatische Ausführung"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                RowLayout {
                                    spacing: 8
                                    Repeater {
                                        model: [
                                            { label: "Täglich 21:30", val: "*-*-* 21:30:00" },
                                            { label: "Täglich 03:00", val: "*-*-* 03:00:00" },
                                            { label: "Täglich 12:00", val: "*-*-* 12:00:00" },
                                            { label: "So 20:00",      val: "Sun *-*-* 20:00:00" }
                                        ]
                                        Rectangle {
                                            required property var modelData
                                            readonly property bool act: root.editSchedule === modelData.val
                                            Layout.preferredHeight: 30; Layout.preferredWidth: scLbl.implicitWidth + 18; radius: Theme.radiusSm
                                            color: act ? Theme.accentSoft : Theme.surface; border.color: act ? Theme.accent : Theme.border; border.width: 1
                                            Text { id: scLbl; anchors.centerIn: parent; text: parent.modelData.label; color: parent.act ? Theme.accent : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.editSchedule = parent.modelData.val }
                                        }
                                    }
                                }

                                Text { text: "Aufbewahrung (Retention)"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); Layout.topMargin: 6 }
                                RowLayout {
                                    spacing: 8
                                    Repeater {
                                        model: [
                                            { label: "7d / 4w / 12m",  d: 7,  w: 4,  m: 12 },
                                            { label: "14d / 4w / 6m",  d: 14, w: 4,  m: 6 },
                                            { label: "30d / 12w / 12m", d: 30, w: 12, m: 12 }
                                        ]
                                        Rectangle {
                                            required property var modelData
                                            readonly property bool act: root.editKeepDaily === modelData.d && root.editKeepWeekly === modelData.w && root.editKeepMonthly === modelData.m
                                            Layout.preferredHeight: 30; Layout.preferredWidth: rtLbl.implicitWidth + 18; radius: Theme.radiusSm
                                            color: act ? Theme.accentSoft : Theme.surface; border.color: act ? Theme.accent : Theme.border; border.width: 1
                                            Text { id: rtLbl; anchors.centerIn: parent; text: parent.modelData.label; color: parent.act ? Theme.accent : Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.editKeepDaily = parent.modelData.d; root.editKeepWeekly = parent.modelData.w; root.editKeepMonthly = parent.modelData.m; } }
                                        }
                                    }
                                }

                                Text { text: "Kompression"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); Layout.topMargin: 6 }
                                RowLayout {
                                    spacing: 8
                                    Repeater {
                                        model: ["lz4", "zstd,3", "zstd,6"]
                                        Rectangle {
                                            required property string modelData
                                            readonly property bool act: root.editCompression === modelData
                                            Layout.preferredHeight: 30; Layout.preferredWidth: 74; radius: Theme.radiusSm
                                            color: act ? Theme.accentSoft : Theme.surface; border.color: act ? Theme.accent : Theme.border; border.width: 1
                                            Text { anchors.centerIn: parent; text: parent.modelData; color: parent.act ? Theme.accent : Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.editCompression = parent.modelData }
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true; spacing: 10; Layout.topMargin: 10
                                    PillBtn { label: "Zeitplan speichern"; primary: true; onClicked: root.saveAllConfig() }
                                    PillBtn {
                                        label: root.timerActive === "active" ? "Timer deaktivieren" : "Timer aktivieren"
                                        enabledBtn: root.configured
                                        onClicked: root.runAdminJson({ action: "timer", enable: root.timerActive !== "active" }, root.timerActive === "active" ? "Timer deaktiviert." : "Timer aktiviert.")
                                    }
                                }
                            }

                            // ---------------- TAB: ARCHIVES ----------------
                            ColumnLayout {
                                visible: root.activeTab === "archives"
                                Layout.fillWidth: true
                                spacing: 10

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: root.archives.length + " Archive gefunden"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); Layout.fillWidth: true }
                                    PillBtn { label: "Neu laden"; enabledBtn: root.configured && root.envExists; onClicked: root.refreshArchives() }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    wrapMode: Text.WordWrap
                                    text: "Tipp: Zum Durchsuchen oder Wiederherstellen einzelner Dateien ohne vollen Speicherbedarf kannst du das Repository in Vorta oder per borg mount einhängen."
                                    color: Theme.textDim
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                }

                                Repeater {
                                    model: root.archives
                                    Rectangle {
                                        id: aRow
                                        required property var modelData
                                        Layout.fillWidth: true; implicitHeight: 46; radius: Theme.radiusMd
                                        color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                        RowLayout {
                                            anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 10; spacing: 10
                                            ColumnLayout {
                                                Layout.fillWidth: true; spacing: 1
                                                Text { text: aRow.modelData.name || ""; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                                Text { text: aRow.modelData.time || ""; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 9 + Theme.fontOffset) }
                                            }
                                            PillBtn {
                                                label: "Entpacken"
                                                onClicked: root.runActionInTerminal("extract '" + aRow.modelData.name + "' '/var/tmp/ursaos-restore-" + aRow.modelData.name + "'", "Restore: " + aRow.modelData.name)
                                            }
                                            PillBtn {
                                                label: root.pendingDeleteArchive === aRow.modelData.name ? "Sicher?" : "Löschen"
                                                danger: true
                                                onClicked: {
                                                    if (root.pendingDeleteArchive === aRow.modelData.name) {
                                                        root.pendingDeleteArchive = "";
                                                        root.runAdminJson({ action: "delete", archive: aRow.modelData.name }, "Archiv gelöscht.");
                                                    } else {
                                                        root.pendingDeleteArchive = aRow.modelData.name;
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                Text {
                                    visible: root.archives.length === 0
                                    text: root.configured ? "Noch keine Archive im Repository." : "Bitte zuerst unter 'Ziel' ein Repository einrichten."
                                    color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                    Layout.topMargin: 12
                                }
                            }

                            // ---------------- TAB: LOG ----------------
                            ColumnLayout {
                                visible: root.activeTab === "log"
                                Layout.fillWidth: true
                                spacing: 10

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        text: root.logLines.length > 0 ? ("Letzte " + root.logLines.length + " Einträge (neueste oben)") : "Noch keine Protokolleinträge vorhanden."
                                        color: Theme.textMuted
                                        font.family: Theme.fontSans
                                        font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                        Layout.fillWidth: true
                                    }
                                    PillBtn { label: "Neu laden"; onClicked: root.refreshLog() }
                                }

                                Rectangle {
                                    visible: root.logLines.length > 0
                                    Layout.fillWidth: true
                                    implicitHeight: logListCol.implicitHeight + 20
                                    radius: Theme.radiusMd
                                    color: Theme.bg
                                    border.color: Theme.borderSubtle
                                    border.width: 1

                                    ColumnLayout {
                                        id: logListCol
                                        anchors.fill: parent
                                        anchors.margins: 10
                                        spacing: 4

                                        Repeater {
                                            model: root.logLines
                                            Text {
                                                required property string modelData
                                                Layout.fillWidth: true
                                                horizontalAlignment: Text.AlignLeft
                                                wrapMode: Text.WrapAnywhere
                                                text: modelData
                                                color: modelData.indexOf(" ERROR ") !== -1 ? Theme.danger
                                                     : modelData.indexOf(" WARN ") !== -1 ? Theme.gold
                                                     : Theme.textMuted
                                                font.family: Theme.fontMono
                                                font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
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
}

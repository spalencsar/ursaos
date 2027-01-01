// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Agents Manager — strict §3.14 linear 2-column AI tools hub.
// Separates CLI agents, Desktop/Web apps, and local Ollama models.
// All installs are explicit, transparent, and user-initiated (§3.8).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "."

PanelWindow {
    id: win
    required property var shellRoot

    visible: shellRoot.activePopup === "agents"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.exclusiveZone: -1

    property real reveal: 0
    property string activePage: "overview" // "overview" | "cli" | "desktop" | "local"
    property var detectedMap: ({})
    property var webAppMap: ({})
    property var ollamaModels: []
    property bool loading: false

    readonly property var cliCatalog: [
        {
            id: "agy",
            name: "Antigravity CLI",
            provider: "Google",
            source: "AUR",
            desc: "Google Antigravity Coding-Agent für das Terminal.",
            installCmd: "if command -v paru >/dev/null 2>&1; then paru -S antigravity-cli; else echo 'Hinweis: Paru/AUR ist optional (nicht installiert).'; fi",
            runCmd: "agy"
        },
        {
            id: "gemini",
            name: "Gemini CLI",
            provider: "Google",
            source: "npm",
            desc: "Interaktives Terminal-CLI für Gemini-Modelle.",
            installCmd: "sudo pacman -S --needed nodejs npm && mkdir -p \"$HOME/.local/bin\" && npm install -g --prefix \"$HOME/.local\" @google/gemini-cli",
            runCmd: "gemini"
        },
        {
            id: "claude",
            name: "Claude Code",
            provider: "Anthropic",
            source: "npm",
            desc: "Agentisches Coding-CLI direkt im Projektordner.",
            installCmd: "sudo pacman -S --needed nodejs npm && mkdir -p \"$HOME/.local/bin\" && npm install -g --prefix \"$HOME/.local\" @anthropic-ai/claude-code",
            runCmd: "claude"
        },
        {
            id: "codex",
            name: "Codex CLI",
            provider: "OpenAI",
            source: "npm",
            desc: "OpenAI Codex Coding-Agent für das Terminal.",
            installCmd: "sudo pacman -S --needed nodejs npm && mkdir -p \"$HOME/.local/bin\" && npm install -g --prefix \"$HOME/.local\" @openai/codex",
            runCmd: "codex"
        },
        {
            id: "opencode",
            name: "OpenCode",
            provider: "Open Source",
            source: "npm",
            desc: "Provider-offener Terminal-Coding-Agent.",
            installCmd: "sudo pacman -S --needed nodejs npm && mkdir -p \"$HOME/.local/bin\" && npm install -g --prefix \"$HOME/.local\" opencode-ai",
            runCmd: "opencode"
        },
        {
            id: "copilot",
            name: "Copilot CLI",
            provider: "GitHub",
            source: "npm",
            desc: "GitHub Copilot direkt in der Shell nutzen.",
            installCmd: "sudo pacman -S --needed nodejs npm && mkdir -p \"$HOME/.local/bin\" && npm install -g --prefix \"$HOME/.local\" @github/copilot",
            runCmd: "copilot"
        },
        {
            id: "freebuff",
            name: "Freebuff",
            provider: "Freebuff",
            source: "npm",
            desc: "Kostenfreies Terminal-Coding-CLI.",
            installCmd: "sudo pacman -S --needed nodejs npm && mkdir -p \"$HOME/.local/bin\" && npm install -g --prefix \"$HOME/.local\" freebuff",
            runCmd: "freebuff"
        },
        {
            id: "hermes",
            name: "Hermes CLI",
            provider: "Nous Research",
            source: "AUR",
            desc: "Hermes KI-Agent für das Terminal.",
            installCmd: "if command -v paru >/dev/null 2>&1; then paru -S hermes-agent; else echo 'Hinweis: Paru/AUR ist optional (nicht installiert).'; fi",
            runCmd: "hermes"
        },
        {
            id: "aichat",
            name: "aichat",
            provider: "Open Source",
            source: "Arch-Repo",
            desc: "Leichtgewichtiges Multi-Provider-CLI (inkl. Ollama).",
            installCmd: "sudo pacman -S --needed aichat",
            runCmd: "aichat"
        }
    ]

    readonly property var desktopCatalog: [
        {
            id: "chatgpt",
            name: "ChatGPT",
            provider: "OpenAI",
            source: "AUR",
            kind: "cmd",
            installCmd: "if command -v paru >/dev/null 2>&1; then paru -S openai-codex-desktop || paru -S chatgpt-desktop; else echo 'Hinweis: Paru/AUR ist optional (nicht installiert).'; fi",
            runCmd: "chatgpt",
            desc: "Offizielle ChatGPT Desktop-App (optional via AUR / Paru)."
        },
        {
            id: "claude-desktop",
            name: "Claude Desktop",
            provider: "Anthropic",
            source: "AUR",
            kind: "cmd",
            installCmd: "if command -v paru >/dev/null 2>&1; then paru -S claude-desktop; else echo 'Hinweis: Paru/AUR ist optional (nicht installiert).'; fi",
            runCmd: "claude-desktop",
            desc: "Claude Desktop-App (optional via AUR / Paru)."
        },
        {
            id: "antigravity",
            name: "Antigravity",
            provider: "Google",
            source: "AUR",
            kind: "cmd",
            installCmd: "if command -v paru >/dev/null 2>&1; then paru -S antigravity; else echo 'Hinweis: Paru/AUR ist optional (nicht installiert).'; fi",
            runCmd: "antigravity",
            desc: "Google Antigravity Desktop-App (optional via AUR / Paru)."
        },
        {
            id: "antigravity-ide",
            name: "Antigravity IDE",
            provider: "Google",
            source: "AUR",
            kind: "cmd",
            installCmd: "if command -v paru >/dev/null 2>&1; then paru -S antigravity-ide; else echo 'Hinweis: Paru/AUR ist optional (nicht installiert).'; fi",
            runCmd: "antigravity-ide",
            desc: "Google Antigravity KI-IDE (optional via AUR / Paru)."
        },
        {
            id: "hermes-desktop",
            name: "Hermes Desktop",
            provider: "Nous Research",
            source: "AUR",
            kind: "cmd",
            installCmd: "if command -v paru >/dev/null 2>&1; then paru -S hermes-agent-desktop-bin || paru -S hermes-agent-desktop; else echo 'Hinweis: Paru/AUR ist optional (nicht installiert).'; fi",
            runCmd: "hermes-desktop",
            desc: "Hermes Desktop-App (optional via AUR / Paru)."
        },
        {
            id: "cursor",
            name: "Cursor",
            provider: "Cursor",
            source: "AUR",
            kind: "cmd",
            installCmd: "if command -v paru >/dev/null 2>&1; then paru -S cursor-bin; else echo 'Hinweis: Paru/AUR ist optional (nicht installiert).'; fi",
            runCmd: "cursor",
            desc: "KI-Code-Editor (optional via AUR / Paru)."
        },
        {
            id: "lmstudio",
            name: "LM Studio",
            provider: "Lokal",
            source: "AUR",
            kind: "cmd",
            installCmd: "if command -v paru >/dev/null 2>&1; then paru -S lmstudio; else echo 'Hinweis: Paru/AUR ist optional (nicht installiert).'; fi",
            runCmd: "lmstudio",
            desc: "Grafische App für lokale Modelle (auf 8 GB RAM eingeschränkt)."
        },
        {
            id: "gemini-web",
            name: "Gemini",
            provider: "Google",
            source: "Web-App",
            kind: "webapp",
            url: "https://gemini.google.com",
            desc: "Eigener App-Starter für Google Gemini im Browser."
        },
        {
            id: "perplexity-web",
            name: "Perplexity",
            provider: "Perplexity",
            source: "Web-App",
            kind: "webapp",
            url: "https://www.perplexity.ai",
            desc: "KI-Suche als eigener Desktop-Starter."
        },
        {
            id: "grok-web",
            name: "Grok",
            provider: "xAI",
            source: "Web-App",
            kind: "webapp",
            url: "https://grok.com",
            desc: "Eigener App-Starter für Grok im Browser."
        }
    ]

    function pageTitle(id) {
        if (id === "cli") return "CLI-Agenten";
        if (id === "desktop") return "Desktop- & Web-Apps";
        if (id === "local") return "Lokale Modelle";
        return "Übersicht";
    }

    function pageSub(id) {
        if (id === "cli") return "Sichtbare Installation im Terminal · keine Hintergrund-Aktionen";
        if (id === "desktop") return "Eigene Web-App-Starter & optionale Desktop-Clients";
        if (id === "local") return "Ollama · lokal & offline";
        return "Erkannte KI-CLIs, Desktop-Apps & aktive Sessions";
    }

    function installedCount() {
        var n = 0;
        for (var i = 0; i < win.cliCatalog.length; i++) {
            if (win.detectedMap[win.cliCatalog[i].id]) n++;
        }
        if (win.detectedMap["ollama"]) n++;
        for (var j = 0; j < win.desktopCatalog.length; j++) {
            var d = win.desktopCatalog[j];
            if (d.kind === "webapp" && win.webAppMap[d.id]) n++;
            else if (d.kind === "cmd" && win.detectedMap[d.id]) n++;
        }
        return n;
    }

    function runningCount() {
        var n = 0;
        for (var k in win.detectedMap) {
            if (win.detectedMap[k] && win.detectedMap[k].running) n++;
        }
        return n;
    }

    function refresh() {
        if (!probeProc.running) {
            win.loading = true;
            probeProc.running = true;
        }
    }

    function runInTerminal(cmd, title) {
        win.shellRoot.activePopup = "";
        Quickshell.execDetached([
            "kitty", "-T", title || "UrsaOS Agenten", "-e", "sh", "-c",
            "export PATH=\"$HOME/.local/bin:$PATH\"; " + cmd + "; echo; printf 'Fertig. Enter zum Schliessen... '; read _"
        ]);
    }

    function installWebApp(item) {
        var desktopContent =
            "[Desktop Entry]\n" +
            "Name=" + item.name + "\n" +
            "Comment=" + item.name + " KI-Web-App\n" +
            "Exec=sh -c 'if command -v chromium >/dev/null 2>&1; then exec chromium --app=" + item.url + "; else exec xdg-open " + item.url + "; fi'\n" +
            "Icon=applications-internet\n" +
            "Terminal=false\n" +
            "Type=Application\n" +
            "Categories=Network;Utility;Development;\n";
        var py =
            "import os, sys\n" +
            "p = os.path.expanduser('~/.local/share/applications/ursaos-ai-" + item.id + ".desktop')\n" +
            "os.makedirs(os.path.dirname(p), exist_ok=True)\n" +
            "open(p, 'w', encoding='utf-8').write(sys.argv[1])\n";
        Quickshell.execDetached(["python3", "-c", py, desktopContent]);
        refreshTimer.restart();
    }

    function launchWebApp(item) {
        win.shellRoot.activePopup = "";
        Quickshell.execDetached([
            "sh", "-c",
            "if command -v chromium >/dev/null 2>&1; then exec chromium --app=" + item.url + "; else exec xdg-open " + item.url + "; fi"
        ]);
    }

    Timer {
        id: refreshTimer
        interval: 450
        repeat: false
        onTriggered: win.refresh()
    }

    onVisibleChanged: {
        if (visible) {
            reveal = 0;
            var pg = win.shellRoot.agentsPage || "overview";
            activePage = (pg === "install") ? "cli" : pg;
            openAnim.restart();
            refresh();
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
        id: probeProc
        command: [
            "python3", "-c",
            "import json, os, shutil, subprocess\n" +
            "ids = ['agy','gemini','claude','codex','opencode','copilot','freebuff','hermes','aichat','ollama','chatgpt','claude-desktop','antigravity','antigravity-ide','hermes-desktop','cursor','lmstudio']\n" +
            "search_path = os.path.expanduser('~/.local/bin') + ':' + os.environ.get('PATH', '')\n" +
            "res = {}\n" +
            "for bid in ids:\n" +
            "    if shutil.which(bid, path=search_path):\n" +
            "        p = subprocess.run(['pgrep','-x',bid], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)\n" +
            "        res[bid] = {'installed': True, 'running': p.returncode == 0}\n" +
            "webapps = {}\n" +
            "apps_dir = os.path.expanduser('~/.local/share/applications')\n" +
            "for wid in ['gemini-web','perplexity-web','grok-web']:\n" +
            "    if os.path.isfile(os.path.join(apps_dir, f'ursaos-ai-{wid}.desktop')):\n" +
            "        webapps[wid] = True\n" +
            "models = []\n" +
            "if shutil.which('ollama'):\n" +
            "    try:\n" +
            "        r = subprocess.run(['ollama','list'], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, timeout=3)\n" +
            "        for ln in (r.stdout or '').splitlines()[1:]:\n" +
            "            parts = ln.split()\n" +
            "            if parts: models.append({'name': parts[0], 'size': parts[2] + ' ' + parts[3] if len(parts) >= 4 else ''})\n" +
            "    except Exception: pass\n" +
            "print(json.dumps({'map': res, 'webapps': webapps, 'models': models}))\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    win.detectedMap = d.map || {};
                    win.webAppMap = d.webapps || {};
                    win.ollamaModels = d.models || [];
                } catch (e) {}
            }
        }
        onExited: win.loading = false
    }

    // Subtle dim backdrop
    Rectangle {
        anchors.fill: parent
        color: "#48000000"
        opacity: win.reveal
        MouseArea { anchors.fill: parent; onClicked: win.shellRoot.activePopup = "" }
    }

    // Outer §3.14 rounded 2-column window
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(880, parent.width - 48)
        height: Math.min(570, parent.height - 64)
        radius: Theme.radiusLg
        color: Theme.bgGlass
        border.color: Theme.border
        border.width: 1
        clip: true
        opacity: win.reveal
        scale: 0.97 + 0.03 * win.reveal
        transformOrigin: Item.Center

        MouseArea { anchors.fill: parent }
        Keys.onEscapePressed: win.shellRoot.activePopup = ""

        RowLayout {
            anchors.fill: parent
            anchors.margins: 1
            spacing: 0

            // Left Sidebar (§3.14)
            Rectangle {
                Layout.preferredWidth: 214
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

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.bottomMargin: 8
                        spacing: 8
                        Icon { name: "bot"; size: 16; color: Theme.accent }
                        Text { text: "Agenten"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 14 + Theme.fontOffset); font.weight: Font.DemiBold }
                    }

                    Text {
                        text: "BEREICHE"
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
                                { id: "overview", label: "Übersicht", icon: "grid" },
                                { id: "cli", label: "CLI-Agenten", icon: "terminal" },
                                { id: "desktop", label: "Desktop-Apps", icon: "monitor" },
                                { id: "local", label: "Lokale Modelle", icon: "shield" }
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
                                    Icon { name: navItem.modelData.icon; size: 13; color: navItem.selected ? Theme.accent : Theme.textMuted }
                                    Text { text: navItem.modelData.label; color: navItem.selected ? Theme.text : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: navItem.selected ? Font.DemiBold : Font.Medium; Layout.fillWidth: true }
                                }

                                MouseArea {
                                    id: navMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: win.activePage = navItem.modelData.id
                                }
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: stCol.implicitHeight + 18
                        radius: Theme.radiusMd
                        color: Theme.surface
                        border.color: Theme.borderSubtle
                        border.width: 1

                        ColumnLayout {
                            id: stCol
                            anchors.fill: parent
                            anchors.margins: 9
                            spacing: 5
                            RowLayout { Layout.fillWidth: true; Text { text: "Installiert"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); Layout.fillWidth: true } Text { text: String(win.installedCount()); color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.DemiBold } }
                            RowLayout { Layout.fillWidth: true; Text { text: "Aktiv"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); Layout.fillWidth: true } Text { text: String(win.runningCount()); color: win.runningCount() > 0 ? Theme.accent : Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.DemiBold } }
                        }
                    }
                }
            }

            // 1px vertical divider (§3.14)
            Rectangle { Layout.preferredWidth: 1; Layout.fillHeight: true; color: Theme.borderSubtle }

            // Right Content Panel (§3.14)
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // Top Header Bar (54px, strictly flush right ×)
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 54

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 20
                        anchors.rightMargin: 14
                        spacing: 10

                        ColumnLayout {
                            Layout.fillWidth: false
                            spacing: 1
                            Text { text: win.pageTitle(win.activePage); color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 15 + Theme.fontOffset); font.weight: Font.DemiBold }
                            Text { text: win.pageSub(win.activePage); color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                        }

                        Item { Layout.fillWidth: true }

                        Rectangle {
                            Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: Theme.radiusSm
                            color: refMa.containsMouse ? Theme.surfaceHover : Theme.surface
                            border.color: Theme.border; border.width: 1
                            Icon { anchors.centerIn: parent; name: "refresh"; size: 12; color: Theme.textMuted }
                            MouseArea { id: refMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.refresh() }
                        }

                        Rectangle {
                            Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 14
                            color: closeMa.containsMouse ? Theme.surfaceHover : "transparent"
                            Icon { anchors.centerIn: parent; name: "close"; size: 14; color: Theme.textMuted }
                            MouseArea { id: closeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.shellRoot.activePopup = "" }
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                Flickable {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentWidth: width
                    contentHeight: pageStack.implicitHeight + 32

                    ColumnLayout {
                        id: pageStack
                        x: 18
                        y: 16
                        width: parent.width - 36
                        spacing: 10

                        // PAGE: OVERVIEW
                        ColumnLayout {
                            visible: win.activePage === "overview"
                            Layout.fillWidth: true
                            spacing: 8

                            Rectangle {
                                visible: win.installedCount() === 0
                                Layout.fillWidth: true
                                implicitHeight: 104
                                radius: Theme.radiusMd
                                color: Theme.surface
                                border.color: Theme.borderSubtle
                                border.width: 1
                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 10
                                    Text { Layout.alignment: Qt.AlignHCenter; text: "Noch keine KI-Tools oder Desktop-Apps eingerichtet."; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.DemiBold }
                                    RowLayout {
                                        Layout.alignment: Qt.AlignHCenter
                                        spacing: 8
                                        Rectangle {
                                            Layout.preferredHeight: 30; Layout.preferredWidth: 124; radius: Theme.radiusSm; color: Theme.accent
                                            Text { anchors.centerIn: parent; text: "CLI-Agenten"; color: Theme.accentText; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.activePage = "cli" }
                                        }
                                        Rectangle {
                                            Layout.preferredHeight: 30; Layout.preferredWidth: 124; radius: Theme.radiusSm; color: Theme.bg; border.color: Theme.border; border.width: 1
                                            Text { anchors.centerIn: parent; text: "Desktop-Apps"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.Medium }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.activePage = "desktop" }
                                        }
                                    }
                                }
                            }

                            Repeater {
                                model: win.cliCatalog
                                Rectangle {
                                    id: ovCli
                                    required property var modelData
                                    readonly property var info: win.detectedMap[modelData.id] || null
                                    visible: info !== null
                                    Layout.fillWidth: true; implicitHeight: 56; radius: Theme.radiusMd
                                    color: Theme.surface; border.color: (ovCli.info && ovCli.info.running) ? Theme.accent : Theme.borderSubtle; border.width: 1
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 12; spacing: 10
                                        Icon { name: "terminal"; size: 15; color: (ovCli.info && ovCli.info.running) ? Theme.accent : Theme.textMuted }
                                        ColumnLayout {
                                            Layout.fillWidth: true; spacing: 1
                                            Text { text: ovCli.modelData.name; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.DemiBold }
                                            Text { text: "CLI  ·  " + ovCli.modelData.provider + "  ·  " + ((ovCli.info && ovCli.info.running) ? "Aktiv" : "Bereit"); color: (ovCli.info && ovCli.info.running) ? Theme.accent : Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                        }
                                        Rectangle {
                                            Layout.preferredHeight: 28; Layout.preferredWidth: 78; radius: Theme.radiusSm; color: Theme.accent
                                            Text { anchors.centerIn: parent; text: "Starten"; color: Theme.accentText; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.runInTerminal(ovCli.modelData.runCmd, ovCli.modelData.name) }
                                        }
                                    }
                                }
                            }

                            Repeater {
                                model: win.desktopCatalog
                                Rectangle {
                                    id: ovDesk
                                    required property var modelData
                                    readonly property bool isAdded: modelData.kind === "webapp" ? !!win.webAppMap[modelData.id] : !!win.detectedMap[modelData.id]
                                    visible: isAdded
                                    Layout.fillWidth: true; implicitHeight: 56; radius: Theme.radiusMd
                                    color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 12; spacing: 10
                                        Icon { name: ovDesk.modelData.kind === "webapp" ? "globe" : "monitor"; size: 15; color: Theme.accent }
                                        ColumnLayout {
                                            Layout.fillWidth: true; spacing: 1
                                            Text { text: ovDesk.modelData.name; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.DemiBold }
                                            Text { text: ovDesk.modelData.source + "  ·  " + ovDesk.modelData.provider; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                        }
                                        Rectangle {
                                            Layout.preferredHeight: 28; Layout.preferredWidth: 78; radius: Theme.radiusSm; color: Theme.bg; border.color: Theme.border; border.width: 1
                                            Text { anchors.centerIn: parent; text: "Öffnen"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.Medium }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (ovDesk.modelData.kind === "webapp") win.launchWebApp(ovDesk.modelData);
                                                    else { win.shellRoot.activePopup = ""; Quickshell.execDetached([ovDesk.modelData.runCmd]); }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // PAGE: CLI AGENTS
                        ColumnLayout {
                            visible: win.activePage === "cli"
                            Layout.fillWidth: true
                            spacing: 8

                            Repeater {
                                model: win.cliCatalog
                                Rectangle {
                                    id: cliRow
                                    required property var modelData
                                    readonly property bool isInstalled: !!win.detectedMap[modelData.id]
                                    Layout.fillWidth: true; implicitHeight: 66; radius: Theme.radiusMd
                                    color: Theme.surface; border.color: isInstalled ? Theme.accent : Theme.borderSubtle; border.width: 1
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 12; spacing: 12
                                        Icon { name: "terminal"; size: 16; color: cliRow.isInstalled ? Theme.accent : Theme.textMuted }
                                        ColumnLayout {
                                            Layout.fillWidth: true; spacing: 2
                                            RowLayout {
                                                spacing: 8
                                                Text { text: cliRow.modelData.name; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.DemiBold }
                                                Rectangle {
                                                    Layout.preferredHeight: 18; Layout.preferredWidth: cSrc.implicitWidth + 10; radius: 9
                                                    color: cliRow.modelData.source === "Arch-Repo" ? Theme.accentSoft : Theme.bg
                                                    border.color: cliRow.modelData.source === "Arch-Repo" ? Theme.accent : Theme.borderSubtle; border.width: 1
                                                    Text { id: cSrc; anchors.centerIn: parent; text: cliRow.modelData.source; color: cliRow.modelData.source === "Arch-Repo" ? Theme.accent : Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 9 + Theme.fontOffset) }
                                                }
                                            }
                                            Text { Layout.fillWidth: true; text: cliRow.modelData.desc; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); elide: Text.ElideRight }
                                        }
                                        Rectangle {
                                            Layout.preferredHeight: 28; Layout.preferredWidth: 96; radius: Theme.radiusSm
                                            color: cliRow.isInstalled ? Theme.surfaceActive : Theme.accent
                                            border.color: cliRow.isInstalled ? Theme.border : "transparent"; border.width: 1
                                            Text { anchors.centerIn: parent; text: cliRow.isInstalled ? "Starten" : "Installieren"; color: cliRow.isInstalled ? Theme.text : Theme.accentText; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (cliRow.isInstalled) win.runInTerminal(cliRow.modelData.runCmd, cliRow.modelData.name);
                                                    else win.runInTerminal(cliRow.modelData.installCmd, cliRow.modelData.name + " installieren");
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // PAGE: DESKTOP & WEB APPS
                        ColumnLayout {
                            visible: win.activePage === "desktop"
                            Layout.fillWidth: true
                            spacing: 8

                            Repeater {
                                model: win.desktopCatalog
                                Rectangle {
                                    id: deskRow
                                    required property var modelData
                                    readonly property bool isAdded: modelData.kind === "webapp" ? !!win.webAppMap[modelData.id] : !!win.detectedMap[modelData.id]
                                    Layout.fillWidth: true; implicitHeight: 66; radius: Theme.radiusMd
                                    color: Theme.surface; border.color: isAdded ? Theme.accent : Theme.borderSubtle; border.width: 1
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 12; spacing: 12
                                        Icon { name: deskRow.modelData.kind === "webapp" ? "globe" : "monitor"; size: 16; color: deskRow.isAdded ? Theme.accent : Theme.textMuted }
                                        ColumnLayout {
                                            Layout.fillWidth: true; spacing: 2
                                            RowLayout {
                                                spacing: 8
                                                Text { text: deskRow.modelData.name; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.DemiBold }
                                                Rectangle {
                                                    Layout.preferredHeight: 18; Layout.preferredWidth: dSrc.implicitWidth + 10; radius: 9
                                                    color: deskRow.modelData.source === "Web-App" ? Theme.accentSoft : Theme.bg
                                                    border.color: deskRow.modelData.source === "Web-App" ? Theme.accent : Theme.borderSubtle; border.width: 1
                                                    Text { id: dSrc; anchors.centerIn: parent; text: deskRow.modelData.source; color: deskRow.modelData.source === "Web-App" ? Theme.accent : Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 9 + Theme.fontOffset) }
                                                }
                                            }
                                            Text { Layout.fillWidth: true; text: deskRow.modelData.desc; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); elide: Text.ElideRight }
                                        }
                                        Rectangle {
                                            Layout.preferredHeight: 28; Layout.preferredWidth: 102; radius: Theme.radiusSm
                                            color: deskRow.isAdded ? Theme.surfaceActive : Theme.accent
                                            border.color: deskRow.isAdded ? Theme.border : "transparent"; border.width: 1
                                            Text {
                                                anchors.centerIn: parent
                                                text: deskRow.isAdded ? "Öffnen" : (deskRow.modelData.kind === "webapp" ? "Hinzufügen" : "Installieren")
                                                color: deskRow.isAdded ? Theme.text : Theme.accentText
                                                font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold
                                            }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (deskRow.modelData.kind === "webapp") {
                                                        if (deskRow.isAdded) win.launchWebApp(deskRow.modelData);
                                                        else win.installWebApp(deskRow.modelData);
                                                    } else {
                                                        if (deskRow.isAdded) { win.shellRoot.activePopup = ""; Quickshell.execDetached([deskRow.modelData.runCmd]); }
                                                        else win.runInTerminal(deskRow.modelData.installCmd, deskRow.modelData.name + " installieren");
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // PAGE: LOCAL MODELS (OLLAMA)
                        ColumnLayout {
                            visible: win.activePage === "local"
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                Layout.fillWidth: true; implicitHeight: 62; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 12; spacing: 10
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 2
                                        Text { text: win.detectedMap["ollama"] ? "Ollama installiert" : "Ollama noch nicht installiert"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.DemiBold }
                                        Text { text: "Auf Geräten mit 8 GB RAM empfehlen sich kleine Modelle (1B–3B, z. B. llama3.2:1b oder qwen2.5:1.5b)."; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); elide: Text.ElideRight; Layout.fillWidth: true }
                                    }
                                    Rectangle {
                                        visible: !win.detectedMap["ollama"]
                                        Layout.preferredHeight: 28; Layout.preferredWidth: 96; radius: Theme.radiusSm; color: Theme.accent
                                        Text { anchors.centerIn: parent; text: "Installieren"; color: Theme.accentText; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.runInTerminal("sudo pacman -S --needed ollama && sudo systemctl enable --now ollama", "Ollama installieren") }
                                    }
                                }
                            }

                            Repeater {
                                model: win.ollamaModels
                                Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true; implicitHeight: 46; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 12; spacing: 10
                                        Text { text: modelData.name; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); Layout.fillWidth: true }
                                        Text { text: modelData.size; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                        Rectangle {
                                            Layout.preferredHeight: 26; Layout.preferredWidth: 72; radius: Theme.radiusSm; color: Theme.bg; border.color: Theme.border; border.width: 1
                                            Text { anchors.centerIn: parent; text: "Starten"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.runInTerminal("ollama run " + modelData.name, modelData.name) }
                                        }
                                    }
                                }
                            }

                            Text {
                                visible: !!win.detectedMap["ollama"] && win.ollamaModels.length === 0
                                text: "Noch keine lokalen Modelle geladen."
                                color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                            }
                        }
                    }
                }
            }
        }
    }
}

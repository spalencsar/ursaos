// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Dateien — native Taiga / Bear 2-column file manager (strict §3.14 UX/UI)
// with dual-pane split tiling and Netzwerk (SMB/SFTP/NFS/GVfs) support.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "."

ShellRoot {
    id: app

    FloatingWindow {
        id: win
        title: "Dateien"
        implicitWidth: 1040
        implicitHeight: 620
        minimumSize: Qt.size(520, 400)
        readonly property bool isNarrow: width < 820
        readonly property bool isVeryNarrow: width < 660
        color: Theme.bgGlass
        visible: true

        readonly property string homeDir: Quickshell.env("HOME") || "/home"
        readonly property string trashDir: homeDir + "/.local/share/Trash/files"
        readonly property string initialDir: (Quickshell.env("URSAOS_FILES_DIR") || "").length > 0
                                             ? Quickshell.env("URSAOS_FILES_DIR")
                                             : homeDir

        property bool splitView: false
        property int activePane: 0 // 0 = left, 1 = right
        property bool showHidden: false
        property string viewMode: "list" // "list" | "grid"
        property string searchQuery: ""
        property string diskUsage: "—"
        property string statusMsg: ""
        property bool statusIsError: false

        // Pane 0 state
        property string p0Path: win.initialDir
        property var p0Back: []
        property var p0Fwd: []
        property var p0Entries: []
        property var p0Selected: null
        property var p0Selection: []
        property string p0Anchor: ""
        property bool p0Loading: false

        // Pane 1 state
        property string p1Path: win.homeDir
        property var p1Back: []
        property var p1Fwd: []
        property var p1Entries: []
        property var p1Selected: null
        property var p1Selection: []
        property string p1Anchor: ""
        property bool p1Loading: false

        // Network state
        property var netMounts: []
        property bool netLoading: false
        property bool netConnecting: false
        property string pendingNetUri: ""

        property bool showMkdir: false
        property bool showRename: false
        property bool showNewFile: false
        property bool showTrashConfirm: false
        property var trashTargets: []
        property string trashAction: "trash" // "trash" | "delete" | "empty"
        property string trashHint: ""
        property bool showConflictModal: false
        property var conflictList: []
        property bool conflictHasDirs: false
        property string conflictKind: ""
        property var conflictReq: null
        property string pendingOp: ""
        property string pendingArg1: ""
        property string pendingArg2: ""
        property string pendingArg3: ""
        property string pendingBatchKind: ""
        property string pendingBatchMode: ""
        property string pendingBatchReqJson: ""
        property string opResult: ""
        property bool opProgressActive: false
        property string opProgressLabel: ""
        property string opProgressItem: ""
        property string opProgressDetail: ""
        property int opProgressPct: 0

        // Internal clipboard for copy/cut/paste (multi-select)
        property string clipMode: "" // "" | "copy" | "cut"
        property var clipPaths: []

        // Drag & drop
        property var dragPaths: []
        property string dropHoverPath: ""
        property bool dragWasActive: false
        property bool dragActiveUi: false
        property string dragLabel: ""
        property real dragGhostX: 0
        property real dragGhostY: 0
        property int pendingCollapseIdx: -1
        property var pendingCollapseItem: null

        // Context menu
        property bool ctxOpen: false
        property real ctxX: 0
        property real ctxY: 0
        property int ctxW: 236
        property var ctxItem: null
        property var ctxItems: []
        property var ctxEntries: []

        // Properties dialog
        property bool showProps: false
        property bool propsLoading: false
        property string pendingPropsPath: ""
        property var propsRows: []

        // Open with dialog
        property bool showOpenWith: false
        property bool openWithLoading: false
        property string openWithPath: ""
        property string openWithName: ""
        property string openWithMime: ""
        property var openWithApps: []
        property string pendingAppsPath: ""

        readonly property string currentPath: activePane === 0 ? p0Path : p1Path
        readonly property string otherPath: activePane === 0 ? p1Path : p0Path
        readonly property var selectedItem: activePane === 0 ? p0Selected : p1Selected
        readonly property var activeSelection: activePane === 0 ? p0Selection : p1Selection
        readonly property int selectionCount: activeSelection ? activeSelection.length : 0
        readonly property bool canGoBack: (activePane === 0 ? p0Back : p1Back).length > 0
        readonly property bool canGoFwd: (activePane === 0 ? p0Fwd : p1Fwd).length > 0
        readonly property bool isNetworkActive: currentPath === "network://"
        readonly property bool isTrashView: currentPath === trashDir

        readonly property var places: [
            { id: "home", label: "Home", icon: "home", path: win.homeDir },
            { id: "desktop", label: "Schreibtisch", icon: "monitor", path: win.homeDir + "/Desktop" },
            { id: "docs", label: "Dokumente", icon: "file-text", path: win.homeDir + "/Dokumente" },
            { id: "downloads", label: "Downloads", icon: "download", path: win.homeDir + "/Downloads" },
            { id: "music", label: "Musik", icon: "music", path: win.homeDir + "/Musik" },
            { id: "pics", label: "Bilder", icon: "image", path: win.homeDir + "/Bilder" },
            { id: "videos", label: "Videos", icon: "video", path: win.homeDir + "/Videos" }
        ]

        readonly property var systemPlaces: [
            { id: "network", label: "Netzwerk", icon: "globe", path: "network://" },
            { id: "trash", label: "Papierkorb", icon: "trash", path: win.trashDir },
            { id: "root", label: "System (/)", icon: "drive", path: "/" }
        ]

        function setFeedback(msg, isErr) {
            win.statusMsg = msg;
            win.statusIsError = !!isErr;
            feedbackTimer.restart();
        }

        function setPanePath(idx, path) {
            if (idx === 0) win.p0Path = path;
            else win.p1Path = path;
        }

        function setPaneSelected(idx, item) {
            win.setPaneSelection(idx, item ? [item] : [], item, item ? item.path : "");
        }

        function setPaneSelection(idx, items, primary, anchorPath) {
            var list = items ? items.slice() : [];
            if (idx === 0) {
                win.p0Selection = list;
                win.p0Selected = primary || null;
                if (anchorPath !== undefined) win.p0Anchor = anchorPath || "";
            } else {
                win.p1Selection = list;
                win.p1Selected = primary || null;
                if (anchorPath !== undefined) win.p1Anchor = anchorPath || "";
            }
            if (list.length <= 1) win.showRename = false;
        }

        function selectionForPane(idx) {
            return (idx === 0 ? win.p0Selection : win.p1Selection) || [];
        }

        function paneAnchorPath(idx) {
            return idx === 0 ? win.p0Anchor : win.p1Anchor;
        }

        function paneItemList(idx) {
            return win.filteredFor(idx === 0 ? win.p0Entries : win.p1Entries);
        }

        function isSelected(idx, path) {
            var s = win.selectionForPane(idx);
            for (var i = 0; i < s.length; i++) {
                if (s[i].path === path) return true;
            }
            return false;
        }

        function selectedItems() {
            var s = win.selectionForPane(win.activePane);
            if (s && s.length > 0) return s.slice();
            return win.selectedItem ? [win.selectedItem] : [];
        }

        function handleItemClick(idx, item, modifiers) {
            if (!item) return;
            var ctrl = (modifiers & Qt.ControlModifier) !== 0;
            var shift = (modifiers & Qt.ShiftModifier) !== 0;
            var sel = win.selectionForPane(idx).slice();
            if (shift) {
                var list = win.paneItemList(idx);
                var anchor = win.paneAnchorPath(idx);
                var a = -1, b = -1;
                for (var i = 0; i < list.length; i++) {
                    if (list[i].path === anchor) a = i;
                    if (list[i].path === item.path) b = i;
                }
                if (b < 0) return;
                if (a < 0) a = b;
                var lo = Math.min(a, b), hi = Math.max(a, b);
                var out = ctrl ? sel : [];
                for (var j = lo; j <= hi; j++) {
                    var pp = list[j].path;
                    var has = false;
                    for (var k = 0; k < out.length; k++) if (out[k].path === pp) has = true;
                    if (!has) out.push(list[j]);
                }
                win.setPaneSelection(idx, out, item, anchor || list[a].path);
            } else if (ctrl) {
                var exists = false;
                var out2 = [];
                for (var m = 0; m < sel.length; m++) {
                    if (sel[m].path === item.path) exists = true;
                    else out2.push(sel[m]);
                }
                if (exists) {
                    win.setPaneSelection(idx, out2, out2.length > 0 ? out2[out2.length - 1] : null, item.path);
                } else {
                    out2.push(item);
                    win.setPaneSelection(idx, out2, item, item.path);
                }
            } else {
                win.setPaneSelection(idx, [item], item, item.path);
            }
        }

        function rightClickItem(idx, item) {
            if (!item) return;
            if (!win.isSelected(idx, item.path)) {
                win.setPaneSelection(idx, [item], item, item.path);
            } else {
                var sel = win.selectionForPane(idx).slice();
                win.setPaneSelection(idx, sel, item, win.paneAnchorPath(idx) || item.path);
            }
        }

        function selectAll() {
            if (win.isNetworkActive) return;
            var list = win.paneItemList(win.activePane);
            if (list.length === 0) return;
            win.setPaneSelection(win.activePane, list, list[list.length - 1], list[0].path);
        }

        function reconcileSelection(idx, entries) {
            var sel = win.selectionForPane(idx).slice();
            if (sel.length === 0) return;
            var out = [];
            for (var i = 0; i < sel.length; i++) {
                for (var j = 0; j < entries.length; j++) {
                    if (entries[j].path === sel[i].path) { out.push(entries[j]); break; }
                }
            }
            var prim = idx === 0 ? win.p0Selected : win.p1Selected;
            var newPrim = null;
            if (prim) {
                for (var k = 0; k < out.length; k++) if (out[k].path === prim.path) { newPrim = out[k]; break; }
            }
            if (idx === 0) {
                win.p0Selection = out;
                win.p0Selected = newPrim;
                if (!newPrim) win.p0Anchor = "";
            } else {
                win.p1Selection = out;
                win.p1Selected = newPrim;
                if (!newPrim) win.p1Anchor = "";
            }
        }

        function navigatePane(idx, targetPath, recordHistory) {
            var p = String(targetPath || "").trim();
            if (!p) return;
            if (p !== "network://" && p.length > 1 && p.endsWith("/")) p = p.slice(0, -1);
            var cur = idx === 0 ? win.p0Path : win.p1Path;
            if (recordHistory !== false && p !== cur) {
                var bs = (idx === 0 ? win.p0Back : win.p1Back).slice();
                bs.push(cur);
                if (bs.length > 40) bs.shift();
                if (idx === 0) { win.p0Back = bs; win.p0Fwd = []; }
                else { win.p1Back = bs; win.p1Fwd = []; }
            }
            win.setPanePath(idx, p);
            win.setPaneSelected(idx, null);
            win.refreshPane(idx);
        }

        function goBack() {
            var idx = win.activePane;
            var bs = (idx === 0 ? win.p0Back : win.p1Back).slice();
            if (bs.length === 0) return;
            var prev = bs.pop();
            var fs = (idx === 0 ? win.p0Fwd : win.p1Fwd).slice();
            fs.push(idx === 0 ? win.p0Path : win.p1Path);
            if (idx === 0) { win.p0Back = bs; win.p0Fwd = fs; }
            else { win.p1Back = bs; win.p1Fwd = fs; }
            win.navigatePane(idx, prev, false);
        }

        function goForward() {
            var idx = win.activePane;
            var fs = (idx === 0 ? win.p0Fwd : win.p1Fwd).slice();
            if (fs.length === 0) return;
            var next = fs.pop();
            var bs = (idx === 0 ? win.p0Back : win.p1Back).slice();
            bs.push(idx === 0 ? win.p0Path : win.p1Path);
            if (idx === 0) { win.p0Back = bs; win.p0Fwd = fs; }
            else { win.p1Back = bs; win.p1Fwd = fs; }
            win.navigatePane(idx, next, false);
        }

        function breadcrumbsFor(p) {
            if (p === "network://") return [{ label: "Netzwerk", path: "network://" }];
            var out = [];
            var path = p || "/";
            if (path.indexOf(win.homeDir) === 0) {
                out.push({ label: "Home", path: win.homeDir });
                var rest = path.slice(win.homeDir.length).split("/").filter(function(s) { return s.length > 0; });
                var acc = win.homeDir;
                for (var i = 0; i < rest.length; i++) {
                    acc += "/" + rest[i];
                    out.push({ label: rest[i], path: acc });
                }
            } else {
                out.push({ label: "/", path: "/" });
                var parts = path.split("/").filter(function(s) { return s.length > 0; });
                var acc2 = "";
                for (var j = 0; j < parts.length; j++) {
                    acc2 += "/" + parts[j];
                    out.push({ label: parts[j], path: acc2 });
                }
            }
            return out.slice(-4);
        }

        function filteredFor(list) {
            var q = win.searchQuery.trim().toLowerCase();
            if (!q) return list;
            var out = [];
            for (var i = 0; i < list.length; i++) {
                if (list[i].name.toLowerCase().indexOf(q) !== -1) out.push(list[i]);
            }
            return out;
        }

        function iconFor(item) {
            if (item.isDir) return "folder";
            var ext = (item.ext || "").toLowerCase();
            if (["png", "jpg", "jpeg", "webp", "svg", "gif", "bmp"].indexOf(ext) !== -1) return "image";
            if (["mp4", "mkv", "webm", "mov", "avi"].indexOf(ext) !== -1) return "video";
            if (["mp3", "flac", "wav", "ogg", "m4a"].indexOf(ext) !== -1) return "music";
            if (["zip", "tar", "gz", "xz", "zst", "7z", "rar"].indexOf(ext) !== -1) return "archive";
            if (["qml", "py", "js", "ts", "sh", "lua", "go", "rs", "c", "cpp", "h", "json", "toml", "yaml", "yml"].indexOf(ext) !== -1) return "code";
            if (["txt", "md", "pdf", "doc", "docx", "odt", "log", "conf", "ini"].indexOf(ext) !== -1) return "file-text";
            return "file";
        }

        function themeIconFor(item) {
            if (item.isDir) {
                var n = (item.name || "").toLowerCase();
                if (n === "downloads" || n === "download") return "folder-teal-download";
                if (n === "documents" || n === "dokumente") return "folder-teal-documents";
                if (n === "pictures" || n === "bilder") return "folder-teal-pictures";
                if (n === "music" || n === "musik") return "folder-teal-music";
                if (n === "videos" || n === "video") return "folder-teal-videos";
                if (n === "desktop" || n === "schreibtisch") return "folder-teal-desktop";
                if (n === "templates" || n === "vorlagen") return "folder-teal-templates";
                if (n === "public" || n === "öffentlich") return "folder-teal-publicshare";
                return "folder-teal";
            }
            var ext = (item.ext || "").toLowerCase();
            if (ext === "pdf") return "application-pdf";
            if (["png", "jpg", "jpeg", "webp", "svg", "gif", "bmp"].indexOf(ext) !== -1) return "image-x-generic";
            if (["mp4", "mkv", "webm", "mov", "avi"].indexOf(ext) !== -1) return "video-x-generic";
            if (["mp3", "flac", "wav", "ogg", "m4a"].indexOf(ext) !== -1) return "audio-x-generic";
            if (["zip", "tar", "gz", "xz", "zst", "7z", "rar"].indexOf(ext) !== -1) return "package-x-generic";
            if (["sh", "py", "js", "ts", "qml", "lua", "go", "rs", "c", "cpp", "h"].indexOf(ext) !== -1) return "text-x-script";
            if (["doc", "docx", "odt"].indexOf(ext) !== -1) return "x-office-document";
            if (["txt", "md", "log", "conf", "ini", "json", "toml", "yaml", "yml"].indexOf(ext) !== -1) return "text-x-generic";
            return "application-x-generic";
        }

        function formatSize(bytes, isDir) {
            if (isDir) return "—";
            if (bytes < 1024) return bytes + " B";
            if (bytes < 1048576) return (bytes / 1024).toFixed(1).replace(".", ",") + " KB";
            if (bytes < 1073741824) return (bytes / 1048576).toFixed(1).replace(".", ",") + " MB";
            return (bytes / 1073741824).toFixed(2).replace(".", ",") + " GB";
        }

        function openItem(idx, item) {
            if (!item) return;
            win.activePane = idx;
            if (item.isDir) win.navigatePane(idx, item.path, true);
            else Quickshell.execDetached(["xdg-open", item.path]);
        }

        function refreshPane(idx) {
            var p = idx === 0 ? win.p0Path : win.p1Path;
            if (p === "network://") {
                win.refreshNetwork();
                return;
            }
            if (idx === 0) {
                win.p0Loading = true;
                listProc0.running = false;
                listProc0.running = true;
            } else {
                win.p1Loading = true;
                listProc1.running = false;
                listProc1.running = true;
            }
        }

        function refreshAll() {
            win.refreshPane(0);
            if (win.splitView) win.refreshPane(1);
            if (!diskProc.running) diskProc.running = true;
        }

        function refreshNetwork() {
            if (!netListProc.running) {
                win.netLoading = true;
                netListProc.running = true;
            }
        }

        function connectServer(uri) {
            var u = String(uri || "").trim();
            if (!u || netMountProc.running) return;
            win.pendingNetUri = u;
            win.netConnecting = true;
            netMountProc.running = true;
        }

        function toggleSplit() {
            win.splitView = !win.splitView;
            if (win.splitView) {
                win.p1Path = win.p0Path;
                win.refreshPane(1);
            } else {
                win.activePane = 0;
            }
        }

        function shQuote(s) {
            return "'" + String(s || "").replace(/'/g, "'\\''") + "'";
        }

        function runOp(op, arg1, arg2, arg3) {
            if (opProc.running) return;
            win.opResult = "";
            win.pendingOp = op;
            win.pendingArg1 = String(arg1 || "");
            win.pendingArg2 = String(arg2 || "");
            win.pendingArg3 = String(arg3 || "");
            opProc.running = true;
        }

        function runBatch(kind, req) {
            if (opProc.running) return;
            win.opResult = "";
            win.pendingOp = "batch";
            win.pendingBatchKind = kind;
            win.pendingBatchMode = String(req.mode || "");
            win.pendingBatchReqJson = JSON.stringify(req);
            win.pendingArg1 = win.pendingBatchReqJson;
            win.pendingArg2 = "";
            win.pendingArg3 = "";
            opProc.running = true;
        }

        function resolveConflict(action) {
            var req = win.conflictReq;
            var kind = win.conflictKind;
            win.showConflictModal = false;
            win.conflictList = [];
            win.conflictHasDirs = false;
            win.conflictReq = null;
            win.conflictKind = "";
            if (!req || !action) return;
            var nextReq = {};
            for (var k in req) nextReq[k] = req[k];
            nextReq.conflict = action;
            win.runBatch(kind, nextReq);
        }

        function setClip(mode, items) {
            if (!items || items.length === 0 || win.isNetworkActive || win.isTrashView) return;
            win.clipMode = mode;
            win.clipPaths = items.slice();
            win.setFeedback((mode === "cut" ? "Ausgeschnitten: " : "Kopiert: ") + (items.length === 1 ? items[0].name : items.length + " Elemente"), false);
        }

        function pasteClipboard() {
            if (!win.clipMode || win.clipPaths.length === 0 || win.isNetworkActive) return;
            if (win.isTrashView) { win.setFeedback("Einfügen in den Papierkorb ist nicht erlaubt.", true); return; }
            win.runBatch("paste", {
                op: "paste",
                mode: win.clipMode,
                paths: win.clipPaths.map(function(it) { return it.path; }),
                dest: win.currentPath
            });
        }

        function duplicateItem(item) {
            if (!item || win.isNetworkActive || win.isTrashView) return;
            win.runBatch("duplicate", { op: "duplicate", paths: [item.path] });
        }

        function duplicateItems(items) {
            if (!items || items.length === 0 || win.isNetworkActive || win.isTrashView) return;
            if (items.length === 1) { win.duplicateItem(items[0]); return; }
            win.runBatch("duplicate", { op: "duplicate", paths: items.map(function(it) { return it.path; }) });
        }

        function beginRename(item) {
            if (!item || win.isNetworkActive || win.isTrashView) return;
            win.setPaneSelected(win.activePane, item);
            win.showRename = true;
            win.showMkdir = false;
            win.showNewFile = false;
            renameInput.text = item.name;
            renameInput.forceActiveFocus();
        }

        function askTrash(item) {
            if (!item || win.isNetworkActive) return;
            if (win.isTrashView) { win.askDeleteItems([item]); return; }
            var sel = win.selectionForPane(win.activePane);
            if (win.isSelected(win.activePane, item.path) && sel.length > 1) win.askTrashItems(sel);
            else win.askTrashItems([item]);
        }

        function askTrashSelection() {
            if (win.isNetworkActive) return;
            var items = win.selectedItems();
            if (items.length === 0) return;
            if (win.isTrashView) { win.askDeleteItems(items); return; }
            win.askTrashItems(items);
        }

        function askTrashItems(items) {
            if (!items || items.length === 0 || win.isNetworkActive || win.isTrashView) return;
            win.closeContext();
            win.trashTargets = items.slice();
            win.trashAction = "trash";
            win.trashHint = "";
            win.showTrashConfirm = true;
        }

        function askDeleteItems(items) {
            if (!items || items.length === 0 || win.isNetworkActive || opProc.running) return;
            win.closeContext();
            win.trashTargets = items.slice();
            win.trashAction = "delete";
            win.trashHint = "";
            win.showTrashConfirm = true;
        }

        function askEmptyTrash() {
            if (win.isNetworkActive || opProc.running) return;
            win.closeContext();
            win.trashTargets = [];
            win.trashAction = "empty";
            win.trashHint = "";
            win.showTrashConfirm = true;
        }

        function restoreItems(items) {
            if (!items || items.length === 0 || !win.isTrashView || opProc.running) return;
            win.closeContext();
            win.runBatch("trashRestore", { op: "restore", paths: items.map(function(it) { return it.path; }) });
        }

        function confirmTrashAction() {
            if (opProc.running) return;
            var action = win.trashAction;
            if (action !== "empty" && (!win.trashTargets || win.trashTargets.length === 0)) return;
            var paths = (win.trashTargets || []).map(function(it) { return it.path; });
            win.showTrashConfirm = false;
            win.trashTargets = [];
            win.trashAction = "trash";
            if (action === "delete") win.runBatch("trashDelete", { op: "delete", paths: paths });
            else if (action === "empty") win.runBatch("trashEmpty", { op: "empty" });
            else win.runBatch("trash", { op: "trash", paths: paths });
        }

        function copyPath(p) {
            Quickshell.execDetached(["sh", "-c", "printf '%s' " + win.shQuote(p) + " | wl-copy"]);
            win.setFeedback("Pfad kopiert.", false);
        }

        function moveSelection(delta, extend) {
            if (win.isNetworkActive) return;
            var entries = win.paneItemList(win.activePane);
            if (entries.length === 0) return;
            var cur = win.selectedItem;
            var idx = -1;
            for (var i = 0; i < entries.length; i++) {
                if (cur && entries[i].path === cur.path) { idx = i; break; }
            }
            var next = idx < 0 ? (delta > 0 ? 0 : entries.length - 1) : Math.max(0, Math.min(entries.length - 1, idx + delta));
            if (extend) {
                var anchor = win.paneAnchorPath(win.activePane);
                var a = -1;
                for (var j = 0; j < entries.length; j++) {
                    if (entries[j].path === anchor) { a = j; break; }
                }
                if (a < 0) a = idx < 0 ? next : idx;
                var lo = Math.min(a, next), hi = Math.max(a, next);
                var out = entries.slice(lo, hi + 1);
                win.setPaneSelection(win.activePane, out, entries[next], entries[a].path);
            } else {
                win.setPaneSelection(win.activePane, [entries[next]], entries[next], entries[next].path);
            }
        }

        function beginDrag(idx, item) {
            if (!item || win.isNetworkActive || win.isTrashView) return;
            if (!win.isSelected(idx, item.path)) win.setPaneSelection(idx, [item], item, item.path);
            var sel = win.selectionForPane(idx);
            win.dragPaths = sel.map(function(it) { return it.path; });
            win.dragLabel = sel.length > 1 ? (sel.length + " Elemente") : (item.name || "");
            win.dragActiveUi = win.dragPaths.length > 0;
        }

        function finishDrag(dragProxy) {
            var target = win.dropHoverPath;
            var paths = (win.dragPaths || []).slice();
            if (dragProxy) {
                try { dragProxy.Drag.drop(); } catch (e) {}
                dragProxy.x = 0;
                dragProxy.y = 0;
            }
            win.dragActiveUi = false;
            win.dragLabel = "";
            win.dropHoverPath = "";
            win.dragPaths = [];
            if (target && paths.length > 0) {
                win.dropPathsOnFolder(target, paths);
            }
        }

        function dropPathsOnFolder(destPath, rawPaths) {
            win.dropHoverPath = "";
            if (!destPath || destPath === win.trashDir || destPath === "network://") return;
            if (!rawPaths || rawPaths.length === 0 || win.isNetworkActive) return;
            var dest = String(destPath).replace(/\/+$/, "");
            if (dest === "") dest = "/";
            var paths = [];
            var seen = {};
            for (var i = 0; i < rawPaths.length; i++) {
                var p = String(rawPaths[i] || "").replace(/\/+$/, "");
                if (!p || seen[p] || p === dest) continue;
                var ix = p.lastIndexOf("/");
                var parent = ix <= 0 ? "/" : p.slice(0, ix);
                if (parent === dest) continue;
                seen[p] = true;
                paths.push(p);
            }
            if (paths.length === 0) return;
            win.runBatch("move", { op: "move", mode: "cut", paths: paths, dest: dest });
        }

        function fileUrl(p) {
            var parts = String(p || "").split("/");
            var out = [];
            for (var i = 0; i < parts.length; i++) out.push(encodeURIComponent(parts[i]));
            return "file://" + out.join("/");
        }

        function dragUrlsFor(idx, item) {
            var sel = win.selectionForPane(idx);
            var use = (item && win.isSelected(idx, item.path) && sel.length > 0) ? sel : (item ? [item] : []);
            var out = [];
            for (var i = 0; i < use.length; i++) out.push(win.fileUrl(use[i].path));
            return out;
        }

        function dragUriListFor(idx, item) {
            var urls = win.dragUrlsFor(idx, item);
            var out = "";
            for (var i = 0; i < urls.length; i++) out += urls[i] + "\r\n";
            return out;
        }

        function dropUrls(drop) {
            var out = [];
            try {
                if (drop.urls && drop.urls.length > 0) {
                    for (var i = 0; i < drop.urls.length; i++) out.push(String(drop.urls[i]));
                    return out;
                }
            } catch (e) {}
            try {
                var raw = drop.getDataAsString ? drop.getDataAsString("text/uri-list") : "";
                var lines = String(raw || "").split(/\r?\n/);
                for (var j = 0; j < lines.length; j++) {
                    var t = lines[j].trim();
                    if (t.length > 0) out.push(t);
                }
            } catch (e2) {}
            return out;
        }

        function pathFromFileUrl(u) {
            var s = String(u || "");
            if (s.indexOf("file://") === 0) s = s.slice(7);
            try { return decodeURIComponent(s); } catch (e) { return s; }
        }

        function dropOnFolder(destPath, urls) {
            win.dropHoverPath = "";
            if (!destPath || destPath === win.trashDir || destPath === "network://") return;
            if (!urls || urls.length === 0 || win.isNetworkActive) return;
            var mine = win.dragPaths || [];
            var paths = [];
            for (var i = 0; i < urls.length; i++) {
                var p = win.pathFromFileUrl(urls[i]).replace(/\/+$/, "");
                for (var j = 0; j < mine.length; j++) {
                    if (mine[j] === p) { paths.push(p); break; }
                }
            }
            if (paths.length === 0) return;
            var dest = String(destPath).replace(/\/+$/, "");
            if (dest === "") dest = "/";
            var allSame = true;
            for (var k = 0; k < paths.length; k++) {
                var ix = paths[k].lastIndexOf("/");
                var parent = ix <= 0 ? "/" : paths[k].slice(0, ix);
                if (parent !== dest) { allSame = false; break; }
            }
            if (allSame) return;
            win.runBatch("move", { op: "move", mode: "cut", paths: paths, dest: dest });
        }

        function showProperties(item) {
            if (!item) return;
            win.pendingPropsPath = item.path;
            win.propsRows = [];
            win.propsLoading = true;
            win.showProps = true;
            if (!propsProc.running) propsProc.running = true;
        }

        function showPropertiesMulti(items) {
            if (!items || items.length === 0) return;
            if (items.length === 1) { win.showProperties(items[0]); return; }
            var dirs = 0, files = 0, bytes = 0;
            for (var i = 0; i < items.length; i++) {
                if (items[i].isDir) dirs++;
                else { files++; bytes += items[i].size || 0; }
            }
            win.propsRows = [
                { label: "Auswahl", value: items.length + " Elemente" },
                { label: "Ordner", value: String(dirs) },
                { label: "Dateien", value: String(files) },
                { label: "Größe", value: win.formatSize(bytes, false) + " (Dateien)" }
            ];
            win.propsLoading = false;
            win.showProps = true;
        }

        function openWithPicker(item) {
            if (!item) return;
            if (item.isDir) { win.openItem(win.activePane, item); return; }
            win.pendingAppsPath = item.path;
            win.openWithPath = item.path;
            win.openWithName = item.name;
            win.openWithMime = "";
            win.openWithApps = [];
            win.openWithLoading = true;
            win.showOpenWith = true;
            if (!appListProc.running) appListProc.running = true;
        }

        function launchWithApp(a) {
            if (!a || !win.openWithPath) return;
            win.showOpenWith = false;
            Quickshell.execDetached(["python3", "-c", win.launchPy, a.cmd || "", win.openWithPath, a.terminal ? "1" : "0"]);
            win.setFeedback("Öffne mit " + a.name + " …", false);
        }

        function isArchiveName(name) {
            var n = String(name || "").toLowerCase();
            return n.endsWith(".zip") || n.endsWith(".tar") || n.endsWith(".tar.gz") || n.endsWith(".tgz")
                || n.endsWith(".tar.bz2") || n.endsWith(".tbz2") || n.endsWith(".tar.xz") || n.endsWith(".txz")
                || n.endsWith(".tar.zst") || n.endsWith(".tzst") || n.endsWith(".7z") || n.endsWith(".rar") || n.endsWith(".iso");
        }

        function formatBytes(b) {
            var n = Number(b) || 0;
            if (n < 1024) return n + " B";
            var units = ["KiB", "MiB", "GiB", "TiB"];
            var u = -1;
            do { n /= 1024; u++; } while (n >= 1024 && u < units.length - 1);
            return n.toFixed(1).replace(".", ",") + " " + units[u];
        }

        function openContext(x, y, item) {
            win.ctxItem = item || null;
            var items = [];
            if (item) {
                var sel = win.selectionForPane(win.activePane);
                if (win.isSelected(win.activePane, item.path) && sel.length > 1) items = sel.slice();
                else items = [item];
            }
            win.ctxItems = items;
            var multi = items.length > 1;
            var m = [];
            if (win.isTrashView) {
                if (item) {
                    m.push({ id: "restore", label: multi ? ("Wiederherstellen (" + items.length + ")") : "Wiederherstellen", icon: "restore", shortcut: "" });
                    m.push({ sep: true });
                    m.push({ id: "deleteForever", label: multi ? ("Endgültig löschen (" + items.length + ")") : "Endgültig löschen", icon: "trash", shortcut: "Entf", danger: true });
                    m.push({ sep: true });
                    m.push({ id: "copyPath", label: multi ? "Pfade kopieren" : "Pfad kopieren", icon: "copy", shortcut: "" });
                    m.push({ id: "props", label: "Eigenschaften", icon: "info", shortcut: "Strg+I" });
                } else {
                    var trashList = win.activePane === 0 ? win.p0Entries : win.p1Entries;
                    m.push({ id: "emptyTrash", label: "Papierkorb leeren", icon: "trash", shortcut: "", danger: true, disabled: trashList.length === 0 });
                    m.push({ sep: true });
                    m.push({ id: "refresh", label: "Aktualisieren", icon: "refresh", shortcut: "F5" });
                }
            } else if (item) {
                m.push({ id: "open", label: "Öffnen", icon: item.isDir ? "folder" : "file-text", shortcut: "Enter", disabled: multi });
                if (!item.isDir && !multi) m.push({ id: "openWith", label: "Öffnen mit …", icon: "grid", shortcut: "" });
                if (!win.isNetworkActive) {
                    if (!item.isDir && !multi && win.isArchiveName(item.name)) {
                        m.push({ sep: true });
                        m.push({ id: "extractHere", label: "Hier entpacken", icon: "archive", shortcut: "" });
                        m.push({ id: "openArchive", label: "Im Archivmanager öffnen", icon: "package", shortcut: "" });
                    }
                    m.push({ sep: true });
                    m.push({ id: "compressZip", label: "Als ZIP komprimieren", icon: "archive", shortcut: "" });
                    m.push({ id: "compressTarZst", label: "Als TAR.ZST komprimieren", icon: "archive", shortcut: "" });
                }
                m.push({ sep: true });
                m.push({ id: "cut", label: "Ausschneiden", icon: "scissors", shortcut: "Strg+X" });
                m.push({ id: "copy", label: "Kopieren", icon: "copy", shortcut: "Strg+C" });
                m.push({ id: "duplicate", label: "Duplizieren", icon: "copy-plus", shortcut: "Strg+D" });
                m.push({ id: "rename", label: "Umbenennen", icon: "edit", shortcut: "F2", disabled: multi });
                m.push({ id: "trash", label: "In den Papierkorb", icon: "trash", shortcut: "Entf", danger: true });
                m.push({ id: "deleteForever", label: multi ? ("Endgültig löschen (" + items.length + ")") : "Endgültig löschen", icon: "trash", shortcut: "Shift+Entf", danger: true });
                m.push({ sep: true });
                m.push({ id: "copyPath", label: multi ? "Pfade kopieren" : "Pfad kopieren", icon: "copy", shortcut: "" });
                m.push({ id: "props", label: "Eigenschaften", icon: "info", shortcut: "Strg+I" });
            } else {
                m.push({ id: "mkdir", label: "Neuer Ordner", icon: "folder-plus", shortcut: "Strg+Shift+N" });
                m.push({ id: "newfile", label: "Neue Datei", icon: "file-plus", shortcut: "" });
                m.push({ sep: true });
                m.push({ id: "paste", label: "Einfügen", icon: "clipboard-paste", shortcut: "Strg+V", disabled: !win.clipMode || win.isNetworkActive });
                m.push({ sep: true });
                m.push({ id: "refresh", label: "Aktualisieren", icon: "refresh", shortcut: "F5" });
                m.push({ id: "terminal", label: "Terminal hier öffnen", icon: "terminal", shortcut: "" });
                m.push({ id: "copyPath", label: "Pfad kopieren", icon: "copy", shortcut: "" });
            }
            var h = 12;
            for (var i = 0; i < m.length; i++) h += m[i].sep ? 9 : 30;
            win.ctxEntries = m;
            win.ctxX = Math.max(8, Math.min(x, rootCard.width - win.ctxW - 8));
            win.ctxY = Math.max(8, Math.min(y, rootCard.height - h - 8));
            win.ctxOpen = true;
        }

        function closeContext() { win.ctxOpen = false; }

        function openTrashSidebarContext(x, y) {
            win.ctxItem = null;
            win.ctxItems = [];
            var m = [
                { id: "openTrash", label: "Papierkorb öffnen", icon: "trash", shortcut: "" },
                { sep: true },
                { id: "emptyTrash", label: "Papierkorb leeren", icon: "trash", shortcut: "", danger: true }
            ];
            var h = 12 + 30 + 9 + 30;
            win.ctxEntries = m;
            win.ctxX = Math.max(8, Math.min(x, rootCard.width - win.ctxW - 8));
            win.ctxY = Math.max(8, Math.min(y, rootCard.height - h - 8));
            win.ctxOpen = true;
        }

        function contextAction(id) {
            var it = win.ctxItem;
            var items = (win.ctxItems && win.ctxItems.length > 0) ? win.ctxItems.slice() : (it ? [it] : []);
            win.ctxOpen = false;
            if (id === "mkdir") {
                win.showMkdir = true; win.showRename = false; win.showNewFile = false;
                mkdirInput.text = ""; Qt.callLater(function() { mkdirInput.forceActiveFocus(); });
            } else if (id === "newfile") {
                win.showNewFile = true; win.showRename = false; win.showMkdir = false;
                newFileInput.text = ""; Qt.callLater(function() { newFileInput.forceActiveFocus(); });
            } else if (id === "openTrash") {
                win.navigatePane(win.activePane, win.trashDir, true);
            } else if (id === "paste") {
                win.pasteClipboard();
            } else if (id === "refresh") {
                win.refreshAll();
            } else if (id === "terminal") {
                if (!win.isNetworkActive) Quickshell.execDetached(["kitty", "--directory", win.currentPath]);
            } else if (id === "copyPath") {
                if (items.length > 1) win.copyPath(items.map(function(x) { return x.path; }).join("\n"));
                else win.copyPath(it ? it.path : win.currentPath);
            } else if (id === "restore") {
                win.restoreItems(items);
            } else if (id === "deleteForever") {
                win.askDeleteItems(items);
            } else if (id === "emptyTrash") {
                win.askEmptyTrash();
            } else if (it) {
                if (id === "open") win.openItem(win.activePane, it);
                else if (id === "openWith") win.openWithPicker(it);
                else if (id === "extractHere") {
                    win.runBatch("extract", { op: "extract", paths: [it.path], dest: win.currentPath });
                } else if (id === "openArchive") {
                    Quickshell.execDetached(["ursaos-archive", it.path]);
                } else if (id === "compressZip") {
                    win.runBatch("compress", { op: "compress", format: "zip", paths: items.map(function(x) { return x.path; }), dest: win.currentPath });
                } else if (id === "compressTarZst") {
                    win.runBatch("compress", { op: "compress", format: "tar.zst", paths: items.map(function(x) { return x.path; }), dest: win.currentPath });
                }
                else if (id === "cut") win.setClip("cut", items);
                else if (id === "copy") win.setClip("copy", items);
                else if (id === "duplicate") win.duplicateItems(items);
                else if (id === "rename") win.beginRename(it);
                else if (id === "trash") win.askTrashItems(items);
                else if (id === "props") win.showPropertiesMulti(items);
            }
        }

        readonly property string touchPy:
            "import os, sys\n" +
            "p = sys.argv[1]\n" +
            "if os.path.exists(p):\n" +
            "    print('Datei existiert bereits.'); sys.exit(1)\n" +
            "os.close(os.open(p, os.O_CREAT | os.O_EXCL | os.O_WRONLY))\n"

        readonly property string renamePy:
            "import os, shutil, sys\n" +
            "src, dst = sys.argv[1], sys.argv[2]\n" +
            "if os.path.abspath(src) == os.path.abspath(dst):\n" +
            "    sys.exit(0)\n" +
            "if os.path.exists(dst):\n" +
            "    print('Ziel existiert bereits.'); sys.exit(1)\n" +
            "try:\n" +
            "    os.rename(src, dst)\n" +
            "except OSError:\n" +
            "    shutil.move(src, dst)\n"

        readonly property string pastePy:
            "import os, shutil, sys\n" +
            "mode, src, dst_dir = sys.argv[1], sys.argv[2], sys.argv[3]\n" +
            "src = src.rstrip('/')\n" +
            "dst = os.path.join(dst_dir, os.path.basename(src))\n" +
            "if os.path.abspath(dst) == os.path.abspath(src):\n" +
            "    print('Quelle und Ziel sind gleich.'); sys.exit(1)\n" +
            "if os.path.exists(dst):\n" +
            "    print('Ziel existiert bereits: ' + os.path.basename(dst)); sys.exit(1)\n" +
            "if mode == 'cut':\n" +
            "    shutil.move(src, dst)\n" +
            "elif os.path.isdir(src):\n" +
            "    shutil.copytree(src, dst)\n" +
            "else:\n" +
            "    shutil.copy2(src, dst)\n"

        readonly property string dupPy:
            "import os, shutil, sys\n" +
            "src = sys.argv[1].rstrip('/')\n" +
            "base, ext = os.path.splitext(src)\n" +
            "dst = base + ' (Kopie)' + ext\n" +
            "n = 2\n" +
            "while os.path.exists(dst):\n" +
            "    dst = base + ' (Kopie ' + str(n) + ')' + ext\n" +
            "    n += 1\n" +
            "if os.path.isdir(src):\n" +
            "    shutil.copytree(src, dst)\n" +
            "else:\n" +
            "    shutil.copy2(src, dst)\n" +
            "print(os.path.basename(dst))\n"

        readonly property string batchPy:
            "import json, os, shutil, subprocess, sys, time, urllib.parse\n" +
            "req = json.loads(sys.argv[1])\n" +
            "op = req.get('op', '')\n" +
            "paths = [p.rstrip('/') for p in req.get('paths', [])]\n" +
            "dest = req.get('dest', '') or '/'\n" +
            "mode = req.get('mode', 'copy')\n" +
            "conflict = req.get('conflict', '')\n" +
            "last_emit = [0.0]\n" +
            "def _emit(label, item, done, total, pct=None):\n" +
            "    now = time.monotonic()\n" +
            "    if pct is None:\n" +
            "        pct = int(done * 100 / total) if total > 0 else 0\n" +
            "    if now - last_emit[0] < 0.08 and pct not in (0, 100, -1):\n" +
            "        return\n" +
            "    last_emit[0] = now\n" +
            "    print('PROGRESS ' + json.dumps({'label': label, 'item': item, 'done': done, 'total': total, 'pct': pct}), flush=True)\n" +
            "def _measure(plist):\n" +
            "    total = 0; count = 0\n" +
            "    for p in plist:\n" +
            "        if os.path.isdir(p) and not os.path.islink(p):\n" +
            "            for root, dirs, files in os.walk(p, followlinks=False):\n" +
            "                for fn in files:\n" +
            "                    fp = os.path.join(root, fn)\n" +
            "                    try:\n" +
            "                        st = os.lstat(fp)\n" +
            "                        total += st.st_size; count += 1\n" +
            "                    except OSError: pass\n" +
            "        else:\n" +
            "            try:\n" +
            "                st = os.lstat(p)\n" +
            "                total += st.st_size; count += 1\n" +
            "            except OSError: pass\n" +
            "    return total, max(count, 1)\n" +
            "def _remove_path(p):\n" +
            "    if os.path.isdir(p) and not os.path.islink(p): shutil.rmtree(p)\n" +
            "    elif os.path.lexists(p): os.remove(p)\n" +
            "def _copy_file_prog(src, dst, stats, label, total_bytes):\n" +
            "    if os.path.islink(src):\n" +
            "        if os.path.lexists(dst): os.remove(dst)\n" +
            "        os.symlink(os.readlink(src), dst)\n" +
            "        stats['copied'] += 1\n" +
            "        return\n" +
            "    name = os.path.basename(src)\n" +
            "    with open(src, 'rb') as fi, open(dst, 'wb') as fo:\n" +
            "        while True:\n" +
            "            buf = fi.read(1048576)\n" +
            "            if not buf: break\n" +
            "            fo.write(buf)\n" +
            "            stats['done'] += len(buf)\n" +
            "            _emit(label, name, stats['done'], total_bytes)\n" +
            "    try: shutil.copystat(src, dst, follow_symlinks=False)\n" +
            "    except OSError: pass\n" +
            "    stats['copied'] += 1\n" +
            "    _emit(label, name, stats['done'], total_bytes)\n" +
            "def _copy_merge(src, dst, overwrite, stats, label, total_bytes):\n" +
            "    if os.path.isdir(src) and not os.path.islink(src):\n" +
            "        if os.path.lexists(dst) and not (os.path.isdir(dst) and not os.path.islink(dst)):\n" +
            "            if not overwrite: stats['skipped'] += 1; return\n" +
            "            _remove_path(dst)\n" +
            "        os.makedirs(dst, exist_ok=True)\n" +
            "        for name in os.listdir(src):\n" +
            "            _copy_merge(os.path.join(src, name), os.path.join(dst, name), overwrite, stats, label, total_bytes)\n" +
            "    else:\n" +
            "        if os.path.lexists(dst):\n" +
            "            if not overwrite:\n" +
            "                try: stats['done'] += os.lstat(src).st_size\n" +
            "                except OSError: pass\n" +
            "                stats['skipped'] += 1; return\n" +
            "            _remove_path(dst)\n" +
            "        _copy_file_prog(src, dst, stats, label, total_bytes)\n" +
            "def _move_merge(src, dst, overwrite, stats, label, total_bytes):\n" +
            "    if os.path.isdir(src) and not os.path.islink(src):\n" +
            "        if os.path.lexists(dst):\n" +
            "            if not (os.path.isdir(dst) and not os.path.islink(dst)):\n" +
            "                if not overwrite: stats['skipped'] += 1; return\n" +
            "                _remove_path(dst)\n" +
            "                shutil.move(src, dst)\n" +
            "                stats['moved'] += 1\n" +
            "                return\n" +
            "            for name in os.listdir(src):\n" +
            "                _move_merge(os.path.join(src, name), os.path.join(dst, name), overwrite, stats, label, total_bytes)\n" +
            "            try:\n" +
            "                if not os.listdir(src): os.rmdir(src)\n" +
            "            except OSError: pass\n" +
            "        else:\n" +
            "            _emit(label, os.path.basename(src), stats['done'], total_bytes)\n" +
            "            shutil.move(src, dst)\n" +
            "            stats['moved'] += 1\n" +
            "    else:\n" +
            "        sz = 0\n" +
            "        try: sz = os.lstat(src).st_size\n" +
            "        except OSError: pass\n" +
            "        if os.path.lexists(dst):\n" +
            "            if not overwrite:\n" +
            "                stats['done'] += sz; stats['skipped'] += 1; return\n" +
            "            _remove_path(dst)\n" +
            "        _emit(label, os.path.basename(src), stats['done'], total_bytes)\n" +
            "        shutil.move(src, dst)\n" +
            "        stats['done'] += sz; stats['moved'] += 1\n" +
            "        _emit(label, os.path.basename(src), stats['done'], total_bytes)\n" +
            "if op in ('paste', 'move'):\n" +
            "    dest = dest.rstrip('/') or '/'\n" +
            "    dest_abs = os.path.abspath(dest)\n" +
            "    seen = set()\n" +
            "    conflicts = []\n" +
            "    has_dirs = False\n" +
            "    for src in paths:\n" +
            "        dst = os.path.join(dest, os.path.basename(src))\n" +
            "        if os.path.abspath(dst) == os.path.abspath(src):\n" +
            "            print('Quelle und Ziel sind gleich.'); sys.exit(1)\n" +
            "        if os.path.isdir(src) and not os.path.islink(src):\n" +
            "            src_abs = os.path.abspath(src)\n" +
            "            if dest_abs == src_abs or dest_abs.startswith(src_abs + os.sep):\n" +
            "                print('Ordner kann nicht in sich selbst verschoben werden.'); sys.exit(1)\n" +
            "        if dst in seen:\n" +
            "            print('Mehrere Elemente mit demselben Namen.'); sys.exit(1)\n" +
            "        seen.add(dst)\n" +
            "        if os.path.lexists(dst):\n" +
            "            conflicts.append(os.path.basename(dst))\n" +
            "            if os.path.isdir(dst) or os.path.isdir(src): has_dirs = True\n" +
            "    if conflicts and conflict == '':\n" +
            "        print(json.dumps({'ok': False, 'conflict': True, 'conflicts': conflicts, 'hasDirs': has_dirs, 'count': len(paths)}))\n" +
            "        sys.exit(0)\n" +
            "    overwrite = (conflict == 'overwrite')\n" +
            "    is_move = (mode == 'cut' or op == 'move')\n" +
            "    label = 'Verschiebe …' if is_move else 'Kopiere …'\n" +
            "    total_bytes, _ = _measure(paths)\n" +
            "    _emit(label, os.path.basename(paths[0]) if paths else '', 0, total_bytes, 0)\n" +
            "    stats = {'copied': 0, 'moved': 0, 'skipped': 0, 'done': 0}\n" +
            "    for src in paths:\n" +
            "        dst = os.path.join(dest, os.path.basename(src))\n" +
            "        if is_move:\n" +
            "            _move_merge(src, dst, overwrite, stats, label, total_bytes)\n" +
            "        else:\n" +
            "            _copy_merge(src, dst, overwrite, stats, label, total_bytes)\n" +
            "    _emit(label, '', total_bytes, total_bytes, 100)\n" +
            "    print(json.dumps({'ok': True, 'count': len(paths), 'skipped': stats['skipped']}))\n" +
            "elif op == 'extract':\n" +
            "    src = paths[0]\n" +
            "    dest = dest.rstrip('/') or '/'\n" +
            "    name = os.path.basename(src)\n" +
            "    _emit('Entpacke …', name, 0, 0, -1)\n" +
            "    low = name.lower()\n" +
            "    if low.endswith('.7z') and shutil.which('7z'):\n" +
            "        r = subprocess.run(['7z', 'x', '-y', '-o' + dest, src], capture_output=True, text=True)\n" +
            "    elif low.endswith('.rar') and shutil.which('unrar'):\n" +
            "        r = subprocess.run(['unrar', 'x', '-o+', src, dest + '/'], capture_output=True, text=True)\n" +
            "    else:\n" +
            "        r = subprocess.run(['bsdtar', '-xf', src, '-C', dest], capture_output=True, text=True)\n" +
            "    if r.returncode != 0:\n" +
            "        print((r.stderr or r.stdout or 'Entpacken fehlgeschlagen.').strip().splitlines()[-1]); sys.exit(1)\n" +
            "    print(json.dumps({'ok': True, 'count': 1, 'name': name}))\n" +
            "elif op == 'compress':\n" +
            "    fmt = req.get('format', 'zip')\n" +
            "    dest = dest.rstrip('/') or '/'\n" +
            "    if not paths: print('Keine Auswahl.'); sys.exit(1)\n" +
            "    base_name = os.path.basename(paths[0]) if len(paths) == 1 else 'Archiv'\n" +
            "    ext = '.zip' if fmt == 'zip' else '.tar.zst'\n" +
            "    out = os.path.join(dest, base_name + ext)\n" +
            "    idx = 2\n" +
            "    while os.path.exists(out):\n" +
            "        out = os.path.join(dest, f'{base_name} ({idx}){ext}')\n" +
            "        idx += 1\n" +
            "    _emit('Komprimiere …', os.path.basename(out), 0, 0, -1)\n" +
            "    parent_dir = os.path.dirname(os.path.abspath(paths[0])) or '/'\n" +
            "    rel_names = [os.path.basename(p) for p in paths]\n" +
            "    if fmt == 'zip':\n" +
            "        cmd = ['bsdtar', '-a', '-cf', out, '-C', parent_dir] + rel_names\n" +
            "    else:\n" +
            "        cmd = ['bsdtar', '--zstd', '-cf', out, '-C', parent_dir] + rel_names\n" +
            "    r = subprocess.run(cmd, capture_output=True, text=True)\n" +
            "    if r.returncode != 0:\n" +
            "        print((r.stderr or r.stdout or 'Komprimieren fehlgeschlagen.').strip().splitlines()[-1]); sys.exit(1)\n" +
            "    print(json.dumps({'ok': True, 'count': len(paths), 'name': os.path.basename(out)}))\n" +
            "elif op == 'duplicate':\n" +
            "    names = []\n" +
            "    for src in paths:\n" +
            "        base, ext = os.path.splitext(src)\n" +
            "        dst = base + ' (Kopie)' + ext\n" +
            "        n = 2\n" +
            "        while os.path.exists(dst):\n" +
            "            dst = base + ' (Kopie ' + str(n) + ')' + ext\n" +
            "            n += 1\n" +
            "        if os.path.isdir(src) and not os.path.islink(src):\n" +
            "            shutil.copytree(src, dst)\n" +
            "        else:\n" +
            "            shutil.copy2(src, dst)\n" +
            "        names.append(os.path.basename(dst))\n" +
            "    print(json.dumps({'ok': True, 'count': len(paths), 'names': names}))\n" +
            "elif op == 'trash':\n" +
            "    for src in paths:\n" +
            "        if not os.path.lexists(src):\n" +
            "            print('Nicht gefunden: ' + os.path.basename(src)); sys.exit(1)\n" +
            "    r = subprocess.run(['gio', 'trash'] + paths, capture_output=True, text=True)\n" +
            "    if r.returncode != 0:\n" +
            "        lines = [l for l in (r.stderr or '').strip().splitlines() if l.strip()]\n" +
            "        err = lines[0] if lines else 'Papierkorb wird auf diesem Laufwerk nicht unterstützt.'\n" +
            "        print(json.dumps({'ok': False, 'trashUnsupported': True, 'error': err, 'paths': paths}))\n" +
            "        sys.exit(0)\n" +
            "    print(json.dumps({'ok': True, 'count': len(paths)}))\n" +
            "elif op in ('delete', 'restore', 'empty'):\n" +
            "    trash = os.path.expanduser('~/.local/share/Trash')\n" +
            "    files_dir = os.path.join(trash, 'files')\n" +
            "    info_dir = os.path.join(trash, 'info')\n" +
            "    if op == 'empty':\n" +
            "        count = 0\n" +
            "        if os.path.isdir(files_dir):\n" +
            "            for name in os.listdir(files_dir):\n" +
            "                p = os.path.join(files_dir, name)\n" +
            "                try:\n" +
            "                    if os.path.isdir(p) and not os.path.islink(p): shutil.rmtree(p)\n" +
            "                    else: os.remove(p)\n" +
            "                    count += 1\n" +
            "                except Exception as e:\n" +
            "                    print('Leeren fehlgeschlagen: ' + str(e)); sys.exit(1)\n" +
            "                info = os.path.join(info_dir, name + '.trashinfo')\n" +
            "                if os.path.isfile(info):\n" +
            "                    try: os.remove(info)\n" +
            "                    except Exception: pass\n" +
            "        if os.path.isdir(info_dir):\n" +
            "            for name in os.listdir(info_dir):\n" +
            "                try: os.remove(os.path.join(info_dir, name))\n" +
            "                except Exception: pass\n" +
            "        print(json.dumps({'ok': True, 'count': count}))\n" +
            "    elif op == 'delete':\n" +
            "        for src in paths:\n" +
            "            if not os.path.lexists(src):\n" +
            "                print('Nicht gefunden: ' + os.path.basename(src)); sys.exit(1)\n" +
            "        for src in paths:\n" +
            "            if os.path.isdir(src) and not os.path.islink(src): shutil.rmtree(src)\n" +
            "            else: os.remove(src)\n" +
            "            info = os.path.join(info_dir, os.path.basename(src) + '.trashinfo')\n" +
            "            if os.path.isfile(info): os.remove(info)\n" +
            "        print(json.dumps({'ok': True, 'count': len(paths)}))\n" +
            "    else:\n" +
            "        items = []\n" +
            "        for src in paths:\n" +
            "            if not os.path.lexists(src):\n" +
            "                print('Nicht gefunden: ' + os.path.basename(src)); sys.exit(1)\n" +
            "            info = os.path.join(info_dir, os.path.basename(src) + '.trashinfo')\n" +
            "            dest = ''\n" +
            "            if os.path.isfile(info):\n" +
            "                for line in open(info, encoding='utf-8', errors='ignore'):\n" +
            "                    if line.startswith('Path='):\n" +
            "                        dest = urllib.parse.unquote(line.strip().split('=', 1)[1]); break\n" +
            "            if not dest:\n" +
            "                print('Kein Ursprungsort gefunden: ' + os.path.basename(src)); sys.exit(1)\n" +
            "            if os.path.lexists(dest):\n" +
            "                print('Ursprungsort existiert bereits: ' + dest); sys.exit(1)\n" +
            "            items.append((src, dest, info))\n" +
            "        for src, dest, info in items:\n" +
            "            parent = os.path.dirname(dest)\n" +
            "            if parent: os.makedirs(parent, exist_ok=True)\n" +
            "            shutil.move(src, dest)\n" +
            "            if os.path.isfile(info): os.remove(info)\n" +
            "        print(json.dumps({'ok': True, 'count': len(items)}))\n" +
            "else:\n" +
            "    print('Unbekannte Aktion.'); sys.exit(1)\n"

        readonly property string propsPy:
            "import datetime, grp, json, os, pwd, stat, sys, time\n" +
            "p = sys.argv[1]\n" +
            "st = os.lstat(p)\n" +
            "name = os.path.basename(p.rstrip('/')) or '/'\n" +
            "is_dir = stat.S_ISDIR(st.st_mode)\n" +
            "is_link = stat.S_ISLNK(st.st_mode)\n" +
            "kind = 'Ordner' if is_dir else ('Symlink' if is_link else 'Datei')\n" +
            "def _fmt(b):\n" +
            "    n = float(b)\n" +
            "    if n < 1024: return f'{int(b):,}'.replace(',', '.') + ' Bytes'\n" +
            "    for u in ('KiB', 'MiB', 'GiB', 'TiB'):\n" +
            "        n /= 1024.0\n" +
            "        if n < 1024.0 or u == 'TiB':\n" +
            "            return f'{n:.1f}'.replace('.', ',') + ' ' + u + '  (' + f'{int(b):,}'.replace(',', '.') + ' Bytes)'\n" +
            "rows = [{'label': 'Name', 'value': name}, {'label': 'Pfad', 'value': p}]\n" +
            "if is_link:\n" +
            "    try: rows.append({'label': 'Ziel', 'value': os.readlink(p)})\n" +
            "    except Exception: pass\n" +
            "if not is_dir:\n" +
            "    ext = os.path.splitext(name)[1].lstrip('.')\n" +
            "    rows.append({'label': 'Typ', 'value': kind + (' · ' + ext.upper() if ext else '')})\n" +
            "    rows.append({'label': 'Größe', 'value': _fmt(st.st_size)})\n" +
            "else:\n" +
            "    rows.append({'label': 'Typ', 'value': kind})\n" +
            "    if not is_link:\n" +
            "        total = 0; n_files = 0; n_dirs = 0; partial = False\n" +
            "        deadline = time.monotonic() + 4.0\n" +
            "        try:\n" +
            "            for root, dirs, files in os.walk(p, followlinks=False):\n" +
            "                n_dirs += len(dirs)\n" +
            "                for fn in files:\n" +
            "                    n_files += 1\n" +
            "                    try: total += os.lstat(os.path.join(root, fn)).st_size\n" +
            "                    except OSError: pass\n" +
            "                if time.monotonic() > deadline:\n" +
            "                    partial = True; break\n" +
            "        except OSError: pass\n" +
            "        rows.append({'label': 'Größe', 'value': ('≥ ' if partial else '') + _fmt(total)})\n" +
            "        rows.append({'label': 'Inhalt', 'value': f'{n_files} Dateien, {n_dirs} Ordner' + (' (teilweise)' if partial else '')})\n" +
            "rows.append({'label': 'Geändert', 'value': datetime.datetime.fromtimestamp(st.st_mtime).strftime('%d.%m.%Y %H:%M:%S')})\n" +
            "rows.append({'label': 'Rechte', 'value': stat.filemode(st.st_mode) + '  (' + oct(st.st_mode & 0o7777)[2:] + ')'})\n" +
            "try: owner = pwd.getpwuid(st.st_uid).pw_name\n" +
            "except Exception: owner = str(st.st_uid)\n" +
            "try: group = grp.getgrgid(st.st_gid).gr_name\n" +
            "except Exception: group = str(st.st_gid)\n" +
            "rows.append({'label': 'Besitzer', 'value': owner + ' : ' + group})\n" +
            "if is_dir and not is_link:\n" +
            "    try: rows.append({'label': 'Einträge', 'value': str(len(os.listdir(p)))})\n" +
            "    except Exception: pass\n" +
            "print(json.dumps({'ok': True, 'rows': rows}))\n"

        readonly property string appsPy:
            "import json, os, subprocess, sys\n" +
            "p = sys.argv[1]\n" +
            "mime = ''\n" +
            "try:\n" +
            "    mime = subprocess.check_output(['xdg-mime', 'query', 'filetype', p], text=True, stderr=subprocess.DEVNULL).strip()\n" +
            "except Exception: pass\n" +
            "dirs = [os.path.expanduser('~/.local/share/applications'), '/usr/local/share/applications', '/usr/share/applications']\n" +
            "seen = set(); matched = []; others = []\n" +
            "for d in dirs:\n" +
            "    if not os.path.isdir(d): continue\n" +
            "    try: names = sorted(os.listdir(d))\n" +
            "    except Exception: continue\n" +
            "    for fn in names:\n" +
            "        if not fn.endswith('.desktop'): continue\n" +
            "        try: txt = open(os.path.join(d, fn), encoding='utf-8', errors='ignore').read()\n" +
            "        except Exception: continue\n" +
            "        vals = {}\n" +
            "        for line in txt.splitlines():\n" +
            "            if line.startswith('[') and line.strip() != '[Desktop Entry]': break\n" +
            "            if '=' in line and not line.startswith('#'):\n" +
            "                k, v = line.split('=', 1)\n" +
            "                vals.setdefault(k.strip(), v.strip())\n" +
            "        if vals.get('Type') != 'Application': continue\n" +
            "        if vals.get('NoDisplay') == 'true' or vals.get('Hidden') == 'true': continue\n" +
            "        cmd = vals.get('Exec', '')\n" +
            "        if not cmd: continue\n" +
            "        disp = vals.get('Name[de]') or vals.get('Name') or fn[:-8]\n" +
            "        if disp in seen: continue\n" +
            "        mimes = [m.strip() for m in vals.get('MimeType', '').split(';') if m.strip()]\n" +
            "        entry = {'name': disp, 'cmd': cmd, 'terminal': vals.get('Terminal', 'false') == 'true'}\n" +
            "        if mime and mime in mimes:\n" +
            "            seen.add(disp); matched.append(entry)\n" +
            "        elif not mime or mime.split('/')[0] in [m.split('/')[0] for m in mimes]:\n" +
            "            others.append(entry)\n" +
            "if len(matched) == 0: matched = others[:20]\n" +
            "print(json.dumps({'mime': mime, 'apps': matched[:24]}))\n"

        readonly property string launchPy:
            "import shlex, subprocess, sys\n" +
            "cmd, path, terminal = sys.argv[1], sys.argv[2], sys.argv[3] == '1'\n" +
            "try: tokens = shlex.split(cmd)\n" +
            "except Exception: tokens = cmd.split()\n" +
            "out = []\n" +
            "for t in tokens:\n" +
            "    if t in ('%f', '%F'): out.append(path)\n" +
            "    elif t in ('%u', '%U'): out.append('file://' + path)\n" +
            "    elif t.startswith('%') and len(t) == 2: pass\n" +
            "    else: out.append(t.replace('%f', path).replace('%F', path).replace('%u', path).replace('%U', path))\n" +
            "if not out: sys.exit(1)\n" +
            "if terminal: out = ['kitty', '-e'] + out\n" +
            "subprocess.Popen(out, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)\n"

        readonly property string listPy:
            "import datetime, json, os, sys\n" +
            "path = sys.argv[1]\n" +
            "show_hidden = (sys.argv[2] == '1')\n" +
            "out = []\n" +
            "try:\n" +
            "    for entry in os.scandir(path):\n" +
            "        if not show_hidden and entry.name.startswith('.'):\n" +
            "            continue\n" +
            "        try:\n" +
            "            st = entry.stat(follow_symlinks=True)\n" +
            "            is_dir = entry.is_dir(follow_symlinks=True)\n" +
            "            dt = datetime.datetime.fromtimestamp(st.st_mtime).strftime('%d.%m.%y  %H:%M')\n" +
            "            ext = '' if is_dir else (os.path.splitext(entry.name)[1].lstrip('.'))\n" +
            "            out.append({'name': entry.name, 'path': entry.path, 'isDir': is_dir, 'size': st.st_size if not is_dir else 0, 'mtime': dt, 'ext': ext})\n" +
            "        except Exception:\n" +
            "            continue\n" +
            "    out.sort(key=lambda x: (0 if x['isDir'] else 1, x['name'].lower()))\n" +
            "    print(json.dumps({'ok': True, 'items': out}))\n" +
            "except Exception as e:\n" +
            "    print(json.dumps({'ok': False, 'error': str(e), 'items': []}))\n"

        Component.onCompleted: {
            win.refreshPane(0);
            diskProc.running = true;
        }

        Timer {
            id: feedbackTimer
            interval: 4000
            repeat: false
            onTriggered: win.statusMsg = ""
        }

        // Live theme loader
        Process {
            running: true
            command: [
                "python3", "-c",
                "import json, os\n" +
                "p = os.path.expanduser('~/.config/ursaos/theme.json')\n" +
                "th = 'taiga'\n" +
                "if os.path.isfile(p):\n" +
                "    try: th = json.load(open(p)).get('theme', 'taiga')\n" +
                "    except Exception: pass\n" +
                "print(th)\n"
            ]
            stdout: SplitParser {
                onRead: function(line) {
                    var t = line.trim();
                    if (t.length > 0) Theme.applyPalette(t);
                }
            }
        }

        Process {
            id: listProc0
            command: ["python3", "-c", win.listPy, win.p0Path, win.showHidden ? "1" : "0"]
            stdout: SplitParser {
                onRead: function(line) {
                    try {
                        var d = JSON.parse(line);
                        var items = d.items || [];
                        win.p0Entries = items;
                        win.reconcileSelection(0, items);
                        if (!d.ok) win.setFeedback("Ordner konnte nicht geöffnet werden.", true);
                    } catch (e) {}
                }
            }
            onExited: win.p0Loading = false
        }

        Process {
            id: listProc1
            command: ["python3", "-c", win.listPy, win.p1Path, win.showHidden ? "1" : "0"]
            stdout: SplitParser {
                onRead: function(line) {
                    try {
                        var d = JSON.parse(line);
                        var items = d.items || [];
                        win.p1Entries = items;
                        win.reconcileSelection(1, items);
                        if (!d.ok) win.setFeedback("Ordner konnte nicht geöffnet werden.", true);
                    } catch (e) {}
                }
            }
            onExited: win.p1Loading = false
        }

        // Mounted network shares (GVfs + CIFS/NFS/SSHFS)
        Process {
            id: netListProc
            command: [
                "python3", "-c",
                "import json, os\n" +
                "out = []\n" +
                "seen = set()\n" +
                "gvfs = os.path.join(os.environ.get('XDG_RUNTIME_DIR', f'/run/user/{os.getuid()}'), 'gvfs')\n" +
                "if os.path.isdir(gvfs):\n" +
                "    for name in sorted(os.listdir(gvfs)):\n" +
                "        p = os.path.join(gvfs, name)\n" +
                "        if os.path.isdir(p):\n" +
                "            seen.add(p)\n" +
                "            out.append({'name': name, 'path': p, 'kind': 'GVfs'})\n" +
                "try:\n" +
                "    for ln in open('/proc/mounts', encoding='utf-8', errors='ignore'):\n" +
                "        parts = ln.split()\n" +
                "        if len(parts) >= 3 and parts[2] in ('cifs', 'nfs', 'nfs4', 'fuse.sshfs', 'smb3'):\n" +
                "            mp = parts[1].replace('\\\\040', ' ')\n" +
                "            if mp not in seen:\n" +
                "                seen.add(mp)\n" +
                "                out.append({'name': parts[0] + '  →  ' + mp, 'path': mp, 'kind': parts[2].upper()})\n" +
                "except Exception: pass\n" +
                "print(json.dumps(out))\n"
            ]
            stdout: SplitParser {
                onRead: function(line) {
                    try { win.netMounts = JSON.parse(line) || []; } catch (e) {}
                }
            }
            onExited: win.netLoading = false
        }

        Process {
            id: netMountProc
            command: ["gio", "mount", win.pendingNetUri]
            stderr: SplitParser {
                onRead: function(line) {
                    var s = line.trim();
                    if (s.length > 0 && win.opResult.length === 0) win.opResult = s;
                }
            }
            onExited: function(code) {
                win.netConnecting = false;
                if (code === 0) {
                    win.setFeedback("Verbunden mit " + win.pendingNetUri, false);
                    win.refreshNetwork();
                } else {
                    win.setFeedback("Verbindung fehlgeschlagen (Code " + code + "). Prüfe Adresse oder gvfs-smb.", true);
                }
            }
        }

        Process {
            id: diskProc
            command: ["sh", "-c", "df -h / 2>/dev/null | awk 'NR==2{print $3 \" / \" $2 \" (\" $5 \")\"}'"]
            stdout: SplitParser {
                onRead: function(line) {
                    var s = line.trim();
                    if (s.length > 0) win.diskUsage = s;
                }
            }
        }

        Process {
            id: opProc
            command: {
                if (win.pendingOp === "mkdir") return ["mkdir", "-p", win.pendingArg1];
                if (win.pendingOp === "touch") return ["python3", "-c", win.touchPy, win.pendingArg1];
                if (win.pendingOp === "rename") return ["python3", "-c", win.renamePy, win.pendingArg1, win.pendingArg2];
                if (win.pendingOp === "trash") return ["gio", "trash", win.pendingArg1];
                if (win.pendingOp === "copy") return ["cp", "-a", win.pendingArg1, win.pendingArg2];
                if (win.pendingOp === "paste") return ["python3", "-c", win.pastePy, win.pendingArg3, win.pendingArg1, win.pendingArg2];
                if (win.pendingOp === "duplicate") return ["python3", "-c", win.dupPy, win.pendingArg1];
                if (win.pendingOp === "batch") return ["python3", "-c", win.batchPy, win.pendingArg1];
                return ["true"];
            }
            stdout: SplitParser {
                onRead: function(line) {
                    var s = line.trim();
                    if (s.indexOf("PROGRESS ") === 0) {
                        try {
                            var pr = JSON.parse(s.slice(9));
                            win.opProgressActive = true;
                            win.opProgressLabel = pr.label || "Arbeite …";
                            win.opProgressItem = pr.item || "";
                            win.opProgressPct = typeof pr.pct === "number" ? pr.pct : 0;
                            if (pr.total > 0) win.opProgressDetail = win.formatBytes(pr.done || 0) + " / " + win.formatBytes(pr.total);
                            else win.opProgressDetail = "";
                        } catch (e) {}
                    } else if (s.length > 0) {
                        win.opResult = s;
                    }
                }
            }
            stderr: SplitParser {
                onRead: function(line) {
                    var s = line.trim();
                    if (s.length > 0 && win.opResult.length === 0) win.opResult = s;
                }
            }
            onExited: function(code) {
                win.opProgressActive = false;
                win.opProgressPct = 0;
                win.opProgressDetail = "";
                if (code === 0) {
                    if (win.pendingOp === "mkdir") {
                        win.showMkdir = false;
                        mkdirInput.text = "";
                        win.setFeedback("Ordner erstellt.", false);
                    } else if (win.pendingOp === "touch") {
                        win.showNewFile = false;
                        newFileInput.text = "";
                        win.setFeedback("Datei erstellt.", false);
                    } else if (win.pendingOp === "rename") {
                        win.showRename = false;
                        renameInput.text = "";
                        win.setFeedback("Umbenannt.", false);
                    } else if (win.pendingOp === "batch") {
                        var res = {};
                        try { res = JSON.parse(win.opResult) || {}; } catch (e) {}
                        if (res.conflict === true) {
                            win.conflictList = res.conflicts || [];
                            win.conflictHasDirs = !!res.hasDirs;
                            win.conflictKind = win.pendingBatchKind;
                            try { win.conflictReq = JSON.parse(win.pendingBatchReqJson); } catch (e2) { win.conflictReq = null; }
                            win.showConflictModal = true;
                            return;
                        }
                        if (res.trashUnsupported === true) {
                            var tp = res.paths || [];
                            win.trashTargets = tp.map(function(p) {
                                var b = String(p).replace(/\/+$/, "");
                                var ix = b.lastIndexOf("/");
                                return { path: p, name: ix >= 0 ? b.slice(ix + 1) : b };
                            });
                            win.trashAction = "delete";
                            win.trashHint = "Papierkorb wird auf diesem Laufwerk (z. B. NFS/SMB) nicht unterstützt. Stattdessen endgültig löschen?";
                            win.showTrashConfirm = true;
                            return;
                        }
                        var n = res.count || 0;
                        var sk = res.skipped || 0;
                        var skSuffix = sk > 0 ? (" (" + sk + " übersprungen)") : "";
                        if (win.pendingBatchKind === "paste") {
                            if (win.pendingBatchMode === "cut") {
                                win.clipMode = "";
                                win.clipPaths = [];
                                win.setFeedback((n > 1 ? ("Verschoben (" + n + ")") : "Verschoben") + skSuffix + ".", false);
                            } else {
                                win.setFeedback((n > 1 ? ("Eingefügt (" + n + ")") : "Eingefügt") + skSuffix + ".", false);
                            }
                        } else if (win.pendingBatchKind === "move") {
                            win.setFeedback((n > 1 ? ("Verschoben (" + n + ")") : "Verschoben") + skSuffix + ".", false);
                        } else if (win.pendingBatchKind === "duplicate") {
                            var names = res.names || [];
                            win.setFeedback(n === 1 && names.length === 1 ? ("Dupliziert als " + names[0]) : (n + " Elemente dupliziert."), false);
                        } else if (win.pendingBatchKind === "extract") {
                            win.setFeedback("Entpackt: " + (res.name || "Archiv"), false);
                        } else if (win.pendingBatchKind === "compress") {
                            win.setFeedback("Archiv erstellt: " + (res.name || ""), false);
                        } else if (win.pendingBatchKind === "trash") {
                            win.setPaneSelected(win.activePane, null);
                            win.setFeedback(n > 1 ? (n + " Elemente in den Papierkorb verschoben.") : "In den Papierkorb verschoben.", false);
                        } else if (win.pendingBatchKind === "trashRestore") {
                            win.setPaneSelected(win.activePane, null);
                            win.setFeedback(n > 1 ? ("Wiederhergestellt (" + n + ").") : "Wiederhergestellt.", false);
                        } else if (win.pendingBatchKind === "trashDelete") {
                            win.setPaneSelected(win.activePane, null);
                            win.setFeedback(n > 1 ? (n + " Elemente endgültig gelöscht.") : "Endgültig gelöscht.", false);
                        } else if (win.pendingBatchKind === "trashEmpty") {
                            win.setPaneSelected(win.activePane, null);
                            win.setFeedback(n > 0 ? (n > 1 ? ("Papierkorb geleert (" + n + " Elemente).") : "Papierkorb geleert.") : "Papierkorb war leer.", false);
                        }
                    } else if (win.pendingOp === "copy") {
                        win.setFeedback("In das zweite Fenster kopiert.", false);
                    } else if (win.pendingOp === "paste") {
                        if (win.pendingArg3 === "cut") {
                            win.clipMode = "";
                            win.clipPaths = [];
                            win.setFeedback("Verschoben.", false);
                        } else {
                            win.setFeedback("Eingefügt.", false);
                        }
                    } else if (win.pendingOp === "duplicate") {
                        win.setFeedback(win.opResult.length > 0 ? ("Dupliziert als " + win.opResult) : "Dupliziert.", false);
                    }
                    win.refreshAll();
                } else {
                    win.setFeedback(win.opResult.length > 0 ? win.opResult : ("Aktion fehlgeschlagen (Code " + code + ")."), true);
                }
            }
        }

        Process {
            id: propsProc
            command: ["python3", "-c", win.propsPy, win.pendingPropsPath]
            stdout: SplitParser {
                onRead: function(line) {
                    try {
                        var d = JSON.parse(line);
                        if (d && d.ok) win.propsRows = d.rows || [];
                    } catch (e) {}
                }
            }
            onExited: win.propsLoading = false
        }

        Process {
            id: appListProc
            command: ["python3", "-c", win.appsPy, win.pendingAppsPath]
            stdout: SplitParser {
                onRead: function(line) {
                    try {
                        var d = JSON.parse(line);
                        win.openWithMime = (d && d.mime) || "";
                        win.openWithApps = (d && d.apps) || [];
                    } catch (e) {}
                }
            }
            onExited: win.openWithLoading = false
        }

        // Reusable pane component (supports normal folder view + Netzwerk view)
        component FilePane: Item {
            id: pane
            required property int paneIndex
            readonly property bool isActive: win.activePane === paneIndex
            readonly property string panePath: paneIndex === 0 ? win.p0Path : win.p1Path
            readonly property var paneEntries: paneIndex === 0 ? win.p0Entries : win.p1Entries
            readonly property bool paneLoading: paneIndex === 0 ? win.p0Loading : win.p1Loading
            readonly property bool isNet: panePath === "network://"

            Rectangle {
                anchors.fill: parent
                color: "transparent"

                // Subtle active-pane top indicator when split view is active
                Rectangle {
                    visible: win.splitView
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 2
                    color: pane.isActive ? Theme.accent : "transparent"
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onPressed: function(mouse) {
                        win.activePane = pane.paneIndex;
                        if (mouse.button === Qt.RightButton) {
                            mouse.accepted = true;
                            var p = mapToItem(rootCard, mouse.x, mouse.y);
                            win.openContext(p.x, p.y, null);
                        } else {
                            mouse.accepted = false;
                        }
                    }
                }

                // === NETWORK VIEW ===
                ColumnLayout {
                    visible: pane.isNet
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 68
                        radius: 12
                        color: Theme.surface
                        border.color: Theme.borderSubtle
                        border.width: 1

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 6

                            Text {
                                text: "Mit Server verbinden"
                                color: Theme.text
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 28
                                    radius: 7
                                    color: Theme.bg
                                    border.color: netInput.activeFocus ? Theme.accent : Theme.border
                                    border.width: 1
                                    TextInput {
                                        id: netInput
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        verticalAlignment: TextInput.AlignVCenter
                                        color: Theme.text
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                        clip: true
                                        onAccepted: if (!win.netConnecting && text.trim().length > 0) win.connectServer(text)
                                        Text {
                                            anchors.fill: parent
                                            verticalAlignment: Text.AlignVCenter
                                            text: "smb://server/freigabe  oder  sftp://user@host"
                                            color: Theme.textDim
                                            font.family: Theme.fontMono
                                            font.pixelSize: 10
                                            visible: netInput.text.length === 0
                                        }
                                    }
                                }
                                Rectangle {
                                    Layout.preferredHeight: 28
                                    Layout.preferredWidth: 88
                                    radius: 7
                                    color: Theme.accent
                                    opacity: win.netConnecting ? 0.6 : 1.0
                                    Text { anchors.centerIn: parent; text: win.netConnecting ? "…" : "Verbinden"; color: Theme.accentText; font.family: Theme.fontSans; font.pixelSize: 11; font.weight: Font.DemiBold }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        enabled: !win.netConnecting
                                        onClicked: if (netInput.text.trim().length > 0) win.connectServer(netInput.text)
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        text: "EINGEBUNDENE FREIGABEN"
                        color: Theme.textDim
                        font.family: Theme.fontSans
                        font.pixelSize: 9
                        font.weight: Font.Bold
                        font.letterSpacing: 0.8
                        Layout.leftMargin: 4
                    }

                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 5
                        clip: true
                        model: win.netMounts

                        delegate: Rectangle {
                            required property var modelData
                            width: ListView.view.width
                            height: 44
                            radius: 10
                            color: nmMa.containsMouse ? Theme.surfaceHover : Theme.surface
                            border.color: Theme.borderSubtle
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 10
                                Icon { name: "globe"; size: 14; color: Theme.accent }
                                Text {
                                    text: modelData.name
                                    color: Theme.text
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                    elide: Text.ElideMiddle
                                    Layout.fillWidth: true
                                }
                                Rectangle {
                                    Layout.preferredHeight: 20
                                    Layout.preferredWidth: ntLbl.implicitWidth + 12
                                    radius: 10
                                    color: Theme.bg
                                    border.color: Theme.borderSubtle
                                    border.width: 1
                                    Text { id: ntLbl; anchors.centerIn: parent; text: modelData.kind; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 9 }
                                }
                            }

                            MouseArea {
                                id: nmMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { win.activePane = pane.paneIndex; win.navigatePane(pane.paneIndex, modelData.path, true); }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: win.netMounts.length === 0
                            text: win.netLoading ? "Suche Freigaben …" : "Keine aktiven Netzwerk-Freigaben eingebunden."
                            color: Theme.textDim
                            font.family: Theme.fontSans
                            font.pixelSize: 12
                        }
                    }
                }

                // === FILE LIST / GRID VIEW ===
                ColumnLayout {
                    visible: !pane.isNet
                    anchors.fill: parent
                    spacing: 0

                    // Mini pane path label only in split mode
                    Rectangle {
                        visible: win.splitView
                        Layout.fillWidth: true
                        Layout.preferredHeight: 28
                        color: "transparent"
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 18
                            anchors.rightMargin: 16
                            spacing: 6
                            Icon { name: "folder"; size: 11; color: pane.isActive ? Theme.accent : Theme.textDim }
                            Text {
                                text: pane.panePath.indexOf(win.homeDir) === 0 ? ("~" + pane.panePath.slice(win.homeDir.length)) : pane.panePath
                                color: pane.isActive ? Theme.text : Theme.textDim
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                elide: Text.ElideLeft
                                Layout.fillWidth: true
                            }
                        }
                    }

                    // Column Header (List view)
                    RowLayout {
                        visible: win.viewMode === "list"
                        Layout.fillWidth: true
                        Layout.leftMargin: 28
                        Layout.rightMargin: 28
                        Layout.topMargin: win.splitView ? 4 : 12
                        Layout.bottomMargin: 4
                        spacing: 10
                        Text { text: "NAME"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: 9; font.weight: Font.Bold; font.letterSpacing: 0.8; Layout.fillWidth: true }
                        Text { text: "GRÖSSE"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: 9; font.weight: Font.Bold; font.letterSpacing: 0.8; Layout.preferredWidth: 74; horizontalAlignment: Text.AlignRight }
                        Text { visible: !win.splitView; text: "GEÄNDERT"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: 9; font.weight: Font.Bold; font.letterSpacing: 0.8; Layout.preferredWidth: 106; horizontalAlignment: Text.AlignRight }
                    }

                    Item {
                        visible: win.viewMode === "list"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.leftMargin: 16
                        Layout.rightMargin: 16
                        Layout.bottomMargin: 10

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onPressed: function(mouse) {
                                win.activePane = pane.paneIndex;
                                if (mouse.button === Qt.RightButton) {
                                    var p = mapToItem(rootCard, mouse.x, mouse.y);
                                    win.openContext(p.x, p.y, null);
                                } else {
                                    win.setPaneSelected(pane.paneIndex, null);
                                }
                            }
                        }

                        DropArea {
                            anchors.fill: parent
                            onEntered: win.dropHoverPath = pane.panePath
                            onExited: if (win.dropHoverPath === pane.panePath) win.dropHoverPath = ""
                            onDropped: function(drop) {
                                win.dropHoverPath = "";
                                var u = win.dropUrls(drop);
                                if (u.length > 0) win.dropOnFolder(pane.panePath, u);
                            }
                        }

                    ListView {
                        id: pList
                        anchors.fill: parent
                        spacing: 3
                        clip: true
                        model: win.filteredFor(pane.paneEntries)

                        delegate: Rectangle {
                            id: row
                            required property var modelData
                                                        readonly property bool selected: win.isSelected(pane.paneIndex, modelData.path)
                            width: pList.width

                            height: 36
                            radius: 8
                            color: win.dropHoverPath === modelData.path ? Theme.accentSoft : (selected ? Theme.surfaceActive : (rowMa.containsMouse ? Theme.surface : "transparent"))
                            border.color: win.dropHoverPath === modelData.path ? Theme.accent : (selected ? (pane.isActive ? Theme.accent : Theme.border) : "transparent")
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 10
                                Item {
                                    Layout.preferredWidth: 18
                                    Layout.preferredHeight: 18
                                    Image {
                                        id: listThemeIcon
                                        anchors.fill: parent
                                        source: Quickshell.iconPath(win.themeIconFor(row.modelData), true)
                                        sourceSize.width: 36
                                        sourceSize.height: 36
                                        smooth: true
                                        asynchronous: true
                                        fillMode: Image.PreserveAspectFit
                                        visible: status === Image.Ready
                                    }
                                    Icon {
                                        anchors.centerIn: parent
                                        visible: listThemeIcon.status !== Image.Ready
                                        name: win.iconFor(row.modelData)
                                        size: 14
                                        color: row.modelData.isDir ? Theme.accent : Theme.textMuted
                                    }
                                }
                                Text {
                                    text: row.modelData.name
                                    color: row.selected ? Theme.text : (row.modelData.isDir ? Theme.text : Theme.textMuted)
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                    font.weight: row.modelData.isDir ? Font.Medium : Font.Normal
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Text {
                                    text: win.formatSize(row.modelData.size, row.modelData.isDir)
                                    color: Theme.textDim
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    Layout.preferredWidth: 74
                                    horizontalAlignment: Text.AlignRight
                                }
                                Text {
                                    visible: !win.splitView
                                    text: row.modelData.mtime
                                    color: Theme.textDim
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    Layout.preferredWidth: 106
                                    horizontalAlignment: Text.AlignRight
                                }
                            }

                            Item {
                                id: rowDragProxy
                                width: 1; height: 1
                                Drag.active: rowMa.drag.active
                                Drag.mimeData: ({ "text/uri-list": win.dragUriListFor(pane.paneIndex, row.modelData) })
                                Drag.hotSpot.x: 0
                                Drag.hotSpot.y: 0
                                Drag.supportedActions: Qt.MoveAction
                            }

                            MouseArea {
                                id: rowMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                drag.target: rowDragProxy
                                drag.axis: Drag.XAndYAxis
                                drag.threshold: 8
                                drag.onActiveChanged: {
                                    if (drag.active) {
                                        win.pendingCollapseItem = null;
                                        win.dragWasActive = true;
                                        win.beginDrag(pane.paneIndex, row.modelData);
                                    } else {
                                        rowDragProxy.x = 0;
                                        rowDragProxy.y = 0;
                                    }
                                }
                                onPositionChanged: function(mouse) {
                                    if (win.dragActiveUi) {
                                        var gp = rowMa.mapToItem(rootCard, mouse.x, mouse.y);
                                        win.dragGhostX = gp.x;
                                        win.dragGhostY = gp.y;
                                    }
                                }
                                onPressed: function(mouse) {
                                    win.activePane = pane.paneIndex;
                                    rootCard.forceActiveFocus();
                                    win.dragWasActive = false;
                                    win.pendingCollapseItem = null;
                                    if (mouse.button === Qt.RightButton) {
                                        win.rightClickItem(pane.paneIndex, row.modelData);
                                        var p = rowMa.mapToItem(rootCard, mouse.x, mouse.y);
                                        win.openContext(p.x, p.y, row.modelData);
                                    } else {
                                        var gp = rowMa.mapToItem(rootCard, mouse.x, mouse.y);
                                        win.dragGhostX = gp.x;
                                        win.dragGhostY = gp.y;
                                        var hasMod = ((mouse.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)) !== 0);
                                        if (!hasMod && win.isSelected(pane.paneIndex, row.modelData.path) && win.selectionForPane(pane.paneIndex).length > 1) {
                                            win.pendingCollapseIdx = pane.paneIndex;
                                            win.pendingCollapseItem = row.modelData;
                                        } else {
                                            win.handleItemClick(pane.paneIndex, row.modelData, mouse.modifiers);
                                        }
                                    }
                                }
                                onReleased: function(mouse) {
                                    if (mouse.button === Qt.LeftButton) {
                                        if (win.dragWasActive || win.dragActiveUi) {
                                            win.finishDrag(rowDragProxy);
                                        } else if (win.pendingCollapseItem) {
                                            win.setPaneSelection(win.pendingCollapseIdx, [win.pendingCollapseItem], win.pendingCollapseItem, win.pendingCollapseItem.path);
                                        }
                                    }
                                    win.pendingCollapseItem = null;
                                    win.dragWasActive = false;
                                }
                                onDoubleClicked: function(mouse) {
                                    if (mouse.button === Qt.LeftButton) win.openItem(pane.paneIndex, row.modelData);
                                }
                            }

                            DropArea {
                                anchors.fill: parent
                                enabled: row.modelData.isDir
                                onEntered: if (row.modelData.isDir) win.dropHoverPath = row.modelData.path
                                onExited: if (win.dropHoverPath === row.modelData.path) win.dropHoverPath = ""
                                onDropped: function(drop) {
                                    win.dropHoverPath = "";
                                    var u = win.dropUrls(drop);
                                    if (row.modelData.isDir && u.length > 0) win.dropOnFolder(row.modelData.path, u);
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: pList.count === 0
                            text: pane.paneLoading ? "Lade Ordner …" : (win.searchQuery.length > 0 ? "Keine Treffer." : "Dieser Ordner ist leer.")
                            color: Theme.textDim
                            font.family: Theme.fontSans
                            font.pixelSize: 12
                        }
                    }
                    }

                    Item {
                        visible: win.viewMode === "grid"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.margins: 16

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onPressed: function(mouse) {
                                win.activePane = pane.paneIndex;
                                if (mouse.button === Qt.RightButton) {
                                    var p = mapToItem(rootCard, mouse.x, mouse.y);
                                    win.openContext(p.x, p.y, null);
                                } else {
                                    win.setPaneSelected(pane.paneIndex, null);
                                }
                            }
                        }

                        DropArea {
                            anchors.fill: parent
                            onEntered: win.dropHoverPath = pane.panePath
                            onExited: if (win.dropHoverPath === pane.panePath) win.dropHoverPath = ""
                            onDropped: function(drop) {
                                win.dropHoverPath = "";
                                var u = win.dropUrls(drop);
                                if (u.length > 0) win.dropOnFolder(pane.panePath, u);
                            }
                        }

                    GridView {
                        id: pGrid
                        anchors.fill: parent
                        cellWidth: 118
                        cellHeight: 96
                        clip: true
                        model: win.filteredFor(pane.paneEntries)

                        delegate: Rectangle {
                            id: gCard
                            required property var modelData
                            readonly property bool selected: win.isSelected(pane.paneIndex, modelData.path)
                            width: 108; height: 86; radius: 10
                            color: win.dropHoverPath === modelData.path ? Theme.accentSoft : (selected ? Theme.surfaceActive : (gMa.containsMouse ? Theme.surfaceHover : Theme.surface))
                            border.color: win.dropHoverPath === modelData.path ? Theme.accent : (selected ? (pane.isActive ? Theme.accent : Theme.border) : Theme.borderSubtle)
                            border.width: 1

                            ColumnLayout {
                                anchors.fill: parent; anchors.margins: 10; spacing: 6
                                Item {
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.preferredWidth: 34
                                    Layout.preferredHeight: 34
                                    Image {
                                        id: gridThemeIcon
                                        anchors.fill: parent
                                        source: Quickshell.iconPath(win.themeIconFor(gCard.modelData), true)
                                        sourceSize.width: 68
                                        sourceSize.height: 68
                                        smooth: true
                                        asynchronous: true
                                        fillMode: Image.PreserveAspectFit
                                        visible: status === Image.Ready
                                    }
                                    Icon {
                                        anchors.centerIn: parent
                                        visible: gridThemeIcon.status !== Image.Ready
                                        name: win.iconFor(gCard.modelData)
                                        size: 24
                                        color: gCard.modelData.isDir ? Theme.accent : Theme.textMuted
                                    }
                                }
                                Text {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: gCard.modelData.name
                                    color: Theme.text
                                    font.family: Theme.fontSans
                                    font.pixelSize: 10
                                    elide: Text.ElideMiddle
                                }
                            }

                            Item {
                                id: gridDragProxy
                                width: 1; height: 1
                                Drag.active: gMa.drag.active
                                Drag.mimeData: ({ "text/uri-list": win.dragUriListFor(pane.paneIndex, gCard.modelData) })
                                Drag.hotSpot.x: 0
                                Drag.hotSpot.y: 0
                                Drag.supportedActions: Qt.MoveAction
                            }

                            MouseArea {
                                id: gMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                drag.target: gridDragProxy
                                drag.axis: Drag.XAndYAxis
                                drag.threshold: 8
                                drag.onActiveChanged: {
                                    if (drag.active) {
                                        win.pendingCollapseItem = null;
                                        win.dragWasActive = true;
                                        win.beginDrag(pane.paneIndex, gCard.modelData);
                                    } else {
                                        gridDragProxy.x = 0;
                                        gridDragProxy.y = 0;
                                    }
                                }
                                onPositionChanged: function(mouse) {
                                    if (win.dragActiveUi) {
                                        var gp = gMa.mapToItem(rootCard, mouse.x, mouse.y);
                                        win.dragGhostX = gp.x;
                                        win.dragGhostY = gp.y;
                                    }
                                }
                                onPressed: function(mouse) {
                                    win.activePane = pane.paneIndex;
                                    rootCard.forceActiveFocus();
                                    win.dragWasActive = false;
                                    win.pendingCollapseItem = null;
                                    if (mouse.button === Qt.RightButton) {
                                        win.rightClickItem(pane.paneIndex, gCard.modelData);
                                        var p = gMa.mapToItem(rootCard, mouse.x, mouse.y);
                                        win.openContext(p.x, p.y, gCard.modelData);
                                    } else {
                                        var gp = gMa.mapToItem(rootCard, mouse.x, mouse.y);
                                        win.dragGhostX = gp.x;
                                        win.dragGhostY = gp.y;
                                        var hasMod = ((mouse.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)) !== 0);
                                        if (!hasMod && win.isSelected(pane.paneIndex, gCard.modelData.path) && win.selectionForPane(pane.paneIndex).length > 1) {
                                            win.pendingCollapseIdx = pane.paneIndex;
                                            win.pendingCollapseItem = gCard.modelData;
                                        } else {
                                            win.handleItemClick(pane.paneIndex, gCard.modelData, mouse.modifiers);
                                        }
                                    }
                                }
                                onReleased: function(mouse) {
                                    if (mouse.button === Qt.LeftButton) {
                                        if (win.dragWasActive || win.dragActiveUi) {
                                            win.finishDrag(gridDragProxy);
                                        } else if (win.pendingCollapseItem) {
                                            win.setPaneSelection(win.pendingCollapseIdx, [win.pendingCollapseItem], win.pendingCollapseItem, win.pendingCollapseItem.path);
                                        }
                                    }
                                    win.pendingCollapseItem = null;
                                    win.dragWasActive = false;
                                }
                                onDoubleClicked: function(mouse) {
                                    if (mouse.button === Qt.LeftButton) win.openItem(pane.paneIndex, gCard.modelData);
                                }
                            }

                            DropArea {
                                anchors.fill: parent
                                enabled: gCard.modelData.isDir
                                onEntered: if (gCard.modelData.isDir) win.dropHoverPath = gCard.modelData.path
                                onExited: if (win.dropHoverPath === gCard.modelData.path) win.dropHoverPath = ""
                                onDropped: function(drop) {
                                    win.dropHoverPath = "";
                                    var u = win.dropUrls(drop);
                                    if (gCard.modelData.isDir && u.length > 0) win.dropOnFolder(gCard.modelData.path, u);
                                }
                            }
                        }
                    }
                    }
                }
            }
        }

        // Outer §3.14 rounded card
        Rectangle {
            id: rootCard
            anchors.fill: parent
            radius: 18
            color: Theme.bgGlass
            border.color: Theme.border
            border.width: 1
            clip: true
            focus: true

            Keys.onPressed: function(event) {
                var ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
                var shift = (event.modifiers & Qt.ShiftModifier) !== 0;
                if (win.ctxOpen) {
                    if (event.key === Qt.Key_Escape) win.closeContext();
                    event.accepted = true;
                    return;
                }
                if (win.showProps) {
                    if (event.key === Qt.Key_Escape) win.showProps = false;
                    event.accepted = true;
                    return;
                }
                if (win.showOpenWith) {
                    if (event.key === Qt.Key_Escape) win.showOpenWith = false;
                    event.accepted = true;
                    return;
                }
                if (win.showConflictModal) {
                    if (event.key === Qt.Key_Escape) win.resolveConflict("");
                    event.accepted = true;
                    return;
                }
                if (win.showTrashConfirm) {
                    if (event.key === Qt.Key_Escape) win.showTrashConfirm = false;
                    event.accepted = true;
                    return;
                }
                if (event.key === Qt.Key_Escape) {
                    if (win.showMkdir) win.showMkdir = false;
                    else if (win.showRename) win.showRename = false;
                    else if (win.showNewFile) win.showNewFile = false;
                    else if (win.searchQuery.length > 0) { win.searchQuery = ""; searchInput.text = ""; }
                    else if (win.selectionCount > 1 && win.selectedItem) win.setPaneSelected(win.activePane, win.selectedItem);
                } else if (event.key === Qt.Key_F3 || (event.key === Qt.Key_Backslash && ctrl)) {
                    win.toggleSplit();
                } else if (event.key === Qt.Key_Tab && win.splitView) {
                    win.activePane = win.activePane === 0 ? 1 : 0;
                    event.accepted = true;
                } else if (event.key === Qt.Key_H && ctrl) {
                    win.showHidden = !win.showHidden;
                    win.refreshAll();
                } else if (event.key === Qt.Key_F && ctrl) {
                    searchInput.forceActiveFocus();
                } else if (event.key === Qt.Key_A && ctrl) {
                    win.selectAll();
                    event.accepted = true;
                } else if (event.key === Qt.Key_C && ctrl) {
                    var ci = win.selectedItems();
                    if (ci.length > 0) win.setClip("copy", ci);
                    event.accepted = true;
                } else if (event.key === Qt.Key_X && ctrl) {
                    var xi = win.selectedItems();
                    if (xi.length > 0) win.setClip("cut", xi);
                    event.accepted = true;
                } else if (event.key === Qt.Key_V && ctrl) {
                    win.pasteClipboard();
                    event.accepted = true;
                } else if (event.key === Qt.Key_D && ctrl) {
                    var di = win.selectedItems();
                    if (di.length > 0) win.duplicateItems(di);
                } else if (event.key === Qt.Key_I && ctrl) {
                    var pi = win.selectedItems();
                    if (pi.length > 0) win.showPropertiesMulti(pi);
                } else if (event.key === Qt.Key_N && ctrl && shift) {
                    win.showMkdir = true; win.showRename = false; win.showNewFile = false;
                    mkdirInput.text = ""; Qt.callLater(function() { mkdirInput.forceActiveFocus(); });
                } else if (event.key === Qt.Key_Left && (event.modifiers & Qt.AltModifier)) {
                    win.goBack();
                } else if (event.key === Qt.Key_Right && (event.modifiers & Qt.AltModifier)) {
                    win.goForward();
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    if (win.showMkdir || win.showNewFile || win.showRename) return;
                    if (win.selectedItem) win.openItem(win.activePane, win.selectedItem);
                } else if (event.key === Qt.Key_Delete && shift && win.selectedItem) {
                    var di2 = win.selectedItems();
                    if (di2.length > 0) win.askDeleteItems(di2);
                } else if (event.key === Qt.Key_Backspace) {
                    if (!win.isNetworkActive && win.currentPath !== "/") {
                        var cp = win.currentPath.replace(/\/+$/, "");
                        var ix = cp.lastIndexOf("/");
                        win.navigatePane(win.activePane, ix <= 0 ? "/" : cp.slice(0, ix), true);
                    }
                } else if (event.key === Qt.Key_Down) {
                    win.moveSelection(1, shift);
                    event.accepted = true;
                } else if (event.key === Qt.Key_Up) {
                    win.moveSelection(-1, shift);
                    event.accepted = true;
                } else if (event.key === Qt.Key_F2 && win.selectedItem && win.selectionCount <= 1) {
                    win.beginRename(win.selectedItem);
                } else if (event.key === Qt.Key_Delete && win.selectedItem) {
                    win.askTrashSelection();
                } else if (event.key === Qt.Key_F5) {
                    win.refreshAll();
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.margins: 1
                spacing: 0

                // Left Sidebar (§3.14, responsive width)
                Rectangle {
                    Layout.preferredWidth: win.isVeryNarrow ? 156 : (win.isNarrow ? 176 : 214)
                    Layout.fillHeight: true
                    radius: 17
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
                            Icon { name: "folder"; size: 15; color: Theme.accent }
                            Text { text: "Dateien"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: 14; font.weight: Font.DemiBold }
                        }

                        Text { text: "ORTE"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: 9; font.weight: Font.Bold; font.letterSpacing: 0.9; Layout.leftMargin: 10 }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Repeater {
                                model: win.places
                                Rectangle {
                                    id: pItem
                                    required property var modelData
                                    readonly property bool active: win.currentPath === modelData.path
                                    Layout.fillWidth: true; Layout.preferredHeight: 30; radius: 8
                                    color: win.dropHoverPath === modelData.path ? Theme.accentSoft : (active ? Theme.surfaceActive : (pMa.containsMouse ? Theme.surface : "transparent"))
                                    border.color: win.dropHoverPath === modelData.path ? Theme.accent : (active ? Theme.border : "transparent"); border.width: 1
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 9
                                        Icon { name: pItem.modelData.icon; size: 13; color: pItem.active ? Theme.accent : Theme.textMuted }
                                        Text { text: pItem.modelData.label; color: pItem.active ? Theme.text : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: 12; font.weight: pItem.active ? Font.DemiBold : Font.Medium; Layout.fillWidth: true }
                                    }
                                    MouseArea { id: pMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.navigatePane(win.activePane, pItem.modelData.path, true) }
                                    DropArea {
                                        anchors.fill: parent
                                        onEntered: win.dropHoverPath = pItem.modelData.path
                                        onExited: if (win.dropHoverPath === pItem.modelData.path) win.dropHoverPath = ""
                                        onDropped: function(drop) {
                                            win.dropHoverPath = "";
                                            var u = win.dropUrls(drop);
                                            if (u.length > 0) win.dropOnFolder(pItem.modelData.path, u);
                                        }
                                    }
                                }
                            }
                        }

                        Text { text: "SYSTEM"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: 9; font.weight: Font.Bold; font.letterSpacing: 0.9; Layout.leftMargin: 10; Layout.topMargin: 8 }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Repeater {
                                model: win.systemPlaces
                                Rectangle {
                                    id: sItem
                                    required property var modelData
                                    readonly property bool active: win.currentPath === modelData.path
                                    readonly property bool droppable: modelData.path !== win.trashDir && modelData.path !== "network://"
                                    Layout.fillWidth: true; Layout.preferredHeight: 30; radius: 8
                                    color: (sItem.droppable && win.dropHoverPath === modelData.path) ? Theme.accentSoft : (active ? Theme.surfaceActive : (sMa.containsMouse ? Theme.surface : "transparent"))
                                    border.color: (sItem.droppable && win.dropHoverPath === modelData.path) ? Theme.accent : (active ? Theme.border : "transparent"); border.width: 1
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 9
                                        Icon { name: sItem.modelData.icon; size: 13; color: sItem.active ? Theme.accent : Theme.textMuted }
                                        Text { text: sItem.modelData.label; color: sItem.active ? Theme.text : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: 12; font.weight: sItem.active ? Font.DemiBold : Font.Medium; Layout.fillWidth: true }
                                    }
                                    MouseArea {
                                        id: sMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        onClicked: function(mouse) {
                                            if (mouse.button === Qt.RightButton) {
                                                if (sItem.modelData.id === "trash") {
                                                    var sp = sMa.mapToItem(rootCard, mouse.x, mouse.y);
                                                    win.openTrashSidebarContext(sp.x, sp.y);
                                                }
                                            } else {
                                                win.navigatePane(win.activePane, sItem.modelData.path, true);
                                            }
                                        }
                                    }
                                    DropArea {
                                        anchors.fill: parent
                                        enabled: sItem.droppable
                                        onEntered: if (sItem.droppable) win.dropHoverPath = sItem.modelData.path
                                        onExited: if (win.dropHoverPath === sItem.modelData.path) win.dropHoverPath = ""
                                        onDropped: function(drop) {
                                            win.dropHoverPath = "";
                                            var u = win.dropUrls(drop);
                                            if (u.length > 0) win.dropOnFolder(sItem.modelData.path, u);
                                        }
                                    }
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }

                        Rectangle {
                            Layout.fillWidth: true; implicitHeight: 62; radius: 10
                            color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                            ColumnLayout {
                                anchors.fill: parent; anchors.margins: 10; spacing: 7
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 6
                                    Icon { name: win.showHidden ? "eye" : "eye-off"; size: 12; color: win.showHidden ? Theme.accent : Theme.textDim }
                                    Text { text: "Versteckte"; color: win.showHidden ? Theme.text : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: 10; Layout.fillWidth: true }
                                    Rectangle {
                                        width: 28; height: 15; radius: 8
                                        color: win.showHidden ? Theme.accent : Theme.bg
                                        border.color: win.showHidden ? Theme.accent : Theme.border; border.width: 1
                                        Rectangle { width: 11; height: 11; radius: 6; y: 2; x: win.showHidden ? 15 : 2; color: win.showHidden ? Theme.accentText : Theme.textDim }
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { win.showHidden = !win.showHidden; win.refreshAll(); } }
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: "Btrfs /"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: 10; Layout.fillWidth: true }
                                    Text { text: win.diskUsage; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 9 }
                                }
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
                            anchors.leftMargin: 18
                            anchors.rightMargin: 14
                            spacing: 8

                            Rectangle {
                                Layout.preferredWidth: 26; Layout.preferredHeight: 26; radius: 7
                                color: backMa.containsMouse && win.canGoBack ? Theme.surfaceHover : Theme.surface
                                border.color: Theme.border; border.width: 1; opacity: win.canGoBack ? 1.0 : 0.4
                                Icon { anchors.centerIn: parent; name: "chevron-left"; size: 13; color: Theme.textMuted }
                                MouseArea { id: backMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; enabled: win.canGoBack; onClicked: win.goBack() }
                            }

                            Rectangle {
                                Layout.preferredWidth: 26; Layout.preferredHeight: 26; radius: 7
                                color: fwdMa.containsMouse && win.canGoFwd ? Theme.surfaceHover : Theme.surface
                                border.color: Theme.border; border.width: 1; opacity: win.canGoFwd ? 1.0 : 0.4
                                Icon { anchors.centerIn: parent; name: "chevron-right"; size: 13; color: Theme.textMuted }
                                MouseArea { id: fwdMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; enabled: win.canGoFwd; onClicked: win.goForward() }
                            }

                            // Responsive Breadcrumbs (never push header buttons off-screen)
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 48
                                clip: true
                                spacing: 4
                                Repeater {
                                    model: win.isVeryNarrow ? win.breadcrumbsFor(win.currentPath).slice(-1) : (win.isNarrow ? win.breadcrumbsFor(win.currentPath).slice(-2) : win.breadcrumbsFor(win.currentPath))
                                    RowLayout {
                                        required property var modelData
                                        required property int index
                                        readonly property int total: win.isVeryNarrow ? 1 : Math.min(win.isNarrow ? 2 : 4, win.breadcrumbsFor(win.currentPath).length)
                                        spacing: 4
                                        Text { visible: index > 0; text: "›"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: 13 }
                                        Text {
                                            text: modelData.label
                                            color: index === total - 1 ? Theme.text : Theme.textMuted
                                            font.family: Theme.fontSans
                                            font.pixelSize: 13
                                            font.weight: index === total - 1 ? Font.DemiBold : Font.Normal
                                            elide: Text.ElideRight
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.navigatePane(win.activePane, modelData.path, true) }
                                        }
                                    }
                                }
                                Item { Layout.fillWidth: true }
                            }

                            Rectangle {
                                visible: !win.isNetworkActive && !win.isVeryNarrow
                                Layout.preferredWidth: win.isNarrow ? 104 : 150; Layout.preferredHeight: 28; radius: 8
                                color: Theme.surface; border.color: searchInput.activeFocus ? Theme.accent : Theme.border; border.width: 1
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 6
                                    Icon { name: "search"; size: 12; color: Theme.textDim }
                                    TextInput {
                                        id: searchInput; Layout.fillWidth: true; color: Theme.text
                                        font.family: Theme.fontSans; font.pixelSize: 11; clip: true
                                        onTextChanged: win.searchQuery = text
                                        Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; text: "Filtern …"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: 11; visible: searchInput.text.length === 0 }
                                    }
                                }
                            }

                            // View toggle (List / Grid)
                            Rectangle {
                                visible: !win.isNetworkActive
                                Layout.preferredWidth: 54; Layout.preferredHeight: 28; radius: 8
                                color: Theme.surface; border.color: Theme.border; border.width: 1
                                RowLayout {
                                    anchors.fill: parent; anchors.margins: 2; spacing: 2
                                    Rectangle {
                                        Layout.fillWidth: true; Layout.fillHeight: true; radius: 6
                                        color: win.viewMode === "list" ? Theme.accentSoft : "transparent"
                                        Icon { anchors.centerIn: parent; name: "list"; size: 12; color: win.viewMode === "list" ? Theme.accent : Theme.textDim }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.viewMode = "list" }
                                    }
                                    Rectangle {
                                        Layout.fillWidth: true; Layout.fillHeight: true; radius: 6
                                        color: win.viewMode === "grid" ? Theme.accentSoft : "transparent"
                                        Icon { anchors.centerIn: parent; name: "grid"; size: 12; color: win.viewMode === "grid" ? Theme.accent : Theme.textDim }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.viewMode = "grid" }
                                    }
                                }
                            }

                            // Split-view (2 panes) toggle
                            Rectangle {
                                Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 8
                                color: win.splitView ? Theme.accentSoft : (splitMa.containsMouse ? Theme.surfaceHover : Theme.surface)
                                border.color: win.splitView ? Theme.accent : Theme.border; border.width: 1
                                Icon { anchors.centerIn: parent; name: "columns"; size: 13; color: win.splitView ? Theme.accent : Theme.textMuted }
                                MouseArea { id: splitMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.toggleSplit() }
                            }

                            // New Folder (collapses to icon-only on narrow half-screen tiling)
                            Rectangle {
                                visible: !win.isNetworkActive
                                Layout.preferredHeight: 28; Layout.preferredWidth: win.isNarrow ? 28 : 82; radius: 8
                                color: win.showMkdir ? Theme.surfaceActive : Theme.accent
                                RowLayout {
                                    anchors.centerIn: parent; spacing: 4
                                    Icon { name: "plus"; size: 12; color: win.showMkdir ? Theme.text : Theme.accentText }
                                    Text { visible: !win.isNarrow; text: "Ordner"; color: win.showMkdir ? Theme.text : Theme.accentText; font.family: Theme.fontSans; font.pixelSize: 11; font.weight: Font.DemiBold }
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: { win.showMkdir = !win.showMkdir; win.showRename = false; win.showNewFile = false; if (win.showMkdir) { mkdirInput.text = ""; Qt.callLater(function() { mkdirInput.forceActiveFocus(); }); } }
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 8
                                color: refMa.containsMouse ? Theme.surfaceHover : Theme.surface
                                border.color: Theme.border; border.width: 1
                                Icon { anchors.centerIn: parent; name: "refresh"; size: 12; color: Theme.textMuted }
                                MouseArea { id: refMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.refreshAll() }
                            }

                            // Circular close button flush right (§3.14)
                            Rectangle {
                                Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 14
                                color: closeMa.containsMouse ? Theme.surfaceHover : "transparent"
                                Icon { anchors.centerIn: parent; name: "close"; size: 14; color: Theme.textMuted }
                                MouseArea { id: closeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Qt.quit() }
                            }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                    // Feedback Banner
                    Rectangle {
                        visible: win.statusMsg.length > 0
                        Layout.fillWidth: true; Layout.leftMargin: 16; Layout.rightMargin: 16; Layout.topMargin: 8
                        implicitHeight: 30; radius: 8
                        color: win.statusIsError ? "#22cf6a62" : Theme.accentSoft
                        border.color: win.statusIsError ? Theme.danger : Theme.accent; border.width: 1
                        Text { anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; verticalAlignment: Text.AlignVCenter; text: win.statusMsg; color: win.statusIsError ? Theme.danger : Theme.accent; font.family: Theme.fontSans; font.pixelSize: 11; elide: Text.ElideRight }
                    }

                    // Inline New Folder
                    Rectangle {
                        visible: win.showMkdir && !win.isNetworkActive
                        Layout.fillWidth: true; Layout.leftMargin: 16; Layout.rightMargin: 16; Layout.topMargin: 8
                        implicitHeight: 44; radius: 10
                        color: Theme.surface; border.color: Theme.accent; border.width: 1
                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 8; spacing: 8
                            TextInput {
                                id: mkdirInput; Layout.fillWidth: true; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: 12; clip: true
                                onAccepted: if (text.trim().length > 0) win.runOp("mkdir", win.currentPath.replace(/\/+$/, "") + "/" + text.trim(), "")
                                Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; text: "Neuer Ordnername …"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: 11; visible: mkdirInput.text.length === 0 }
                            }
                            Rectangle {
                                Layout.preferredHeight: 28; Layout.preferredWidth: 76; radius: 7; color: Theme.accent
                                Text { anchors.centerIn: parent; text: "Erstellen"; color: Theme.accentText; font.family: Theme.fontSans; font.pixelSize: 11; font.weight: Font.DemiBold }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (mkdirInput.text.trim().length > 0) win.runOp("mkdir", win.currentPath.replace(/\/+$/, "") + "/" + mkdirInput.text.trim(), "") }
                            }
                        }
                    }

                    // Inline New File
                    Rectangle {
                        visible: win.showNewFile && !win.isNetworkActive
                        Layout.fillWidth: true; Layout.leftMargin: 16; Layout.rightMargin: 16; Layout.topMargin: 8
                        implicitHeight: 44; radius: 10
                        color: Theme.surface; border.color: Theme.accent; border.width: 1
                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 8; spacing: 8
                            TextInput {
                                id: newFileInput; Layout.fillWidth: true; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: 12; clip: true
                                onAccepted: if (text.trim().length > 0) win.runOp("touch", win.currentPath + "/" + text.trim(), "")
                                Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; text: "Neuer Dateiname …"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: 11; visible: newFileInput.text.length === 0 }
                            }
                            Rectangle {
                                Layout.preferredHeight: 28; Layout.preferredWidth: 76; radius: 7; color: Theme.accent
                                Text { anchors.centerIn: parent; text: "Erstellen"; color: Theme.accentText; font.family: Theme.fontSans; font.pixelSize: 11; font.weight: Font.DemiBold }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (newFileInput.text.trim().length > 0) win.runOp("touch", win.currentPath + "/" + newFileInput.text.trim(), "") }
                            }
                        }
                    }

                    // Inline Rename
                    Rectangle {
                        visible: win.showRename && win.selectedItem !== null && !win.isNetworkActive
                        Layout.fillWidth: true; Layout.leftMargin: 16; Layout.rightMargin: 16; Layout.topMargin: 8
                        implicitHeight: 44; radius: 10
                        color: Theme.surface; border.color: Theme.gold; border.width: 1
                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 8; spacing: 8
                            TextInput {
                                id: renameInput; Layout.fillWidth: true; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: 12; clip: true
                                onAccepted: if (win.selectedItem && text.trim().length > 0) win.runOp("rename", win.selectedItem.path, win.currentPath + "/" + text.trim())
                            }
                            Rectangle {
                                Layout.preferredHeight: 28; Layout.preferredWidth: 88; radius: 7; color: Theme.gold
                                Text { anchors.centerIn: parent; text: "Umbenennen"; color: Theme.accentText; font.family: Theme.fontSans; font.pixelSize: 11; font.weight: Font.DemiBold }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (win.selectedItem && renameInput.text.trim().length > 0) win.runOp("rename", win.selectedItem.path, win.currentPath + "/" + renameInput.text.trim()) }
                            }
                        }
                    }

                    // Dual-pane container
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 0

                        FilePane {
                            paneIndex: 0
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                        }

                        Rectangle {
                            visible: win.splitView
                            Layout.preferredWidth: 1
                            Layout.fillHeight: true
                            color: Theme.borderSubtle
                        }

                        FilePane {
                            visible: win.splitView
                            paneIndex: 1
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                        }
                    }

                    // Bottom Status / Action Bar
                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 42

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 18
                            anchors.rightMargin: 14
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                text: win.isNetworkActive
                                      ? (win.netMounts.length + " Netzwerk-Freigabe(n)")
                                      : (win.selectionCount > 1
                                         ? (win.selectionCount + " Elemente ausgewählt")
                                         : (win.selectedItem
                                            ? (win.selectedItem.name + (win.selectedItem.isDir ? "  ·  Ordner" : ("  ·  " + win.formatSize(win.selectedItem.size, false))))
                                            : (win.filteredFor(win.activePane === 0 ? win.p0Entries : win.p1Entries).length + " Element(e)" + (win.splitView ? ("  ·  Fenster " + (win.activePane + 1)) : ""))))
                                color: Theme.textMuted
                                font.family: Theme.fontSans
                                font.pixelSize: 11
                                elide: Text.ElideMiddle
                            }

                            // Copy to other pane (split mode)
                            Rectangle {
                                visible: win.splitView && win.selectionCount > 0 && !win.isNetworkActive && !win.isTrashView && win.otherPath !== "network://"
                                Layout.preferredHeight: 26; Layout.preferredWidth: 96; radius: 7
                                color: Theme.accentSoft; border.color: Theme.accent; border.width: 1
                                Text { anchors.centerIn: parent; text: win.activePane === 0 ? "Kopieren →" : "← Kopieren"; color: Theme.accent; font.family: Theme.fontSans; font.pixelSize: 10; font.weight: Font.DemiBold }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.runBatch("paste", { op: "paste", mode: "copy", paths: win.selectedItems().map(function(x) { return x.path; }), dest: win.otherPath }) }
                            }

                            Rectangle {
                                visible: win.selectionCount === 1 && !win.isNetworkActive && !win.isTrashView
                                Layout.preferredHeight: 26; Layout.preferredWidth: 64; radius: 7
                                color: Theme.surface; border.color: Theme.border; border.width: 1
                                Text { anchors.centerIn: parent; text: "Öffnen"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: 10; font.weight: Font.Medium }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.openItem(win.activePane, win.selectedItem) }
                            }

                            Rectangle {
                                visible: win.selectionCount === 1 && !win.isNetworkActive && !win.isTrashView
                                Layout.preferredHeight: 26; Layout.preferredWidth: 84; radius: 7
                                color: Theme.surface; border.color: Theme.border; border.width: 1
                                Text { anchors.centerIn: parent; text: "Umbenennen"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: 10; font.weight: Font.Medium }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.beginRename(win.selectedItem) }
                            }

                            Rectangle {
                                visible: !win.isNetworkActive && !win.isTrashView
                                Layout.preferredHeight: 26; Layout.preferredWidth: 74; radius: 7
                                color: Theme.surface; border.color: Theme.border; border.width: 1
                                Text { anchors.centerIn: parent; text: "Terminal"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: 10; font.weight: Font.Medium }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Quickshell.execDetached(["kitty", "--directory", win.currentPath]) }
                            }

                            Rectangle {
                                visible: win.isTrashView && win.selectionCount > 0
                                Layout.preferredHeight: 26; Layout.preferredWidth: 104; radius: 7
                                color: restoreMa.containsMouse ? Theme.surfaceHover : Theme.surface
                                border.color: Theme.border; border.width: 1
                                Text { anchors.centerIn: parent; text: "Wiederherstellen"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: 10; font.weight: Font.Medium }
                                MouseArea { id: restoreMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.restoreItems(win.selectedItems()) }
                            }

                            Rectangle {
                                visible: win.isTrashView && win.selectionCount > 0
                                Layout.preferredHeight: 26; Layout.preferredWidth: 74; radius: 7
                                color: delMa.containsMouse ? Theme.dangerSoft : Theme.surface
                                border.color: delMa.containsMouse ? Theme.danger : Theme.border; border.width: 1
                                Text { anchors.centerIn: parent; text: "Löschen"; color: delMa.containsMouse ? Theme.danger : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: 10; font.weight: Font.Medium }
                                MouseArea { id: delMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.askTrashSelection() }
                            }

                            Rectangle {
                                visible: win.isTrashView
                                Layout.preferredHeight: 26; Layout.preferredWidth: 70; radius: 7
                                color: emptyMa.containsMouse ? Theme.danger : Theme.dangerSoft
                                border.color: Theme.danger; border.width: 1
                                Text { anchors.centerIn: parent; text: "Leeren"; color: emptyMa.containsMouse ? Theme.bg : Theme.danger; font.family: Theme.fontSans; font.pixelSize: 10; font.weight: Font.DemiBold }
                                MouseArea { id: emptyMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.askEmptyTrash() }
                            }

                            Rectangle {
                                visible: win.selectionCount > 0 && !win.isNetworkActive && !win.isTrashView
                                Layout.preferredHeight: 26; Layout.preferredWidth: 78; radius: 7
                                color: trashMa.containsMouse ? Theme.dangerSoft : Theme.surface
                                border.color: trashMa.containsMouse ? Theme.danger : Theme.border; border.width: 1
                                Text { anchors.centerIn: parent; text: "Papierkorb"; color: trashMa.containsMouse ? Theme.danger : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: 10; font.weight: Font.Medium }
                                MouseArea { id: trashMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.askTrashSelection() }
                            }
                        }
                    }
                }
            }

            // Context menu backdrop (click outside closes it)
            Item {
                visible: win.ctxOpen
                anchors.fill: parent
                z: 55
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                    onPressed: win.closeContext()
                }
            }

            // Context menu (§3.14 card)
            Rectangle {
                visible: win.ctxOpen
                z: 60
                x: win.ctxX
                y: win.ctxY
                width: win.ctxW
                height: ctxCol.implicitHeight + 12
                radius: 12
                color: Theme.surface
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    id: ctxCol
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 0

                    Repeater {
                        model: win.ctxEntries
                        Rectangle {
                            id: ctxRow
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: ctxRow.modelData.sep ? 9 : 30
                            color: "transparent"

                            Rectangle {
                                visible: !!ctxRow.modelData.sep
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: 6
                                anchors.rightMargin: 6
                                height: 1
                                color: Theme.borderSubtle
                            }

                            Rectangle {
                                visible: !ctxRow.modelData.sep
                                anchors.fill: parent
                                anchors.topMargin: 1
                                anchors.bottomMargin: 1
                                radius: 7
                                color: !ctxRow.modelData.disabled && ctxMa.containsMouse
                                       ? (ctxRow.modelData.danger ? Theme.dangerSoft : Theme.surfaceHover)
                                       : "transparent"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 9
                                    Icon {
                                        name: ctxRow.modelData.icon || "file"
                                        size: 13
                                        color: ctxRow.modelData.disabled ? Theme.textDim : (ctxRow.modelData.danger ? Theme.danger : Theme.accent)
                                    }
                                    Text {
                                        text: ctxRow.modelData.label || ""
                                        color: ctxRow.modelData.disabled ? Theme.textDim : (ctxRow.modelData.danger ? Theme.danger : Theme.text)
                                        font.family: Theme.fontSans
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        visible: (ctxRow.modelData.shortcut || "").length > 0
                                        text: ctxRow.modelData.shortcut || ""
                                        color: Theme.textDim
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                    }
                                }

                                MouseArea {
                                    id: ctxMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    enabled: !ctxRow.modelData.disabled
                                    onClicked: win.contextAction(ctxRow.modelData.id)
                                }
                            }
                        }
                    }
                }
            }

            // Properties backdrop
            Rectangle {
                visible: win.showProps
                anchors.fill: parent
                z: 65
                color: "#66000000"
                MouseArea { anchors.fill: parent; onClicked: win.showProps = false }
            }

            // Properties dialog
            Rectangle {
                visible: win.showProps
                z: 66
                anchors.centerIn: parent
                width: Math.min(460, rootCard.width - 48)
                height: propsCol.implicitHeight + 24
                radius: 16
                color: Theme.bgGlass
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    id: propsCol
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 6
                        Layout.rightMargin: 2
                        spacing: 8
                        Icon { name: "info"; size: 15; color: Theme.accent }
                        Text { text: "Eigenschaften"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: 14; font.weight: Font.DemiBold; Layout.fillWidth: true }
                        Rectangle {
                            width: 26; height: 26; radius: 13
                            color: pCloseMa.containsMouse ? Theme.surfaceHover : "transparent"
                            Icon { anchors.centerIn: parent; name: "close"; size: 13; color: Theme.textMuted }
                            MouseArea { id: pCloseMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.showProps = false }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                    Text {
                        visible: win.propsLoading
                        text: "Lade Eigenschaften …"
                        color: Theme.textDim
                        font.family: Theme.fontSans
                        font.pixelSize: 11
                        Layout.leftMargin: 6
                    }

                    Repeater {
                        model: win.propsRows
                        RowLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.leftMargin: 6
                            Layout.rightMargin: 6
                            spacing: 10
                            Text {
                                text: modelData.label
                                color: Theme.textDim
                                font.family: Theme.fontSans
                                font.pixelSize: 11
                                Layout.preferredWidth: 86
                                Layout.alignment: Qt.AlignTop
                            }
                            Text {
                                text: modelData.value
                                color: Theme.text
                                font.family: Theme.fontSans
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                wrapMode: Text.WrapAnywhere
                                Layout.fillWidth: true
                            }
                        }
                    }

                    Rectangle {
                        visible: !win.propsLoading && win.propsRows.length === 0
                        Layout.fillWidth: true
                        Layout.preferredHeight: 40
                        radius: 9
                        color: Theme.surface
                        border.color: Theme.borderSubtle
                        border.width: 1
                        Text { anchors.centerIn: parent; text: "Keine Eigenschaften verfügbar."; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: 11 }
                    }

                    Rectangle {
                        Layout.alignment: Qt.AlignRight
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: 86
                        radius: 8
                        color: pOkMa.containsMouse ? Theme.surfaceHover : Theme.surface
                        border.color: Theme.border
                        border.width: 1
                        Text { anchors.centerIn: parent; text: "Schließen"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: 11; font.weight: Font.Medium }
                        MouseArea { id: pOkMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.showProps = false }
                    }
                }
            }

            // Open with backdrop
            Rectangle {
                visible: win.showOpenWith
                anchors.fill: parent
                z: 70
                color: "#66000000"
                MouseArea { anchors.fill: parent; onClicked: win.showOpenWith = false }
            }

            // Open with dialog
            Rectangle {
                visible: win.showOpenWith
                z: 71
                anchors.centerIn: parent
                width: Math.min(400, rootCard.width - 48)
                height: Math.min(440, rootCard.height - 60, owCol.implicitHeight + 24)
                radius: 16
                color: Theme.bgGlass
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    id: owCol
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 6
                        Layout.rightMargin: 2
                        spacing: 8
                        Icon { name: "grid"; size: 15; color: Theme.accent }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1
                            Text { text: "Öffnen mit"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: 14; font.weight: Font.DemiBold }
                            Text { text: win.openWithName; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 9; elide: Text.ElideMiddle; Layout.fillWidth: true }
                        }
                        Rectangle {
                            width: 26; height: 26; radius: 13
                            color: owCloseMa.containsMouse ? Theme.surfaceHover : "transparent"
                            Icon { anchors.centerIn: parent; name: "close"; size: 13; color: Theme.textMuted }
                            MouseArea { id: owCloseMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.showOpenWith = false }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                    Text {
                        visible: win.openWithLoading
                        text: "Suche Anwendungen …"
                        color: Theme.textDim
                        font.family: Theme.fontSans
                        font.pixelSize: 11
                        Layout.leftMargin: 6
                    }

                    Flickable {
                        visible: win.openWithApps.length > 0
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.min(260, Math.max(36, win.openWithApps.length * 35))
                        clip: true
                        contentWidth: width
                        contentHeight: owApps.implicitHeight

                        ColumnLayout {
                            id: owApps
                            width: parent.width
                            spacing: 3
                            Repeater {
                                model: win.openWithApps
                                Rectangle {
                                    id: appRow
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 32
                                    radius: 8
                                    color: appMa.containsMouse ? Theme.surfaceHover : Theme.surface
                                    border.color: Theme.borderSubtle
                                    border.width: 1
                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        spacing: 9
                                        Icon { name: "grid"; size: 13; color: Theme.accent }
                                        Text {
                                            text: appRow.modelData.name
                                            color: Theme.text
                                            font.family: Theme.fontSans
                                            font.pixelSize: 11
                                            font.weight: Font.Medium
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                    }
                                    MouseArea { id: appMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.launchWithApp(appRow.modelData) }
                                }
                            }
                        }
                    }

                    Text {
                        visible: !win.openWithLoading && win.openWithApps.length === 0
                        text: "Keine passende Anwendung gefunden. Öffne die Datei mit der Standard-Anwendung."
                        color: Theme.textDim
                        font.family: Theme.fontSans
                        font.pixelSize: 11
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                        Layout.leftMargin: 6
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Text { text: win.openWithMime; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 9; Layout.fillWidth: true; elide: Text.ElideMiddle }
                        Rectangle {
                            Layout.preferredHeight: 28
                            Layout.preferredWidth: 112
                            radius: 8
                            color: owDefaultMa.containsMouse ? Theme.surfaceHover : Theme.surface
                            border.color: Theme.border
                            border.width: 1
                            Text { anchors.centerIn: parent; text: "Standard-App"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: 11; font.weight: Font.Medium }
                            MouseArea {
                                id: owDefaultMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { win.showOpenWith = false; if (win.openWithPath.length > 0) Quickshell.execDetached(["xdg-open", win.openWithPath]); }
                            }
                        }
                    }
                }
            }

            // Trash confirmation backdrop
            Rectangle {
                visible: win.showTrashConfirm
                anchors.fill: parent
                z: 75
                color: "#66000000"
                MouseArea { anchors.fill: parent; onClicked: win.showTrashConfirm = false }
            }

            // Trash confirmation dialog
            Rectangle {
                visible: win.showTrashConfirm
                z: 76
                anchors.centerIn: parent
                width: Math.min(400, rootCard.width - 48)
                height: trashCol.implicitHeight + 24
                radius: 16
                color: Theme.bgGlass
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    id: trashCol
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 6
                        Layout.rightMargin: 2
                        spacing: 8
                        Icon { name: "trash"; size: 15; color: Theme.danger }
                        Text { text: win.trashAction === "empty" ? "Papierkorb leeren" : (win.trashAction === "delete" ? "Endgültig löschen" : "In den Papierkorb"); color: Theme.text; font.family: Theme.fontSans; font.pixelSize: 14; font.weight: Font.DemiBold; Layout.fillWidth: true }
                        Rectangle {
                            width: 26; height: 26; radius: 13
                            color: trCloseMa.containsMouse ? Theme.surfaceHover : "transparent"
                            Icon { anchors.centerIn: parent; name: "close"; size: 13; color: Theme.textMuted }
                            MouseArea { id: trCloseMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.showTrashConfirm = false }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                    Text {
                        Layout.fillWidth: true
                        Layout.leftMargin: 6
                        Layout.rightMargin: 6
                        text: win.trashHint.length > 0
                              ? (win.trashHint + "\n\n" + (win.trashTargets.length > 1
                                 ? (win.trashTargets.length + " Elemente werden endgültig gelöscht.")
                                 : ("„" + (win.trashTargets.length === 1 ? win.trashTargets[0].name : "Element") + "“ wird endgültig gelöscht.")))
                              : (win.trashAction === "empty"
                              ? "Alle Elemente im Papierkorb werden endgültig gelöscht. Das kann nicht rückgängig gemacht werden."
                              : (win.trashAction === "delete"
                                 ? (win.trashTargets.length > 1
                                    ? (win.trashTargets.length + " Elemente werden endgültig gelöscht. Das kann nicht rückgängig gemacht werden.")
                                    : ("„" + (win.trashTargets.length === 1 ? win.trashTargets[0].name : "Element") + "“ wird endgültig gelöscht. Das kann nicht rückgängig gemacht werden."))
                                 : (win.trashTargets.length > 1
                                    ? (win.trashTargets.length + " Elemente werden in den Papierkorb verschoben. Du kannst sie im Papierkorb wiederherstellen.")
                                    : (win.trashTargets.length === 1
                                       ? ("„" + win.trashTargets[0].name + "“ wird in den Papierkorb verschoben. Du kannst es im Papierkorb wiederherstellen.")
                                       : "Wird in den Papierkorb verschoben."))))
                        color: Theme.textMuted
                        font.family: Theme.fontSans
                        font.pixelSize: 11
                        wrapMode: Text.WordWrap
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 2
                        spacing: 8
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: 96
                            radius: 8
                            color: trCancelMa.containsMouse ? Theme.surfaceHover : Theme.surface
                            border.color: Theme.border
                            border.width: 1
                            Text { anchors.centerIn: parent; text: "Abbrechen"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: 11; font.weight: Font.Medium }
                            MouseArea { id: trCancelMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.showTrashConfirm = false }
                        }
                        Rectangle {
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: 148
                            radius: 8
                            color: trOkMa.containsMouse ? Qt.darker(Theme.danger, 1.15) : Theme.danger
                            Text { anchors.centerIn: parent; text: win.trashAction === "empty" ? "Leeren" : (win.trashAction === "delete" ? "Endgültig löschen" : "In den Papierkorb"); color: Theme.bg; font.family: Theme.fontSans; font.pixelSize: 11; font.weight: Font.DemiBold }
                            MouseArea { id: trOkMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.confirmTrashAction() }
                        }
                    }
                }
            }
            // Visible floating drag ghost badge (§3.14)
            Rectangle {
                visible: win.dragActiveUi && win.dragLabel.length > 0
                z: 95
                x: Math.max(8, Math.min(win.dragGhostX + 14, rootCard.width - width - 8))
                y: Math.max(8, Math.min(win.dragGhostY + 12, rootCard.height - height - 8))
                width: dragGhostRow.implicitWidth + 20
                height: 30
                radius: 10
                color: Theme.accentSoft
                border.color: Theme.accent
                border.width: 1
                opacity: 0.95
                RowLayout {
                    id: dragGhostRow
                    anchors.centerIn: parent
                    spacing: 7
                    Icon { name: win.dragPaths.length > 1 ? "copy" : "file"; size: 13; color: Theme.accent }
                    Text {
                        text: win.dragLabel
                        color: Theme.text
                        font.family: Theme.fontSans
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        elide: Text.ElideMiddle
                        Layout.maximumWidth: 220
                    }
                }
            }

            // Floating operation progress pill (§3.14)
            Rectangle {
                visible: win.opProgressActive
                z: 65
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 44
                width: Math.min(420, rootCard.width - 48)
                height: progCol.implicitHeight + 18
                radius: 12
                color: Theme.bgGlass
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    id: progCol
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Text {
                            text: win.opProgressLabel
                            color: Theme.text
                            font.family: Theme.fontSans
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }
                        Text {
                            Layout.fillWidth: true
                            text: win.opProgressItem
                            color: Theme.textMuted
                            font.family: Theme.fontSans
                            font.pixelSize: 11
                            elide: Text.ElideMiddle
                        }
                        Text {
                            text: win.opProgressPct >= 0 ? (win.opProgressPct + "%") : ""
                            color: Theme.accent
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 5
                        radius: 3
                        color: Theme.surface
                        clip: true

                        Rectangle {
                            height: parent.height
                            radius: 3
                            color: Theme.accent
                            width: win.opProgressPct >= 0
                                   ? Math.max(4, parent.width * Math.min(1, Math.max(0, win.opProgressPct / 100)))
                                   : parent.width * 0.32
                            x: {
                                if (win.opProgressPct >= 0) return 0;
                                return progAnim.offset * (parent.width - width);
                            }
                            Behavior on width { enabled: win.opProgressPct >= 0; NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
                            Item {
                                id: progAnim
                                property real offset: 0
                                SequentialAnimation on offset {
                                    running: win.opProgressActive && win.opProgressPct < 0
                                    loops: Animation.Infinite
                                    NumberAnimation { from: 0; to: 1; duration: 900; easing.type: Easing.InOutQuad }
                                    NumberAnimation { from: 1; to: 0; duration: 900; easing.type: Easing.InOutQuad }
                                }
                            }
                        }
                    }

                    Text {
                        visible: win.opProgressDetail.length > 0
                        text: win.opProgressDetail
                        color: Theme.textDim
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                    }
                }
            }

            // Conflict confirmation backdrop
            Rectangle {
                visible: win.showConflictModal
                anchors.fill: parent
                z: 77
                color: "#66000000"
                MouseArea { anchors.fill: parent; onClicked: win.resolveConflict("") }
            }

            // Conflict confirmation dialog (overwrite / skip / merge)
            Rectangle {
                visible: win.showConflictModal
                z: 78
                anchors.centerIn: parent
                width: Math.min(440, rootCard.width - 48)
                height: conflictCol.implicitHeight + 24
                radius: 16
                color: Theme.bgGlass
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    id: conflictCol
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 6
                        Layout.rightMargin: 2
                        spacing: 8
                        Icon { name: "alert-triangle"; size: 15; color: Theme.gold }
                        Text {
                            text: win.conflictHasDirs ? "Ordner / Dateien bereits vorhanden" : "Dateien bereits vorhanden"
                            color: Theme.text
                            font.family: Theme.fontSans
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                            Layout.fillWidth: true
                        }
                        Rectangle {
                            width: 26; height: 26; radius: 13
                            color: cfCloseMa.containsMouse ? Theme.surfaceHover : "transparent"
                            Icon { anchors.centerIn: parent; name: "close"; size: 13; color: Theme.textMuted }
                            MouseArea { id: cfCloseMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.resolveConflict("") }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                    Text {
                        Layout.fillWidth: true
                        Layout.leftMargin: 6
                        Layout.rightMargin: 6
                        text: {
                            var cl = win.conflictList || [];
                            var head = cl.length === 1
                                ? ("„" + cl[0] + "“ existiert bereits im Zielordner.")
                                : (cl.length + " Elemente existieren bereits im Zielordner:\n" + cl.slice(0, 5).join(", ") + (cl.length > 5 ? " … und " + (cl.length - 5) + " weitere" : ""));
                            var tail = win.conflictHasDirs
                                ? "\n\nOrdner werden zusammengeführt. Sollen vorhandene Dateien überschrieben oder übersprungen werden?"
                                : "\n\nSollen vorhandene Dateien überschrieben oder übersprungen werden?";
                            return head + tail;
                        }
                        color: Theme.textMuted
                        font.family: Theme.fontSans
                        font.pixelSize: 11
                        wrapMode: Text.WordWrap
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 2
                        spacing: 8
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: 88
                            radius: 8
                            color: cfCancelMa.containsMouse ? Theme.surfaceHover : Theme.surface
                            border.color: Theme.border
                            border.width: 1
                            Text { anchors.centerIn: parent; text: "Abbrechen"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: 11; font.weight: Font.Medium }
                            MouseArea { id: cfCancelMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.resolveConflict("") }
                        }
                        Rectangle {
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: 108
                            radius: 8
                            color: cfSkipMa.containsMouse ? Theme.surfaceHover : Theme.surface
                            border.color: Theme.border
                            border.width: 1
                            Text { anchors.centerIn: parent; text: "Überspringen"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: 11; font.weight: Font.Medium }
                            MouseArea { id: cfSkipMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.resolveConflict("skip") }
                        }
                        Rectangle {
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: 116
                            radius: 8
                            color: cfOkMa.containsMouse ? Qt.darker(Theme.accent, 1.1) : Theme.accent
                            Text { anchors.centerIn: parent; text: "Überschreiben"; color: Theme.accentText; font.family: Theme.fontSans; font.pixelSize: 11; font.weight: Font.DemiBold }
                            MouseArea { id: cfOkMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.resolveConflict("overwrite") }
                        }
                    }
                }
            }
        }
    }
}

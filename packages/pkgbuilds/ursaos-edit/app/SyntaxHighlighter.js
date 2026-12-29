// SPDX-License-Identifier: GPL-3.0-or-later
// Lightweight pure-JS syntax highlighter for UrsaOS Editor (produces HTML for read-only TextEdit layer).
.pragma library

function esc(s) {
    return String(s)
        .replace(/&/g, "&amp;")
        .replace(/</g, "&lt;")
        .replace(/>/g, "&gt;");
}

function span(color, text, extraStyle) {
    return "<span style='color:" + color + ";" + (extraStyle || "") + "'>" + esc(text) + "</span>";
}

function highlightLine(line, mode, p) {
    if (line.length === 0) return "";

    if (mode === "Markdown") {
        if (/^\s*#{1,6}\s/.test(line)) return span(p.heading, line, "font-weight:bold;");
        if (/^\s*```/.test(line)) return span(p.comment, line);
        if (/^\s*>\s?/.test(line)) return span(p.comment, line, "font-style:italic;");
        var out = "";
        var mRe = /(`[^`]+`|\*\*[^*]+\*\*|\[[^\]]+\]\([^)]+\)|^\s*[-*+]\s|\s*[-*+]\s(?=\S))/g;
        var pos = 0, mm;
        while ((mm = mRe.exec(line)) !== null) {
            if (mm.index > pos) out += esc(line.substring(pos, mm.index));
            var tok = mm[0];
            if (tok.charAt(0) === "`") out += span(p.keyword, tok);
            else if (tok.indexOf("**") === 0) out += span(p.str, tok, "font-weight:bold;");
            else if (tok.charAt(0) === "[") out += span(p.keyword, tok);
            else out += span(p.num, tok);
            pos = mRe.lastIndex;
        }
        if (pos < line.length) out += esc(line.substring(pos));
        return out;
    }

    if (mode === "Config" || mode === "TOML") {
        if (/^\s*[#;]/.test(line)) return span(p.comment, line, "font-style:italic;");
        if (/^\s*\[.*\]\s*$/.test(line)) return span(p.heading, line, "font-weight:bold;");
        var eq = line.match(/^(\s*)([A-Za-z0-9_.-]+)(\s*=\s*)(.*)$/);
        if (eq) {
            return esc(eq[1]) + span(p.keyword, eq[2]) + esc(eq[3]) + highlightExpr(eq[4], mode, p);
        }
        return highlightExpr(line, mode, p);
    }

    if (mode === "YAML") {
        if (/^\s*#/.test(line)) return span(p.comment, line, "font-style:italic;");
        var ym = line.match(/^(\s*(?:-\s+)?)([A-Za-z0-9_.-]+)(\s*:\s*)(.*)$/);
        if (ym) {
            return esc(ym[1]) + span(p.keyword, ym[2]) + esc(ym[3]) + highlightExpr(ym[4], mode, p);
        }
        return highlightExpr(line, mode, p);
    }

    if (mode === "Markup") {
        if (/^\s*<!--.*-->\s*$/.test(line)) return span(p.comment, line, "font-style:italic;");
        var hOut = "", hPos = 0;
        var tagRe = /<!--.*?-->|<\/?[A-Za-z0-9:_-]+|\/?>|"[^"]*"|'[^']*'/g;
        var tm;
        while ((tm = tagRe.exec(line)) !== null) {
            if (tm.index > hPos) hOut += esc(line.substring(hPos, tm.index));
            var t = tm[0];
            if (t.indexOf("<!--") === 0) hOut += span(p.comment, t, "font-style:italic;");
            else if (t.charAt(0) === '"' || t.charAt(0) === "'") hOut += span(p.str, t);
            else hOut += span(p.keyword, t);
            hPos = tagRe.lastIndex;
        }
        if (hPos < line.length) hOut += esc(line.substring(hPos));
        return hOut;
    }

    return highlightExpr(line, mode, p);
}

var KEYWORDS = {
    "Lua": /\b(local|function|end|if|then|else|elseif|for|in|do|while|repeat|until|return|break|and|or|not|nil|true|false)\b/,
    "Python": /\b(def|class|import|from|as|if|elif|else|for|while|in|return|try|except|finally|with|lambda|yield|pass|break|continue|and|or|not|is|None|True|False|async|await)\b/,
    "Shell": /\b(if|then|else|elif|fi|for|in|do|done|while|case|esac|function|local|export|return|exit|set|unset|source|true|false|end|begin)\b/,
    "QML": /\b(import|pragma|property|readonly|signal|function|var|let|const|if|else|for|while|return|switch|case|break|default|true|false|null|undefined|this|new|typeof)\b/,
    "JSON": /\b(true|false|null)\b/,
    "Config": /\b(true|false|yes|no|on|off)\b/i,
    "TOML": /\b(true|false)\b/,
    "YAML": /\b(true|false|null|yes|no)\b/i
};

function highlightExpr(line, mode, p) {
    var kwRe = KEYWORDS[mode] || null;
    var commentPrefix = (mode === "Lua") ? "--" : ((mode === "QML" || mode === "JSON") ? "//" : "#");
    var reStr = (mode === "Lua")
        ? "(--.*$|\"(?:\\\\.|[^\"\\\\])*\"|'(?:\\\\.|[^'\\\\])*'|\\b\\d+(?:\\.\\d+)?\\b|\\b[A-Za-z_][A-Za-z0-9_]*\\b)"
        : (mode === "QML" || mode === "JSON")
            ? "(//.*$|\"(?:\\\\.|[^\"\\\\])*\"|'(?:\\\\.|[^'\\\\])*'|\\b\\d+(?:\\.\\d+)?\\b|\\b[A-Za-z_][A-Za-z0-9_]*\\b)"
            : (mode === "Shell")
                ? "(#.*$|\"(?:\\\\.|[^\"\\\\])*\"|'[^']*'|\\$[A-Za-z_][A-Za-z0-9_]*|\\$\\{[^}]+\\}|\\b\\d+(?:\\.\\d+)?\\b|\\b[A-Za-z_][A-Za-z0-9_]*\\b)"
                : (mode === "Python")
                    ? "(#.*$|\"(?:\\\\.|[^\"\\\\])*\"|'(?:\\\\.|[^'\\\\])*'|@[A-Za-z_][A-Za-z0-9_.]*|\\b\\d+(?:\\.\\d+)?\\b|\\b[A-Za-z_][A-Za-z0-9_]*\\b)"
                    : "(#.*$|\"(?:\\\\.|[^\"\\\\])*\"|'(?:\\\\.|[^'\\\\])*'|\\b\\d+(?:\\.\\d+)?\\b|\\b[A-Za-z_][A-Za-z0-9_]*\\b)";
    var re = new RegExp(reStr, "g");
    var out = "";
    var pos = 0;
    var m;
    while ((m = re.exec(line)) !== null) {
        if (m.index > pos) out += esc(line.substring(pos, m.index));
        var tok = m[0];
        if (tok.indexOf(commentPrefix) === 0) {
            out += span(p.comment, tok, "font-style:italic;");
        } else if (tok.charAt(0) === '"' || tok.charAt(0) === "'") {
            // JSON keys ("foo":) get keyword color
            var after = line.substring(re.lastIndex);
            if (mode === "JSON" && /^\s*:/.test(after)) out += span(p.keyword, tok);
            else out += span(p.str, tok);
        } else if (tok.charAt(0) === "$" || tok.charAt(0) === "@") {
            out += span(p.heading, tok);
        } else if (/^\d/.test(tok)) {
            out += span(p.num, tok);
        } else if (kwRe && kwRe.test(tok)) {
            out += span(p.keyword, tok, "font-weight:bold;");
        } else {
            out += esc(tok);
        }
        pos = re.lastIndex;
    }
    if (pos < line.length) out += esc(line.substring(pos));
    return out;
}

function highlight(text, mode, palette) {
    if (!text) return "";
    if (!mode || mode === "Text" || text.length > 80000) return esc(text).replace(/\n/g, "<br/>");
    var lines = text.split("\n");
    var out = new Array(lines.length);
    for (var i = 0; i < lines.length; i++) {
        out[i] = highlightLine(lines[i], mode, palette);
    }
    return "<pre style='margin:0;white-space:pre-wrap;font-family:inherit;'>" + out.join("\n") + "</pre>";
}

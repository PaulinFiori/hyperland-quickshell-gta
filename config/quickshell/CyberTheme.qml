pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: theme

    // Modos disponíveis GTA VI / Vice City: "vice" | "sunset" | "ocean" | "dynamic"
    property string themeMode: "vice"
    readonly property bool dynamicTheme: themeMode === "dynamic"
    property string wallpaperUrl: "file:///home/paulo/.config/hypr/current-wallpaper"

    readonly property var themeOrder: ["vice", "sunset", "ocean", "dynamic"]

    readonly property string themeLabel: {
        if (themeMode === "sunset") return "Sunset"
        if (themeMode === "ocean") return "Ocean"
        if (themeMode === "dynamic") return "Dinâmico"
        return "Vice Neon"
    }

    function setTheme(mode) {
        if (themeOrder.indexOf(mode) === -1) return
        themeMode = mode
        if (mode === "dynamic") {
            reloadWallpaperColor()
        }
        syncHyprBorder()
        saveThemeProc.command = ["bash", "-c", "printf '{\"theme\":\"%s\"}\\n' \"" + mode + "\" > /home/paulo/.config/quickshell/theme.json"]
        saveThemeProc.running = true
    }

    Process {
        id: saveThemeProc
    }

    Process {
        id: loadThemeProc
        running: true
        command: ["bash", "-c", "cat /home/paulo/.config/quickshell/theme.json 2>/dev/null || echo '{\"theme\":\"vice\"}'"]
        stdout: SplitParser {
            onRead: data => {
                try {
                    var parsed = JSON.parse(data.trim())
                    if (parsed && parsed.theme && theme.themeOrder.indexOf(parsed.theme) !== -1) {
                        theme.themeMode = parsed.theme
                        if (parsed.theme === "dynamic") theme.reloadWallpaperColor()
                        theme.syncHyprBorder()
                    } else {
                        theme.themeMode = "vice"
                        theme.syncHyprBorder()
                    }
                } catch(e) {
                    theme.syncHyprBorder()
                }
            }
        }
    }

    function cycleTheme() {
        var idx = themeOrder.indexOf(themeMode)
        var next = themeOrder[(idx + 1) % themeOrder.length]
        setTheme(next)
    }

    function reloadWallpaperColor() {
        wallpaperUrl = ""
        wallpaperUrl = "file:///home/paulo/.config/hypr/current-wallpaper"
    }

    function hexNoHash(c) {
        var r = Math.round(c.r * 255).toString(16).padStart(2, "0")
        var g = Math.round(c.g * 255).toString(16).padStart(2, "0")
        var b = Math.round(c.b * 255).toString(16).padStart(2, "0")
        return r + g + b
    }

    function syncHyprBorder() {
        var cMain = hexNoHash(crimson)
        var cBright = hexNoHash(crimsonBright)
        var cDarkAccent = hexNoHash(crimsonDark)
        var borderExpr = (themeMode === "vice")
            ? "rgba(ff4d8dff) rgba(00f0ffff) 45deg"
            : ("rgba(" + cMain + "ff) rgba(00f0ffff) 45deg")
        hyprBorderProc.command = [
            "bash", "-c",
            "hyprctl keyword general:col.active_border '" + borderExpr + "' >/dev/null 2>&1; " +
            "printf '# Gerado pelo CyberTheme.qml (GTA VI Vice City)\\ncursor #" + cMain + "\\nactive_border_color #" + cMain + "\\nactive_tab_background #" + cMain + "\\n' > /home/paulo/.config/kitty/cyber-theme.conf; " +
            "printf '/* Gerado automaticamente pelo CyberTheme.qml (Vice City) */\\n@define-color cyber_accent #" + cMain + ";\\n@define-color cyber_accent_bright #" + cBright + ";\\n@define-color cyber_accent_dark #" + cDarkAccent + ";\\n' > /home/paulo/.config/gtk-4.0/cyber-accent.css; " +
            "for s in /tmp/kitty-cyber*; do [ -S \"$s\" ] && kitty @ --to \"unix:$s\" set-colors --all cursor=#" + cMain + " active_border_color=#" + cMain + " active_tab_background=#" + cMain + " 2>/dev/null || true; done"
        ]
        hyprBorderProc.running = true
    }

    Process {
        id: hyprBorderProc
    }

    ColorQuantizer {
        id: quantizer
        source: theme.dynamicTheme ? theme.wallpaperUrl : ""
        depth: 3
        rescaleSize: 64
        onColorsChanged: {
            if (theme.dynamicTheme) theme.syncHyprBorder()
        }
    }

    readonly property color extractedAccent: {
        if (!quantizer.colors || quantizer.colors.length === 0) return "#ff2e97"
        var best = "#ff2e97"
        var bestScore = -1
        for (var i = 0; i < quantizer.colors.length; i++) {
            var c = quantizer.colors[i]
            var maxC = Math.max(c.r, c.g, c.b)
            var minC = Math.min(c.r, c.g, c.b)
            var sat = maxC > 0 ? (maxC - minC) / maxC : 0
            var lum = 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
            var score = sat * 2.0 + (lum > 0.25 && lum < 0.85 ? 1.0 : 0.0)
            if (score > bestScore && sat > 0.18) {
                bestScore = score
                best = c
            }
        }
        return best
    }

    // Cores Vice City / Miami Midnight
    readonly property color bg: "#0c0716"
    readonly property color bgTranslucent: "#ec0c0716"
    readonly property color bgCard: "#160e26"
    readonly property color bgCardHover: "#221638"
    readonly property color bgActive: "#2d1436"

    // Acentos complementares Vice City / GTA VI
    readonly property color vicePink: "#ff2e97"
    readonly property color viceCyan: "#00f5ff"
    readonly property color viceSunset: "#ff7b54"
    readonly property color viceGold: "#ffd166"
    readonly property color vicePurple: "#a855f7"

    readonly property color crimson: {
        if (themeMode === "sunset") return "#ff7b54"
        if (themeMode === "ocean") return "#00e5ff"
        if (themeMode === "dynamic") return extractedAccent
        return "#ff2e97"
    }

    readonly property color crimsonBright: {
        if (themeMode === "sunset") return "#ffb07c"
        if (themeMode === "ocean") return "#67f7ff"
        if (themeMode === "dynamic") return Qt.lighter(extractedAccent, 1.25)
        return "#ff6ec7"
    }

    readonly property color crimsonDark: {
        if (themeMode === "sunset") return "#b84323"
        if (themeMode === "ocean") return "#0284c7"
        if (themeMode === "dynamic") return Qt.darker(extractedAccent, 1.6)
        return "#a6125f"
    }

    readonly property color border: crimson
    readonly property color borderDim: Qt.rgba(crimson.r, crimson.g, crimson.b, 0.30)
    readonly property color borderBright: crimsonBright

    readonly property color text: "#f8fafc"
    readonly property color textDim: "#c4b5fd"
    readonly property color textMuted: "#7c6fa0"

    readonly property string fontFamily: "JetBrainsMono Nerd Font"
}

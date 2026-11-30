import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: smokeOverlay

    property var modelData
    screen: modelData

    readonly property string monName: modelData ? modelData.name : ""

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    // 100% click-through: nunca bloqueia cliques, arrastes ou foco de nenhuma janela!
    mask: Region {}

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    visible: particles.length > 0

    property var particles: []

    function spawnSmoke(kind) {
        var w = width > 0 ? width : 1920
        var h = height > 0 ? height : 1080
        var next = particles.slice()

        // Limita total para manter 60fps liso mesmo abrindo vários apps juntos
        if (next.length > 55) next = next.slice(next.length - 35)

        var count = (kind === "move") ? 18 : 26
        var cx = w * (0.35 + Math.random() * 0.30)
        var cy = h * (0.32 + Math.random() * 0.34)

        for (var i = 0; i < count; i++) {
            var angle = Math.random() * Math.PI * 2
            var spread = (kind === "move" ? 260 : 420) * Math.sqrt(Math.random())
            var px = cx + Math.cos(angle) * spread
            var py = cy + Math.sin(angle) * (spread * 0.65)

            // Mistura fumaça escura densa (como no efeito Smoke) com névoa neon Vice City
            var tone = i % 5
            var r = 10, g = 6, b = 22
            if (tone === 1) { r = 255; g = 77; b = 141 }       // Rosa Vice (#FF4D8D)
            else if (tone === 2) { r = 0; g = 240; b = 255 }   // Ciano Vice (#00F0FF)
            else if (tone === 3) { r = 92; g = 28; b = 135 }   // Roxo fumaça
            else { r = 12; g = 7; b = 24 }                     // Fumaça escura densa

            next.push({
                x: px,
                y: py,
                vx: (Math.random() - 0.5) * 2.2,
                vy: -(0.9 + Math.random() * 2.4),
                radius: 55 + Math.random() * 65,
                grow: 2.2 + Math.random() * 2.6,
                alpha: (tone === 0 || tone === 4) ? (0.48 + Math.random() * 0.20) : (0.20 + Math.random() * 0.14),
                decay: 0.015 + Math.random() * 0.012,
                r: r,
                g: g,
                b: b
            })
        }

        particles = next
        smokeCanvas.requestPaint()
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            var ev = event.name
            if (ev !== "openwindow" && ev !== "closewindow" && ev !== "movewindow" && ev !== "movewindowv2" && ev !== "changefloatingmode") {
                return
            }
            // Dispara apenas no monitor atualmente focado (ou se não souber, no HDMI-A-1)
            var focusedName = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "HDMI-A-1"
            if (smokeOverlay.monName !== focusedName) return

            if (ev === "movewindow" || ev === "movewindowv2" || ev === "changefloatingmode") {
                smokeOverlay.spawnSmoke("move")
            } else {
                smokeOverlay.spawnSmoke("window")
            }
        }
    }

    Timer {
        interval: 24
        running: smokeOverlay.particles.length > 0
        repeat: true
        onTriggered: {
            var cur = smokeOverlay.particles
            var alive = []
            for (var i = 0; i < cur.length; i++) {
                var p = cur[i]
                p.x += p.vx
                p.y += p.vy
                p.vx *= 0.985
                p.radius += p.grow
                p.alpha -= p.decay
                if (p.alpha > 0.012) {
                    alive.push(p)
                }
            }
            smokeOverlay.particles = alive
            smokeCanvas.requestPaint()
        }
    }

    Canvas {
        id: smokeCanvas
        anchors.fill: parent

        onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            var list = smokeOverlay.particles
            for (var i = 0; i < list.length; i++) {
                var p = list[i]
                var grad = ctx.createRadialGradient(p.x, p.y, p.radius * 0.08, p.x, p.y, p.radius)
                grad.addColorStop(0.0, "rgba(" + p.r + "," + p.g + "," + p.b + "," + p.alpha.toFixed(3) + ")")
                grad.addColorStop(0.55, "rgba(" + p.r + "," + p.g + "," + p.b + "," + (p.alpha * 0.42).toFixed(3) + ")")
                grad.addColorStop(1.0, "rgba(" + p.r + "," + p.g + "," + p.b + ",0)")
                ctx.fillStyle = grad
                ctx.beginPath()
                ctx.arc(p.x, p.y, p.radius, 0, Math.PI * 2)
                ctx.fill()
            }
        }
    }
}

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io

PanelWindow {
    id: screenshotOverlay

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    visible: false

    // Fases: "select" (selecionando recorte) | "edit" (editando estilo Flameshot)
    property string mode: "select"
    property bool selecting: false
    property real startX: 0
    property real startY: 0
    property real currentX: 0
    property real currentY: 0

    // Snapshot congelado do monitor atual (capturado antes de abrir o overlay)
    property string baseImagePath: "/tmp/qs-shot-base.png"
    property string baseImageUrl: ""

    // Estado de edição Flameshot
    // Ferramentas: "arrow" | "rect" | "pen" | "highlight" | "pixelate" | "text" | "step"
    property string activeTool: "arrow"
    property string activeColor: "#FF4D8D"
    property int strokeWidth: 4
    property var annotations: []
    property var draftAnn: null
    property bool drawing: false
    property int stepCounter: 1

    // Entrada inline para ferramenta Texto
    property bool typingText: false
    property real textX: 0
    property real textY: 0

    readonly property real selX: Math.min(startX, currentX)
    readonly property real selY: Math.min(startY, currentY)
    readonly property real selW: Math.abs(currentX - startX)
    readonly property real selH: Math.abs(currentY - startY)
    readonly property bool hasSelection: selW > 8 && selH > 8

    readonly property var toolsList: [
        { id: "arrow",     icon: "↗",  tip: "Seta" },
        { id: "rect",      icon: "▭",  tip: "Retângulo" },
        { id: "pen",       icon: "✎",  tip: "Caneta" },
        { id: "highlight", icon: "󰸱",  tip: "Marcador" },
        { id: "pixelate",  icon: "▦",  tip: "Censura" },
        { id: "text",      icon: "T",  tip: "Texto" },
        { id: "step",      icon: "①",  tip: "Passo" }
    ]

    readonly property var paletteColors: [
        "#FF4D8D", "#00F0FF", "#FFD166", "#ff003c", "#22c55e", "#ffffff"
    ]

    function open(targetScreen) {
        launcherWindow.close()
        dashboardWindow.close()
        volumePopup.close()
        notificationPopup.close()
        mediaPopup.close()
        settingsPopup.close()
        clipboardPopup.close()
        weaponWheel.close()

        var forcedMon = ""
        if (targetScreen) forcedMon = targetScreen.name
        else if (powerMenuPopup.visible && powerMenuPopup.screen) forcedMon = powerMenuPopup.screen.name

        if (prepProc.running) prepProc.running = false
        prepProc.command = [
            "python3", "-c",
            "import json, subprocess, sys, time\n" +
            "forced = sys.argv[1]\n" +
            "mons = json.loads(subprocess.check_output(['hyprctl', 'monitors', '-j'], text=True))\n" +
            "chosen = None\n" +
            "if forced:\n" +
            "  chosen = next((m for m in mons if m['name'] == forced), None)\n" +
            "if not chosen:\n" +
            "  cur = json.loads(subprocess.check_output(['hyprctl', 'cursorpos', '-j'], text=True))\n" +
            "  cx, cy = cur.get('x', 0), cur.get('y', 0)\n" +
            "  chosen = next((m for m in mons if m['x'] <= cx < m['x'] + m['width'] and m['y'] <= cy < m['y'] + m['height']), None)\n" +
            "if not chosen:\n" +
            "  chosen = next((m for m in mons if m.get('focused')), mons[0])\n" +
            "out = '/tmp/qs-shot-base.png'\n" +
            "subprocess.run(['grim', '-o', chosen['name'], out], check=True)\n" +
            "print(json.dumps({'name': chosen['name'], 'ts': int(time.time() * 1000)}))\n",
            forcedMon
        ]
        prepProc.running = true
    }

    function showCaptured(monName, ts) {
        var list = Quickshell.screens
        var matched = null
        for (var i = 0; i < list.length; i++) {
            if (list[i].name === monName) { matched = list[i]; break }
        }
        screen = matched || (list.length > 0 ? list[0] : null)

        mode = "select"
        selecting = false
        drawing = false
        typingText = false
        annotations = []
        draftAnn = null
        stepCounter = 1
        startX = 0; startY = 0; currentX = 0; currentY = 0
        baseImageUrl = "file://" + baseImagePath + "?t=" + ts
        visible = true
        annCanvas.requestPaint()
        focusCatcher.forceActiveFocus()
    }

    function close() {
        selecting = false
        drawing = false
        typingText = false
        draftAnn = null
        annotations = []
        visible = false
        baseImageUrl = ""
    }

    function resetSelection() {
        mode = "select"
        selecting = false
        drawing = false
        typingText = false
        draftAnn = null
        annotations = []
        stepCounter = 1
        startX = 0; startY = 0; currentX = 0; currentY = 0
        annCanvas.requestPaint()
        focusCatcher.forceActiveFocus()
    }

    function selectFullMonitor() {
        startX = 0
        startY = 0
        currentX = width
        currentY = height
        selecting = false
        mode = "edit"
        annCanvas.requestPaint()
        focusCatcher.forceActiveFocus()
    }

    function undoAnnotation() {
        if (annotations.length === 0) return
        var copy = annotations.slice()
        var popped = copy.pop()
        if (popped && popped.tool === "step" && stepCounter > 1) {
            stepCounter -= 1
        }
        annotations = copy
        annCanvas.requestPaint()
    }

    function clearAnnotations() {
        annotations = []
        draftAnn = null
        stepCounter = 1
        annCanvas.requestPaint()
    }

    function commitInlineText() {
        var txt = inlineTextInput.text.trim()
        typingText = false
        if (txt.length > 0) {
            var copy = annotations.slice()
            copy.push({
                tool: "text",
                x1: textX,
                y1: textY,
                text: txt,
                color: activeColor,
                width: strokeWidth
            })
            annotations = copy
            annCanvas.requestPaint()
        }
        inlineTextInput.text = ""
        focusCatcher.forceActiveFocus()
    }

    function finalizeAndSave() {
        if (!hasSelection) return
        if (typingText) commitInlineText()

        var payload = {
            src: baseImagePath,
            x: selX,
            y: selY,
            w: selW,
            h: selH,
            annotations: annotations
        }
        var jsonStr = JSON.stringify(payload)
        close()

        renderProc.command = [
            "python3", "-c",
            "import sys, subprocess\n" +
            "p = '/tmp/qs-shot-job.json'\n" +
            "with open(p, 'w', encoding='utf-8') as f: f.write(sys.argv[1])\n" +
            "subprocess.Popen(['python3', '/home/paulo/.config/hypr/scripts/screenshot-render.py', p])\n",
            jsonStr
        ]
        renderProc.running = true
    }

    function captureActiveWindow() {
        close()
        renderProc.command = [
            "bash", "-c",
            "sleep 0.08 && /bin/bash /home/paulo/.config/hypr/scripts/screenshot.sh window"
        ]
        renderProc.running = true
    }

    Process {
        id: prepProc
        stdout: SplitParser {
            onRead: data => {
                try {
                    var info = JSON.parse(data.trim())
                    screenshotOverlay.showCaptured(info.name, info.ts)
                } catch(e) {}
            }
        }
    }

    Process {
        id: renderProc
    }

    FocusScope {
        id: focusCatcher
        anchors.fill: parent

        Keys.onEscapePressed: {
            if (screenshotOverlay.typingText) {
                screenshotOverlay.typingText = false
                inlineTextInput.text = ""
                focusCatcher.forceActiveFocus()
            } else {
                screenshotOverlay.close()
            }
        }
        Keys.onReturnPressed: {
            if (!screenshotOverlay.typingText && screenshotOverlay.hasSelection) {
                screenshotOverlay.finalizeAndSave()
            }
        }
        Keys.onEnterPressed: {
            if (!screenshotOverlay.typingText && screenshotOverlay.hasSelection) {
                screenshotOverlay.finalizeAndSave()
            }
        }
        Keys.onPressed: event => {
            if (screenshotOverlay.typingText) return
            if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_Z) {
                event.accepted = true
                screenshotOverlay.undoAnnotation()
            } else if ((event.modifiers & Qt.ControlModifier) && (event.key === Qt.Key_C || event.key === Qt.Key_S)) {
                if (screenshotOverlay.hasSelection) {
                    event.accepted = true
                    screenshotOverlay.finalizeAndSave()
                }
            }
        }

        // 1. FRAME CONGELADO DA TELA (Capturado antes do overlay abrir — nitidez 100%)
        Image {
            anchors.fill: parent
            source: screenshotOverlay.baseImageUrl
            fillMode: Image.PreserveAspectCrop
            cache: false
            smooth: false
        }

        // 2. MÁSCARA ESCURA COM RECORTE TRANSPARENTE NA ÁREA SELECIONADA
        Rectangle {
            anchors.fill: parent
            color: "#6b080412"
            visible: !screenshotOverlay.hasSelection
        }
        Rectangle {
            visible: screenshotOverlay.hasSelection
            x: 0; y: 0; width: parent.width; height: screenshotOverlay.selY
            color: "#7a080412"
        }
        Rectangle {
            visible: screenshotOverlay.hasSelection
            x: 0; y: screenshotOverlay.selY + screenshotOverlay.selH
            width: parent.width; height: Math.max(0, parent.height - (screenshotOverlay.selY + screenshotOverlay.selH))
            color: "#7a080412"
        }
        Rectangle {
            visible: screenshotOverlay.hasSelection
            x: 0; y: screenshotOverlay.selY
            width: screenshotOverlay.selX; height: screenshotOverlay.selH
            color: "#7a080412"
        }
        Rectangle {
            visible: screenshotOverlay.hasSelection
            x: screenshotOverlay.selX + screenshotOverlay.selW; y: screenshotOverlay.selY
            width: Math.max(0, parent.width - (screenshotOverlay.selX + screenshotOverlay.selW))
            height: screenshotOverlay.selH
            color: "#7a080412"
        }

        // 3. CANVAS DE ANOTAÇÕES AO VIVO (Setas, Retângulos, Caneta, Marcador, Censura, Passos, Texto)
        Canvas {
            id: annCanvas
            anchors.fill: parent

            function drawItem(ctx, ann) {
                var tool = ann.tool
                var w = ann.width || 4
                var col = ann.color || "#FF4D8D"
                ctx.save()

                if (tool === "arrow") {
                    var dx = ann.x2 - ann.x1
                    var dy = ann.y2 - ann.y1
                    var dist = Math.sqrt(dx * dx + dy * dy)
                    if (dist >= 2) {
                        var head = Math.max(14, w * 4.2)
                        var ang = Math.atan2(dy, dx)
                        ctx.strokeStyle = col
                        ctx.fillStyle = col
                        ctx.lineWidth = w
                        ctx.lineCap = "round"
                        ctx.beginPath()
                        ctx.moveTo(ann.x1, ann.y1)
                        ctx.lineTo(ann.x2 - Math.cos(ang) * head * 0.65, ann.y2 - Math.sin(ang) * head * 0.65)
                        ctx.stroke()

                        ctx.beginPath()
                        ctx.moveTo(ann.x2, ann.y2)
                        ctx.lineTo(ann.x2 - head * Math.cos(ang - Math.PI / 6.5), ann.y2 - head * Math.sin(ang - Math.PI / 6.5))
                        ctx.lineTo(ann.x2 - head * Math.cos(ang + Math.PI / 6.5), ann.y2 - head * Math.sin(ang + Math.PI / 6.5))
                        ctx.closePath()
                        ctx.fill()
                    }
                } else if (tool === "rect") {
                    var rx = Math.min(ann.x1, ann.x2)
                    var ry = Math.min(ann.y1, ann.y2)
                    var rw = Math.abs(ann.x2 - ann.x1)
                    var rh = Math.abs(ann.y2 - ann.y1)
                    ctx.strokeStyle = col
                    ctx.lineWidth = w
                    ctx.strokeRect(rx, ry, rw, rh)
                } else if (tool === "pixelate") {
                    var px = Math.min(ann.x1, ann.x2)
                    var py = Math.min(ann.y1, ann.y2)
                    var pw = Math.abs(ann.x2 - ann.x1)
                    var ph = Math.abs(ann.y2 - ann.y1)
                    var step = 12
                    for (var gx = px; gx < px + pw; gx += step) {
                        for (var gy = py; gy < py + ph; gy += step) {
                            var alt = ((Math.floor((gx - px) / step) + Math.floor((gy - py) / step)) % 2 === 0)
                            ctx.fillStyle = alt ? "rgba(18, 12, 32, 0.88)" : "rgba(38, 24, 62, 0.88)"
                            ctx.fillRect(gx, gy, Math.min(step, px + pw - gx), Math.min(step, py + ph - gy))
                        }
                    }
                    ctx.strokeStyle = "rgba(0, 240, 255, 0.55)"
                    ctx.lineWidth = 1
                    ctx.strokeRect(px, py, pw, ph)
                } else if (tool === "pen" || tool === "highlight") {
                    var pts = ann.points || []
                    if (pts.length >= 2) {
                        ctx.beginPath()
                        ctx.moveTo(pts[0].x, pts[0].y)
                        for (var k = 1; k < pts.length; k++) {
                            ctx.lineTo(pts[k].x, pts[k].y)
                        }
                        ctx.strokeStyle = col
                        ctx.globalAlpha = (tool === "highlight") ? 0.42 : 1.0
                        ctx.lineWidth = (tool === "highlight") ? (w * 4) : w
                        ctx.lineCap = "round"
                        ctx.lineJoin = "round"
                        ctx.stroke()
                    }
                } else if (tool === "step") {
                    ctx.beginPath()
                    ctx.arc(ann.x1, ann.y1, 15, 0, Math.PI * 2)
                    ctx.fillStyle = col
                    ctx.fill()
                    ctx.strokeStyle = "#0e0a18"
                    ctx.lineWidth = 2
                    ctx.stroke()
                    ctx.fillStyle = "#0e0a18"
                    ctx.font = "bold 15px JetBrainsMono Nerd Font"
                    ctx.textAlign = "center"
                    ctx.textBaseline = "middle"
                    ctx.fillText(String(ann.num || 1), ann.x1, ann.y1 + 1)
                } else if (tool === "text" && ann.text) {
                    var fSize = Math.max(16, w * 4 + 6)
                    ctx.font = "bold " + fSize + "px JetBrainsMono Nerd Font"
                    ctx.textBaseline = "top"
                    ctx.fillStyle = "rgba(0,0,0,0.78)"
                    ctx.fillText(ann.text, ann.x1 + 2, ann.y1 + 2)
                    ctx.fillStyle = col
                    ctx.fillText(ann.text, ann.x1, ann.y1)
                }
                ctx.restore()
            }

            onPaint: {
                var ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)
                if (!screenshotOverlay.hasSelection) return

                // Clipa anotações dentro do retângulo selecionado
                ctx.save()
                ctx.beginPath()
                ctx.rect(screenshotOverlay.selX, screenshotOverlay.selY, screenshotOverlay.selW, screenshotOverlay.selH)
                ctx.clip()

                for (var i = 0; i < screenshotOverlay.annotations.length; i++) {
                    drawItem(ctx, screenshotOverlay.annotations[i])
                }
                if (screenshotOverlay.draftAnn) {
                    drawItem(ctx, screenshotOverlay.draftAnn)
                }
                ctx.restore()
            }
        }

        // 4. MOLDURA NEON DA SELEÇÃO + BADGE DE DIMENSÕES
        Rectangle {
            visible: screenshotOverlay.hasSelection
            x: screenshotOverlay.selX
            y: screenshotOverlay.selY
            width: screenshotOverlay.selW
            height: screenshotOverlay.selH
            color: "transparent"
            border.color: screenshotOverlay.mode === "edit" ? "#00F0FF" : "#FF4D8D"
            border.width: 2

            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.margins: 6
                height: 22
                implicitWidth: dimText.implicitWidth + 14
                radius: 6
                color: "#dd0e0a18"
                border.color: "#FF4D8D"
                border.width: 1

                Text {
                    id: dimText
                    anchors.centerIn: parent
                    text: Math.round(screenshotOverlay.selW) + " × " + Math.round(screenshotOverlay.selH)
                    font.family: CyberTheme.fontFamily
                    font.pixelSize: 10
                    font.bold: true
                    color: "#ffffff"
                }
            }
        }

        // 5. ÁREA INTERATIVA (Fase 1: selecionar recorte | Fase 2: desenhar anotações)
        MouseArea {
            anchors.fill: parent
            cursorShape: screenshotOverlay.mode === "edit" && screenshotOverlay.activeTool === "text"
                         ? Qt.IBeamCursor
                         : Qt.CrossCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton

            onPressed: mouse => {
                if (mouse.button === Qt.RightButton) {
                    if (screenshotOverlay.mode === "edit") screenshotOverlay.undoAnnotation()
                    else screenshotOverlay.close()
                    return
                }
                if (screenshotOverlay.typingText) {
                    screenshotOverlay.commitInlineText()
                    return
                }

                if (screenshotOverlay.mode === "select") {
                    screenshotOverlay.selecting = true
                    screenshotOverlay.startX = mouse.x
                    screenshotOverlay.startY = mouse.y
                    screenshotOverlay.currentX = mouse.x
                    screenshotOverlay.currentY = mouse.y
                } else {
                    // Só desenha se o clique estiver dentro da área recortada
                    if (mouse.x < screenshotOverlay.selX || mouse.x > screenshotOverlay.selX + screenshotOverlay.selW ||
                        mouse.y < screenshotOverlay.selY || mouse.y > screenshotOverlay.selY + screenshotOverlay.selH) {
                        return
                    }
                    var t = screenshotOverlay.activeTool
                    if (t === "text") {
                        screenshotOverlay.textX = mouse.x
                        screenshotOverlay.textY = mouse.y
                        inlineTextInput.text = ""
                        screenshotOverlay.typingText = true
                        inlineTextInput.forceActiveFocus()
                        return
                    }
                    if (t === "step") {
                        var copy = screenshotOverlay.annotations.slice()
                        copy.push({
                            tool: "step",
                            x1: mouse.x,
                            y1: mouse.y,
                            num: screenshotOverlay.stepCounter,
                            color: screenshotOverlay.activeColor,
                            width: screenshotOverlay.strokeWidth
                        })
                        screenshotOverlay.stepCounter += 1
                        screenshotOverlay.annotations = copy
                        annCanvas.requestPaint()
                        return
                    }
                    screenshotOverlay.drawing = true
                    if (t === "pen" || t === "highlight") {
                        screenshotOverlay.draftAnn = {
                            tool: t,
                            points: [{ x: mouse.x, y: mouse.y }],
                            color: screenshotOverlay.activeColor,
                            width: screenshotOverlay.strokeWidth
                        }
                    } else {
                        screenshotOverlay.draftAnn = {
                            tool: t,
                            x1: mouse.x,
                            y1: mouse.y,
                            x2: mouse.x,
                            y2: mouse.y,
                            color: screenshotOverlay.activeColor,
                            width: screenshotOverlay.strokeWidth
                        }
                    }
                    annCanvas.requestPaint()
                }
            }

            onPositionChanged: mouse => {
                if (!pressed) return
                if (screenshotOverlay.mode === "select" && screenshotOverlay.selecting) {
                    screenshotOverlay.currentX = mouse.x
                    screenshotOverlay.currentY = mouse.y
                } else if (screenshotOverlay.mode === "edit" && screenshotOverlay.drawing && screenshotOverlay.draftAnn) {
                    var d = screenshotOverlay.draftAnn
                    if (d.tool === "pen" || d.tool === "highlight") {
                        d.points.push({ x: mouse.x, y: mouse.y })
                    } else {
                        d.x2 = mouse.x
                        d.y2 = mouse.y
                    }
                    screenshotOverlay.draftAnn = d
                    annCanvas.requestPaint()
                }
            }

            onReleased: {
                if (screenshotOverlay.mode === "select" && screenshotOverlay.selecting) {
                    screenshotOverlay.selecting = false
                    if (screenshotOverlay.hasSelection) {
                        screenshotOverlay.mode = "edit"
                        annCanvas.requestPaint()
                    }
                } else if (screenshotOverlay.mode === "edit" && screenshotOverlay.drawing) {
                    screenshotOverlay.drawing = false
                    if (screenshotOverlay.draftAnn) {
                        var copy = screenshotOverlay.annotations.slice()
                        copy.push(screenshotOverlay.draftAnn)
                        screenshotOverlay.annotations = copy
                        screenshotOverlay.draftAnn = null
                        annCanvas.requestPaint()
                    }
                }
            }
        }

        // 6. INPUT INLINE PARA FERRAMENTA DE TEXTO (T)
        Rectangle {
            visible: screenshotOverlay.typingText
            x: Math.min(parent.width - width - 16, Math.max(16, screenshotOverlay.textX))
            y: Math.min(parent.height - height - 70, Math.max(16, screenshotOverlay.textY - 4))
            width: Math.max(180, inlineTextInput.implicitWidth + 24)
            height: 36
            radius: 8
            color: "#e60e0a18"
            border.color: "#00F0FF"
            border.width: 2

            TextInput {
                id: inlineTextInput
                anchors.fill: parent
                anchors.margins: 8
                verticalAlignment: Text.AlignVCenter
                font.family: CyberTheme.fontFamily
                font.pixelSize: 13
                font.bold: true
                color: screenshotOverlay.activeColor
                selectionColor: "#FF4D8D"
                Keys.onReturnPressed: screenshotOverlay.commitInlineText()
                Keys.onEnterPressed: screenshotOverlay.commitInlineText()
                Keys.onEscapePressed: {
                    screenshotOverlay.typingText = false
                    inlineTextInput.text = ""
                    focusCatcher.forceActiveFocus()
                }
                Text {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    text: "Digite e Enter..."
                    font.family: CyberTheme.fontFamily
                    font.pixelSize: 11
                    color: CyberTheme.textMuted
                    visible: !inlineTextInput.text
                }
            }
        }

        // 7. BARRA FLUTUANTE FASE 1 (SELEÇÃO INICIAL)
        Rectangle {
            visible: screenshotOverlay.mode === "select" && !screenshotOverlay.selecting
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 52
            height: 46
            width: selToolbarRow.implicitWidth + 24
            radius: 13
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "#FF4D8D" }
                GradientStop { position: 1.0; color: "#00F0FF" }
            }

            Rectangle {
                anchors.fill: parent
                anchors.margins: 1.5
                radius: 11.5
                color: "#f00e0a18"
            }

            RowLayout {
                id: selToolbarRow
                anchors.centerIn: parent
                spacing: 10

                RowLayout {
                    spacing: 6
                    Text { text: "󰩭"; font.family: CyberTheme.fontFamily; font.pixelSize: 14; color: "#00F0FF" }
                    Text { text: "Arraste para recortar e editar"; font.family: CyberTheme.fontFamily; font.pixelSize: 11; color: "#f8fafc" }
                }

                Rectangle { width: 1; height: 20; color: "#33ffffff" }

                Rectangle {
                    height: 28; implicitWidth: fullRow.implicitWidth + 14; radius: 7
                    color: fullMouse.containsMouse ? "#FF4D8D" : CyberTheme.bgCard
                    border.color: CyberTheme.borderDim; border.width: 1
                    RowLayout {
                        id: fullRow; anchors.centerIn: parent; spacing: 5
                        Text { text: "󰍹"; font.family: CyberTheme.fontFamily; font.pixelSize: 13; color: "#ffffff" }
                        Text { text: "Tela Inteira"; font.family: CyberTheme.fontFamily; font.pixelSize: 11; font.bold: true; color: "#ffffff" }
                    }
                    MouseArea { id: fullMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: screenshotOverlay.selectFullMonitor() }
                }

                Rectangle {
                    height: 28; implicitWidth: winRow.implicitWidth + 14; radius: 7
                    color: winMouse.containsMouse ? "#FF4D8D" : CyberTheme.bgCard
                    border.color: CyberTheme.borderDim; border.width: 1
                    RowLayout {
                        id: winRow; anchors.centerIn: parent; spacing: 5
                        Text { text: "󰖯"; font.family: CyberTheme.fontFamily; font.pixelSize: 13; color: "#ffffff" }
                        Text { text: "Janela"; font.family: CyberTheme.fontFamily; font.pixelSize: 11; font.bold: true; color: "#ffffff" }
                    }
                    MouseArea { id: winMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: screenshotOverlay.captureActiveWindow() }
                }

                Rectangle {
                    height: 28; width: 28; radius: 7
                    color: cancelMouse.containsMouse ? "#a6125f" : CyberTheme.bgCard
                    border.color: CyberTheme.borderDim; border.width: 1
                    Text { anchors.centerIn: parent; text: "✕"; font.family: CyberTheme.fontFamily; font.pixelSize: 12; color: "#ffffff" }
                    MouseArea { id: cancelMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: screenshotOverlay.close() }
                }
            }
        }

        // 8. BARRA FLUTUANTE FASE 2 — EDITOR FLAMESHOT VICE CITY
        Rectangle {
            id: editToolbar
            visible: screenshotOverlay.mode === "edit" && !screenshotOverlay.drawing
            width: Math.min(parent.width - 32, editToolbarRow.implicitWidth + 26)
            height: 48
            x: Math.max(16, Math.min(parent.width - width - 16, screenshotOverlay.selX + screenshotOverlay.selW / 2 - width / 2))
            y: {
                var below = screenshotOverlay.selY + screenshotOverlay.selH + 12
                if (below + height + 14 < parent.height) return below
                var above = screenshotOverlay.selY - height - 12
                if (above > 14) return above
                return parent.height - height - 20
            }
            radius: 13
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "#FF4D8D" }
                GradientStop { position: 1.0; color: "#00F0FF" }
            }

            Rectangle {
                anchors.fill: parent
                anchors.margins: 1.5
                radius: 11.5
                color: "#f20e0a18"
            }

            MouseArea {
                anchors.fill: parent
                onClicked: {}
            }

            RowLayout {
                id: editToolbarRow
                anchors.centerIn: parent
                spacing: 6

                // 7 Ferramentas de Anotação
                Repeater {
                    model: screenshotOverlay.toolsList

                    Rectangle {
                        id: tBtn
                        required property var modelData
                        readonly property bool isAct: screenshotOverlay.activeTool === modelData.id
                        width: 32
                        height: 32
                        radius: 8
                        color: isAct ? "#38FF4D8D" : (tMouse.containsMouse ? CyberTheme.bgCardHover : "transparent")
                        border.color: isAct ? "#00F0FF" : "transparent"
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: tBtn.modelData.icon
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 15
                            font.bold: true
                            color: tBtn.isAct ? "#00F0FF" : "#e2e8f0"
                        }

                        MouseArea {
                            id: tMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: screenshotOverlay.activeTool = tBtn.modelData.id
                        }
                    }
                }

                Rectangle { width: 1; height: 22; color: "#33ffffff" }

                // Paleta Rápida de 6 Cores Vice City
                RowLayout {
                    spacing: 5
                    Repeater {
                        model: screenshotOverlay.paletteColors
                        Rectangle {
                            id: cDot
                            required property string modelData
                            readonly property bool isSel: screenshotOverlay.activeColor === modelData
                            width: isSel ? 18 : 14
                            height: isSel ? 18 : 14
                            radius: 9
                            color: modelData
                            border.color: isSel ? "#ffffff" : "#44000000"
                            border.width: isSel ? 2 : 1
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: screenshotOverlay.activeColor = cDot.modelData
                            }
                        }
                    }
                }

                // Espessura (cicla 3 -> 5 -> 8)
                Rectangle {
                    width: 28; height: 28; radius: 7
                    color: wMouse.containsMouse ? CyberTheme.bgCardHover : CyberTheme.bgCard
                    border.color: CyberTheme.borderDim; border.width: 1
                    Text {
                        anchors.centerIn: parent
                        text: screenshotOverlay.strokeWidth <= 3 ? "S" : (screenshotOverlay.strokeWidth <= 5 ? "M" : "L")
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                        color: "#ffffff"
                    }
                    MouseArea {
                        id: wMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: screenshotOverlay.strokeWidth = (screenshotOverlay.strokeWidth <= 3 ? 5 : (screenshotOverlay.strokeWidth <= 5 ? 8 : 3))
                    }
                }

                Rectangle { width: 1; height: 22; color: "#33ffffff" }

                // Desfazer (Ctrl+Z)
                Rectangle {
                    width: 30; height: 30; radius: 7
                    color: undoMouse.containsMouse ? CyberTheme.bgCardHover : "transparent"
                    Text { anchors.centerIn: parent; text: "󰕌"; font.family: CyberTheme.fontFamily; font.pixelSize: 15; color: screenshotOverlay.annotations.length > 0 ? "#ffffff" : CyberTheme.textMuted }
                    MouseArea { id: undoMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: screenshotOverlay.undoAnnotation() }
                }

                // Limpar anotações
                Rectangle {
                    width: 30; height: 30; radius: 7
                    color: clrMouse.containsMouse ? CyberTheme.bgCardHover : "transparent"
                    Text { anchors.centerIn: parent; text: "󰃢"; font.family: CyberTheme.fontFamily; font.pixelSize: 14; color: screenshotOverlay.annotations.length > 0 ? "#FFD166" : CyberTheme.textMuted }
                    MouseArea { id: clrMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: screenshotOverlay.clearAnnotations() }
                }

                // Reselecionar área
                Rectangle {
                    width: 30; height: 30; radius: 7
                    color: reSelMouse.containsMouse ? CyberTheme.bgCardHover : "transparent"
                    Text { anchors.centerIn: parent; text: "󰩭"; font.family: CyberTheme.fontFamily; font.pixelSize: 14; color: "#e2e8f0" }
                    MouseArea { id: reSelMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: screenshotOverlay.resetSelection() }
                }

                // Botão Copiar & Salvar (Enter)
                Rectangle {
                    height: 32
                    implicitWidth: saveRow.implicitWidth + 18
                    radius: 8
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "#FF4D8D" }
                        GradientStop { position: 1.0; color: "#00F0FF" }
                    }
                    RowLayout {
                        id: saveRow; anchors.centerIn: parent; spacing: 5
                        Text { text: "󰆏"; font.family: CyberTheme.fontFamily; font.pixelSize: 13; color: "#0e0a18" }
                        Text { text: "Copiar"; font.family: CyberTheme.fontFamily; font.pixelSize: 11; font.bold: true; color: "#0e0a18" }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: screenshotOverlay.finalizeAndSave() }
                }

                // Fechar
                Rectangle {
                    width: 28; height: 28; radius: 7
                    color: closeEdMouse.containsMouse ? "#a6125f" : CyberTheme.bgCard
                    border.color: CyberTheme.borderDim; border.width: 1
                    Text { anchors.centerIn: parent; text: "✕"; font.family: CyberTheme.fontFamily; font.pixelSize: 12; color: "#ffffff" }
                    MouseArea { id: closeEdMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: screenshotOverlay.close() }
                }
            }
        }
    }
}

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io

PanelWindow {
    id: weaponWheel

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

    property int hoveredIndex: -1
    property int pendingIndex: -1
    property int subActionIndex: 0
    property string currentMonitorName: "HDMI-A-1"
    property double openedTimestamp: 0

    // 3 sub-ações cicláveis por setor (estilo troca de armas na categoria do GTA V)
    readonly property var subActions: [
        {
            id: "goto",
            label: "Ir para WS",
            dispatch: "workspace",
            color: "#00F0FF",
            glow: "rgba(0, 240, 255, 0.42)",
            fill0: "rgba(0, 240, 255, 0.36)",
            fill1: "rgba(255, 77, 141, 0.24)"
        },
        {
            id: "move",
            label: "Mover janela p/ WS",
            dispatch: "movetoworkspace",
            color: "#FF4D8D",
            glow: "rgba(255, 77, 141, 0.48)",
            fill0: "rgba(255, 77, 141, 0.48)",
            fill1: "rgba(168, 85, 247, 0.30)"
        },
        {
            id: "silent",
            label: "Enviar em 2º plano",
            dispatch: "movetoworkspacesilent",
            color: "#FFD166",
            glow: "rgba(255, 209, 102, 0.45)",
            fill0: "rgba(168, 85, 247, 0.46)",
            fill1: "rgba(255, 209, 102, 0.34)"
        }
    ]

    readonly property var activeSubAction: subActions[subActionIndex]

    // 8 workspaces contextuais do monitor atual (1–8 no HDMI-A-1 | 9–16 no DP-1)
    readonly property var monitorWsIds: currentMonitorName === "DP-1"
                                        ? [9, 10, 11, 12, 13, 14, 15, 16]
                                        : [1, 2, 3, 4, 5, 6, 7, 8]

    readonly property var currentMonObj: Hyprland.monitors
                                         ? Hyprland.monitors.values.find(m => m.name === currentMonitorName)
                                         : null
    readonly property int activeWsId: currentMonObj && currentMonObj.activeWorkspace
                                      ? currentMonObj.activeWorkspace.id
                                      : -1

    // Sempre que o mouse entrar em um novo setor, reseta para Sub-item 1 (Ir para WS)
    onHoveredIndexChanged: {
        subActionIndex = 0
        wheelCanvas.requestPaint()
    }

    function cycleSubAction(delta) {
        subActionIndex = (subActionIndex + delta + subActions.length) % subActions.length
        wheelCanvas.requestPaint()
    }

    function toggleWheelMonitor() {
        currentMonitorName = (currentMonitorName === "DP-1") ? "HDMI-A-1" : "DP-1"
        subActionIndex = 0
        wheelCanvas.requestPaint()
    }

    function resolveAppIcon(t) {
        if (!t) return ""
        var cls = (t.lastIpcObject && t.lastIpcObject.class) ? t.lastIpcObject.class : (t.wayland && t.wayland.appId ? t.wayland.appId : "")
        var title = t.title || ""
        var low = (cls + " " + title).toLowerCase()
        if (low.indexOf("youtube music") !== -1) {
            var ym = Quickshell.iconPath("youtube-music", true)
            if (ym !== "") return ym
        }
        if (cls) {
            var entry = DesktopEntries.heuristicLookup(cls)
            if (entry && entry.icon) {
                var p = Quickshell.iconPath(entry.icon, true)
                if (p !== "") return p
            }
            var p2 = Quickshell.iconPath(cls.split("_")[0].toLowerCase(), true)
            if (p2 !== "") return p2
        }
        if (low.indexOf("chrome") !== -1) return Quickshell.iconPath("google-chrome", true)
        if (low.indexOf("kitty") !== -1) return Quickshell.iconPath("kitty", true)
        if (low.indexOf("nautilus") !== -1) return Quickshell.iconPath("org.gnome.Nautilus", true)
        if (low.indexOf("telegram") !== -1) return Quickshell.iconPath("telegram", true)
        if (low.indexOf("idea") !== -1) return Quickshell.iconPath("intellij-idea-community", true) || Quickshell.iconPath("idea", true)
        return ""
    }

    function wsMeta(wsId) {
        var wsObj = Hyprland.workspaces ? Hyprland.workspaces.values.find(w => w.id === wsId) : null
        var count = (wsObj && wsObj.toplevels && wsObj.toplevels.values) ? wsObj.toplevels.values.length : 0
        var icon = ""
        var title = "Vazio"
        if (count > 0) {
            var firstWin = wsObj.toplevels.values[0]
            icon = resolveAppIcon(firstWin)
            var cls = (firstWin.lastIpcObject && firstWin.lastIpcObject.class) ? firstWin.lastIpcObject.class : ""
            title = firstWin.title || cls || (count + " janela" + (count > 1 ? "s" : ""))
        }
        return { id: wsId, count: count, icon: icon, title: title, active: wsId === activeWsId }
    }

    function openOnScreen(targetScreen) {
        if (targetScreen) {
            screen = targetScreen
            currentMonitorName = targetScreen.name
        } else if (Quickshell.screens.length > 0) {
            screen = Quickshell.screens[0]
            currentMonitorName = screen.name
        }
        hoveredIndex = -1
        pendingIndex = -1
        subActionIndex = 0
        openedTimestamp = Date.now()
        visible = true
        wheelCanvas.requestPaint()
        focusCatcher.forceActiveFocus()
    }

    function toggle(targetScreen) {
        if (visible && (!targetScreen || screen === targetScreen)) {
            close()
            return
        }
        if (targetScreen) {
            openOnScreen(targetScreen)
            return
        }
        detectMonProc.running = true
    }

    function close() {
        visible = false
        hoveredIndex = -1
        pendingIndex = -1
        subActionIndex = 0
    }

    function executeSlot(idx, actionIdx) {
        if (idx < 0 || idx >= monitorWsIds.length) return
        var targetWs = monitorWsIds[idx]
        var act = subActions[actionIdx >= 0 ? actionIdx : subActionIndex]
        close()
        Hyprland.dispatch(act.dispatch + " " + targetWs)
    }

    function flashAndExecute(idx) {
        if (idx < 0 || idx >= monitorWsIds.length) return
        var keepSub = (idx === hoveredIndex) ? subActionIndex : 0
        hoveredIndex = idx
        subActionIndex = keepSub
        pendingIndex = idx
        wheelCanvas.requestPaint()
        keyFlashTimer.restart()
    }

    Timer {
        id: keyFlashTimer
        interval: 135
        repeat: false
        onTriggered: {
            if (weaponWheel.pendingIndex >= 0) {
                var idx = weaponWheel.pendingIndex
                var actIdx = weaponWheel.subActionIndex
                weaponWheel.pendingIndex = -1
                weaponWheel.executeSlot(idx, actIdx)
            }
        }
    }

    Process {
        id: detectMonProc
        command: [
            "python3", "-c",
            "import json, subprocess\n" +
            "cur = json.loads(subprocess.check_output(['hyprctl', 'cursorpos', '-j'], text=True))\n" +
            "mons = json.loads(subprocess.check_output(['hyprctl', 'monitors', '-j'], text=True))\n" +
            "cx, cy = cur.get('x', 0), cur.get('y', 0)\n" +
            "chosen = None\n" +
            "for m in mons:\n" +
            "  if m['x'] <= cx < m['x'] + m['width'] and m['y'] <= cy < m['y'] + m['height']:\n" +
            "    chosen = m; break\n" +
            "if not chosen:\n" +
            "  chosen = next((m for m in mons if m.get('focused')), mons[0])\n" +
            "print(chosen['name'])\n"
        ]
        stdout: SplitParser {
            onRead: data => {
                var monName = data.trim()
                var list = Quickshell.screens
                var matched = null
                for (var i = 0; i < list.length; i++) {
                    if (list[i].name === monName) {
                        matched = list[i]
                        break
                    }
                }
                weaponWheel.openOnScreen(matched || (list.length > 0 ? list[0] : null))
            }
        }
    }

    FocusScope {
        id: focusCatcher
        anchors.fill: parent

        Keys.onEscapePressed: weaponWheel.close()
        Keys.onLeftPressed: weaponWheel.cycleSubAction(-1)
        Keys.onRightPressed: weaponWheel.cycleSubAction(1)
        Keys.onTabPressed: event => {
            event.accepted = true
            weaponWheel.toggleWheelMonitor()
        }
        Keys.onReturnPressed: {
            if (weaponWheel.hoveredIndex >= 0) weaponWheel.flashAndExecute(weaponWheel.hoveredIndex)
            else weaponWheel.close()
        }
        Keys.onSpacePressed: {
            if (Date.now() - weaponWheel.openedTimestamp < 250) return
            if (weaponWheel.hoveredIndex >= 0) weaponWheel.flashAndExecute(weaponWheel.hoveredIndex)
            else weaponWheel.close()
        }
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Tab) {
                event.accepted = true
                weaponWheel.toggleWheelMonitor()
            } else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_8) {
                weaponWheel.flashAndExecute(event.key - Qt.Key_1)
            }
        }

        // Backdrop escuro estilo GTA VI Weapon Wheel
        Rectangle {
            anchors.fill: parent
            color: "#96080412"
            MouseArea {
                anchors.fill: parent
                onClicked: weaponWheel.close()
            }
        }

        // Container da Roda Radial (510x510)
        Item {
            id: wheelContainer
            width: 510
            height: 510
            anchors.centerIn: parent

            // Scroll do mouse cicla entre os 3 sub-itens da categoria (Ir / Mover / 2º plano)
            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: event => {
                    if (event.angleDelta.y > 0) weaponWheel.cycleSubAction(-1)
                    else if (event.angleDelta.y < 0) weaponWheel.cycleSubAction(1)
                }
            }

            Canvas {
                id: wheelCanvas
                anchors.fill: parent
                property int hovIdx: weaponWheel.hoveredIndex
                property int subIdx: weaponWheel.subActionIndex
                property int actWs: weaponWheel.activeWsId
                property string monName: weaponWheel.currentMonitorName
                onHovIdxChanged: requestPaint()
                onSubIdxChanged: requestPaint()
                onActWsChanged: requestPaint()
                onMonNameChanged: requestPaint()

                onPaint: {
                    var ctx = getContext("2d")
                    ctx.clearRect(0, 0, width, height)
                    var cx = width / 2
                    var cy = height / 2
                    var rIn = 104
                    var rOut = 228
                    var ids = weaponWheel.monitorWsIds
                    var count = ids.length
                    var slice = (Math.PI * 2) / count
                    var gap = 0.042
                    var actSub = weaponWheel.activeSubAction

                    for (var i = 0; i < count; i++) {
                        var wsId = ids[i]
                        var isHov = (i === hovIdx)
                        var isAct = (wsId === actWs)
                        var meta = weaponWheel.wsMeta(wsId)
                        var startA = -Math.PI / 2 - slice / 2 + i * slice + gap / 2
                        var endA = startA + slice - gap

                        ctx.beginPath()
                        ctx.arc(cx, cy, isHov ? rOut + 10 : (isAct ? rOut + 4 : rOut), startA, endA, false)
                        ctx.arc(cx, cy, rIn, endA, startA, true)
                        ctx.closePath()

                        if (isHov) {
                            var grad = ctx.createRadialGradient(cx, cy, rIn, cx, cy, rOut + 10)
                            grad.addColorStop(0, actSub.fill0)
                            grad.addColorStop(1, actSub.fill1)
                            ctx.fillStyle = grad
                            ctx.fill()
                            ctx.save()
                            ctx.strokeStyle = actSub.glow
                            ctx.lineWidth = 7
                            ctx.stroke()
                            ctx.strokeStyle = actSub.color
                            ctx.lineWidth = 2.5
                            ctx.stroke()
                            ctx.restore()
                        } else if (isAct) {
                            var gradAct = ctx.createRadialGradient(cx, cy, rIn, cx, cy, rOut + 4)
                            gradAct.addColorStop(0, "rgba(255, 77, 141, 0.34)")
                            gradAct.addColorStop(1, "rgba(168, 85, 247, 0.22)")
                            ctx.fillStyle = gradAct
                            ctx.fill()
                            ctx.strokeStyle = "#FF4D8D"
                            ctx.lineWidth = 2.2
                            ctx.stroke()
                        } else {
                            ctx.fillStyle = meta.count > 0 ? "rgba(22, 14, 38, 0.88)" : "rgba(14, 10, 24, 0.80)"
                            ctx.fill()
                            ctx.strokeStyle = meta.count > 0 ? "rgba(0, 240, 255, 0.40)" : "rgba(255, 77, 141, 0.22)"
                            ctx.lineWidth = 1.5
                            ctx.stroke()
                        }
                    }

                    // Anel central Vice City (muda cor de acento conforme sub-ação ativa)
                    ctx.beginPath()
                    ctx.arc(cx, cy, rIn - 6, 0, Math.PI * 2)
                    ctx.fillStyle = "rgba(14, 10, 24, 0.95)"
                    ctx.fill()
                    var centerGrad = ctx.createLinearGradient(cx - rIn, cy - rIn, cx + rIn, cy + rIn)
                    centerGrad.addColorStop(0.0, hovIdx >= 0 ? actSub.color : "#FF4D8D")
                    centerGrad.addColorStop(1.0, hovIdx >= 0 ? "#FF4D8D" : "#00F0FF")
                    ctx.strokeStyle = centerGrad
                    ctx.lineWidth = 2.5
                    ctx.stroke()
                }
            }

            // 8 Setores Radiais com Número Real + Ícone/Contagem + Cor da Sub-ação
            Repeater {
                model: weaponWheel.monitorWsIds

                Item {
                    id: sectorItem
                    required property int modelData
                    required property int index
                    readonly property var info: weaponWheel.wsMeta(modelData)
                    readonly property bool isHov: weaponWheel.hoveredIndex === index
                    readonly property bool isAct: modelData === weaponWheel.activeWsId
                    readonly property color subColor: weaponWheel.activeSubAction.color
                    readonly property real angle: -Math.PI / 2 + index * ((Math.PI * 2) / weaponWheel.monitorWsIds.length)
                    readonly property real radius: isHov ? 172 : 165

                    x: wheelContainer.width / 2 + Math.cos(angle) * radius - 34
                    y: wheelContainer.height / 2 + Math.sin(angle) * radius - 34
                    width: 68
                    height: 68
                    scale: isHov ? 1.16 : (isAct ? 1.05 : 1.0)

                    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }

                    // Halo neon suave ao passar o mouse (cor reage à sub-ação) ou no WS ativo
                    Rectangle {
                        anchors.centerIn: parent
                        width: 56
                        height: 56
                        radius: 28
                        color: sectorItem.isHov
                               ? Qt.rgba(sectorItem.subColor.r, sectorItem.subColor.g, sectorItem.subColor.b, 0.18)
                               : "#24FF4D8D"
                        border.color: sectorItem.isHov ? sectorItem.subColor : "#FF4D8D"
                        border.width: 1
                        opacity: (sectorItem.isHov || sectorItem.isAct) ? 1.0 : 0.0
                        Behavior on opacity { NumberAnimation { duration: 140 } }
                    }

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 2

                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 4

                            Text {
                                text: sectorItem.modelData.toString()
                                font.family: "Nimbus Sans Narrow"
                                font.pixelSize: 22
                                font.weight: Font.Black
                                color: (sectorItem.isHov || sectorItem.isAct) ? "#ffffff" : (sectorItem.info.count > 0 ? "#00F0FF" : "#cbd5e1")
                            }

                            IconImage {
                                visible: sectorItem.info.icon !== ""
                                width: 16
                                height: 16
                                source: sectorItem.info.icon
                            }
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: sectorItem.info.count > 0
                                  ? (sectorItem.info.count + (sectorItem.info.count === 1 ? " app" : " apps"))
                                  : ("[" + (sectorItem.index + 1) + "]")
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 9
                            font.bold: sectorItem.info.count > 0 || sectorItem.isHov
                            color: sectorItem.isHov
                                   ? sectorItem.subColor
                                   : (sectorItem.isAct ? "#FF4D8D" : (sectorItem.info.count > 0 ? "#e2e8f0" : CyberTheme.textMuted))
                        }
                    }
                }
            }

            // Núcleo Central Estilo GTA V: Monitor (clicável/Tab) + WS + Sub-ação + < ● ○ ○ >
            ColumnLayout {
                anchors.centerIn: parent
                width: 174
                spacing: 2

                readonly property int targetWsId: weaponWheel.hoveredIndex >= 0
                                                  ? weaponWheel.monitorWsIds[weaponWheel.hoveredIndex]
                                                  : weaponWheel.activeWsId
                readonly property var focusInfo: weaponWheel.wsMeta(targetWsId)

                // Badge do Monitor Atual (Clique ou Tab alterna HDMI-A-1 <-> DP-1)
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    height: 20
                    implicitWidth: monRow.implicitWidth + 14
                    radius: 10
                    color: "#2400F0FF"
                    border.color: "#8C00F0FF"
                    border.width: 1

                    RowLayout {
                        id: monRow
                        anchors.centerIn: parent
                        spacing: 4
                        Text {
                            text: "󰍹"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 10
                            color: "#00F0FF"
                        }
                        Text {
                            text: weaponWheel.currentMonitorName
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 10
                            font.bold: true
                            color: "#ffffff"
                        }
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "WORKSPACES // VICE CITY"
                    font.family: CyberTheme.fontFamily
                    font.pixelSize: 7
                    font.bold: true
                    font.letterSpacing: 1.1
                    color: "#FF4D8D"
                }

                // Número do Workspace em destaque
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "WS " + (parent.targetWsId > 0 ? parent.targetWsId : "-")
                    font.family: "Nimbus Sans Narrow"
                    font.pixelSize: 24
                    font.weight: Font.Black
                    color: "#ffffff"
                }

                // Nome da Sub-ação selecionada (Ir / Mover / 2º Plano)
                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: weaponWheel.activeSubAction.label
                    font.family: CyberTheme.fontFamily
                    font.pixelSize: 10
                    font.bold: true
                    color: weaponWheel.activeSubAction.color
                }

                // Indicador de Paginação estilo GTA V: < ● ○ ○ > (1/3)
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 2
                    spacing: 6

                    Text {
                        text: "‹"
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 13
                        font.bold: true
                        color: weaponWheel.activeSubAction.color
                    }

                    Repeater {
                        model: 3
                        Rectangle {
                            required property int index
                            readonly property bool activeDot: weaponWheel.subActionIndex === index
                            width: activeDot ? 14 : 6
                            height: 6
                            radius: 3
                            color: activeDot ? weaponWheel.subActions[index].color : "#44ffffff"
                            Behavior on width { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        }
                    }

                    Text {
                        text: "›"
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 13
                        font.bold: true
                        color: weaponWheel.activeSubAction.color
                    }
                }

                // Dica rápida (Tab alterna monitor | Scroll cicla ação)
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 1
                    text: (weaponWheel.subActionIndex + 1) + "/3  •  [TAB] Monitor"
                    font.family: CyberTheme.fontFamily
                    font.pixelSize: 8
                    color: CyberTheme.textDim
                }
            }

            // MouseArea polar (clique no centro alterna monitor; clique no setor executa sub-ação)
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor

                function isInsideCenter(mx, my) {
                    var dx = mx - width / 2
                    var dy = my - height / 2
                    return Math.sqrt(dx * dx + dy * dy) < 96
                }

                function updateSlice(mx, my) {
                    var dx = mx - width / 2
                    var dy = my - height / 2
                    var dist = Math.sqrt(dx * dx + dy * dy)
                    if (dist < 96 || dist > 250) {
                        weaponWheel.hoveredIndex = -1
                        return
                    }
                    var count = weaponWheel.monitorWsIds.length
                    var slice = (Math.PI * 2) / count
                    var ang = Math.atan2(dy, dx) + Math.PI / 2 + slice / 2
                    while (ang < 0) ang += Math.PI * 2
                    while (ang >= Math.PI * 2) ang -= Math.PI * 2
                    weaponWheel.hoveredIndex = Math.floor(ang / slice) % count
                }

                onPositionChanged: mouse => updateSlice(mouse.x, mouse.y)
                onExited: weaponWheel.hoveredIndex = -1
                onClicked: mouse => {
                    if (isInsideCenter(mouse.x, mouse.y)) {
                        weaponWheel.toggleWheelMonitor()
                        return
                    }
                    updateSlice(mouse.x, mouse.y)
                    if (weaponWheel.hoveredIndex >= 0) {
                        weaponWheel.flashAndExecute(weaponWheel.hoveredIndex)
                    } else {
                        weaponWheel.close()
                    }
                }
            }
        }
    }
}

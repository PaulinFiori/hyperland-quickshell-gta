import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Widgets
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Services.Mpris
import Quickshell.Services.SystemTray
import Quickshell.Io

PanelWindow {
    id: barRoot

    WlrLayershell.layer: WlrLayer.Top

    property var modelData
    screen: modelData

    anchors {
        top: true
        left: true
        right: true
    }

    margins {
        top: 6
        left: 10
        right: 10
        bottom: 0
    }

    implicitHeight: 44
    color: "transparent"

    // Identificação do Monitor e seus Workspaces
    readonly property string monitorName: modelData ? modelData.name : ""
    readonly property var currentMon: Hyprland.monitors ? Hyprland.monitors.values.find(m => m.name === monitorName) : null
    readonly property int activeWsId: currentMon && currentMon.activeWorkspace ? currentMon.activeWorkspace.id : -1
    readonly property bool isMonFocused: currentMon ? currentMon.focused : false

    readonly property var dayNames: [
        "domingo", "segunda-feira", "terça-feira", "quarta-feira",
        "quinta-feira", "sexta-feira", "sábado"
    ]
    readonly property var monthNames: [
        "janeiro", "fevereiro", "março", "abril", "maio", "junho",
        "julho", "agosto", "setembro", "outubro", "novembro", "dezembro"
    ]

    readonly property var monitorWorkspaces: {
        var base = (monitorName === "DP-1") ? [9, 10, 11, 12, 13, 14, 15, 16] : [1, 2, 3, 4, 5, 6, 7, 8];
        return base;
    }

    // Inibidor nativo Wayland (Modo Café)
    IdleInhibitor {
        enabled: root.caffeineActive
        window: barRoot
    }

    // Relógio do Sistema
    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }

    // Carga de CPU/GPU para acender estrelas do Wanted Level (atualizado a cada 8s)
    property int sysLoadStars: 0

    Process {
        id: wantedLoadProc
        command: [
            "python3", "-c",
            "import os, glob\n" +
            "cpu_pct = 0\n" +
            "try:\n" +
            "  with open('/proc/loadavg') as f: l1 = float(f.read().split()[0])\n" +
            "  cpu_pct = int((l1 / (os.cpu_count() or 8)) * 100)\n" +
            "except Exception: pass\n" +
            "gpu_pct = 0\n" +
            "for p in glob.glob('/sys/class/drm/card*/device/gpu_busy_percent'):\n" +
            "  try:\n" +
            "    with open(p) as f: gpu_pct = max(gpu_pct, int(f.read().strip()))\n" +
            "  except Exception: pass\n" +
            "peak = max(cpu_pct, gpu_pct)\n" +
            "stars = 5 if peak >= 92 else (4 if peak >= 80 else (3 if peak >= 65 else (2 if peak >= 50 else (1 if peak >= 35 else 0))))\n" +
            "print(stars)\n"
        ]
        stdout: SplitParser {
            onRead: data => {
                var v = parseInt(data.trim())
                if (!isNaN(v)) barRoot.sysLoadStars = Math.max(0, Math.min(5, v))
            }
        }
    }

    Timer {
        interval: 8000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!wantedLoadProc.running) wantedLoadProc.running = true
    }

    // Componente de Pílula Glass Vice City com Borda Gradiente Rosa → Ciano (1.5px)
    component VicePill: Item {
        id: pillBox
        property color c1: "#FF4D8D"
        property color c2: "#00F0FF"
        property real rad: 14

        Canvas {
            anchors.fill: parent
            property color col1: pillBox.c1
            property color col2: pillBox.c2
            onCol1Changed: requestPaint()
            onCol2Changed: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()

            onPaint: {
                var ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)
                var r = pillBox.rad
                var x = 1.25, y = 1.25, w = width - 2.5, h = height - 2.5
                if (w <= 0 || h <= 0) return

                ctx.beginPath()
                ctx.moveTo(x + r, y)
                ctx.lineTo(x + w - r, y)
                ctx.quadraticCurveTo(x + w, y, x + w, y + r)
                ctx.lineTo(x + w, y + h - r)
                ctx.quadraticCurveTo(x + w, y + h, x + w - r, y + h)
                ctx.lineTo(x + r, y + h)
                ctx.quadraticCurveTo(x, y + h, x, y + h - r)
                ctx.lineTo(x, y + r)
                ctx.quadraticCurveTo(x, y, x + r, y)
                ctx.closePath()

                ctx.fillStyle = "rgba(14, 10, 24, 0.78)"
                ctx.fill()

                var grad = ctx.createLinearGradient(0, 0, width, 0)
                grad.addColorStop(0.0, col1)
                grad.addColorStop(1.0, col2)
                ctx.strokeStyle = grad
                ctx.lineWidth = 1.5
                ctx.stroke()
            }
        }
    }

    Item {
        anchors.fill: parent

        // =========================================================================
        // 1. PÍLULA ESQUERDA: WORKSPACES NUMERADOS + LAUNCHER / WHEEL / FERRAMENTAS
        // =========================================================================
        VicePill {
            id: leftPill
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            height: 40
            width: leftPillRow.implicitWidth + 20

            RowLayout {
                id: leftPillRow
                anchors.centerIn: parent
                spacing: 6

                // Workspaces numerados em quadrados neon estilo Vice City
                Repeater {
                    model: barRoot.monitorWorkspaces

                    Rectangle {
                        id: wsBtn
                        required property int modelData

                        readonly property var currentWs: Hyprland.workspaces.values.find(w => w.id === modelData)
                        readonly property bool isActive: barRoot.activeWsId === modelData
                        readonly property bool isFocusedActive: isActive && barRoot.isMonFocused
                        readonly property bool isVisibleActive: isActive && !barRoot.isMonFocused
                        readonly property bool isOccupied: currentWs !== undefined && currentWs.toplevels.values.length > 0

                        width: 26
                        height: 26
                        radius: 7
                        color: wsBtn.isFocusedActive
                               ? CyberTheme.crimson
                               : (wsBtn.isVisibleActive
                                  ? Qt.rgba(CyberTheme.crimson.r, CyberTheme.crimson.g, CyberTheme.crimson.b, 0.45)
                                  : (wsMouse.containsMouse
                                     ? Qt.rgba(CyberTheme.viceCyan.r, CyberTheme.viceCyan.g, CyberTheme.viceCyan.b, 0.22)
                                     : "#44160e26"))
                        border.color: wsBtn.isFocusedActive
                                      ? CyberTheme.crimsonBright
                                      : (wsBtn.isOccupied ? CyberTheme.viceCyan : "#38ffffff")
                        border.width: wsBtn.isFocusedActive || wsBtn.isOccupied ? 1 : 1

                        Text {
                            anchors.centerIn: parent
                            text: wsBtn.modelData
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 12
                            font.bold: wsBtn.isActive || wsBtn.isOccupied
                            color: wsBtn.isActive
                                   ? "#ffffff"
                                   : (wsBtn.isOccupied ? "#e2e8f0" : CyberTheme.textMuted)
                        }

                        // Micro ponto indicador quando ocupado e não ativo
                        Rectangle {
                            visible: wsBtn.isOccupied && !wsBtn.isActive
                            width: 4
                            height: 4
                            radius: 2
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 2
                            color: CyberTheme.crimsonBright
                        }

                        MouseArea {
                            id: wsMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Hyprland.dispatch("workspace " + wsBtn.modelData)
                            onEntered: {
                                if (wsBtn.isOccupied && !wsBtn.isActive && wsBtn.currentWs && wsBtn.currentWs.toplevels) {
                                    wsPreview.showFor(barRoot.modelData, wsBtn.modelData, wsBtn.currentWs.toplevels.values)
                                }
                            }
                            onExited: wsPreview.scheduleHide()
                        }
                    }
                }

                // Divisor vertical sutil
                Rectangle {
                    width: 1
                    height: 18
                    color: "#33ffffff"
                    Layout.leftMargin: 2
                    Layout.rightMargin: 2
                }

                // Botão Menu Vice City (Esquerdo = Launcher | Direito = Weapon Wheel)
                Rectangle {
                    width: 26
                    height: 26
                    radius: 7
                    color: menuMouse.containsMouse ? Qt.rgba(CyberTheme.crimson.r, CyberTheme.crimson.g, CyberTheme.crimson.b, 0.35) : "transparent"
                    Image {
                        anchors.centerIn: parent
                        width: 20
                        height: 20
                        source: "file:///home/paulo/.config/quickshell/assets/vice-menu.svg"
                        sourceSize: Qt.size(40, 40)
                        smooth: true
                    }
                    MouseArea {
                        id: menuMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton) weaponWheel.toggle(barRoot.modelData)
                            else launcherWindow.toggle(barRoot.modelData)
                        }
                    }
                }

                // Botão GTA Weapon Wheel
                Rectangle {
                    width: 26
                    height: 26
                    radius: 7
                    color: wheelMouse.containsMouse ? Qt.rgba(CyberTheme.viceCyan.r, CyberTheme.viceCyan.g, CyberTheme.viceCyan.b, 0.25) : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: "󰀻"
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 15
                        color: (wheelMouse.containsMouse || weaponWheel.visible) ? CyberTheme.viceCyan : CyberTheme.crimsonBright
                    }
                    MouseArea {
                        id: wheelMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: weaponWheel.toggle(barRoot.modelData)
                    }
                }

                // Clipboard
                Rectangle {
                    width: 24
                    height: 24
                    radius: 6
                    color: clipMouse.containsMouse ? "#28ffffff" : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: "󰅌"
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 13
                        color: clipMouse.containsMouse ? CyberTheme.viceCyan : CyberTheme.textDim
                    }
                    MouseArea {
                        id: clipMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: clipboardPopup.toggle(barRoot.modelData)
                    }
                }

                // Screenshot
                Rectangle {
                    width: 24
                    height: 24
                    radius: 6
                    color: shotMouse.containsMouse ? "#28ffffff" : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: "󰄀"
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 13
                        color: shotMouse.containsMouse ? CyberTheme.crimsonBright : CyberTheme.textDim
                    }
                    MouseArea {
                        id: shotMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: screenshotOverlay.open(barRoot.modelData)
                    }
                }

                // Carrossel de Wallpapers Vice City
                Rectangle {
                    width: 24
                    height: 24
                    radius: 6
                    color: wpMouse.containsMouse ? "#28ffffff" : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: "󰸉"
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 13
                        color: (wpMouse.containsMouse || wallpaperCarousel.visible) ? "#00F0FF" : CyberTheme.textDim
                    }
                    MouseArea {
                        id: wpMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: wallpaperCarousel.toggle(barRoot.modelData)
                    }
                }

                // Modo Café (IdleInhibitor)
                Rectangle {
                    width: 24
                    height: 24
                    radius: 6
                    color: root.caffeineActive ? Qt.rgba(CyberTheme.viceSunset.r, CyberTheme.viceSunset.g, CyberTheme.viceSunset.b, 0.28) : (cafMouse.containsMouse ? "#28ffffff" : "transparent")
                    Text {
                        anchors.centerIn: parent
                        text: root.caffeineActive ? "󰅶" : "󰛊"
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 13
                        color: root.caffeineActive ? CyberTheme.viceGold : CyberTheme.textDim
                    }
                    MouseArea {
                        id: cafMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.caffeineActive = !root.caffeineActive
                    }
                }
            }
        }

        // =========================================================================
        // 2. PÍLULA CENTRAL: RADAR + RELÓGIO & DATA POR EXTENSO + GLOBO TÁTICO
        // =========================================================================
        VicePill {
            id: centerPill
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            height: 40
            width: Math.max(248, centerRow.implicitWidth + 28)

            RowLayout {
                id: centerRow
                anchors.centerIn: parent
                spacing: 14

                // Radar tático esquerdo (estilo minimapa GTA)
                Canvas {
                    width: 24
                    height: 24
                    onPaint: {
                        var ctx = getContext("2d")
                        ctx.clearRect(0, 0, width, height)
                        ctx.strokeStyle = "#00f5ff"
                        ctx.lineWidth = 1.2
                        ctx.beginPath()
                        ctx.arc(12, 12, 10, 0, Math.PI * 2)
                        ctx.stroke()
                        ctx.strokeStyle = "rgba(255, 46, 151, 0.75)"
                        ctx.beginPath()
                        ctx.moveTo(12, 12); ctx.lineTo(12, 3); ctx.lineTo(18, 7); ctx.closePath()
                        ctx.fillStyle = "rgba(255, 46, 151, 0.45)"
                        ctx.fill()
                        ctx.stroke()
                        ctx.fillStyle = "#ffffff"
                        ctx.beginPath(); ctx.arc(12, 12, 2, 0, Math.PI * 2); ctx.fill()
                    }
                }

                // Hora (fonte condensada pesada estilo GTA) + Data limpa
                ColumnLayout {
                    spacing: -2
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Qt.formatDateTime(clock.date, "HH:mm:ss")
                        font.family: "Nimbus Sans Narrow"
                        font.pixelSize: 18
                        font.weight: Font.Black
                        font.letterSpacing: 1.0
                        color: "#ffffff"
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: barRoot.dayNames[clock.date.getDay()] + ", " + clock.date.getDate() + " de " + barRoot.monthNames[clock.date.getMonth()]
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 9
                        color: CyberTheme.textDim
                    }
                }

                // Globo tático direito
                Text {
                    text: "󰇧"
                    font.family: CyberTheme.fontFamily
                    font.pixelSize: 17
                    color: CyberTheme.crimsonBright
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) calendarProcess.running = true
                    else dashboardWindow.toggle(barRoot.modelData)
                }
            }
        }

        // =========================================================================
        // 2.5 PÍLULA DE MÍDIA / EQUALIZADOR VICE CITY (Ao lado do relógio)
        // Clique = abre MediaPopup (com arraste/play/seek) | Arrastar = trocar faixa
        // =========================================================================
        VicePill {
            id: mediaPill
            readonly property var activePlayer: Mpris.players && Mpris.players.values.length > 0 ? Mpris.players.values[0] : null
            readonly property bool isPlaying: activePlayer !== null && activePlayer.playbackState === MprisPlaybackState.Playing

            visible: activePlayer !== null && (activePlayer.trackTitle || "") !== ""
            anchors.left: centerPill.right
            anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            height: 40
            width: Math.min(248, mediaPillRow.implicitWidth + 24)

            RowLayout {
                id: mediaPillRow
                anchors.centerIn: parent
                spacing: 8

                // Mini Equalizador Neon Rosa & Ciano animado
                Canvas {
                    id: miniEqCanvas
                    width: 46
                    height: 18
                    property real phase: 0.0

                    Timer {
                        interval: 60
                        running: mediaPill.visible && mediaPill.isPlaying
                        repeat: true
                        onTriggered: {
                            miniEqCanvas.phase += 0.30
                            miniEqCanvas.requestPaint()
                        }
                    }

                    Component.onCompleted: requestPaint()

                    onPaint: {
                        var ctx = getContext("2d")
                        ctx.clearRect(0, 0, width, height)
                        var bars = 10
                        var gap = 2
                        var bw = Math.max(2, (width - (bars - 1) * gap) / bars)
                        for (var i = 0; i < bars; i++) {
                            var amp = mediaPill.isPlaying
                                ? Math.abs(Math.sin(i * 0.65 + phase) * 0.6 + Math.cos(i * 1.3 - phase * 1.5) * 0.4)
                                : 0.18
                            var bh = Math.max(3, height * amp)
                            var bx = i * (bw + gap)
                            ctx.fillStyle = (i % 2 === 0) ? "#FF4D8D" : "#00F0FF"
                            ctx.fillRect(bx, height - bh, bw, bh)
                        }
                    }
                }

                Text {
                    Layout.maximumWidth: 164
                    elide: Text.ElideRight
                    text: mediaPill.activePlayer ? (mediaPill.activePlayer.trackTitle || "Mídia") : ""
                    font.family: CyberTheme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                    color: "#ffffff"
                }
            }

            // Clique abre o card completo | Arrastar esquerda/direita troca de música | Botão direito pausa/toca
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                property real pressX: 0
                property bool dragged: false

                onPressed: mouse => {
                    pressX = mouse.x
                    dragged = false
                }
                onPositionChanged: mouse => {
                    if (pressed && Math.abs(mouse.x - pressX) > 28) {
                        dragged = true
                    }
                }
                onReleased: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        if (mediaPill.activePlayer) mediaPill.activePlayer.togglePlaying()
                        return
                    }
                    var dx = mouse.x - pressX
                    if (dragged && mediaPill.activePlayer) {
                        if (dx > 28) mediaPill.activePlayer.next()
                        else if (dx < -28) mediaPill.activePlayer.previous()
                    } else {
                        mediaPopup.toggle(barRoot.modelData)
                    }
                }
            }
        }

        // =========================================================================
        // 3. PÍLULA DIREITA: 5 ESTRELAS WANTED + TRAY + REDE/BT/SOM/SETTINGS/POWER
        // =========================================================================
        VicePill {
            id: rightPill
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            height: 40
            width: rightPillRow.implicitWidth + 22

            RowLayout {
                id: rightPillRow
                anchors.centerIn: parent
                spacing: 8

                // 5 Estrelas de Procurado GTA (Notificações pendentes OU carga elevada de CPU/GPU)
                Item {
                    implicitWidth: starsRow.implicitWidth
                    implicitHeight: 24

                    RowLayout {
                        id: starsRow
                        anchors.centerIn: parent
                        spacing: 2
                        readonly property int notifStars: notifManager.dndEnabled ? 0 : Math.min(5, notifManager.totalCount)
                        readonly property int wantedStars: Math.min(5, Math.max(notifStars, barRoot.sysLoadStars))

                        Text {
                            visible: notifManager.dndEnabled
                            text: "󰂛"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 13
                            color: CyberTheme.textMuted
                        }

                        Repeater {
                            model: notifManager.dndEnabled ? 0 : 5
                            Text {
                                required property int index
                                readonly property bool isLit: index < starsRow.wantedStars
                                text: isLit ? "★" : "☆"
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 13
                                color: isLit
                                       ? (index < starsRow.notifStars ? "#ffffff" : "#00F0FF")
                                       : "#40ffffff"
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mouse => {
                            if (mouse.button === Qt.LeftButton) notificationPopup.toggle(barRoot.modelData)
                            else if (mouse.button === Qt.RightButton) notifManager.clearAll()
                            else if (mouse.button === Qt.MiddleButton) notifManager.toggleDnd()
                        }
                    }
                }

                // Divisor
                Rectangle {
                    width: 1
                    height: 18
                    color: "#33ffffff"
                }

                // SystemTray (Apps em segundo plano com menu nativo no botão direito)
                RowLayout {
                    visible: SystemTray.items.values.length > 0
                    spacing: 5

                    Repeater {
                        model: SystemTray.items

                        Item {
                            id: traySlot
                            required property var modelData
                            width: 18
                            height: 18

                            IconImage {
                                anchors.centerIn: parent
                                width: 15
                                height: 15
                                source: traySlot.modelData.icon
                            }

                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: mouse => {
                                    if (mouse.button === Qt.RightButton) {
                                        if (traySlot.modelData.hasMenu) {
                                            var pos = traySlot.mapToItem(null, 0, traySlot.height + 6)
                                            traySlot.modelData.display(barRoot, pos.x, pos.y)
                                        } else {
                                            traySlot.modelData.secondaryActivate()
                                        }
                                    } else if (mouse.button === Qt.MiddleButton) {
                                        traySlot.modelData.secondaryActivate()
                                    } else {
                                        if (traySlot.modelData.onlyMenu && traySlot.modelData.hasMenu) {
                                            var pos2 = traySlot.mapToItem(null, 0, traySlot.height + 6)
                                            traySlot.modelData.display(barRoot, pos2.x, pos2.y)
                                        } else {
                                            traySlot.modelData.activate()
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Wi-Fi
                Text {
                    text: "󰤨"
                    font.family: CyberTheme.fontFamily
                    font.pixelSize: 14
                    color: (wifiMouse.containsMouse || wifiPopup.visible) ? CyberTheme.viceCyan : "#e2e8f0"
                    MouseArea {
                        id: wifiMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: wifiPopup.toggle(barRoot.modelData)
                    }
                }

                // Bluetooth
                Text {
                    text: "󰂯"
                    font.family: CyberTheme.fontFamily
                    font.pixelSize: 14
                    color: (btMouse.containsMouse || bluetoothPopup.visible) ? CyberTheme.viceCyan : "#e2e8f0"
                    MouseArea {
                        id: btMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: bluetoothPopup.toggle(barRoot.modelData)
                    }
                }

                // Volume (scroll ajusta, clique abre mixer, direito muta)
                Item {
                    implicitWidth: volInnerRow.implicitWidth
                    implicitHeight: 24

                    RowLayout {
                        id: volInnerRow
                        anchors.centerIn: parent
                        spacing: 4
                        Text {
                            text: volumePopup.volumeIcon
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 14
                            color: volumePopup.muted ? CyberTheme.textMuted : "#ffffff"
                        }
                        Text {
                            text: volumePopup.muted ? "MUTE" : (volumePopup.volumePercent + "%")
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 10
                            font.bold: true
                            color: volumePopup.muted ? CyberTheme.textMuted : CyberTheme.textDim
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton) volumePopup.toggleMute()
                            else volumePopup.toggle(barRoot.modelData)
                        }
                        onWheel: wheel => volumePopup.stepVolume(wheel.angleDelta.y > 0 ? 5 : -5)
                    }
                }

                // Configurações (Esquerdo = Rápidas | Direito = Janela Completa)
                Text {
                    text: "⚙"
                    font.family: CyberTheme.fontFamily
                    font.pixelSize: 15
                    color: (settingsMouse.containsMouse || settingsPopup.visible) ? CyberTheme.crimsonBright : "#e2e8f0"
                    MouseArea {
                        id: settingsMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton) settingsWindow.toggle(barRoot.modelData)
                            else settingsPopup.toggle(barRoot.modelData)
                        }
                    }
                }

                // Botão Power / Pause Menu (Esquerdo = Pause Menu | Direito = CyberLock)
                Rectangle {
                    width: 24
                    height: 24
                    radius: 12
                    color: powerMouse.containsMouse ? CyberTheme.crimson : Qt.rgba(CyberTheme.crimson.r, CyberTheme.crimson.g, CyberTheme.crimson.b, 0.35)
                    border.color: CyberTheme.crimsonBright
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "⏻"
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 12
                        color: "#ffffff"
                    }

                    MouseArea {
                        id: powerMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton) Hyprland.dispatch("exec /home/paulo/.config/hypr/scripts/lock.sh")
                            else powerMenuPopup.toggle(barRoot.modelData)
                        }
                    }
                }
            }
        }
    }

    Process {
        id: calendarProcess
        command: ["/bin/bash", "/home/paulo/.config/hypr/scripts/calendar.sh"]
    }
}

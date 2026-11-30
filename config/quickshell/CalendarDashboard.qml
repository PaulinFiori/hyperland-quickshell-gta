import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Widgets
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Io

PanelWindow {
    id: dashboardWindow

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    visible: false

    // Estado de navegação e abas
    property int activeTab: 0 // 0: Dashboard, 1: Media, 2: Performance, 3: Workspaces
    property int viewYear: new Date().getFullYear()
    property int viewMonth: new Date().getMonth()

    // Métricas ao vivo (atualizadas somente com o popup aberto)
    property string uptimeText: "calculando..."
    property real cpuRatio: 0.15
    property real ramRatio: 0.35
    property real diskRatio: 0.45
    property real gpuRatio: 0.05
    property string cpuLabel: "15%"
    property string ramLabel: "35%"
    property string diskLabel: "45%"
    property string gpuLabel: "5%"
    property string cpuTempText: "42°C"
    property string gpuTempText: "45°C"
    property real cpuTempRatio: 0.42
    property real gpuTempRatio: 0.45
    property string ramUsedText: "4.0GiB"
    property string diskUsedText: "120GiB"

    // Clima e Notícias Tech (cacheados)
    property string weatherTemp: "--°C"
    property string weatherCond: "Clima"
    property string weatherIcon: "󰖙"
    property real lastWeatherFetch: 0
    property var techNews: []
    property real lastNewsFetch: 0

    // Player MPRIS ativo
    readonly property var activePlayer: Mpris.players.values.length > 0 ? Mpris.players.values[0] : null

    readonly property var monthNames: [
        "Janeiro", "Fevereiro", "Março", "Abril", "Maio", "Junho",
        "Julho", "Agosto", "Setembro", "Outubro", "Novembro", "Dezembro"
    ]
    readonly property var shortDayNames: ["Dom", "Seg", "Ter", "Qua", "Qui", "Sex", "Sáb"]
    readonly property var weekHeaders: ["Seg", "Ter", "Qua", "Qui", "Sex", "Sáb", "Dom"]

    function toggle(targetScreen) {
        if (visible && (!targetScreen || screen === targetScreen)) {
            visible = false
            return
        }
        if (targetScreen) {
            screen = targetScreen
        }
        visible = true
        var now = new Date()
        viewYear = now.getFullYear()
        viewMonth = now.getMonth()
        focusCatcher.forceActiveFocus()
        statsProcess.running = true
        var nowMs = Date.now()
        if (nowMs - lastWeatherFetch > 900000 || weatherTemp === "--°C") {
            lastWeatherFetch = nowMs
            weatherProcess.running = true
        }
        if (nowMs - lastNewsFetch > 900000 || techNews.length === 0) {
            lastNewsFetch = nowMs
            newsProcess.running = true
        }
    }

    function close() {
        visible = false
    }

    function prevMonth() {
        if (viewMonth === 0) {
            viewMonth = 11
            viewYear -= 1
        } else {
            viewMonth -= 1
        }
    }

    function nextMonth() {
        if (viewMonth === 11) {
            viewMonth = 0
            viewYear += 1
        } else {
            viewMonth += 1
        }
    }

    function resetToday() {
        var now = new Date()
        viewYear = now.getFullYear()
        viewMonth = now.getMonth()
    }

    readonly property var calendarDays: {
        var y = viewYear
        var m = viewMonth
        var now = new Date()
        var todayY = now.getFullYear()
        var todayM = now.getMonth()
        var todayD = now.getDate()

        var firstDay = new Date(y, m, 1).getDay() // 0=Dom, 1=Seg...
        var mondayOffset = (firstDay + 6) % 7
        var daysInMonth = new Date(y, m + 1, 0).getDate()
        var daysInPrev = new Date(y, m, 0).getDate()

        var cells = []
        for (var i = mondayOffset - 1; i >= 0; i--) {
            cells.push({ day: daysInPrev - i, inMonth: false, isToday: false })
        }
        for (var d = 1; d <= daysInMonth; d++) {
            cells.push({
                day: d,
                inMonth: true,
                isToday: (y === todayY && m === todayM && d === todayD)
            })
        }
        var nextDay = 1
        while (cells.length < 42) {
            cells.push({ day: nextDay++, inMonth: false, isToday: false })
        }
        return cells
    }

    SystemClock {
        id: dashClock
        precision: SystemClock.Minutes
    }

    // Timer de telemetria (ativo apenas quando o popup está visível)
    Timer {
        interval: 2500
        running: dashboardWindow.visible
        repeat: true
        onTriggered: statsProcess.running = true
    }

    Process {
        id: statsProcess
        command: [
            "python3", "-c",
            "import json, shutil, subprocess, glob, os\n" +
            "try:\n" +
            "  up = subprocess.check_output(['uptime', '-p']).decode().strip()\n" +
            "except: up = 'ativo'\n" +
            "cpu = 0.0\n" +
            "try:\n" +
            "  with open('/proc/loadavg') as f: load = float(f.read().split()[0])\n" +
            "  cores = os.cpu_count() or 4\n" +
            "  cpu = min(1.0, load / cores)\n" +
            "except: pass\n" +
            "ram = 0.0; ram_gib = '0.0GiB'\n" +
            "try:\n" +
            "  info = {}\n" +
            "  with open('/proc/meminfo') as f:\n" +
            "    for l in f:\n" +
            "      p = l.split()\n" +
            "      if len(p) >= 2: info[p[0].rstrip(':')] = int(p[1])\n" +
            "  tot = info.get('MemTotal', 1)\n" +
            "  avail = info.get('MemAvailable', 0)\n" +
            "  used_kb = max(0, tot - avail)\n" +
            "  ram = max(0.0, min(1.0, used_kb / tot))\n" +
            "  ram_gib = f'{used_kb / (1024*1024):.1f}GiB'\n" +
            "except: pass\n" +
            "du = shutil.disk_usage('/')\n" +
            "disk = du.used / du.total if du.total else 0.0\n" +
            "disk_gib = f'{int(du.used / (1024**3))}GiB'\n" +
            "cpu_t = 0; gpu_t = 0; gpu_u = 0.0\n" +
            "for p in glob.glob('/sys/class/hwmon/hwmon*'):\n" +
            "  try:\n" +
            "    name = open(p + '/name').read().strip()\n" +
            "    if name in ('k10temp', 'coretemp') and os.path.exists(p + '/temp1_input'):\n" +
            "      cpu_t = int(open(p + '/temp1_input').read().strip()) // 1000\n" +
            "    elif name == 'amdgpu' and os.path.exists(p + '/temp1_input'):\n" +
            "      gpu_t = int(open(p + '/temp1_input').read().strip()) // 1000\n" +
            "  except: pass\n" +
            "for g in glob.glob('/sys/class/drm/card*/device/gpu_busy_percent'):\n" +
            "  try:\n" +
            "    gpu_u = int(open(g).read().strip()) / 100.0; break\n" +
            "  except: pass\n" +
            "print(json.dumps({'up': up, 'cpu': round(cpu, 2), 'ram': round(ram, 2), 'disk': round(disk, 2), 'gpu': round(gpu_u, 2), 'cpu_t': cpu_t, 'gpu_t': gpu_t, 'ram_gib': ram_gib, 'disk_gib': disk_gib}))\n"
        ]
        stdout: SplitParser {
            onRead: data => {
                try {
                    var s = JSON.parse(data.trim())
                    if (s.up) dashboardWindow.uptimeText = s.up
                    if (s.cpu !== undefined) {
                        dashboardWindow.cpuRatio = s.cpu
                        dashboardWindow.cpuLabel = Math.round(s.cpu * 100) + "%"
                    }
                    if (s.ram !== undefined) {
                        dashboardWindow.ramRatio = s.ram
                        dashboardWindow.ramLabel = Math.round(s.ram * 100) + "%"
                    }
                    if (s.disk !== undefined) {
                        dashboardWindow.diskRatio = s.disk
                        dashboardWindow.diskLabel = Math.round(s.disk * 100) + "%"
                    }
                    if (s.gpu !== undefined) {
                        dashboardWindow.gpuRatio = s.gpu
                        dashboardWindow.gpuLabel = Math.round(s.gpu * 100) + "%"
                    }
                    if (s.cpu_t > 0) {
                        dashboardWindow.cpuTempText = s.cpu_t + "°C"
                        dashboardWindow.cpuTempRatio = Math.min(1.0, s.cpu_t / 95.0)
                    }
                    if (s.gpu_t > 0) {
                        dashboardWindow.gpuTempText = s.gpu_t + "°C"
                        dashboardWindow.gpuTempRatio = Math.min(1.0, s.gpu_t / 95.0)
                    }
                    if (s.ram_gib) dashboardWindow.ramUsedText = s.ram_gib
                    if (s.disk_gib) dashboardWindow.diskUsedText = s.disk_gib
                } catch(e) {}
            }
        }
    }

    Process {
        id: weatherProcess
        command: ["bash", "-c", "curl -s --max-time 4 'https://wttr.in/?format=%t|%C&lang=pt' 2>/dev/null || echo '--°C|Offline'"]
        stdout: SplitParser {
            onRead: data => {
                var line = data.trim()
                if (line.indexOf("|") !== -1) {
                    var parts = line.split("|")
                    var temp = parts[0].replace("+", "").trim()
                    var cond = parts[1].trim()
                    if (temp && temp.indexOf("Unknown") === -1 && temp.length < 12) {
                        dashboardWindow.weatherTemp = temp
                        dashboardWindow.weatherCond = cond.length > 18 ? cond.substring(0, 16) + "…" : cond
                        var lc = cond.toLowerCase()
                        if (lc.indexOf("chuva") !== -1 || lc.indexOf("rain") !== -1) dashboardWindow.weatherIcon = "󰖗"
                        else if (lc.indexOf("nublado") !== -1 || lc.indexOf("cloud") !== -1) dashboardWindow.weatherIcon = "󰖐"
                        else if (lc.indexOf("tempest") !== -1 || lc.indexOf("storm") !== -1) dashboardWindow.weatherIcon = "󰖓"
                        else dashboardWindow.weatherIcon = "󰖙"
                    }
                }
            }
        }
    }

    Process {
        id: gnomeCalProcess
        command: ["/bin/bash", "/home/paulo/.config/hypr/scripts/calendar.sh"]
    }

    Process {
        id: openLinkProc
    }

    Process {
        id: newsProcess
        command: [
            "python3", "-c",
            "import json, urllib.request, xml.etree.ElementTree as ET\n" +
            "feeds = [('Olhar Digital', 'https://olhardigital.com.br/feed/'), ('G1 Tech', 'https://g1.globo.com/rss/g1/tecnologia/'), ('Tecnoblog', 'https://tecnoblog.net/feed/')]\n" +
            "out = []\n" +
            "for src, url in feeds:\n" +
            "  try:\n" +
            "    req = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'})\n" +
            "    root = ET.fromstring(urllib.request.urlopen(req, timeout=3).read())\n" +
            "    for it in root.findall('.//item')[:2]:\n" +
            "      t = (it.findtext('title') or '').strip()\n" +
            "      l = (it.findtext('link') or '').strip()\n" +
            "      if t: out.append({'src': src, 'title': t, 'link': l})\n" +
            "    if len(out) >= 3: break\n" +
            "  except: continue\n" +
            "print(json.dumps(out[:3], ensure_ascii=False))\n"
        ]
        stdout: SplitParser {
            onRead: data => {
                try {
                    var parsed = JSON.parse(data.trim())
                    if (parsed && parsed.length > 0) dashboardWindow.techNews = parsed
                } catch(e) {}
            }
        }
    }

    // Captura ESC para fechar
    FocusScope {
        id: focusCatcher
        anchors.fill: parent
        Keys.onEscapePressed: dashboardWindow.close()

        // Backdrop clicável para fechar ao clicar fora
        MouseArea {
            anchors.fill: parent
            onClicked: dashboardWindow.close()
        }

        // Card Principal Estilo GTA VI / Vice City Bento (Borda Gradiente Ciano → Rosa)
        Rectangle {
            id: mainPanel
            width: 760
            height: 434
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 56
            radius: 16
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "#FF4D8D" }
                GradientStop { position: 1.0; color: "#00F0FF" }
            }

            // Fundo vidro escuro noite de Miami
            Rectangle {
                anchors.fill: parent
                anchors.margins: 2
                radius: 14
                color: "#f20e0a18"
            }

            // Bloqueia cliques internos de fecharem o popup
            MouseArea {
                anchors.fill: parent
                onClicked: {}
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 14

                // =====================================================
                // BARRA DE ABAS SUPERIOR (Dashboard | Media | Performance | Workspaces)
                // =====================================================
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.preferredHeight: 42
                    Layout.maximumHeight: 42
                    spacing: 8

                    Repeater {
                        model: [
                            { icon: "󰕮", label: "Dashboard" },
                            { icon: "󰎈", label: "Media" },
                            { icon: "󰓅", label: "Performance" },
                            { icon: "󰍹", label: "Workspaces" }
                        ]

                        Rectangle {
                            id: tabBtn
                            required property var modelData
                            required property int index

                            Layout.fillWidth: true
                            height: 42
                            radius: 8
                            color: dashboardWindow.activeTab === index
                                   ? Qt.rgba(CyberTheme.crimson.r, CyberTheme.crimson.g, CyberTheme.crimson.b, 0.20)
                                   : (tabMouse.containsMouse ? CyberTheme.bgCardHover : "transparent")

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 2

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: tabBtn.modelData.icon
                                    font.family: CyberTheme.fontFamily
                                    font.pixelSize: 15
                                    color: dashboardWindow.activeTab === tabBtn.index ? CyberTheme.viceCyan : CyberTheme.textDim
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: tabBtn.modelData.label
                                    font.family: CyberTheme.fontFamily
                                    font.pixelSize: 11
                                    font.bold: dashboardWindow.activeTab === tabBtn.index
                                    color: dashboardWindow.activeTab === tabBtn.index ? "#ffffff" : CyberTheme.textDim
                                }
                            }

                            // Linha indicadora ativa inferior em gradiente Vice City
                            Rectangle {
                                anchors.bottom: parent.bottom
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: dashboardWindow.activeTab === tabBtn.index ? parent.width * 0.65 : 0
                                height: 2.5
                                radius: 2
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: CyberTheme.viceCyan }
                                    GradientStop { position: 1.0; color: CyberTheme.crimsonBright }
                                }
                                Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                            }

                            MouseArea {
                                id: tabMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: dashboardWindow.activeTab = tabBtn.index
                            }
                        }
                    }
                }

                // Divisor sutil
                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: CyberTheme.borderDim
                }

                // =====================================================
                // CONTEÚDO DAS ABAS
                // =====================================================
                StackLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    currentIndex: dashboardWindow.activeTab

                    // -------------------------------------------------
                    // ABA 0: DASHBOARD (Clima + Perfil + Relógio + Calendário + Barras + Media)
                    // -------------------------------------------------
                    RowLayout {
                        spacing: 12

                        // COLUNA ESQUERDA + CENTRO
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 12

                            // LINHA SUPERIOR: Clima + Perfil/Sistema
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: false
                                Layout.preferredHeight: 92
                                Layout.minimumHeight: 92
                                Layout.maximumHeight: 92
                                spacing: 12

                                // Card Clima
                                Rectangle {
                                    Layout.preferredWidth: 190
                                    Layout.fillHeight: true
                                    radius: 12
                                    color: CyberTheme.bgCard
                                    border.color: CyberTheme.borderDim
                                    border.width: 1

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: 12
                                        spacing: 10

                                        Text {
                                            text: dashboardWindow.weatherIcon
                                            font.family: CyberTheme.fontFamily
                                            font.pixelSize: 32
                                            color: CyberTheme.viceGold
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 2
                                            Text {
                                                text: dashboardWindow.weatherTemp
                                                font.family: CyberTheme.fontFamily
                                                font.pixelSize: 20
                                                font.bold: true
                                                color: "#ffffff"
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                text: dashboardWindow.weatherCond
                                                font.family: CyberTheme.fontFamily
                                                font.pixelSize: 10
                                                color: CyberTheme.textDim
                                                elide: Text.ElideRight
                                            }
                                        }
                                    }
                                }

                                // Card Perfil / Info do Sistema
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 12
                                    color: CyberTheme.bgCard
                                    border.color: CyberTheme.borderDim
                                    border.width: 1

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: 12
                                        spacing: 12

                                        // Avatar Circular GTA VI Vice City com anel Rosa → Ciano
                                        Item {
                                            width: 58
                                            height: 58

                                            Rectangle {
                                                anchors.fill: parent
                                                radius: 29
                                                gradient: Gradient {
                                                    GradientStop { position: 0.0; color: CyberTheme.crimson }
                                                    GradientStop { position: 1.0; color: CyberTheme.viceCyan }
                                                }
                                            }

                                            ClippingRectangle {
                                                anchors.fill: parent
                                                anchors.margins: 2
                                                radius: 27
                                                color: "#160e26"

                                                Image {
                                                    anchors.fill: parent
                                                    source: "file:///home/paulo/.config/quickshell/assets/vice-avatar.png"
                                                    fillMode: Image.PreserveAspectCrop
                                                    smooth: true
                                                }
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 4

                                            Text {
                                                text: "  Ubuntu 26.04"
                                                font.family: CyberTheme.fontFamily
                                                font.pixelSize: 11
                                                font.bold: true
                                                color: "#ffffff"
                                            }
                                            Text {
                                                text: "  Hyprland"
                                                font.family: CyberTheme.fontFamily
                                                font.pixelSize: 11
                                                color: CyberTheme.crimsonBright
                                            }
                                            Text {
                                                text: "󰥔  " + dashboardWindow.uptimeText
                                                font.family: CyberTheme.fontFamily
                                                font.pixelSize: 10
                                                color: CyberTheme.textDim
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                            }
                                        }
                                    }
                                }
                            }

                            // LINHA INFERIOR: Calendário (Esquerda) + Notícias Tech (Direita)
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: 12

                                // Card Calendário Mensal Interativo (Esquerda, tamanho preservado)
                                Rectangle {
                                    Layout.preferredWidth: 265
                                    Layout.fillHeight: true
                                    radius: 12
                                    color: CyberTheme.bgCard
                                    border.color: CyberTheme.borderDim
                                    border.width: 1

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 10
                                        spacing: 6

                                        // Cabeçalho Mês/Ano + Navegação
                                        RowLayout {
                                            Layout.fillWidth: true

                                            Rectangle {
                                                width: 22
                                                height: 22
                                                radius: 6
                                                color: prevMouse.containsMouse ? CyberTheme.bgCardHover : "transparent"
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "‹"
                                                    font.family: CyberTheme.fontFamily
                                                    font.pixelSize: 15
                                                    font.bold: true
                                                    color: CyberTheme.crimsonBright
                                                }
                                                MouseArea {
                                                    id: prevMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: dashboardWindow.prevMonth()
                                                }
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                horizontalAlignment: Text.AlignHCenter
                                                text: dashboardWindow.monthNames[dashboardWindow.viewMonth] + " " + dashboardWindow.viewYear
                                                font.family: CyberTheme.fontFamily
                                                font.pixelSize: 12
                                                font.bold: true
                                                color: "#ffffff"

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: dashboardWindow.resetToday()
                                                }
                                            }

                                            Rectangle {
                                                width: 22
                                                height: 22
                                                radius: 6
                                                color: nextMouse.containsMouse ? CyberTheme.bgCardHover : "transparent"
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "›"
                                                    font.family: CyberTheme.fontFamily
                                                    font.pixelSize: 15
                                                    font.bold: true
                                                    color: CyberTheme.crimsonBright
                                                }
                                                MouseArea {
                                                    id: nextMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: dashboardWindow.nextMonth()
                                                }
                                            }
                                        }

                                        // Dias da Semana
                                        GridLayout {
                                            Layout.fillWidth: true
                                            columns: 7
                                            columnSpacing: 2

                                            Repeater {
                                                model: dashboardWindow.weekHeaders
                                                Text {
                                                    required property string modelData
                                                    Layout.fillWidth: true
                                                    horizontalAlignment: Text.AlignHCenter
                                                    text: modelData
                                                    font.family: CyberTheme.fontFamily
                                                    font.pixelSize: 10
                                                    font.bold: true
                                                    color: CyberTheme.crimsonBright
                                                }
                                            }
                                        }

                                        // Grade dos Dias (6 semanas x 7 dias)
                                        GridLayout {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            columns: 7
                                            rowSpacing: 2
                                            columnSpacing: 2

                                            Repeater {
                                                model: dashboardWindow.calendarDays

                                                Item {
                                                    required property var modelData
                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: true

                                                    Rectangle {
                                                        anchors.centerIn: parent
                                                        width: 23
                                                        height: 23
                                                        radius: 12
                                                        color: modelData.isToday ? CyberTheme.crimson : "transparent"
                                                        border.color: modelData.isToday ? CyberTheme.crimsonBright : "transparent"
                                                        border.width: modelData.isToday ? 1 : 0

                                                        Text {
                                                            anchors.centerIn: parent
                                                            text: modelData.day.toString()
                                                            font.family: CyberTheme.fontFamily
                                                            font.pixelSize: 11
                                                            font.bold: modelData.isToday
                                                            color: modelData.isToday
                                                                   ? "#ffffff"
                                                                   : (modelData.inMonth ? CyberTheme.text : "#475569")
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // Card Notícias Tech em Tempo Real (Direita)
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 12
                                    color: CyberTheme.bgCard
                                    border.color: CyberTheme.borderDim
                                    border.width: 1

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 10
                                        spacing: 7

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6
                                            Text {
                                                text: "󰎕"
                                                font.family: CyberTheme.fontFamily
                                                font.pixelSize: 13
                                                color: CyberTheme.crimsonBright
                                            }
                                            Text {
                                                text: "Notícias Tech"
                                                font.family: CyberTheme.fontFamily
                                                font.pixelSize: 11
                                                font.bold: true
                                                color: "#ffffff"
                                            }
                                            Item { Layout.fillWidth: true }
                                            Text {
                                                text: "󰑐"
                                                font.family: CyberTheme.fontFamily
                                                font.pixelSize: 12
                                                color: refNewsMouse.containsMouse ? CyberTheme.crimsonBright : CyberTheme.textMuted
                                                MouseArea {
                                                    id: refNewsMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: newsProcess.running = true
                                                }
                                            }
                                        }

                                        Rectangle { Layout.fillWidth: true; height: 1; color: CyberTheme.borderDim }

                                        Text {
                                            visible: dashboardWindow.techNews.length === 0
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            verticalAlignment: Text.AlignVCenter
                                            horizontalAlignment: Text.AlignHCenter
                                            text: "Carregando notícias..."
                                            font.family: CyberTheme.fontFamily
                                            font.pixelSize: 10
                                            color: CyberTheme.textMuted
                                        }

                                        Repeater {
                                            model: dashboardWindow.techNews

                                            Rectangle {
                                                id: nCard
                                                required property var modelData
                                                Layout.fillWidth: true
                                                Layout.fillHeight: true
                                                radius: 7
                                                color: nItemMouse.containsMouse ? CyberTheme.bgCardHover : "#161923"
                                                border.color: nItemMouse.containsMouse ? CyberTheme.crimson : "transparent"
                                                border.width: 1

                                                ColumnLayout {
                                                    anchors.fill: parent
                                                    anchors.margins: 6
                                                    spacing: 2

                                                    Text {
                                                        text: nCard.modelData.src || "Tech"
                                                        font.family: CyberTheme.fontFamily
                                                        font.pixelSize: 9
                                                        font.bold: true
                                                        color: CyberTheme.crimsonBright
                                                    }

                                                    Text {
                                                        Layout.fillWidth: true
                                                        Layout.fillHeight: true
                                                        text: nCard.modelData.title || ""
                                                        font.family: CyberTheme.fontFamily
                                                        font.pixelSize: 10
                                                        color: "#ffffff"
                                                        wrapMode: Text.WordWrap
                                                        maximumLineCount: 2
                                                        elide: Text.ElideRight
                                                    }
                                                }

                                                MouseArea {
                                                    id: nItemMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (nCard.modelData.link) {
                                                            openLinkProc.command = ["xdg-open", nCard.modelData.link]
                                                            openLinkProc.running = true
                                                            dashboardWindow.close()
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // COLUNA DIREITA: Card Player Multimídia
                        Rectangle {
                            Layout.preferredWidth: 195
                            Layout.fillHeight: true
                            radius: 12
                            color: CyberTheme.bgCard
                            border.color: CyberTheme.borderDim
                            border.width: 1

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 14
                                spacing: 10

                                // Capa Circular estilo Vinil
                                ClippingRectangle {
                                    Layout.alignment: Qt.AlignHCenter
                                    width: 118
                                    height: 118
                                    radius: 59
                                    color: "#180a12"
                                    border.color: CyberTheme.crimson
                                    border.width: 2

                                    Image {
                                        anchors.fill: parent
                                        source: dashboardWindow.activePlayer && dashboardWindow.activePlayer.trackArtUrl
                                                ? dashboardWindow.activePlayer.trackArtUrl
                                                : ""
                                        fillMode: Image.PreserveAspectCrop
                                        visible: source !== ""
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰎆"
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 42
                                        color: CyberTheme.crimsonBright
                                        visible: !dashboardWindow.activePlayer || !dashboardWindow.activePlayer.trackArtUrl
                                    }

                                    // Pino central do vinil
                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: 16
                                        height: 16
                                        radius: 8
                                        color: CyberTheme.bg
                                        border.color: CyberTheme.crimsonBright
                                        border.width: 2
                                    }
                                }

                                // Título e Artista
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 3

                                    Text {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        text: dashboardWindow.activePlayer
                                              ? (dashboardWindow.activePlayer.trackTitle || "Sem título")
                                              : "Nenhuma mídia"
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: "#ffffff"
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        text: dashboardWindow.activePlayer
                                              ? (dashboardWindow.activePlayer.trackArtist || dashboardWindow.activePlayer.identity || "")
                                              : "Toque algo no Spotify/Navegador"
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 10
                                        color: CyberTheme.textDim
                                        elide: Text.ElideRight
                                    }
                                }

                                // Controles de Reprodução
                                RowLayout {
                                    Layout.alignment: Qt.AlignHCenter
                                    spacing: 14

                                    Text {
                                        text: "󰒮"
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 18
                                        color: prevTrackMouse.containsMouse ? "#ffffff" : CyberTheme.textDim
                                        MouseArea {
                                            id: prevTrackMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: if (dashboardWindow.activePlayer) dashboardWindow.activePlayer.previous()
                                        }
                                    }

                                    Rectangle {
                                        width: 34
                                        height: 34
                                        radius: 17
                                        color: playMouse.containsMouse ? CyberTheme.crimsonBright : CyberTheme.crimson
                                        Text {
                                            anchors.centerIn: parent
                                            text: dashboardWindow.activePlayer && dashboardWindow.activePlayer.playbackState === MprisPlaybackState.Playing ? "󰏤" : "󰐊"
                                            font.family: CyberTheme.fontFamily
                                            font.pixelSize: 16
                                            color: "#ffffff"
                                        }
                                        MouseArea {
                                            id: playMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: if (dashboardWindow.activePlayer) dashboardWindow.activePlayer.togglePlaying()
                                        }
                                    }

                                    Text {
                                        text: "󰒭"
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 18
                                        color: nextTrackMouse.containsMouse ? "#ffffff" : CyberTheme.textDim
                                        MouseArea {
                                            id: nextTrackMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: if (dashboardWindow.activePlayer) dashboardWindow.activePlayer.next()
                                        }
                                    }
                                }

                                Item { Layout.fillHeight: true }

                                // Botão rápido para abrir GNOME Calendar
                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 28
                                    radius: 6
                                    color: openCalMouse.containsMouse ? CyberTheme.crimsonDark : "#1a1d28"
                                    border.color: CyberTheme.borderDim
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰃭  Abrir Agenda"
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: CyberTheme.text
                                    }

                                    MouseArea {
                                        id: openCalMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            gnomeCalProcess.running = true
                                            dashboardWindow.close()
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // -------------------------------------------------
                    // ABA 1: MEDIA EXPANDIDO (Com Seek Bar Interativa + Ondas Sonoras)
                    // -------------------------------------------------
                    Rectangle {
                        id: mediaTabCard
                        radius: 12
                        color: CyberTheme.bgCard
                        border.color: CyberTheme.borderDim
                        border.width: 1

                        property real trackPos: dashboardWindow.activePlayer ? dashboardWindow.activePlayer.position : 0
                        readonly property real trackLen: dashboardWindow.activePlayer && dashboardWindow.activePlayer.length > 0 ? dashboardWindow.activePlayer.length : 0
                        readonly property real trackRatio: trackLen > 0 ? Math.max(0, Math.min(1, trackPos / trackLen)) : 0
                        readonly property bool isMediaPlaying: dashboardWindow.activePlayer !== null && dashboardWindow.activePlayer.playbackState === MprisPlaybackState.Playing

                        function fmtTime(sec) {
                            if (!sec || sec < 0 || isNaN(sec)) return "0:00"
                            var s = Math.floor(sec)
                            var m = Math.floor(s / 60)
                            var r = s % 60
                            return m + ":" + (r < 10 ? "0" + r : r)
                        }

                        Timer {
                            interval: 1000
                            running: dashboardWindow.visible && dashboardWindow.activeTab === 1 && dashboardWindow.activePlayer !== null
                            repeat: true
                            triggeredOnStart: true
                            onTriggered: {
                                if (dashboardWindow.activePlayer) {
                                    mediaTabCard.trackPos = dashboardWindow.activePlayer.position
                                }
                            }
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 22
                            spacing: 12

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: dashboardWindow.activePlayer ? ("󰎈  " + (dashboardWindow.activePlayer.identity || "Player Ativo")) : "󰎊  Nenhum Player Ativo"
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 13
                                font.bold: true
                                color: "#00F0FF"
                            }

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: dashboardWindow.activePlayer ? (dashboardWindow.activePlayer.trackTitle || "Sem faixa") : "Inicie uma música ou vídeo para controlar por aqui"
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 18
                                font.bold: true
                                color: "#ffffff"
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: dashboardWindow.activePlayer ? (dashboardWindow.activePlayer.trackArtist || "") : ""
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 12
                                color: CyberTheme.textDim
                                elide: Text.ElideRight
                            }

                            // Barra de Progresso Interativa + Tempo Decorrido / Total
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.leftMargin: 36
                                Layout.rightMargin: 36
                                spacing: 4

                                Item {
                                    id: seekTrack
                                    Layout.fillWidth: true
                                    height: 18

                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        height: 6
                                        radius: 3
                                        color: "#221638"

                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.left: parent.left
                                            width: parent.width * mediaTabCard.trackRatio
                                            height: parent.height
                                            radius: 3
                                            gradient: Gradient {
                                                orientation: Gradient.Horizontal
                                                GradientStop { position: 0.0; color: "#FF4D8D" }
                                                GradientStop { position: 1.0; color: "#00F0FF" }
                                            }
                                        }
                                    }

                                    Rectangle {
                                        visible: mediaTabCard.trackLen > 0
                                        width: 12
                                        height: 12
                                        radius: 6
                                        anchors.verticalCenter: parent.verticalCenter
                                        x: Math.max(0, Math.min(parent.width - width, mediaTabCard.trackRatio * parent.width - width / 2))
                                        color: "#ffffff"
                                        border.color: "#00F0FF"
                                        border.width: 2
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: mediaTabCard.trackLen > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        function seekTo(mx) {
                                            if (!dashboardWindow.activePlayer || mediaTabCard.trackLen <= 0) return
                                            var r = Math.max(0, Math.min(1, mx / width))
                                            var targetPos = r * mediaTabCard.trackLen
                                            dashboardWindow.activePlayer.position = targetPos
                                            mediaTabCard.trackPos = targetPos
                                        }
                                        onPressed: mouse => seekTo(mouse.x)
                                        onPositionChanged: mouse => { if (pressed) seekTo(mouse.x) }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        text: mediaTabCard.fmtTime(mediaTabCard.trackPos)
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 10
                                        color: CyberTheme.textDim
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        text: mediaTabCard.fmtTime(mediaTabCard.trackLen)
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 10
                                        color: CyberTheme.textDim
                                    }
                                }
                            }

                            // Controles de Reprodução
                            RowLayout {
                                Layout.alignment: Qt.AlignHCenter
                                spacing: 24

                                Rectangle {
                                    width: 42; height: 42; radius: 21
                                    color: prevTabMouse.containsMouse ? "#2d1436" : "#1e1333"
                                    border.color: prevTabMouse.containsMouse ? "#00F0FF" : CyberTheme.borderDim
                                    border.width: 1
                                    Text { anchors.centerIn: parent; text: "󰒮"; font.family: CyberTheme.fontFamily; font.pixelSize: 19; color: "#ffffff" }
                                    MouseArea { id: prevTabMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (dashboardWindow.activePlayer) dashboardWindow.activePlayer.previous() }
                                }
                                Rectangle {
                                    width: 52; height: 52; radius: 26
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: "#FF4D8D" }
                                        GradientStop { position: 1.0; color: "#00F0FF" }
                                    }
                                    Text {
                                        anchors.centerIn: parent
                                        text: mediaTabCard.isMediaPlaying ? "󰏤" : "󰐊"
                                        font.family: CyberTheme.fontFamily; font.pixelSize: 22; color: "#0e0a18"
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (dashboardWindow.activePlayer) dashboardWindow.activePlayer.togglePlaying() }
                                }
                                Rectangle {
                                    width: 42; height: 42; radius: 21
                                    color: nextTabMouse.containsMouse ? "#2d1436" : "#1e1333"
                                    border.color: nextTabMouse.containsMouse ? "#00F0FF" : CyberTheme.borderDim
                                    border.width: 1
                                    Text { anchors.centerIn: parent; text: "󰒭"; font.family: CyberTheme.fontFamily; font.pixelSize: 19; color: "#ffffff" }
                                    MouseArea { id: nextTabMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (dashboardWindow.activePlayer) dashboardWindow.activePlayer.next() }
                                }
                            }

                            // Visualizador de Ondas Sonoras Minimalista abaixo dos controles
                            Canvas {
                                id: mediaWaveCanvas
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.minimumHeight: 46
                                Layout.leftMargin: 48
                                Layout.rightMargin: 48
                                property real phase: 0.0

                                Timer {
                                    interval: 55
                                    running: dashboardWindow.visible && dashboardWindow.activeTab === 1 && mediaTabCard.isMediaPlaying
                                    repeat: true
                                    onTriggered: {
                                        mediaWaveCanvas.phase += 0.26
                                        mediaWaveCanvas.requestPaint()
                                    }
                                }

                                Component.onCompleted: requestPaint()
                                onWidthChanged: requestPaint()

                                onPaint: {
                                    var ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
                                    var bars = 36
                                    var gap = 5
                                    var bw = Math.max(3, (width - (bars - 1) * gap) / bars)
                                    var midY = height / 2

                                    for (var i = 0; i < bars; i++) {
                                        var norm = i / bars
                                        var env = 0.25 + 0.75 * Math.sin(norm * Math.PI)
                                        var amp = mediaTabCard.isMediaPlaying
                                            ? Math.abs(
                                                Math.sin(i * 0.45 + phase) * 0.55 +
                                                Math.cos(i * 1.1 - phase * 1.4) * 0.30 +
                                                Math.sin(i * 1.9 + phase * 2.0) * 0.15
                                              )
                                            : 0.14
                                        var h = Math.max(4, (height * 0.86) * amp * env)
                                        var x = i * (bw + gap)
                                        var y = midY - h / 2

                                        var grad = ctx.createLinearGradient(x, y, x, y + h)
                                        if (i % 2 === 0) {
                                            grad.addColorStop(0.0, "#FF4D8D")
                                            grad.addColorStop(1.0, "#a855f7")
                                        } else {
                                            grad.addColorStop(0.0, "#00F0FF")
                                            grad.addColorStop(1.0, "#38bdf8")
                                        }
                                        ctx.fillStyle = grad
                                        ctx.fillRect(x, y, bw, h)
                                    }
                                }
                            }
                        }
                    }

                    // -------------------------------------------------
                    // ABA 2: PERFORMANCE (3 Anéis Circulares Estilo Caelestia: GPU | CPU | Memória)
                    // -------------------------------------------------
                    Rectangle {
                        radius: 12
                        color: CyberTheme.bgCard
                        border.color: CyberTheme.borderDim
                        border.width: 1

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 20
                            spacing: 12

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: 20

                                Repeater {
                                    model: [
                                        {
                                            bigVal: dashboardWindow.gpuTempText,
                                            subLbl: "GPU temp",
                                            sideVal: dashboardWindow.gpuLabel,
                                            sideLbl: "Uso",
                                            ratio: dashboardWindow.gpuTempRatio,
                                            secRatio: dashboardWindow.gpuRatio,
                                            ringSize: 158
                                        },
                                        {
                                            bigVal: dashboardWindow.cpuTempText,
                                            subLbl: "CPU temp",
                                            sideVal: dashboardWindow.cpuLabel,
                                            sideLbl: "Uso",
                                            ratio: dashboardWindow.cpuTempRatio,
                                            secRatio: dashboardWindow.cpuRatio,
                                            ringSize: 186
                                        },
                                        {
                                            bigVal: dashboardWindow.ramUsedText,
                                            subLbl: "Memória RAM",
                                            sideVal: Math.round(dashboardWindow.ramRatio * 100) + "%",
                                            sideLbl: "Uso",
                                            ratio: dashboardWindow.ramRatio,
                                            secRatio: dashboardWindow.ramRatio,
                                            ringSize: 158
                                        }
                                    ]

                                    Item {
                                        id: gaugeItem
                                        required property var modelData
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true

                                        Item {
                                            anchors.centerIn: parent
                                            width: gaugeItem.modelData.ringSize
                                            height: gaugeItem.modelData.ringSize

                                            Canvas {
                                                id: ringCanvas
                                                anchors.fill: parent
                                                property real pRatio: gaugeItem.modelData.ratio
                                                property real sRatio: gaugeItem.modelData.secRatio
                                                onPRatioChanged: requestPaint()
                                                onSRatioChanged: requestPaint()
                                                Component.onCompleted: requestPaint()

                                                onPaint: {
                                                    var ctx = getContext("2d")
                                                    ctx.reset()
                                                    var cx = width / 2
                                                    var cy = height / 2
                                                    var r = Math.min(cx, cy) - 10

                                                    // Trilha de fundo
                                                    ctx.beginPath()
                                                    ctx.arc(cx, cy, r, 0, Math.PI * 2, false)
                                                    ctx.lineWidth = 8
                                                    ctx.strokeStyle = "#221638"
                                                    ctx.stroke()

                                                    // Arco principal em Rosa Vice City (#FF4D8D)
                                                    var startA = Math.PI * 0.75
                                                    var spanA = Math.PI * 1.5 * Math.max(0.05, Math.min(1.0, pRatio))
                                                    ctx.beginPath()
                                                    ctx.arc(cx, cy, r, startA, startA + spanA, false)
                                                    ctx.lineWidth = 8
                                                    ctx.lineCap = "round"
                                                    ctx.strokeStyle = "#FF4D8D"
                                                    ctx.stroke()

                                                    // Arco secundário interno em Ciano Vice City (#00F0FF)
                                                    var r2 = r - 11
                                                    ctx.beginPath()
                                                    ctx.arc(cx, cy, r2, startA, startA + Math.PI * 1.5 * Math.max(0.04, Math.min(1.0, sRatio)), false)
                                                    ctx.lineWidth = 3.5
                                                    ctx.lineCap = "round"
                                                    ctx.strokeStyle = "#00F0FF"
                                                    ctx.stroke()
                                                }
                                            }

                                            ColumnLayout {
                                                anchors.centerIn: parent
                                                spacing: 2

                                                Text {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    text: gaugeItem.modelData.bigVal
                                                    font.family: CyberTheme.fontFamily
                                                    font.pixelSize: gaugeItem.modelData.ringSize > 170 ? 28 : 22
                                                    font.bold: true
                                                    color: "#ffffff"
                                                }

                                                Text {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    text: gaugeItem.modelData.subLbl
                                                    font.family: CyberTheme.fontFamily
                                                    font.pixelSize: 11
                                                    color: CyberTheme.textDim
                                                }

                                                Text {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    Layout.topMargin: 4
                                                    text: gaugeItem.modelData.sideVal + " " + gaugeItem.modelData.sideLbl
                                                    font.family: CyberTheme.fontFamily
                                                    font.pixelSize: 10
                                                    font.bold: true
                                                    color: CyberTheme.crimsonBright
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Barra Horizontal Limpa de Uso de Disco (separada da RAM)
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.leftMargin: 28
                                Layout.rightMargin: 28
                                spacing: 5

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        text: "󰋊  Armazenamento (Disco)"
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: "#00F0FF"
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        text: dashboardWindow.diskUsedText + "  •  " + Math.round(dashboardWindow.diskRatio * 100) + "%"
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: "#ffffff"
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 8
                                    radius: 4
                                    color: "#221638"

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        width: parent.width * Math.max(0.03, Math.min(1.0, dashboardWindow.diskRatio))
                                        radius: 4
                                        gradient: Gradient {
                                            orientation: Gradient.Horizontal
                                            GradientStop { position: 0.0; color: "#FF4D8D" }
                                            GradientStop { position: 1.0; color: "#00F0FF" }
                                        }
                                    }
                                }
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: "󰥔  Tempo ligado: " + dashboardWindow.uptimeText
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 11
                                color: CyberTheme.textDim
                            }
                        }
                    }

                    // -------------------------------------------------
                    // ABA 3: WORKSPACES (Visão Geral Dual-Monitor)
                    // -------------------------------------------------
                    RowLayout {
                        spacing: 12

                        Repeater {
                            model: [
                                { title: "󰍹  HDMI-A-1 (Esquerdo • 1–8)", ids: [1, 2, 3, 4, 5, 6, 7, 8] },
                                { title: "󰍹  DP-1 (Direito • 9–16)", ids: [9, 10, 11, 12, 13, 14, 15, 16] }
                            ]

                            Rectangle {
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 12
                                color: CyberTheme.bgCard
                                border.color: CyberTheme.borderDim
                                border.width: 1

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 16
                                    spacing: 12

                                    Text {
                                        text: modelData.title
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 13
                                        font.bold: true
                                        color: CyberTheme.crimsonBright
                                    }

                                    GridLayout {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        columns: 4
                                        rowSpacing: 10
                                        columnSpacing: 10

                                        Repeater {
                                            model: modelData.ids

                                            Rectangle {
                                                id: wsCard
                                                required property int modelData
                                                Layout.fillWidth: true
                                                Layout.fillHeight: true
                                                radius: 10

                                                readonly property var wsObj: Hyprland.workspaces.values.find(w => w.id === modelData)
                                                readonly property var wsApps: {
                                                    var list = []
                                                    if (!wsObj || !wsObj.toplevels || !wsObj.toplevels.values) return list
                                                    for (var i = 0; i < wsObj.toplevels.values.length; i++) {
                                                        var t = wsObj.toplevels.values[i]
                                                        if (!t) continue
                                                        var cls = (t.lastIpcObject && t.lastIpcObject.class) ? t.lastIpcObject.class : (t.wayland && t.wayland.appId ? t.wayland.appId : "")
                                                        var title = t.title || cls || "App"
                                                        var low = (cls + " " + title).toLowerCase()
                                                        var iconUrl = ""
                                                        var shortName = cls.split("_")[0]
                                                        if (low.indexOf("youtube music") !== -1) {
                                                            iconUrl = Quickshell.iconPath("youtube-music", true)
                                                            shortName = "YT Music"
                                                        } else if (low.indexOf("chrome") !== -1) {
                                                            iconUrl = Quickshell.iconPath("google-chrome", true)
                                                            shortName = "Chrome"
                                                        } else if (low.indexOf("telegram") !== -1) {
                                                            iconUrl = Quickshell.iconPath("telegram", true)
                                                            shortName = "Telegram"
                                                        } else if (low.indexOf("idea") !== -1) {
                                                            iconUrl = Quickshell.iconPath("intellij-idea-community", true) || Quickshell.iconPath("idea", true)
                                                            shortName = "IntelliJ"
                                                        } else if (low.indexOf("nautilus") !== -1) {
                                                            iconUrl = Quickshell.iconPath("org.gnome.Nautilus", true)
                                                            shortName = "Arquivos"
                                                        } else if (low.indexOf("kitty") !== -1) {
                                                            iconUrl = Quickshell.iconPath("kitty", true)
                                                            shortName = "Kitty"
                                                        } else if (low.indexOf("antigravity") !== -1) {
                                                            shortName = "Antigravity"
                                                        } else if (low.indexOf("devin") !== -1) {
                                                            shortName = "Devin"
                                                        }
                                                        if (iconUrl === "" && cls) {
                                                            var entry = DesktopEntries.heuristicLookup(cls)
                                                            if (entry && entry.icon) iconUrl = Quickshell.iconPath(entry.icon, true)
                                                            if (iconUrl === "") iconUrl = Quickshell.iconPath(cls.split("_")[0].toLowerCase(), true)
                                                            if (entry && entry.name && shortName === cls.split("_")[0]) shortName = entry.name
                                                        }
                                                        list.push({ iconUrl: iconUrl, name: shortName || "App" })
                                                    }
                                                    return list
                                                }
                                                readonly property int winCount: wsApps.length
                                                readonly property bool isFocused: Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id === modelData

                                                color: isFocused ? CyberTheme.crimson : (wsCardMouse.containsMouse ? CyberTheme.bgCardHover : "#181028")
                                                border.color: isFocused ? "#00F0FF" : (winCount > 0 ? "#6600F0FF" : "#252038")
                                                border.width: 1

                                                ColumnLayout {
                                                    anchors.fill: parent
                                                    anchors.margins: 6
                                                    spacing: 4

                                                    Text {
                                                        Layout.alignment: Qt.AlignHCenter
                                                        text: wsCard.modelData.toString()
                                                        font.family: "Nimbus Sans Narrow"
                                                        font.pixelSize: 18
                                                        font.weight: Font.Black
                                                        color: "#ffffff"
                                                    }

                                                    // Ícones dos apps abertos neste workspace (até 3)
                                                    RowLayout {
                                                        Layout.alignment: Qt.AlignHCenter
                                                        visible: wsCard.winCount > 0
                                                        spacing: 4

                                                        Repeater {
                                                            model: wsCard.wsApps.slice(0, 3)

                                                            Item {
                                                                id: appSlot
                                                                required property var modelData
                                                                width: 18
                                                                height: 18

                                                                IconImage {
                                                                    anchors.centerIn: parent
                                                                    width: 17
                                                                    height: 17
                                                                    visible: appSlot.modelData.iconUrl !== ""
                                                                    source: appSlot.modelData.iconUrl
                                                                }

                                                                Text {
                                                                    anchors.centerIn: parent
                                                                    visible: appSlot.modelData.iconUrl === ""
                                                                    text: "󰣆"
                                                                    font.family: CyberTheme.fontFamily
                                                                    font.pixelSize: 14
                                                                    color: wsCard.isFocused ? "#ffffff" : "#00F0FF"
                                                                }
                                                            }
                                                        }
                                                    }

                                                    Text {
                                                        Layout.fillWidth: true
                                                        horizontalAlignment: Text.AlignHCenter
                                                        elide: Text.ElideRight
                                                        text: wsCard.winCount === 0
                                                              ? "vazio"
                                                              : (wsCard.winCount === 1 ? wsCard.wsApps[0].name : (wsCard.winCount + " apps"))
                                                        font.family: CyberTheme.fontFamily
                                                        font.pixelSize: 9
                                                        font.bold: wsCard.winCount > 0
                                                        color: wsCard.isFocused ? "#ffffff" : (wsCard.winCount > 0 ? "#e2e8f0" : CyberTheme.textMuted)
                                                    }
                                                }

                                                MouseArea {
                                                    id: wsCardMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        Hyprland.dispatch("workspace " + wsCard.modelData)
                                                        dashboardWindow.close()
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
    }
}

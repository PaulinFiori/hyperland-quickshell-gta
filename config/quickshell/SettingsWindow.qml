import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Io

PanelWindow {
    id: settingsWin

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

    property int activePage: 0
    property string searchFilter: ""

    // Estado Wi-Fi / Rede
    property bool wifiEnabled: true
    property var wifiNetworks: []
    property string wifiSelectedSsid: ""
    property bool wifiAskPass: false
    property string netSummary: "Verificando rede..."

    // Estado Energia / Mouse / Sistema
    property string powerProfile: "balanced"
    property real mouseSens: 0.0
    property bool naturalScroll: false
    property int hyprGapsOut: 0
    property int hyprRounding: 10
    property var sysInfo: ({ os: "Ubuntu 26.04 LTS", kernel: "", cpu: "", gpu: "", mem: "", host: "", uptime: "" })

    readonly property var pages: [
        { id: "wifi", icon: "󰤨", label: "Wi-Fi", group: "Rede" },
        { id: "network", icon: "󰈀", label: "Rede", group: "Rede" },
        { id: "bluetooth", icon: "󰂯", label: "Bluetooth", group: "Rede" },
        { id: "displays", icon: "󰍹", label: "Monitores", group: "Hardware" },
        { id: "sound", icon: "󰕾", label: "Som", group: "Hardware" },
        { id: "power", icon: "󰂄", label: "Energia", group: "Hardware" },
        { id: "appearance", icon: "󰏘", label: "Aparência", group: "Personalização" },
        { id: "notifications", icon: "󰂚", label: "Notificações", group: "Personalização" },
        { id: "input", icon: "󰍽", label: "Mouse e Teclado", group: "Sistema" },
        { id: "about", icon: "󰋼", label: "Sistema e Sobre", group: "Sistema" }
    ]

    readonly property var outputSinks: {
        if (!Pipewire.nodes || !Pipewire.nodes.values) return []
        return Pipewire.nodes.values.filter(function(n) { return n && n.isSink && !n.isStream && n.audio !== null })
    }

    readonly property var appStreams: {
        if (!Pipewire.nodes || !Pipewire.nodes.values) return []
        return Pipewire.nodes.values.filter(function(n) { return n && n.isStream && !n.isSink && n.audio !== null })
    }

    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink].concat(settingsWin.outputSinks).concat(settingsWin.appStreams)
    }

    function selectTargetScreen(targetScreen) {
        if (targetScreen) {
            screen = targetScreen
            return
        }
        var focusedName = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "HDMI-A-1"
        var list = Quickshell.screens
        for (var i = 0; i < list.length; i++) {
            if (list[i].name === focusedName) {
                screen = list[i]
                return
            }
        }
    }

    function toggle(targetScreen) {
        if (visible && (!targetScreen || screen === targetScreen)) {
            close()
            return
        }
        selectTargetScreen(targetScreen)
        wifiAskPass = false
        wifiScanProc.running = true
        netInfoProc.running = true
        sysInfoProc.running = true
        powerProfQueryProc.running = true
        visible = true
        focusCatcher.forceActiveFocus()
    }

    function close() {
        visible = false
        wifiAskPass = false
    }

    // Switch reutilizável estilo moderno
    component CyberSwitch: Rectangle {
        id: sw
        property bool checked: false
        signal toggled()

        width: 44
        height: 24
        radius: 12
        color: checked ? CyberTheme.crimson : "#252938"
        border.color: checked ? CyberTheme.crimsonBright : CyberTheme.borderDim
        border.width: 1

        Behavior on color { ColorAnimation { duration: 150 } }

        Rectangle {
            width: 18
            height: 18
            radius: 9
            anchors.verticalCenter: parent.verticalCenter
            x: sw.checked ? (parent.width - width - 3) : 3
            color: "#ffffff"
            Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: sw.toggled()
        }
    }

    // Processos de leitura / ação
    Process {
        id: wifiScanProc
        command: [
            "python3", "-c",
            "import json, subprocess\n" +
            "enabled = subprocess.check_output(['nmcli', 'radio', 'wifi']).decode().strip() == 'enabled'\n" +
            "saved = set()\n" +
            "try:\n" +
            "  for l in subprocess.check_output(['nmcli', '-t', '-f', 'NAME', 'connection', 'show']).decode().splitlines(): saved.add(l.strip())\n" +
            "except: pass\n" +
            "nets = []; seen = set()\n" +
            "if enabled:\n" +
            "  try:\n" +
            "    for l in subprocess.check_output(['nmcli', '-t', '-f', 'ACTIVE,SSID,SIGNAL,SECURITY', 'dev', 'wifi', 'list']).decode().splitlines():\n" +
            "      p = l.split(':')\n" +
            "      if len(p) < 4 or not p[1] or p[1] in seen: continue\n" +
            "      seen.add(p[1])\n" +
            "      nets.append({'active': p[0] == 'yes', 'ssid': p[1], 'signal': int(p[2] or 0), 'security': p[3], 'saved': p[1] in saved})\n" +
            "  except: pass\n" +
            "nets.sort(key=lambda x: (not x['active'], -x['signal']))\n" +
            "print(json.dumps({'enabled': enabled, 'networks': nets[:15]}, ensure_ascii=False))\n"
        ]
        stdout: SplitParser {
            onRead: data => {
                try {
                    var parsed = JSON.parse(data.trim())
                    settingsWin.wifiEnabled = !!parsed.enabled
                    settingsWin.wifiNetworks = parsed.networks || []
                } catch(e) {}
            }
        }
    }

    Process {
        id: netInfoProc
        command: [
            "bash", "-c",
            "nmcli -t -f DEVICE,TYPE,STATE,CONNECTION dev status 2>/dev/null | grep ':connected:' | head -n 2 | tr '\\n' '  •  ' || echo 'Sem conexão ativa'"
        ]
        stdout: SplitParser {
            onRead: data => {
                var s = data.trim()
                if (s) settingsWin.netSummary = s
            }
        }
    }

    Process {
        id: powerProfQueryProc
        command: ["bash", "-c", "powerprofilesctl get 2>/dev/null || echo balanced"]
        stdout: SplitParser {
            onRead: data => {
                var p = data.trim()
                if (p) settingsWin.powerProfile = p
            }
        }
    }

    Process {
        id: sysInfoProc
        command: [
            "python3", "-c",
            "import json, os, platform, subprocess\n" +
            "os_name = 'Ubuntu 26.04 LTS'\n" +
            "try:\n" +
            "  for l in open('/etc/os-release'):\n" +
            "    if l.startswith('PRETTY_NAME='): os_name = l.split('=',1)[1].strip().strip('\"')\n" +
            "except: pass\n" +
            "cpu = 'AMD Ryzen'\n" +
            "try:\n" +
            "  for l in open('/proc/cpuinfo'):\n" +
            "    if l.startswith('model name'): cpu = l.split(':',1)[1].strip(); break\n" +
            "except: pass\n" +
            "mem = ''\n" +
            "try:\n" +
            "  for l in open('/proc/meminfo'):\n" +
            "    if l.startswith('MemTotal:'): mem = f'{int(l.split()[1]) / (1024*1024):.1f} GiB'; break\n" +
            "except: pass\n" +
            "up = ''\n" +
            "try: up = subprocess.check_output(['uptime', '-p']).decode().strip()\n" +
            "except: pass\n" +
            "gpu = 'AMD Radeon'\n" +
            "try:\n" +
            "  for l in subprocess.check_output(['lspci']).decode().splitlines():\n" +
            "    if 'VGA' in l or 'Display' in l: gpu = l.split(':', 2)[-1].strip(); break\n" +
            "except: pass\n" +
            "print(json.dumps({'os': os_name, 'kernel': platform.release(), 'cpu': cpu, 'gpu': gpu, 'mem': mem, 'host': platform.node(), 'uptime': up}, ensure_ascii=False))\n"
        ]
        stdout: SplitParser {
            onRead: data => {
                try { settingsWin.sysInfo = JSON.parse(data.trim()) } catch(e) {}
            }
        }
    }

    Process {
        id: runProc
    }

    Timer {
        id: rescanWifiTimer
        interval: 2200
        repeat: false
        onTriggered: {
            wifiScanProc.running = true
            netInfoProc.running = true
        }
    }

    FocusScope {
        id: focusCatcher
        anchors.fill: parent
        Keys.onEscapePressed: settingsWin.close()

        // Backdrop escuro
        Rectangle {
            anchors.fill: parent
            color: "#7705060a"
            MouseArea {
                anchors.fill: parent
                onClicked: settingsWin.close()
            }
        }

        // Janela Principal de Configurações (Estilo Ubuntu + Cyberpunk Quickshell)
        Rectangle {
            width: Math.min(parent.width - 100, 1020)
            height: Math.min(parent.height - 100, 660)
            anchors.centerIn: parent
            radius: 16
            color: "#f50a0b10"
            border.color: CyberTheme.crimson
            border.width: 2

            Rectangle {
                anchors.fill: parent
                anchors.margins: -3
                radius: 18
                color: "transparent"
                border.color: CyberTheme.borderDim
                border.width: 2
                z: -1
            }

            MouseArea {
                anchors.fill: parent
                onClicked: {}
            }

            RowLayout {
                anchors.fill: parent
                spacing: 0

                // =====================================================
                // SIDEBAR ESQUERDA (Categorias do Ubuntu Settings)
                // =====================================================
                Rectangle {
                    Layout.preferredWidth: 235
                    Layout.fillHeight: true
                    color: "#0e1017"
                    topLeftRadius: 14
                    bottomLeftRadius: 14

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 10

                        // Título + Busca
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Text { text: "⚙"; font.family: CyberTheme.fontFamily; font.pixelSize: 18; color: CyberTheme.crimsonBright }
                            Text { text: "Configurações"; font.family: CyberTheme.fontFamily; font.pixelSize: 15; font.bold: true; color: "#ffffff" }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            height: 32
                            radius: 7
                            color: CyberTheme.bgCard
                            border.color: sideSearch.activeFocus ? CyberTheme.crimson : CyberTheme.borderDim
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                spacing: 6
                                Text { text: ""; font.family: CyberTheme.fontFamily; font.pixelSize: 11; color: CyberTheme.textMuted }
                                TextInput {
                                    id: sideSearch
                                    Layout.fillWidth: true
                                    font.family: CyberTheme.fontFamily
                                    font.pixelSize: 11
                                    color: "#ffffff"
                                    onTextChanged: settingsWin.searchFilter = text.toLowerCase().trim()
                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        text: "Buscar seção..."
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 11
                                        color: CyberTheme.textMuted
                                        visible: !sideSearch.text
                                    }
                                }
                            }
                        }

                        // Lista de Categorias
                        ListView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 4
                            model: settingsWin.pages

                            delegate: Rectangle {
                                id: navItem
                                required property var modelData
                                required property int index

                                readonly property bool matches: settingsWin.searchFilter === "" || modelData.label.toLowerCase().indexOf(settingsWin.searchFilter) !== -1
                                visible: matches
                                width: ListView.view.width
                                height: matches ? 36 : 0
                                radius: 8
                                color: settingsWin.activePage === index
                                       ? CyberTheme.crimsonDark
                                       : (navMouse.containsMouse ? CyberTheme.bgCardHover : "transparent")
                                border.color: settingsWin.activePage === index ? CyberTheme.crimsonBright : "transparent"
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 10

                                    Text {
                                        text: navItem.modelData.icon
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 14
                                        color: settingsWin.activePage === navItem.index ? "#ffffff" : CyberTheme.crimsonBright
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: navItem.modelData.label
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 12
                                        font.bold: settingsWin.activePage === navItem.index
                                        color: settingsWin.activePage === navItem.index ? "#ffffff" : CyberTheme.text
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    id: navMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: settingsWin.activePage = navItem.index
                                }
                            }
                        }

                        // Atalho para GNOME Control Center completo
                        Rectangle {
                            Layout.fillWidth: true
                            height: 32
                            radius: 8
                            color: gnomeBtnMouse.containsMouse ? CyberTheme.bgCardHover : CyberTheme.bgCard
                            border.color: CyberTheme.borderDim
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: "󰒓  GNOME Settings"
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 10
                                color: CyberTheme.textDim
                            }

                            MouseArea {
                                id: gnomeBtnMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    runProc.command = ["env", "XDG_CURRENT_DESKTOP=GNOME", "gnome-control-center"]
                                    runProc.running = true
                                    settingsWin.close()
                                }
                            }
                        }
                    }
                }

                // Divisor Vertical
                Rectangle {
                    Layout.fillHeight: true
                    width: 1
                    color: CyberTheme.borderDim
                }

                // =====================================================
                // ÁREA DE CONTEÚDO DIREITA
                // =====================================================
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 0

                    // Barra de Título da Página Ativa + Botão Fechar
                    Rectangle {
                        Layout.fillWidth: true
                        height: 54
                        color: "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 24
                            anchors.rightMargin: 18

                            Text {
                                text: settingsWin.pages[settingsWin.activePage].icon + "  " + settingsWin.pages[settingsWin.activePage].label
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 16
                                font.bold: true
                                color: "#ffffff"
                            }

                            Item { Layout.fillWidth: true }

                            Rectangle {
                                width: 28; height: 28; radius: 8
                                color: closeWinBtn.containsMouse ? CyberTheme.crimson : CyberTheme.bgCard
                                border.color: CyberTheme.borderDim
                                border.width: 1
                                Text { anchors.centerIn: parent; text: "✕"; font.family: CyberTheme.fontFamily; font.pixelSize: 13; color: "#ffffff" }
                                MouseArea {
                                    id: closeWinBtn
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: settingsWin.close()
                                }
                            }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; height: 1; color: CyberTheme.borderDim }

                    // Conteúdo das 10 Páginas
                    StackLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.margins: 22
                        currentIndex: settingsWin.activePage

                        // -------------------------------------------------
                        // 0. WI-FI
                        // -------------------------------------------------
                        ColumnLayout {
                            spacing: 12

                            Rectangle {
                                Layout.fillWidth: true
                                height: 54; radius: 10
                                color: CyberTheme.bgCard
                                border.color: CyberTheme.borderDim; border.width: 1

                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16
                                    ColumnLayout {
                                        spacing: 2
                                        Text { text: "Wi-Fi"; font.family: CyberTheme.fontFamily; font.pixelSize: 13; font.bold: true; color: "#ffffff" }
                                        Text { text: settingsWin.wifiEnabled ? "Ativado" : "Desativado"; font.family: CyberTheme.fontFamily; font.pixelSize: 10; color: CyberTheme.textDim }
                                    }
                                    Item { Layout.fillWidth: true }
                                    CyberSwitch {
                                        checked: settingsWin.wifiEnabled
                                        onToggled: {
                                            var next = settingsWin.wifiEnabled ? "off" : "on"
                                            settingsWin.wifiEnabled = !settingsWin.wifiEnabled
                                            runProc.command = ["nmcli", "radio", "wifi", next]
                                            runProc.running = true
                                            rescanWifiTimer.restart()
                                        }
                                    }
                                }
                            }

                            // Senha inline para rede nova
                            Rectangle {
                                visible: settingsWin.wifiAskPass
                                Layout.fillWidth: true
                                height: 42; radius: 8
                                color: CyberTheme.bgCard
                                border.color: CyberTheme.crimson; border.width: 1
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 8
                                    Text { text: "󰌾"; font.family: CyberTheme.fontFamily; color: CyberTheme.crimsonBright }
                                    TextInput {
                                        id: wPassInput
                                        Layout.fillWidth: true
                                        echoMode: TextInput.Password
                                        font.family: CyberTheme.fontFamily; font.pixelSize: 12; color: "#ffffff"
                                        Keys.onReturnPressed: {
                                            runProc.command = ["nmcli", "device", "wifi", "connect", settingsWin.wifiSelectedSsid, "password", wPassInput.text]
                                            runProc.running = true
                                            settingsWin.wifiAskPass = false
                                            rescanWifiTimer.restart()
                                        }
                                        Text {
                                            anchors.fill: parent; verticalAlignment: Text.AlignVCenter
                                            text: "Digite a senha para " + settingsWin.wifiSelectedSsid + " e aperte Enter"
                                            font.family: CyberTheme.fontFamily; font.pixelSize: 11; color: CyberTheme.textMuted
                                            visible: !wPassInput.text
                                        }
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "Redes visíveis"; font.family: CyberTheme.fontFamily; font.pixelSize: 11; font.bold: true; color: CyberTheme.textDim }
                                Item { Layout.fillWidth: true }
                                Rectangle {
                                    height: 26; implicitWidth: rescanTxt.implicitWidth + 14; radius: 6
                                    color: CyberTheme.bgCard; border.color: CyberTheme.borderDim; border.width: 1
                                    Text { id: rescanTxt; anchors.centerIn: parent; text: "󰑐  Atualizar"; font.family: CyberTheme.fontFamily; font.pixelSize: 10; color: CyberTheme.text }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: wifiScanProc.running = true }
                                }
                            }

                            ListView {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                spacing: 6
                                model: settingsWin.wifiNetworks
                                delegate: Rectangle {
                                    id: wRow
                                    required property var modelData
                                    width: ListView.view.width
                                    height: 46; radius: 8
                                    color: modelData.active ? "#26ff003c" : (wm.containsMouse ? CyberTheme.bgCardHover : CyberTheme.bgCard)
                                    border.color: modelData.active ? CyberTheme.crimsonBright : CyberTheme.borderDim
                                    border.width: 1
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 10
                                        Text { text: wRow.modelData.signal > 65 ? "󰤨" : "󰤥"; font.family: CyberTheme.fontFamily; font.pixelSize: 15; color: wRow.modelData.active ? CyberTheme.crimsonBright : CyberTheme.textDim }
                                        Text { Layout.fillWidth: true; text: wRow.modelData.ssid; font.family: CyberTheme.fontFamily; font.pixelSize: 12; font.bold: wRow.modelData.active; color: "#ffffff"; elide: Text.ElideRight }
                                        Text { text: wRow.modelData.active ? "Conectado" : (wRow.modelData.signal + "%"); font.family: CyberTheme.fontFamily; font.pixelSize: 10; color: wRow.modelData.active ? CyberTheme.crimsonBright : CyberTheme.textDim }
                                    }
                                    MouseArea {
                                        id: wm
                                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (wRow.modelData.active) return
                                            if (wRow.modelData.saved || wRow.modelData.security === "") {
                                                runProc.command = ["nmcli", "device", "wifi", "connect", wRow.modelData.ssid]
                                                runProc.running = true
                                                rescanWifiTimer.restart()
                                            } else {
                                                settingsWin.wifiSelectedSsid = wRow.modelData.ssid
                                                wPassInput.text = ""
                                                settingsWin.wifiAskPass = true
                                                wPassInput.forceActiveFocus()
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // -------------------------------------------------
                        // 1. REDE
                        // -------------------------------------------------
                        ColumnLayout {
                            spacing: 14
                            Rectangle {
                                Layout.fillWidth: true; height: 74; radius: 10
                                color: CyberTheme.bgCard; border.color: CyberTheme.borderDim; border.width: 1
                                ColumnLayout {
                                    anchors.fill: parent; anchors.margins: 16; spacing: 4
                                    Text { text: "Conexões Ativas"; font.family: CyberTheme.fontFamily; font.pixelSize: 12; font.bold: true; color: CyberTheme.crimsonBright }
                                    Text { Layout.fillWidth: true; text: settingsWin.netSummary; font.family: CyberTheme.fontFamily; font.pixelSize: 11; color: "#ffffff"; elide: Text.ElideRight }
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true; height: 46; radius: 10
                                color: nmBtnM.containsMouse ? CyberTheme.crimson : CyberTheme.bgCard
                                border.color: CyberTheme.borderDim; border.width: 1
                                Text { anchors.centerIn: parent; text: "󰈀  Abrir Editor Avançado de Rede (VPN / Proxy / IPv4)"; font.family: CyberTheme.fontFamily; font.pixelSize: 12; font.bold: true; color: "#ffffff" }
                                MouseArea {
                                    id: nmBtnM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: { runProc.command = ["nm-connection-editor"]; runProc.running = true; settingsWin.close() }
                                }
                            }
                            Item { Layout.fillHeight: true }
                        }

                        // -------------------------------------------------
                        // 2. BLUETOOTH
                        // -------------------------------------------------
                        ColumnLayout {
                            spacing: 12
                            Rectangle {
                                Layout.fillWidth: true; height: 54; radius: 10
                                color: CyberTheme.bgCard; border.color: CyberTheme.borderDim; border.width: 1
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16
                                    ColumnLayout {
                                        spacing: 2
                                        Text { text: "Bluetooth"; font.family: CyberTheme.fontFamily; font.pixelSize: 13; font.bold: true; color: "#ffffff" }
                                        Text { text: Bluetooth.defaultAdapter ? (Bluetooth.defaultAdapter.enabled ? "Ativado" : "Desativado") : "Adaptador não encontrado"; font.family: CyberTheme.fontFamily; font.pixelSize: 10; color: CyberTheme.textDim }
                                    }
                                    Item { Layout.fillWidth: true }
                                    CyberSwitch {
                                        checked: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.enabled : false
                                        onToggled: if (Bluetooth.defaultAdapter) Bluetooth.defaultAdapter.enabled = !Bluetooth.defaultAdapter.enabled
                                    }
                                }
                            }

                            Text { text: "Dispositivos"; font.family: CyberTheme.fontFamily; font.pixelSize: 11; font.bold: true; color: CyberTheme.textDim }

                            ListView {
                                Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 6
                                model: Bluetooth.devices ? Bluetooth.devices.values : []
                                delegate: Rectangle {
                                    id: btDev
                                    required property var modelData
                                    width: ListView.view.width; height: 46; radius: 8
                                    color: modelData.connected ? "#26ff003c" : CyberTheme.bgCard
                                    border.color: modelData.connected ? CyberTheme.crimsonBright : CyberTheme.borderDim; border.width: 1
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 10
                                        Text { text: "󰂯"; font.family: CyberTheme.fontFamily; font.pixelSize: 15; color: btDev.modelData.connected ? CyberTheme.crimsonBright : CyberTheme.textDim }
                                        Text { Layout.fillWidth: true; text: btDev.modelData.name || btDev.modelData.address; font.family: CyberTheme.fontFamily; font.pixelSize: 12; color: "#ffffff"; elide: Text.ElideRight }
                                        Text { text: btDev.modelData.connected ? "Conectado" : "Conectar"; font.family: CyberTheme.fontFamily; font.pixelSize: 10; color: btDev.modelData.connected ? CyberTheme.crimsonBright : CyberTheme.textDim }
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: btDev.modelData.connected = !btDev.modelData.connected
                                    }
                                }
                            }
                        }

                        // -------------------------------------------------
                        // 3. MONITORES & LAYOUT HYPRLAND
                        // -------------------------------------------------
                        ColumnLayout {
                            spacing: 12

                            Repeater {
                                model: Hyprland.monitors ? Hyprland.monitors.values : []
                                Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true; height: 58; radius: 10
                                    color: CyberTheme.bgCard; border.color: modelData.focused ? CyberTheme.crimson : CyberTheme.borderDim; border.width: 1
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 12
                                        Text { text: "󰍹"; font.family: CyberTheme.fontFamily; font.pixelSize: 22; color: CyberTheme.crimsonBright }
                                        ColumnLayout {
                                            Layout.fillWidth: true; spacing: 2
                                            Text { text: modelData.name + (modelData.focused ? "  (Em foco)" : ""); font.family: CyberTheme.fontFamily; font.pixelSize: 12; font.bold: true; color: "#ffffff" }
                                            Text { text: modelData.width + "×" + modelData.height + "  •  Escala " + modelData.scale.toFixed(1) + "  •  Posição " + modelData.x + "," + modelData.y; font.family: CyberTheme.fontFamily; font.pixelSize: 10; color: CyberTheme.textDim }
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true; height: 54; radius: 10
                                color: CyberTheme.bgCard; border.color: CyberTheme.borderDim; border.width: 1
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16
                                    ColumnLayout {
                                        spacing: 2
                                        Text { text: "Janelas em Tela Cheia (gaps_out = 0)"; font.family: CyberTheme.fontFamily; font.pixelSize: 12; font.bold: true; color: "#ffffff" }
                                        Text { text: "Desative para adicionar margem externa de 8px nas bordas"; font.family: CyberTheme.fontFamily; font.pixelSize: 10; color: CyberTheme.textDim }
                                    }
                                    Item { Layout.fillWidth: true }
                                    CyberSwitch {
                                        checked: settingsWin.hyprGapsOut === 0
                                        onToggled: {
                                            settingsWin.hyprGapsOut = (settingsWin.hyprGapsOut === 0) ? 8 : 0
                                            runProc.command = ["hyprctl", "keyword", "general:gaps_out", settingsWin.hyprGapsOut.toString()]
                                            runProc.running = true
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }
                        }

                        // -------------------------------------------------
                        // 4. SOM (PipeWire Master + Saídas + Apps)
                        // -------------------------------------------------
                        ColumnLayout {
                            spacing: 12

                            Rectangle {
                                Layout.fillWidth: true; height: 58; radius: 10
                                color: CyberTheme.bgCard; border.color: CyberTheme.borderDim; border.width: 1
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 12
                                    Text {
                                        text: volumePopup.volumeIcon; font.family: CyberTheme.fontFamily; font.pixelSize: 18; color: CyberTheme.crimsonBright
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: volumePopup.toggleMute() }
                                    }
                                    Item {
                                        Layout.fillWidth: true; height: 22
                                        readonly property real r: Math.max(0, Math.min(1, volumePopup.volumePercent / 150.0))
                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.right: parent.right; height: 6; radius: 3; color: "#1e2230"
                                            Rectangle { anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; width: parent.width * parent.parent.r; height: 6; radius: 3; color: volumePopup.muted ? "#64748b" : CyberTheme.crimson }
                                        }
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onPressed: m => volumePopup.setVolume((Math.max(0, Math.min(1, m.x / width))) * 150)
                                            onPositionChanged: m => { if (pressed) volumePopup.setVolume((Math.max(0, Math.min(1, m.x / width))) * 150) }
                                        }
                                    }
                                    Text { text: volumePopup.muted ? "MUTE" : (volumePopup.volumePercent + "%"); font.family: CyberTheme.fontFamily; font.pixelSize: 12; font.bold: true; color: "#ffffff" }
                                }
                            }

                            Text { text: "Dispositivo de Saída"; font.family: CyberTheme.fontFamily; font.pixelSize: 11; font.bold: true; color: CyberTheme.textDim }

                            Repeater {
                                model: settingsWin.outputSinks
                                Rectangle {
                                    id: sOut
                                    required property var modelData
                                    readonly property bool isDef: Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.id === modelData.id
                                    Layout.fillWidth: true; height: 42; radius: 8
                                    color: isDef ? "#26ff003c" : CyberTheme.bgCard
                                    border.color: isDef ? CyberTheme.crimsonBright : CyberTheme.borderDim; border.width: 1
                                    Text {
                                        anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; verticalAlignment: Text.AlignVCenter
                                        text: (sOut.isDef ? "●  " : "○  ") + (sOut.modelData.description || sOut.modelData.name)
                                        font.family: CyberTheme.fontFamily; font.pixelSize: 11; font.bold: sOut.isDef; color: "#ffffff"; elide: Text.ElideRight
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: { Pipewire.preferredDefaultAudioSink = sOut.modelData; volumePopup.refresh() }
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }
                        }

                        // -------------------------------------------------
                        // 5. ENERGIA & MODO CAFÉ
                        // -------------------------------------------------
                        ColumnLayout {
                            spacing: 12

                            Rectangle {
                                Layout.fillWidth: true; height: 56; radius: 10
                                color: CyberTheme.bgCard; border.color: CyberTheme.borderDim; border.width: 1
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16
                                    ColumnLayout {
                                        spacing: 2
                                        Text { text: "☕ Modo Café (Inibir Inatividade)"; font.family: CyberTheme.fontFamily; font.pixelSize: 12; font.bold: true; color: "#ffffff" }
                                        Text { text: "Impede o bloqueio automático e o desligamento das telas"; font.family: CyberTheme.fontFamily; font.pixelSize: 10; color: CyberTheme.textDim }
                                    }
                                    Item { Layout.fillWidth: true }
                                    CyberSwitch {
                                        checked: root.caffeineActive
                                        onToggled: root.caffeineActive = !root.caffeineActive
                                    }
                                }
                            }

                            Text { text: "Perfil de Energia"; font.family: CyberTheme.fontFamily; font.pixelSize: 11; font.bold: true; color: CyberTheme.textDim }

                            RowLayout {
                                Layout.fillWidth: true; spacing: 10
                                Repeater {
                                    model: [
                                        { id: "power-saver", label: "Economia", icon: "󰌪" },
                                        { id: "balanced", label: "Balanceado", icon: "󰾅" },
                                        { id: "performance", label: "Desempenho", icon: "󰓅" }
                                    ]
                                    Rectangle {
                                        id: ppCard
                                        required property var modelData
                                        readonly property bool isSel: settingsWin.powerProfile === modelData.id
                                        Layout.fillWidth: true; height: 64; radius: 10
                                        color: isSel ? CyberTheme.crimsonDark : CyberTheme.bgCard
                                        border.color: isSel ? CyberTheme.crimsonBright : CyberTheme.borderDim; border.width: 1
                                        ColumnLayout {
                                            anchors.centerIn: parent; spacing: 4
                                            Text { Layout.alignment: Qt.AlignHCenter; text: ppCard.modelData.icon; font.family: CyberTheme.fontFamily; font.pixelSize: 18; color: "#ffffff" }
                                            Text { Layout.alignment: Qt.AlignHCenter; text: ppCard.modelData.label; font.family: CyberTheme.fontFamily; font.pixelSize: 11; font.bold: ppCard.isSel; color: "#ffffff" }
                                        }
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                settingsWin.powerProfile = ppCard.modelData.id
                                                runProc.command = ["powerprofilesctl", "set", ppCard.modelData.id]
                                                runProc.running = true
                                            }
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }
                        }

                        // -------------------------------------------------
                        // 6. APARÊNCIA & WALLPAPERS
                        // -------------------------------------------------
                        ColumnLayout {
                            spacing: 14

                            Text { text: "Paleta de Cores do Quickshell & Hyprland"; font.family: CyberTheme.fontFamily; font.pixelSize: 11; font.bold: true; color: CyberTheme.textDim }

                            RowLayout {
                                Layout.fillWidth: true; spacing: 12
                                Repeater {
                                    model: [
                                        { id: "crimson", label: "Crimson", swatch: "#ff003c" },
                                        { id: "yellow", label: "Amarelo", swatch: "#facc15" },
                                        { id: "blue", label: "Azul", swatch: "#00d4ff" },
                                        { id: "dynamic", label: "Dinâmico", swatch: "#a855f7" }
                                    ]
                                    Rectangle {
                                        id: tCard
                                        required property var modelData
                                        readonly property bool isSel: CyberTheme.themeMode === modelData.id
                                        Layout.fillWidth: true; height: 78; radius: 12
                                        color: isSel ? "#24ffffff" : CyberTheme.bgCard
                                        border.color: isSel ? modelData.swatch : CyberTheme.borderDim
                                        border.width: isSel ? 2 : 1
                                        ColumnLayout {
                                            anchors.centerIn: parent; spacing: 8
                                            Rectangle { Layout.alignment: Qt.AlignHCenter; width: 26; height: 26; radius: 13; color: tCard.modelData.swatch }
                                            Text { Layout.alignment: Qt.AlignHCenter; text: tCard.modelData.label; font.family: CyberTheme.fontFamily; font.pixelSize: 11; font.bold: tCard.isSel; color: "#ffffff" }
                                        }
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: CyberTheme.setTheme(tCard.modelData.id)
                                        }
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true; spacing: 12
                                Rectangle {
                                    Layout.fillWidth: true; height: 48; radius: 10
                                    color: wOpenM.containsMouse ? CyberTheme.crimson : CyberTheme.bgCard
                                    border.color: CyberTheme.borderDim; border.width: 1
                                    Text { anchors.centerIn: parent; text: "󰸉  Abrir Carrossel de Wallpapers"; font.family: CyberTheme.fontFamily; font.pixelSize: 12; font.bold: true; color: "#ffffff" }
                                    MouseArea { id: wOpenM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { settingsWin.close(); launcherWindow.openWallpapers() } }
                                }
                                Rectangle {
                                    Layout.fillWidth: true; height: 48; radius: 10
                                    color: lOpenM.containsMouse ? CyberTheme.crimson : CyberTheme.bgCard
                                    border.color: CyberTheme.borderDim; border.width: 1
                                    Text { anchors.centerIn: parent; text: "󰌾  Testar Tela de Bloqueio (Cyberlock)"; font.family: CyberTheme.fontFamily; font.pixelSize: 12; font.bold: true; color: "#ffffff" }
                                    MouseArea { id: lOpenM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { settingsWin.close(); cyberLock.lock() } }
                                }
                            }

                            Item { Layout.fillHeight: true }
                        }

                        // -------------------------------------------------
                        // 7. NOTIFICAÇÕES & OSD (Estilo da foto!)
                        // -------------------------------------------------
                        ColumnLayout {
                            spacing: 12

                            Rectangle {
                                Layout.fillWidth: true; height: 56; radius: 10
                                color: CyberTheme.bgCard; border.color: CyberTheme.borderDim; border.width: 1
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16
                                    ColumnLayout {
                                        spacing: 2
                                        Text { text: "Não Perturbe (Do Not Disturb)"; font.family: CyberTheme.fontFamily; font.pixelSize: 12; font.bold: true; color: "#ffffff" }
                                        Text { text: "Silencia popups flutuantes mantendo o histórico na central"; font.family: CyberTheme.fontFamily; font.pixelSize: 10; color: CyberTheme.textDim }
                                    }
                                    Item { Layout.fillWidth: true }
                                    CyberSwitch {
                                        checked: notifManager.dndEnabled
                                        onToggled: notifManager.toggleDnd()
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true; spacing: 10
                                Rectangle {
                                    Layout.fillWidth: true; height: 44; radius: 10
                                    color: tNotifM.containsMouse ? CyberTheme.crimson : CyberTheme.bgCard
                                    border.color: CyberTheme.borderDim; border.width: 1
                                    Text { anchors.centerIn: parent; text: "󰂚  Testar Notificação"; font.family: CyberTheme.fontFamily; font.pixelSize: 12; font.bold: true; color: "#ffffff" }
                                    MouseArea {
                                        id: tNotifM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            runProc.command = ["notify-send", "-a", "Configurações", "-i", "/home/paulo/.config/hypr/assets/hologram.gif", "Notificação de Teste", "O servidor nativo de notificações do Quickshell está funcionando perfeitamente!"]
                                            runProc.running = true
                                        }
                                    }
                                }
                                Rectangle {
                                    Layout.fillWidth: true; height: 44; radius: 10
                                    color: tOsdM.containsMouse ? CyberTheme.crimson : CyberTheme.bgCard
                                    border.color: CyberTheme.borderDim; border.width: 1
                                    Text { anchors.centerIn: parent; text: "󰕾  Testar OSD"; font.family: CyberTheme.fontFamily; font.pixelSize: 12; font.bold: true; color: "#ffffff" }
                                    MouseArea {
                                        id: tOsdM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: osdPopup.show("volume", volumePopup.volumePercent, volumePopup.muted)
                                    }
                                }
                                Rectangle {
                                    Layout.fillWidth: true; height: 44; radius: 10
                                    color: cNotifM.containsMouse ? CyberTheme.crimsonDark : CyberTheme.bgCard
                                    border.color: CyberTheme.borderDim; border.width: 1
                                    Text { anchors.centerIn: parent; text: "󰎟  Limpar Histórico"; font.family: CyberTheme.fontFamily; font.pixelSize: 12; font.bold: true; color: "#ffffff" }
                                    MouseArea {
                                        id: cNotifM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: notifManager.clearAll()
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }
                        }

                        // -------------------------------------------------
                        // 8. MOUSE & TECLADO
                        // -------------------------------------------------
                        ColumnLayout {
                            spacing: 12

                            Rectangle {
                                Layout.fillWidth: true; height: 56; radius: 10
                                color: CyberTheme.bgCard; border.color: CyberTheme.borderDim; border.width: 1
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16
                                    ColumnLayout {
                                        spacing: 2
                                        Text { text: "Rolagem Natural (Natural Scroll)"; font.family: CyberTheme.fontFamily; font.pixelSize: 12; font.bold: true; color: "#ffffff" }
                                        Text { text: "Inverte a direção do scroll do mouse"; font.family: CyberTheme.fontFamily; font.pixelSize: 10; color: CyberTheme.textDim }
                                    }
                                    Item { Layout.fillWidth: true }
                                    CyberSwitch {
                                        checked: settingsWin.naturalScroll
                                        onToggled: {
                                            settingsWin.naturalScroll = !settingsWin.naturalScroll
                                            runProc.command = ["hyprctl", "keyword", "input:natural_scroll", settingsWin.naturalScroll ? "true" : "false"]
                                            runProc.running = true
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true; height: 48; radius: 10
                                color: csOpenM.containsMouse ? CyberTheme.crimson : CyberTheme.bgCard
                                border.color: CyberTheme.borderDim; border.width: 1
                                Text { anchors.centerIn: parent; text: "󰌌  Abrir Cheat Sheet de Atalhos do Teclado (SUPER + F1)"; font.family: CyberTheme.fontFamily; font.pixelSize: 12; font.bold: true; color: "#ffffff" }
                                MouseArea {
                                    id: csOpenM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: { var s = settingsWin.screen; settingsWin.close(); cheatSheetPopup.toggle(s) }
                                }
                            }

                            Item { Layout.fillHeight: true }
                        }

                        // -------------------------------------------------
                        // 9. SISTEMA & SOBRE
                        // -------------------------------------------------
                        ColumnLayout {
                            spacing: 12

                            Rectangle {
                                Layout.fillWidth: true; implicitHeight: aboutCol.implicitHeight + 28; radius: 12
                                color: CyberTheme.bgCard; border.color: CyberTheme.borderDim; border.width: 1

                                ColumnLayout {
                                    id: aboutCol
                                    anchors.fill: parent; anchors.margins: 16; spacing: 8

                                    Repeater {
                                        model: [
                                            { k: "Sistema", v: settingsWin.sysInfo.os || "Ubuntu 26.04 LTS" },
                                            { k: "Interface", v: "Hyprland + Quickshell 0.3.2 (GTA VI / Vice City)" },
                                            { k: "Kernel", v: settingsWin.sysInfo.kernel || "" },
                                            { k: "Processador", v: settingsWin.sysInfo.cpu || "" },
                                            { k: "Placa de Vídeo", v: settingsWin.sysInfo.gpu || "" },
                                            { k: "Memória RAM", v: settingsWin.sysInfo.mem || "" },
                                            { k: "Tempo Ligado", v: settingsWin.sysInfo.uptime || "" }
                                        ]
                                        RowLayout {
                                            required property var modelData
                                            Layout.fillWidth: true
                                            Text { Layout.preferredWidth: 130; text: modelData.k; font.family: CyberTheme.fontFamily; font.pixelSize: 11; font.bold: true; color: CyberTheme.crimsonBright }
                                            Text { Layout.fillWidth: true; text: modelData.v; font.family: CyberTheme.fontFamily; font.pixelSize: 11; color: "#ffffff"; elide: Text.ElideRight }
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true; height: 46; radius: 10
                                color: updSysM.containsMouse ? CyberTheme.crimson : CyberTheme.bgCard
                                border.color: CyberTheme.borderDim; border.width: 1
                                Text { anchors.centerIn: parent; text: "󰏗  Atualizar Sistema (APT + Snap)"; font.family: CyberTheme.fontFamily; font.pixelSize: 12; font.bold: true; color: "#ffffff" }
                                MouseArea {
                                    id: updSysM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        runProc.command = ["kitty", "--title", "Cyberpunk System Updater", "-e", "/bin/bash", "/home/paulo/.config/hypr/scripts/auto-update.sh", "interactive"]
                                        runProc.running = true
                                        settingsWin.close()
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }
                        }
                    }
                }
            }
        }
    }
}

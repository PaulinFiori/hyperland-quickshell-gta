import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io

PanelWindow {
    id: bluetoothPopup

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

    property bool btPowered: false
    property bool btScanning: false
    property var devices: []
    property string statusMsg: ""
    property string busyMac: ""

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
        statusMsg = "Verificando adaptador..."
        visible = true
        refreshState()
        focusCatcher.forceActiveFocus()
    }

    function close() {
        visible = false
        stopScan()
    }

    function refreshState() {
        if (!queryProc.running) {
            queryProc.running = true
        }
    }

    function togglePower() {
        if (btPowered) {
            statusMsg = "Desativando Bluetooth..."
            stopScan()
            actionProc.command = ["bash", "-c", "bluetoothctl power off >/dev/null 2>&1"]
        } else {
            statusMsg = "Ativando Bluetooth..."
            actionProc.command = ["bash", "-c", "rfkill unblock bluetooth >/dev/null 2>&1; sleep 0.35; bluetoothctl power on >/dev/null 2>&1"]
        }
        actionProc.running = true
        rescanTimer.interval = 1200
        rescanTimer.restart()
    }

    function startScan() {
        if (!btPowered) {
            statusMsg = "Ative o Bluetooth primeiro"
            return
        }
        if (btScanning) {
            stopScan()
            return
        }
        btScanning = true
        statusMsg = "Buscando dispositivos próximos..."
        scanProc.command = ["bash", "-c", "bluetoothctl --timeout 12 scan on >/dev/null 2>&1"]
        scanProc.running = true
        scanPollTimer.restart()
        scanStopTimer.restart()
    }

    function stopScan() {
        if (btScanning) {
            btScanning = false
            scanPollTimer.stop()
            scanStopTimer.stop()
            if (scanProc.running) scanProc.running = false
            stopScanProc.command = ["bash", "-c", "bluetoothctl scan off >/dev/null 2>&1 || true"]
            stopScanProc.running = true
        }
    }

    function toggleDevice(dev) {
        if (!btPowered || busyMac !== "") return
        busyMac = dev.mac
        if (dev.connected) {
            statusMsg = "Desconectando " + dev.name + "..."
            actionProc.command = ["bash", "-c", "bluetoothctl disconnect '" + dev.mac + "' >/dev/null 2>&1"]
        } else if (dev.paired) {
            statusMsg = "Conectando a " + dev.name + "..."
            actionProc.command = ["bash", "-c", "bluetoothctl connect '" + dev.mac + "' >/dev/null 2>&1"]
        } else {
            statusMsg = "Pareando e conectando a " + dev.name + "..."
            actionProc.command = [
                "bash", "-c",
                "bluetoothctl trust '" + dev.mac + "' >/dev/null 2>&1; " +
                "bluetoothctl pair '" + dev.mac + "' >/dev/null 2>&1; " +
                "bluetoothctl connect '" + dev.mac + "' >/dev/null 2>&1"
            ]
        }
        actionProc.running = true
    }

    function forgetDevice(dev) {
        if (busyMac !== "") return
        busyMac = dev.mac
        statusMsg = "Removendo " + dev.name + "..."
        actionProc.command = ["bash", "-c", "bluetoothctl remove '" + dev.mac + "' >/dev/null 2>&1"]
        actionProc.running = true
    }

    Timer {
        id: rescanTimer
        interval: 1200
        repeat: false
        onTriggered: bluetoothPopup.refreshState()
    }

    Timer {
        id: scanPollTimer
        interval: 2200
        repeat: true
        onTriggered: bluetoothPopup.refreshState()
    }

    Timer {
        id: scanStopTimer
        interval: 12500
        repeat: false
        onTriggered: {
            bluetoothPopup.btScanning = false
            scanPollTimer.stop()
            bluetoothPopup.refreshState()
        }
    }

    Process {
        id: scanProc
    }

    Process {
        id: stopScanProc
    }

    Process {
        id: bluemanProc
        command: ["blueman-manager"]
    }

    Process {
        id: actionProc
        onExited: {
            bluetoothPopup.busyMac = ""
            rescanTimer.interval = 650
            rescanTimer.restart()
        }
    }

    Process {
        id: queryProc
        command: [
            "python3", "-c",
            "import json, re, subprocess\n" +
            "def run(cmd):\n" +
            "  try: return subprocess.check_output(cmd, text=True, stderr=subprocess.DEVNULL, timeout=4)\n" +
            "  except Exception: return ''\n" +
            "show = run(['bluetoothctl', 'show'])\n" +
            "powered = 'Powered: yes' in show\n" +
            "blocked = 'off-blocked' in show\n" +
            "devs_out = run(['bluetoothctl', 'devices'])\n" +
            "devices = []\n" +
            "for line in devs_out.splitlines():\n" +
            "  m = re.match(r'^Device\\s+([0-9A-Fa-f:]{17})\\s+(.*)$', line.strip())\n" +
            "  if not m: continue\n" +
            "  mac, name = m.group(1), m.group(2).strip()\n" +
            "  info = run(['bluetoothctl', 'info', mac])\n" +
            "  conn = 'Connected: yes' in info\n" +
            "  paired = 'Paired: yes' in info\n" +
            "  trusted = 'Trusted: yes' in info\n" +
            "  im = re.search(r'Icon:\\s*(\\S+)', info)\n" +
            "  icon_name = im.group(1).lower() if im else ''\n" +
            "  bm = re.search(r'Battery Percentage:.*\\((\\d+)\\)', info)\n" +
            "  bat = int(bm.group(1)) if bm else -1\n" +
            "  nl = name.lower()\n" +
            "  if 'headset' in icon_name or 'headphone' in icon_name or 'buds' in nl or 'airpods' in nl or 'fone' in nl:\n" +
            "    glyph = '󰋋'\n" +
            "  elif 'audio' in icon_name or 'speaker' in icon_name:\n" +
            "    glyph = '󰓃'\n" +
            "  elif 'mouse' in icon_name or 'mouse' in nl:\n" +
            "    glyph = '󰍽'\n" +
            "  elif 'keyboard' in icon_name or 'keyboard' in nl or 'teclado' in nl:\n" +
            "    glyph = '󰌌'\n" +
            "  elif 'gaming' in icon_name or 'controller' in nl or 'xbox' in nl or 'dualsense' in nl:\n" +
            "    glyph = '󰊗'\n" +
            "  elif 'phone' in icon_name:\n" +
            "    glyph = '󰏲'\n" +
            "  elif 'computer' in icon_name:\n" +
            "    glyph = '󰍹'\n" +
            "  else:\n" +
            "    glyph = '󰂯'\n" +
            "  devices.append({'mac': mac, 'name': name or mac, 'connected': conn, 'paired': paired, 'trusted': trusted, 'glyph': glyph, 'battery': bat})\n" +
            "devices.sort(key=lambda d: (not d['connected'], not d['paired'], d['name'].lower()))\n" +
            "print(json.dumps({'powered': powered, 'blocked': blocked, 'devices': devices}, ensure_ascii=False))\n"
        ]
        stdout: SplitParser {
            onRead: data => {
                try {
                    var parsed = JSON.parse(data.trim())
                    bluetoothPopup.btPowered = !!parsed.powered
                    bluetoothPopup.devices = parsed.devices || []
                    if (bluetoothPopup.busyMac === "") {
                        if (!bluetoothPopup.btPowered) {
                            bluetoothPopup.statusMsg = parsed.blocked ? "Bluetooth bloqueado (clique em ON para ativar)" : "Bluetooth desativado"
                        } else if (bluetoothPopup.btScanning) {
                            bluetoothPopup.statusMsg = "Buscando... (" + bluetoothPopup.devices.length + " encontrados)"
                        } else {
                            var count = bluetoothPopup.devices.length
                            bluetoothPopup.statusMsg = count === 1 ? "1 dispositivo disponível" : (count + " dispositivos disponíveis")
                        }
                    }
                } catch(e) {}
            }
        }
    }

    FocusScope {
        id: focusCatcher
        anchors.fill: parent
        Keys.onEscapePressed: bluetoothPopup.close()

        MouseArea {
            anchors.fill: parent
            onClicked: bluetoothPopup.close()
        }

        Rectangle {
            width: 400
            height: 470
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.rightMargin: 82
            anchors.topMargin: 56
            radius: 16
            color: "#f20a0b10"
            border.color: CyberTheme.crimson
            border.width: 2

            Rectangle {
                anchors.fill: parent
                anchors.margins: -3
                radius: 18
                color: "transparent"
                border.color: Qt.rgba(CyberTheme.crimson.r, CyberTheme.crimson.g, CyberTheme.crimson.b, 0.24)
                border.width: 2
                z: -1
            }

            MouseArea {
                anchors.fill: parent
                onClicked: {}
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 12

                // Cabeçalho
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.preferredHeight: 30
                    Layout.maximumHeight: 30
                    spacing: 8

                    Text {
                        text: bluetoothPopup.btPowered ? "󰂯" : "󰂲"
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 18
                        color: bluetoothPopup.btPowered ? CyberTheme.crimsonBright : CyberTheme.textDim
                    }

                    Text {
                        text: "Bluetooth"
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 14
                        font.bold: true
                        color: "#ffffff"
                    }

                    Item { Layout.fillWidth: true }

                    // Botão Buscar (Scan)
                    Rectangle {
                        visible: bluetoothPopup.btPowered
                        height: 26
                        implicitWidth: scanBtnTxt.implicitWidth + 14
                        radius: 7
                        color: bluetoothPopup.btScanning ? CyberTheme.bgActive : (scanBtnMouse.containsMouse ? CyberTheme.bgCardHover : CyberTheme.bgCard)
                        border.color: bluetoothPopup.btScanning ? CyberTheme.crimsonBright : CyberTheme.borderDim
                        border.width: 1

                        Text {
                            id: scanBtnTxt
                            anchors.centerIn: parent
                            text: bluetoothPopup.btScanning ? "󰑐 Parar" : "󰑐 Buscar"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 10
                            font.bold: true
                            color: bluetoothPopup.btScanning ? CyberTheme.crimsonBright : CyberTheme.text
                        }

                        MouseArea {
                            id: scanBtnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: bluetoothPopup.startScan()
                        }
                    }

                    // Botão Blueman avançado
                    Rectangle {
                        height: 26
                        width: 28
                        radius: 7
                        color: bluemanMouse.containsMouse ? CyberTheme.bgCardHover : CyberTheme.bgCard
                        border.color: CyberTheme.borderDim
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "󰒓"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 13
                            color: CyberTheme.textDim
                        }

                        MouseArea {
                            id: bluemanMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                bluemanProc.running = true
                                bluetoothPopup.close()
                            }
                        }
                    }

                    // Toggle ON / OFF
                    Rectangle {
                        height: 26
                        implicitWidth: powerTxt.implicitWidth + 16
                        radius: 7
                        color: bluetoothPopup.btPowered ? CyberTheme.crimson : CyberTheme.bgCard
                        border.color: bluetoothPopup.btPowered ? CyberTheme.crimsonBright : CyberTheme.borderDim
                        border.width: 1

                        Text {
                            id: powerTxt
                            anchors.centerIn: parent
                            text: bluetoothPopup.btPowered ? "ON" : "OFF"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 10
                            font.bold: true
                            color: "#ffffff"
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: bluetoothPopup.togglePower()
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: CyberTheme.borderDim
                }

                // Estado vazio / desligado
                Item {
                    visible: !bluetoothPopup.btPowered || bluetoothPopup.devices.length === 0
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 10

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: bluetoothPopup.btPowered ? "󰂰" : "󰂲"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 38
                            color: CyberTheme.textMuted
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: bluetoothPopup.btPowered
                                  ? "Nenhum dispositivo encontrado"
                                  : "Bluetooth está desativado"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                            color: CyberTheme.textDim
                        }

                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            height: 30
                            implicitWidth: emptyActionTxt.implicitWidth + 24
                            radius: 8
                            color: emptyActionMouse.containsMouse ? CyberTheme.crimsonBright : CyberTheme.crimson

                            Text {
                                id: emptyActionTxt
                                anchors.centerIn: parent
                                text: bluetoothPopup.btPowered ? "Buscar dispositivos" : "Ativar Bluetooth"
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 11
                                font.bold: true
                                color: "#ffffff"
                            }

                            MouseArea {
                                id: emptyActionMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (bluetoothPopup.btPowered) bluetoothPopup.startScan()
                                    else bluetoothPopup.togglePower()
                                }
                            }
                        }
                    }
                }

                // Lista de Dispositivos
                ListView {
                    id: devList
                    visible: bluetoothPopup.btPowered && bluetoothPopup.devices.length > 0
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 6
                    model: bluetoothPopup.devices

                    delegate: Rectangle {
                        id: dCard
                        required property var modelData
                        readonly property bool isBusy: bluetoothPopup.busyMac === modelData.mac
                        width: devList.width
                        height: 54
                        radius: 9
                        color: modelData.connected
                               ? Qt.rgba(CyberTheme.crimson.r, CyberTheme.crimson.g, CyberTheme.crimson.b, 0.16)
                               : (dMouse.containsMouse ? CyberTheme.bgCardHover : CyberTheme.bgCard)
                        border.color: modelData.connected
                                      ? CyberTheme.crimsonBright
                                      : (isBusy ? "#facc15" : CyberTheme.borderDim)
                        border.width: 1

                        MouseArea {
                            id: dMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: bluetoothPopup.toggleDevice(dCard.modelData)
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 10
                            spacing: 10

                            Text {
                                text: dCard.modelData.glyph
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 18
                                color: dCard.modelData.connected ? CyberTheme.crimsonBright : CyberTheme.textDim
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                Text {
                                    Layout.fillWidth: true
                                    text: dCard.modelData.name
                                    font.family: CyberTheme.fontFamily
                                    font.pixelSize: 12
                                    font.bold: dCard.modelData.connected
                                    color: "#ffffff"
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: {
                                        if (dCard.isBusy) return "Processando..."
                                        if (dCard.modelData.connected) {
                                            return dCard.modelData.battery >= 0
                                                   ? ("Conectado • Bateria " + dCard.modelData.battery + "%")
                                                   : "Conectado • Clique para desconectar"
                                        }
                                        return dCard.modelData.paired ? "Pareado • Clique para conectar" : "Disponível • Clique para parear"
                                    }
                                    font.family: CyberTheme.fontFamily
                                    font.pixelSize: 10
                                    color: dCard.modelData.connected ? CyberTheme.crimsonBright : CyberTheme.textMuted
                                }
                            }

                            // Botão esquecer dispositivo (apenas para pareados)
                            Rectangle {
                                visible: dCard.modelData.paired
                                width: 26
                                height: 26
                                radius: 6
                                color: forgetMouse.containsMouse ? "#38ff003c" : "transparent"
                                border.color: forgetMouse.containsMouse ? "#ff003c" : "transparent"
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰆴"
                                    font.family: CyberTheme.fontFamily
                                    font.pixelSize: 13
                                    color: forgetMouse.containsMouse ? "#ff3b6b" : CyberTheme.textMuted
                                }

                                MouseArea {
                                    id: forgetMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: bluetoothPopup.forgetDevice(dCard.modelData)
                                }
                            }
                        }
                    }
                }

                // Rodapé de status
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: bluetoothPopup.statusMsg
                    font.family: CyberTheme.fontFamily
                    font.pixelSize: 10
                    color: CyberTheme.textDim
                }
            }
        }
    }
}

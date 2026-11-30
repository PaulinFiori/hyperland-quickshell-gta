import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io

PanelWindow {
    id: wifiPopup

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

    property bool wifiEnabled: true
    property var networks: []
    property string statusMsg: ""
    property string selectedSsid: ""
    property bool askingPassword: false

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
        askingPassword = false
        selectedSsid = ""
        statusMsg = "Buscando redes..."
        scanProc.running = true
        visible = true
        focusCatcher.forceActiveFocus()
    }

    function close() {
        visible = false
        askingPassword = false
    }

    function toggleWifiRadio() {
        var nextState = wifiEnabled ? "off" : "on"
        wifiEnabled = !wifiEnabled
        actionProc.command = ["nmcli", "radio", "wifi", nextState]
        actionProc.running = true
        rescanTimer.restart()
    }

    function connectTo(net) {
        if (net.active) return
        statusMsg = "Conectando a " + net.ssid + "..."
        if (net.saved || net.security === "") {
            actionProc.command = ["nmcli", "device", "wifi", "connect", net.ssid]
            actionProc.running = true
            rescanTimer.restart()
        } else {
            selectedSsid = net.ssid
            passField.text = ""
            askingPassword = true
            passField.forceActiveFocus()
        }
    }

    function submitWifiPassword() {
        if (!selectedSsid) return
        statusMsg = "Conectando a " + selectedSsid + "..."
        actionProc.command = ["nmcli", "device", "wifi", "connect", selectedSsid, "password", passField.text]
        actionProc.running = true
        askingPassword = false
        rescanTimer.restart()
    }

    Timer {
        id: rescanTimer
        interval: 2200
        repeat: false
        onTriggered: scanProc.running = true
    }

    Process {
        id: scanProc
        command: [
            "python3", "-c",
            "import json, subprocess\n" +
            "enabled = subprocess.check_output(['nmcli', 'radio', 'wifi']).decode().strip() == 'enabled'\n" +
            "saved = set()\n" +
            "try:\n" +
            "  for l in subprocess.check_output(['nmcli', '-t', '-f', 'NAME', 'connection', 'show']).decode().splitlines():\n" +
            "    saved.add(l.strip())\n" +
            "except: pass\n" +
            "nets = []; seen = set()\n" +
            "if enabled:\n" +
            "  try:\n" +
            "    out = subprocess.check_output(['nmcli', '-t', '-f', 'ACTIVE,SSID,SIGNAL,SECURITY', 'dev', 'wifi', 'list']).decode()\n" +
            "    for l in out.splitlines():\n" +
            "      p = l.split(':')\n" +
            "      if len(p) < 4 or not p[1] or p[1] in seen: continue\n" +
            "      seen.add(p[1])\n" +
            "      nets.append({'active': p[0] == 'yes', 'ssid': p[1], 'signal': int(p[2] or 0), 'security': p[3], 'saved': p[1] in saved})\n" +
            "  except: pass\n" +
            "nets.sort(key=lambda x: (not x['active'], -x['signal']))\n" +
            "print(json.dumps({'enabled': enabled, 'networks': nets[:20]}, ensure_ascii=False))\n"
        ]
        stdout: SplitParser {
            onRead: data => {
                try {
                    var parsed = JSON.parse(data.trim())
                    wifiPopup.wifiEnabled = !!parsed.enabled
                    wifiPopup.networks = parsed.networks || []
                    wifiPopup.statusMsg = wifiPopup.wifiEnabled ? (wifiPopup.networks.length + " redes encontradas") : "Wi-Fi desativado"
                } catch(e) {}
            }
        }
    }

    Process {
        id: actionProc
    }

    FocusScope {
        id: focusCatcher
        anchors.fill: parent
        Keys.onEscapePressed: wifiPopup.close()

        MouseArea {
            anchors.fill: parent
            onClicked: wifiPopup.close()
        }

        Rectangle {
            width: 390
            height: 450
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.rightMargin: 96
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
                border.color: "#38ff003c"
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

                    Text { text: wifiPopup.wifiEnabled ? "󰤨" : "󰤭"; font.family: CyberTheme.fontFamily; font.pixelSize: 18; color: CyberTheme.crimsonBright }
                    Text { text: "Redes Wi-Fi"; font.family: CyberTheme.fontFamily; font.pixelSize: 14; font.bold: true; color: "#ffffff" }
                    Item { Layout.fillWidth: true }

                    Rectangle {
                        height: 26
                        implicitWidth: radioTxt.implicitWidth + 16
                        radius: 7
                        color: wifiPopup.wifiEnabled ? CyberTheme.crimson : CyberTheme.bgCard
                        border.color: CyberTheme.borderDim
                        border.width: 1
                        Text {
                            id: radioTxt
                            anchors.centerIn: parent
                            text: wifiPopup.wifiEnabled ? "ON" : "OFF"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 10
                            font.bold: true
                            color: "#ffffff"
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: wifiPopup.toggleWifiRadio()
                        }
                    }
                }

                // Campo de senha (quando selecionar rede nova protegida)
                Rectangle {
                    visible: wifiPopup.askingPassword
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.preferredHeight: 38
                    Layout.maximumHeight: 38
                    radius: 8
                    color: CyberTheme.bgCard
                    border.color: CyberTheme.crimson
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Text { text: "󰌾"; font.family: CyberTheme.fontFamily; font.pixelSize: 13; color: CyberTheme.crimsonBright }
                        TextInput {
                            id: passField
                            Layout.fillWidth: true
                            echoMode: TextInput.Password
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 12
                            color: "#ffffff"
                            Keys.onReturnPressed: wifiPopup.submitWifiPassword()
                            Keys.onEscapePressed: wifiPopup.askingPassword = false
                            Text {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                text: "Senha para " + wifiPopup.selectedSsid + " (Enter)"
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 11
                                color: CyberTheme.textMuted
                                visible: !passField.text
                            }
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: CyberTheme.borderDim }

                // Lista de Redes
                ListView {
                    id: netList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 6
                    model: wifiPopup.networks

                    delegate: Rectangle {
                        id: nCard
                        required property var modelData
                        width: netList.width
                        height: 46
                        radius: 8
                        color: modelData.active ? "#26ff003c" : (nMouse.containsMouse ? CyberTheme.bgCardHover : CyberTheme.bgCard)
                        border.color: modelData.active ? CyberTheme.crimsonBright : CyberTheme.borderDim
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 10

                            Text {
                                text: nCard.modelData.signal > 70 ? "󰤨" : (nCard.modelData.signal > 40 ? "󰤥" : "󰤟")
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 16
                                color: nCard.modelData.active ? CyberTheme.crimsonBright : CyberTheme.textDim
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                Text {
                                    Layout.fillWidth: true
                                    text: nCard.modelData.ssid
                                    font.family: CyberTheme.fontFamily
                                    font.pixelSize: 12
                                    font.bold: nCard.modelData.active
                                    color: "#ffffff"
                                    elide: Text.ElideRight
                                }
                                Text {
                                    text: nCard.modelData.active ? "Conectado" : (nCard.modelData.saved ? "Salva" : (nCard.modelData.security || "Aberta"))
                                    font.family: CyberTheme.fontFamily
                                    font.pixelSize: 10
                                    color: nCard.modelData.active ? CyberTheme.crimsonBright : CyberTheme.textMuted
                                }
                            }

                            Text {
                                text: nCard.modelData.signal + "%"
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 10
                                color: CyberTheme.textDim
                            }
                        }

                        MouseArea {
                            id: nMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: wifiPopup.connectTo(nCard.modelData)
                        }
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: wifiPopup.statusMsg
                    font.family: CyberTheme.fontFamily
                    font.pixelSize: 10
                    color: CyberTheme.textDim
                }
            }
        }
    }
}

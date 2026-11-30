import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Bluetooth
import Quickshell.Io

PanelWindow {
    id: settingsPopup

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

    property string netStatus: "Conectado"
    property bool netConnected: true
    property bool netIsWifi: false

    readonly property bool btAvailable: Bluetooth.defaultAdapter !== null
    readonly property bool btEnabled: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.enabled : false

    function toggle(targetScreen) {
        if (visible && (!targetScreen || screen === targetScreen)) {
            visible = false
            return
        }
        if (targetScreen) {
            screen = targetScreen
        }
        netQueryProc.running = true
        visible = true
        focusCatcher.forceActiveFocus()
    }

    function close() {
        visible = false
    }

    Process {
        id: netQueryProc
        command: [
            "bash", "-c",
            "nmcli -t -f TYPE,STATE,CONNECTION dev status 2>/dev/null | grep ':connected:' | head -n 1 || echo 'none:disconnected:Desconectado'"
        ]
        stdout: SplitParser {
            onRead: data => {
                var parts = data.trim().split(":")
                if (parts.length >= 3) {
                    settingsPopup.netIsWifi = (parts[0] === "wifi")
                    settingsPopup.netConnected = (parts[1] === "connected")
                    settingsPopup.netStatus = parts[2] || (settingsPopup.netConnected ? "Conectado" : "Desconectado")
                }
            }
        }
    }

    Process {
        id: cmdProc
    }

    FocusScope {
        id: focusCatcher
        anchors.fill: parent
        Keys.onEscapePressed: settingsPopup.close()

        MouseArea {
            anchors.fill: parent
            onClicked: settingsPopup.close()
        }

        // Card Principal Vice City (Configurações Rápidas — Borda Gradiente #FF4D8D -> #00F0FF)
        Rectangle {
            id: settingsCard
            width: 360
            height: 278
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.rightMargin: 28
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

            MouseArea {
                anchors.fill: parent
                onClicked: {}
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 12

                // CABEÇALHO
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.preferredHeight: 30
                    Layout.maximumHeight: 30
                    spacing: 8

                    Text {
                        text: "⚙"
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 18
                        color: CyberTheme.crimsonBright
                    }

                    Text {
                        text: "Configurações Rápidas"
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 13
                        font.bold: true
                        color: "#ffffff"
                    }

                    Item { Layout.fillWidth: true }

                    // Botão GNOME Settings completo
                    Rectangle {
                        height: 26
                        implicitWidth: fullSetRow.implicitWidth + 12
                        radius: 7
                        color: fullSetMouse.containsMouse ? CyberTheme.crimson : CyberTheme.bgCard
                        border.color: CyberTheme.borderDim
                        border.width: 1

                        RowLayout {
                            id: fullSetRow
                            anchors.centerIn: parent
                            spacing: 4
                            Text { text: "󰒓"; font.family: CyberTheme.fontFamily; font.pixelSize: 12; color: "#ffffff" }
                            Text { text: "Sistema"; font.family: CyberTheme.fontFamily; font.pixelSize: 10; font.bold: true; color: "#ffffff" }
                        }

                        MouseArea {
                            id: fullSetMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                var target = settingsPopup.screen
                                settingsPopup.close()
                                settingsWindow.toggle(target)
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: CyberTheme.borderDim
                }

                // GRADE 2x2 DE ATALHOS RÁPIDOS (Rede | Bluetooth | DND | Wallpapers)
                GridLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    columns: 2
                    rowSpacing: 10
                    columnSpacing: 10

                    // 1. Rede / Wi-Fi
                    Rectangle {
                        Layout.fillWidth: true
                        height: 58
                        radius: 10
                        color: settingsPopup.netConnected ? "#26ff003c" : (netTileMouse.containsMouse ? CyberTheme.bgCardHover : CyberTheme.bgCard)
                        border.color: settingsPopup.netConnected ? CyberTheme.crimson : CyberTheme.borderDim
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 10

                            Text {
                                text: settingsPopup.netIsWifi ? "󰤨" : (settingsPopup.netConnected ? "󰈀" : "󰤭")
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 20
                                color: settingsPopup.netConnected ? CyberTheme.crimsonBright : CyberTheme.textDim
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                Text {
                                    text: "Rede"
                                    font.family: CyberTheme.fontFamily
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: "#ffffff"
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: settingsPopup.netStatus
                                    font.family: CyberTheme.fontFamily
                                    font.pixelSize: 10
                                    color: CyberTheme.textDim
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        MouseArea {
                            id: netTileMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                var target = settingsPopup.screen
                                settingsPopup.close()
                                wifiPopup.toggle(target)
                            }
                        }
                    }

                    // 2. Bluetooth (Nativo Quickshell.Bluetooth)
                    Rectangle {
                        Layout.fillWidth: true
                        height: 58
                        radius: 10
                        color: settingsPopup.btEnabled ? "#26ff003c" : (btTileMouse.containsMouse ? CyberTheme.bgCardHover : CyberTheme.bgCard)
                        border.color: settingsPopup.btEnabled ? CyberTheme.crimson : CyberTheme.borderDim
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 10

                            Text {
                                text: settingsPopup.btEnabled ? "󰂯" : "󰂲"
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 20
                                color: settingsPopup.btEnabled ? CyberTheme.crimsonBright : CyberTheme.textDim
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                Text {
                                    text: "Bluetooth"
                                    font.family: CyberTheme.fontFamily
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: "#ffffff"
                                }
                                Text {
                                    text: !settingsPopup.btAvailable ? "Indisponível" : (settingsPopup.btEnabled ? "Ativado" : "Desativado")
                                    font.family: CyberTheme.fontFamily
                                    font.pixelSize: 10
                                    color: CyberTheme.textDim
                                }
                            }
                        }

                        MouseArea {
                            id: btTileMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton) {
                                    bluetoothPopup.togglePower()
                                } else {
                                    var target = settingsPopup.screen
                                    settingsPopup.close()
                                    bluetoothPopup.toggle(target)
                                }
                            }
                        }
                    }

                    // 3. Não Perturbe (DND)
                    Rectangle {
                        Layout.fillWidth: true
                        height: 58
                        radius: 10
                        color: notifManager.dndEnabled ? "#26ff003c" : (dndTileMouse.containsMouse ? CyberTheme.bgCardHover : CyberTheme.bgCard)
                        border.color: notifManager.dndEnabled ? CyberTheme.crimson : CyberTheme.borderDim
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 10

                            Text {
                                text: notifManager.dndEnabled ? "󰂛" : "󰂚"
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 20
                                color: notifManager.dndEnabled ? CyberTheme.crimsonBright : CyberTheme.textDim
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                Text {
                                    text: "Não Perturbe"
                                    font.family: CyberTheme.fontFamily
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: "#ffffff"
                                }
                                Text {
                                    text: notifManager.dndEnabled ? "Silenciado" : "Normal"
                                    font.family: CyberTheme.fontFamily
                                    font.pixelSize: 10
                                    color: CyberTheme.textDim
                                }
                            }
                        }

                        MouseArea {
                            id: dndTileMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: notifManager.toggleDnd()
                        }
                    }

                    // 4. Seletor de Tema Cor (Crimson | Amarelo | Azul | Dinâmico)
                    Rectangle {
                        Layout.fillWidth: true
                        height: 58
                        radius: 10
                        color: dynTileMouse.containsMouse ? CyberTheme.bgCardHover : CyberTheme.bgCard
                        border.color: CyberTheme.crimson
                        border.width: 1

                        MouseArea {
                            id: dynTileMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton) {
                                    var target = settingsPopup.screen
                                    settingsPopup.close()
                                    wallpaperCarousel.toggle(target)
                                } else {
                                    CyberTheme.cycleTheme()
                                }
                            }
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 4

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6
                                Text {
                                    text: "󰏘"
                                    font.family: CyberTheme.fontFamily
                                    font.pixelSize: 14
                                    color: CyberTheme.crimsonBright
                                }
                                Text {
                                    text: CyberTheme.themeLabel
                                    font.family: CyberTheme.fontFamily
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: "#ffffff"
                                }
                            }

                            // 4 bolinhas de seleção direta (Vice Neon, Sunset, Ocean, Dinâmico)
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Repeater {
                                    model: [
                                        { id: "vice", swatch: "#ff2e97" },
                                        { id: "sunset", swatch: "#ff7b54" },
                                        { id: "ocean", swatch: "#00e5ff" },
                                        { id: "dynamic", swatch: "#a855f7" }
                                    ]

                                    Rectangle {
                                        id: swBtn
                                        required property var modelData
                                        readonly property bool isSel: CyberTheme.themeMode === modelData.id
                                        width: 16
                                        height: 16
                                        radius: 8
                                        color: modelData.swatch
                                        border.color: isSel ? "#ffffff" : "transparent"
                                        border.width: isSel ? 2 : 0

                                        Text {
                                            visible: swBtn.modelData.id === "dynamic"
                                            anchors.centerIn: parent
                                            text: "✦"
                                            font.pixelSize: 9
                                            color: "#ffffff"
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: CyberTheme.setTheme(swBtn.modelData.id)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // RODAPÉ DE AÇÕES RÁPIDAS
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        Layout.fillWidth: true
                        height: 32
                        radius: 8
                        color: shortMouse.containsMouse ? CyberTheme.bgCardHover : CyberTheme.bgCard
                        border.color: CyberTheme.borderDim
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "󰌌  Atalhos"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 11
                            color: CyberTheme.text
                        }
                        MouseArea {
                            id: shortMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                var target = settingsPopup.screen
                                settingsPopup.close()
                                cheatSheetPopup.toggle(target)
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 32
                        radius: 8
                        color: updMouse.containsMouse ? CyberTheme.crimson : CyberTheme.bgCard
                        border.color: CyberTheme.borderDim
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "󰏗  Atualizar"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 11
                            color: "#ffffff"
                        }
                        MouseArea {
                            id: updMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                cmdProc.command = ["kitty", "--title", "Cyberpunk System Updater", "-e", "/bin/bash", "/home/paulo/.config/hypr/scripts/auto-update.sh", "interactive"]
                                cmdProc.running = true
                                settingsPopup.close()
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 32
                        radius: 8
                        color: reloadMouse.containsMouse ? CyberTheme.bgCardHover : CyberTheme.bgCard
                        border.color: CyberTheme.borderDim
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "󰑐  Recarregar"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 11
                            color: CyberTheme.text
                        }
                        MouseArea {
                            id: reloadMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                cmdProc.command = ["hyprctl", "reload"]
                                cmdProc.running = true
                                settingsPopup.close()
                            }
                        }
                    }
                }
            }
        }
    }
}

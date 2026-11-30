import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io

PanelWindow {
    id: powerMenuPopup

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

    readonly property var actionsList: [
        { id: "lock", key: "L", icon: "󰌾", label: "Bloquear", desc: "Cyberlock" },
        { id: "suspend", key: "S", icon: "󰤄", label: "Suspender", desc: "Modo espera" },
        { id: "hibernate", key: "H", icon: "󰋊", label: "Hibernar", desc: "Salvar em disco" },
        { id: "logout", key: "E", icon: "󰍃", label: "Logout", desc: "Sair do Hyprland" },
        { id: "reboot", key: "R", icon: "󰜉", label: "Reiniciar", desc: "Reboot" },
        { id: "shutdown", key: "P", icon: "⏻", label: "Desligar", desc: "Poweroff" }
    ]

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
        visible = true
        focusCatcher.forceActiveFocus()
    }

    function close() {
        visible = false
    }

    function executeAction(actionId) {
        close()
        if (actionId === "lock") {
            powerExecProc.command = ["/bin/bash", "/home/paulo/.config/hypr/scripts/lock.sh"]
            powerExecProc.running = true
        } else if (actionId === "suspend") {
            powerExecProc.command = ["systemctl", "suspend"]
            powerExecProc.running = true
        } else if (actionId === "hibernate") {
            powerExecProc.command = ["systemctl", "hibernate"]
            powerExecProc.running = true
        } else if (actionId === "logout") {
            powerExecProc.command = ["hyprctl", "dispatch", "exit"]
            powerExecProc.running = true
        } else if (actionId === "reboot") {
            powerExecProc.command = ["systemctl", "reboot"]
            powerExecProc.running = true
        } else if (actionId === "shutdown") {
            powerExecProc.command = ["systemctl", "poweroff"]
            powerExecProc.running = true
        }
    }

    property string activeFlashId: ""

    Timer {
        id: flashActionTimer
        interval: 145
        repeat: false
        onTriggered: {
            var aid = powerMenuPopup.activeFlashId
            powerMenuPopup.activeFlashId = ""
            if (aid !== "") powerMenuPopup.executeAction(aid)
        }
    }

    function flashAndExecute(actionId) {
        activeFlashId = actionId
        flashActionTimer.restart()
    }

    Process {
        id: powerExecProc
    }

    FocusScope {
        id: focusCatcher
        anchors.fill: parent

        Keys.onEscapePressed: powerMenuPopup.close()
        Keys.onPressed: event => {
            if (event.key === Qt.Key_L) powerMenuPopup.flashAndExecute("lock")
            else if (event.key === Qt.Key_S) powerMenuPopup.flashAndExecute("suspend")
            else if (event.key === Qt.Key_H) powerMenuPopup.flashAndExecute("hibernate")
            else if (event.key === Qt.Key_E) powerMenuPopup.flashAndExecute("logout")
            else if (event.key === Qt.Key_R) powerMenuPopup.flashAndExecute("reboot")
            else if (event.key === Qt.Key_P) powerMenuPopup.flashAndExecute("shutdown")
        }

        // Backdrop escuro
        Rectangle {
            anchors.fill: parent
            color: "#8805060a"
            MouseArea {
                anchors.fill: parent
                onClicked: powerMenuPopup.close()
            }
        }

        // Container Central estilo GTA VI Pause Menu (Borda Gradiente #FF4D8D -> #00F0FF)
        Rectangle {
            width: 820
            height: 234
            anchors.centerIn: parent
            radius: 18
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "#FF4D8D" }
                GradientStop { position: 1.0; color: "#00F0FF" }
            }

            Rectangle {
                anchors.fill: parent
                anchors.margins: 2
                radius: 16
                color: "#f40e0a18"
            }

            MouseArea {
                anchors.fill: parent
                onClicked: {}
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 14

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "★  VICE CITY // PAUSE MENU"
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 13
                        font.bold: true
                        font.letterSpacing: 1.5
                        color: "#ffffff"
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: "L • S • H • E • R • P   |   [ESC] Voltar"
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 10
                        color: CyberTheme.textDim
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 12

                    Repeater {
                        model: powerMenuPopup.actionsList

                        Rectangle {
                            id: pCard
                            required property var modelData
                            readonly property bool isLit: pCardMouse.containsMouse || powerMenuPopup.activeFlashId === modelData.id
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 12
                            scale: isLit ? 1.05 : 1.0
                            color: isLit ? "#38FF4D8D" : CyberTheme.bgCard
                            border.color: isLit ? "#00F0FF" : CyberTheme.borderDim
                            border.width: isLit ? 2 : 1

                            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                            Behavior on color { ColorAnimation { duration: 130 } }

                            // Halo neon externo suave ao passar o mouse ou acionar atalho
                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: -3
                                radius: 14
                                color: "transparent"
                                border.color: "#7700F0FF"
                                border.width: 2
                                opacity: pCard.isLit ? 1.0 : 0.0
                                z: -1
                                Behavior on opacity { NumberAnimation { duration: 140 } }
                            }

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 6

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: pCard.modelData.icon
                                    font.family: CyberTheme.fontFamily
                                    font.pixelSize: 30
                                    color: pCard.isLit ? "#00F0FF" : CyberTheme.crimsonBright
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: pCard.modelData.label
                                    font.family: CyberTheme.fontFamily
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: "#ffffff"
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: "[" + pCard.modelData.key + "]"
                                    font.family: CyberTheme.fontFamily
                                    font.pixelSize: 10
                                    font.bold: pCard.isLit
                                    color: pCard.isLit ? "#00F0FF" : CyberTheme.textMuted
                                }
                            }

                            MouseArea {
                                id: pCardMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: powerMenuPopup.flashAndExecute(pCard.modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }
}

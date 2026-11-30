import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io

PanelWindow {
    id: cheatSheetPopup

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

    function openOnScreen(targetScreen) {
        if (targetScreen) {
            screen = targetScreen
        } else if (Quickshell.screens.length > 0) {
            screen = Quickshell.screens[0]
        }
        visible = true
        focusCatcher.forceActiveFocus()
    }

    function toggle(targetScreen) {
        if (visible && (!targetScreen || screen === targetScreen)) {
            visible = false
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
    }

    Process {
        id: detectMonProc
        command: [
            "python3", "-c",
            "import json, subprocess\n" +
            "cur = json.loads(subprocess.check_output(['hyprctl', 'cursorpos', '-j'], text=True))\n" +
            "mons = json.loads(subprocess.check_output(['hyprctl', 'monitors', '-j'], text=True))\n" +
            "cx, cy = cur.get('x', 0), cur.get('y', 0)\n" +
            "chosen = next((m for m in mons if m['x'] <= cx < m['x'] + m['width'] and m['y'] <= cy < m['y'] + m['height']), None)\n" +
            "if not chosen: chosen = next((m for m in mons if m.get('focused')), mons[0])\n" +
            "print(chosen['name'])\n"
        ]
        stdout: SplitParser {
            onRead: data => {
                var monName = data.trim()
                var list = Quickshell.screens
                var matched = null
                for (var i = 0; i < list.length; i++) {
                    if (list[i].name === monName) { matched = list[i]; break }
                }
                cheatSheetPopup.openOnScreen(matched || (list.length > 0 ? list[0] : null))
            }
        }
    }

    // Componente reutilizável para cada categoria de atalhos
    component ShortcutSection: ColumnLayout {
        property string title: ""
        property var items: []

        Layout.fillWidth: true
        spacing: 7

        Text {
            text: title
            font.family: CyberTheme.fontFamily
            font.pixelSize: 13
            font.bold: true
            color: CyberTheme.crimsonBright
            Layout.bottomMargin: 2
        }

        Repeater {
            model: items

            RowLayout {
                id: bindRow
                required property var modelData
                Layout.fillWidth: true
                spacing: 8

                // Teclas estilizadas como keycaps
                RowLayout {
                    spacing: 3
                    Layout.alignment: Qt.AlignVCenter

                    Repeater {
                        model: bindRow.modelData.keys

                        RowLayout {
                            required property string modelData
                            required property int index
                            spacing: 3

                            Text {
                                visible: index > 0
                                text: "+"
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 9
                                color: CyberTheme.textMuted
                            }

                            Rectangle {
                                height: 21
                                implicitWidth: Math.max(22, keyTxt.implicitWidth + 10)
                                radius: 5
                                color: modelData === "󰖳" ? "#26ff003c" : "#181b26"
                                border.color: modelData === "󰖳" ? CyberTheme.crimson : "#334155"
                                border.width: 1

                                Text {
                                    id: keyTxt
                                    anchors.centerIn: parent
                                    text: modelData
                                    font.family: CyberTheme.fontFamily
                                    font.pixelSize: modelData === "󰖳" ? 11 : 10
                                    font.bold: true
                                    color: modelData === "󰖳" ? CyberTheme.crimsonBright : "#f1f5f9"
                                }
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // Descrição do atalho
                Text {
                    text: bindRow.modelData.desc
                    font.family: CyberTheme.fontFamily
                    font.pixelSize: 11
                    color: CyberTheme.textDim
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideRight
                }
            }
        }
    }

    FocusScope {
        id: focusCatcher
        anchors.fill: parent
        Keys.onEscapePressed: cheatSheetPopup.close()

        // Backdrop escuro translúcido clicável para fechar
        Rectangle {
            anchors.fill: parent
            color: "#66000000"
            MouseArea {
                anchors.fill: parent
                onClicked: cheatSheetPopup.close()
            }
        }

        // Card Central Estilo End-4 Cheat Sheet (Tema Cyberpunk Crimson)
        Rectangle {
            id: sheetCard
            width: Math.min(parent.width - 80, 1220)
            height: Math.min(parent.height - 100, 620)
            anchors.centerIn: parent
            radius: 16
            color: "#f40a0b10"
            border.color: CyberTheme.crimson
            border.width: 2

            // Glow externo sutil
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
                anchors.margins: 24
                spacing: 18

                // CABEÇALHO CENTRALIZADO + BOTÃO FECHAR (✕)
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.preferredHeight: 32
                    Layout.maximumHeight: 32

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 10

                        Text {
                            text: "󰌌"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 20
                            color: CyberTheme.crimsonBright
                        }

                        Text {
                            text: "Cheat Sheet — Atalhos do Sistema"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 18
                            font.bold: true
                            color: "#ffffff"
                        }
                    }

                    Rectangle {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 28
                        height: 28
                        radius: 8
                        color: closeSheetMouse.containsMouse ? CyberTheme.crimson : CyberTheme.bgCard
                        border.color: CyberTheme.borderDim
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "✕"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 13
                            color: "#ffffff"
                        }

                        MouseArea {
                            id: closeSheetMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: cheatSheetPopup.close()
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: CyberTheme.borderDim
                }

                // GRADE DE 4 COLUNAS (Idêntica à referência)
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 24

                    // COLUNA 1: Shell + Captura & Wallpapers
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.alignment: Qt.AlignTop
                        spacing: 20

                        ShortcutSection {
                            title: "Shell"
                            items: [
                                { keys: ["󰖳", "D"], desc: "Abrir Launcher / Apps" },
                                { keys: ["󰖳", "C"], desc: "Histórico Clipboard" },
                                { keys: ["󰖳", "N"], desc: "Seletor de Wi-Fi" },
                                { keys: ["󰖳", "F1"], desc: "Abrir Cheat Sheet" },
                                { keys: ["󰖳", "Shift", "B"], desc: "Reiniciar Quickshell" },
                                { keys: ["Ctrl", "󰖳", "W"], desc: "Carrossel Wallpapers" }
                            ]
                        }

                        ShortcutSection {
                            title: "Captura & Utilidades"
                            items: [
                                { keys: ["Print"], desc: "Print tela inteira" },
                                { keys: ["󰖳", "Print"], desc: "Recorte congelado" },
                                { keys: ["󰖳", "Shift", "Print"], desc: "Print janela ativa" },
                                { keys: ["Ctrl", "󰖳", "←/→"], desc: "Trocar wallpaper" },
                                { keys: ["Ctrl", "󰖳", "R"], desc: "Wallpaper aleatório" }
                            ]
                        }

                        Item { Layout.fillHeight: true }
                    }

                    // COLUNA 2: Janelas
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.alignment: Qt.AlignTop
                        spacing: 20

                        ShortcutSection {
                            title: "Janelas"
                            items: [
                                { keys: ["󰖳", "←/↑/↓/→"], desc: "Focar direção" },
                                { keys: ["󰖳", "Shift", "←/↑/↓/→"], desc: "Mover janela" },
                                { keys: ["󰖳", "Alt", "←/↑/↓/→"], desc: "Redimensionar" },
                                { keys: ["󰖳", "Q"], desc: "Fechar janela" },
                                { keys: ["Alt", "F4"], desc: "Fechar janela" },
                                { keys: ["󰖳", "V"], desc: "Flutuante / Tile" },
                                { keys: ["󰖳", "F"], desc: "Tela cheia" },
                                { keys: ["󰖳", "M"], desc: "Maximizar" },
                                { keys: ["󰖳", "G"], desc: "Agrupar em abas" },
                                { keys: ["󰖳", "Tab"], desc: "Alternar janelas" }
                            ]
                        }

                        Item { Layout.fillHeight: true }
                    }

                    // COLUNA 3: Workspaces & Monitores
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.alignment: Qt.AlignTop
                        spacing: 20

                        ShortcutSection {
                            title: "Workspaces"
                            items: [
                                { keys: ["󰖳", "1..0"], desc: "Ir ao workspace 1–10" },
                                { keys: ["󰖳", "Shift", "1..0"], desc: "Enviar janela" },
                                { keys: ["Alt", "Tab"], desc: "Próximo ocupado" },
                                { keys: ["Alt", "Shift", "Tab"], desc: "Anterior ocupado" },
                                { keys: ["󰖳", "S"], desc: "Abrir Scratchpad" },
                                { keys: ["󰖳", "Shift", "S"], desc: "Enviar Scratchpad" }
                            ]
                        }

                        ShortcutSection {
                            title: "Monitores"
                            items: [
                                { keys: ["󰖳", ", / ."], desc: "Focar monitor" },
                                { keys: ["󰖳", "Shift", ", / ."], desc: "Mover janela p/ tela" },
                                { keys: ["󰖳", "Alt", ", / ."], desc: "Mover workspace" }
                            ]
                        }

                        Item { Layout.fillHeight: true }
                    }

                    // COLUNA 4: Sessão + Mídia + Aplicativos
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.alignment: Qt.AlignTop
                        spacing: 18

                        ShortcutSection {
                            title: "Sessão"
                            items: [
                                { keys: ["󰖳", "L"], desc: "Bloquear (Cyberlock)" },
                                { keys: ["󰖳", "Esc"], desc: "Menu de Energia" }
                            ]
                        }

                        ShortcutSection {
                            title: "Mídia & Áudio"
                            items: [
                                { keys: ["󰖳", "F8"], desc: "Play / Pause" },
                                { keys: ["󰖳", "F7"], desc: "Faixa anterior" },
                                { keys: ["󰖳", "F9"], desc: "Próxima faixa" },
                                { keys: ["󰖳", "F11/F12"], desc: "Volume - / +" },
                                { keys: ["󰖳", "F5/F6"], desc: "Brilho - / +" }
                            ]
                        }

                        ShortcutSection {
                            title: "Aplicativos"
                            items: [
                                { keys: ["󰖳", "Enter"], desc: "Terminal (Kitty)" },
                                { keys: ["󰖳", "E"], desc: "Arquivos (Nautilus)" },
                                { keys: ["󰖳", "I"], desc: "Configurações GNOME" }
                            ]
                        }

                        Item { Layout.fillHeight: true }
                    }
                }
            }
        }
    }
}

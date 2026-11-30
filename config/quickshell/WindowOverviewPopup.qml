import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: windowOverview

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

    property int selectedIndex: 0

    readonly property var windowsList: {
        var out = []
        if (!Hyprland.workspaces || !Hyprland.workspaces.values) return out
        var wss = [...Hyprland.workspaces.values].sort(function(a, b) { return a.id - b.id })
        for (var i = 0; i < wss.length; i++) {
            var ws = wss[i]
            if (!ws || ws.id < 1 || !ws.toplevels || !ws.toplevels.values) continue
            for (var j = 0; j < ws.toplevels.values.length; j++) {
                var tl = ws.toplevels.values[j]
                if (!tl || !tl.wayland) continue
                var cls = (tl.lastIpcObject && tl.lastIpcObject.class) ? tl.lastIpcObject.class : (tl.wayland.appId || "")
                out.push({
                    toplevel: tl,
                    wayland: tl.wayland,
                    title: tl.title || cls || "Janela",
                    appClass: cls,
                    wsId: ws.id,
                    wsName: ws.name
                })
            }
        }
        return out
    }

    function selectTargetScreen() {
        var focusedName = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "HDMI-A-1"
        var list = Quickshell.screens
        for (var i = 0; i < list.length; i++) {
            if (list[i].name === focusedName) {
                screen = list[i]
                return
            }
        }
    }

    function toggle() {
        if (visible) {
            close()
            return
        }
        selectTargetScreen()
        selectedIndex = 0
        visible = true
        focusCatcher.forceActiveFocus()
    }

    function close() {
        visible = false
    }

    function activateWindow(item) {
        if (!item) return
        Hyprland.dispatch("workspace " + item.wsId)
        if (item.wayland) {
            item.wayland.activate()
        }
        close()
    }

    FocusScope {
        id: focusCatcher
        anchors.fill: parent

        Keys.onEscapePressed: windowOverview.close()
        Keys.onLeftPressed: {
            if (windowOverview.windowsList.length > 0)
                windowOverview.selectedIndex = (windowOverview.selectedIndex - 1 + windowOverview.windowsList.length) % windowOverview.windowsList.length
        }
        Keys.onRightPressed: {
            if (windowOverview.windowsList.length > 0)
                windowOverview.selectedIndex = (windowOverview.selectedIndex + 1) % windowOverview.windowsList.length
        }
        Keys.onTabPressed: {
            if (windowOverview.windowsList.length > 0)
                windowOverview.selectedIndex = (windowOverview.selectedIndex + 1) % windowOverview.windowsList.length
        }
        Keys.onReturnPressed: {
            if (windowOverview.windowsList.length > 0 && windowOverview.selectedIndex < windowOverview.windowsList.length) {
                windowOverview.activateWindow(windowOverview.windowsList[windowOverview.selectedIndex])
            }
        }

        // Backdrop escuro clicável para fechar
        Rectangle {
            anchors.fill: parent
            color: "#9905060a"
            MouseArea {
                anchors.fill: parent
                onClicked: windowOverview.close()
            }
        }

        // Container Principal Mission Control
        Rectangle {
            width: Math.min(parent.width - 100, 1280)
            height: Math.min(parent.height - 120, 700)
            anchors.centerIn: parent
            radius: 18
            color: "#f20a0b10"
            border.color: CyberTheme.crimson
            border.width: 2

            Rectangle {
                anchors.fill: parent
                anchors.margins: -3
                radius: 20
                color: "transparent"
                border.color: CyberTheme.borderDim
                border.width: 2
                z: -1
            }

            MouseArea {
                anchors.fill: parent
                onClicked: {}
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 22
                spacing: 16

                // Cabeçalho
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.preferredHeight: 32
                    Layout.maximumHeight: 32
                    spacing: 10

                    Text { text: "󰖲"; font.family: CyberTheme.fontFamily; font.pixelSize: 20; color: CyberTheme.crimsonBright }
                    Text { text: "Overview de Janelas ao Vivo"; font.family: CyberTheme.fontFamily; font.pixelSize: 16; font.bold: true; color: "#ffffff" }
                    Rectangle {
                        height: 20
                        implicitWidth: wCntTxt.implicitWidth + 12
                        radius: 10
                        color: CyberTheme.crimson
                        Text {
                            id: wCntTxt
                            anchors.centerIn: parent
                            text: windowOverview.windowsList.length + " abertas"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 10
                            font.bold: true
                            color: "#ffffff"
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: "←/→ ou Tab para navegar  •  Enter para focar  •  Esc para sair"
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 10
                        color: CyberTheme.textMuted
                    }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: CyberTheme.borderDim }

                // Grade de Miniaturas ao Vivo (ScreencopyView)
                GridView {
                    id: winGrid
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    cellWidth: Math.floor(width / 3)
                    cellHeight: 230
                    model: windowOverview.windowsList

                    delegate: Item {
                        id: tileWrap
                        required property var modelData
                        required property int index

                        width: winGrid.cellWidth
                        height: winGrid.cellHeight

                        readonly property bool isSel: windowOverview.selectedIndex === index

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 8
                            radius: 12
                            color: tileWrap.isSel ? "#28ff003c" : (tileMouse.containsMouse ? CyberTheme.bgCardHover : CyberTheme.bgCard)
                            border.color: tileWrap.isSel ? CyberTheme.crimsonBright : (tileMouse.containsMouse ? CyberTheme.crimson : CyberTheme.borderDim)
                            border.width: tileWrap.isSel ? 2 : 1

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 8

                                // Prévia ao vivo da janela via ScreencopyView
                                ClippingRectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 8
                                    color: "#090a0f"
                                    border.color: CyberTheme.borderDim
                                    border.width: 1

                                    ScreencopyView {
                                        anchors.fill: parent
                                        captureSource: windowOverview.visible ? tileWrap.modelData.wayland : null
                                        live: windowOverview.visible
                                        paintCursor: false
                                    }

                                    // Badge do Workspace no canto superior esquerdo
                                    Rectangle {
                                        anchors.top: parent.top
                                        anchors.left: parent.left
                                        anchors.margins: 6
                                        height: 20
                                        implicitWidth: wsBadgeTxt.implicitWidth + 10
                                        radius: 5
                                        color: "#dd0a0b10"
                                        border.color: CyberTheme.crimson
                                        border.width: 1
                                        Text {
                                            id: wsBadgeTxt
                                            anchors.centerIn: parent
                                            text: "WS " + tileWrap.modelData.wsId
                                            font.family: CyberTheme.fontFamily
                                            font.pixelSize: 9
                                            font.bold: true
                                            color: CyberTheme.crimsonBright
                                        }
                                    }

                                    // Botão fechar janela (✕) no canto superior direito
                                    Rectangle {
                                        anchors.top: parent.top
                                        anchors.right: parent.right
                                        anchors.margins: 6
                                        width: 22
                                        height: 22
                                        radius: 6
                                        color: closeWinMouse.containsMouse ? CyberTheme.crimson : "#cc0a0b10"
                                        border.color: CyberTheme.borderDim
                                        border.width: 1
                                        z: 5

                                        Text {
                                            anchors.centerIn: parent
                                            text: "✕"
                                            font.family: CyberTheme.fontFamily
                                            font.pixelSize: 10
                                            color: "#ffffff"
                                        }

                                        MouseArea {
                                            id: closeWinMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (tileWrap.modelData.wayland) tileWrap.modelData.wayland.close()
                                            }
                                        }
                                    }
                                }

                                // Rodapé: Ícone + Título da Janela
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    readonly property string iconUrl: {
                                        var c = tileWrap.modelData.appClass
                                        if (!c) return ""
                                        var e = DesktopEntries.heuristicLookup(c)
                                        if (e && e.icon) {
                                            var p = Quickshell.iconPath(e.icon, true)
                                            if (p !== "") return p
                                        }
                                        return Quickshell.iconPath(c.split("_")[0].toLowerCase(), true)
                                    }

                                    IconImage {
                                        width: 16
                                        height: 16
                                        source: parent.iconUrl
                                        visible: source !== ""
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: tileWrap.modelData.title
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 11
                                        font.bold: tileWrap.isSel
                                        color: "#ffffff"
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            MouseArea {
                                id: tileMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: windowOverview.selectedIndex = tileWrap.index
                                onClicked: windowOverview.activateWindow(tileWrap.modelData)
                            }
                        }
                    }
                }
            }
        }
    }
}

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: wsPreview

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        left: true
    }

    margins {
        top: 52
        left: 14
    }

    readonly property int cardCount: Math.max(1, Math.min(3, targetWindows.length))
    implicitWidth: Math.min(920, cardCount * 292 + 24)
    implicitHeight: 222
    color: "transparent"
    visible: false

    property int targetWsId: -1
    property var targetWindows: []

    function showFor(targetScreen, wsId, windowsArray) {
        hideTimer.stop()
        if (!windowsArray || windowsArray.length === 0) {
            visible = false
            return
        }
        if (targetScreen) screen = targetScreen
        targetWsId = wsId
        targetWindows = windowsArray
        visible = true
    }

    function keepOpen() {
        hideTimer.stop()
    }

    function scheduleHide() {
        hideTimer.restart()
    }

    function close() {
        hideTimer.stop()
        visible = false
        targetWindows = []
    }

    Timer {
        id: hideTimer
        interval: 260
        repeat: false
        onTriggered: {
            wsPreview.visible = false
            wsPreview.targetWindows = []
        }
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: 4
        radius: 12
        color: "#f20a0b10"
        border.color: CyberTheme.crimson
        border.width: 2

        // Mantém aberto se o usuário mover o mouse para dentro do preview para clicar em uma janela
        HoverHandler {
            onHoveredChanged: {
                if (hovered) wsPreview.keepOpen()
                else wsPreview.scheduleHide()
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 8

            // Cabeçalho do Workspace
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    height: 18
                    implicitWidth: wsTag.implicitWidth + 10
                    radius: 5
                    color: CyberTheme.crimson
                    Text {
                        id: wsTag
                        anchors.centerIn: parent
                        text: "WS " + wsPreview.targetWsId
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 9
                        font.bold: true
                        color: "#ffffff"
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: wsPreview.targetWindows.length + (wsPreview.targetWindows.length === 1 ? " janela aberta" : " janelas abertas")
                    font.family: CyberTheme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                    color: CyberTheme.textDim
                }
            }

            // Linha de Previews ao Vivo (até 3 janelas lado a lado clicáveis)
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 10

                Repeater {
                    model: wsPreview.targetWindows.slice(0, 3)

                    Rectangle {
                        id: winSlot
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 8
                        color: slotMouse.containsMouse ? CyberTheme.bgCardHover : CyberTheme.bgCard
                        border.color: slotMouse.containsMouse ? CyberTheme.crimsonBright : CyberTheme.borderDim
                        border.width: 1

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 6
                            spacing: 5

                            ClippingRectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 6
                                color: "#090a0f"

                                ScreencopyView {
                                    anchors.fill: parent
                                    captureSource: wsPreview.visible ? winSlot.modelData.wayland : null
                                    live: wsPreview.visible
                                    paintCursor: false
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: winSlot.modelData.title || "Janela"
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 10
                                font.bold: slotMouse.containsMouse
                                color: "#ffffff"
                                elide: Text.ElideRight
                                horizontalAlignment: Text.AlignHCenter
                            }
                        }

                        MouseArea {
                            id: slotMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Hyprland.dispatch("workspace " + wsPreview.targetWsId)
                                if (winSlot.modelData.wayland) {
                                    winSlot.modelData.wayland.activate()
                                }
                                wsPreview.close()
                            }
                        }
                    }
                }
            }
        }
    }
}

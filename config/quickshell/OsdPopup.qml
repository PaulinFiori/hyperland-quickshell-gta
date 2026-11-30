import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: osdPopup

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
    }

    margins {
        top: 20
    }

    implicitWidth: 260
    implicitHeight: 48
    color: "transparent"
    visible: false

    property string osdKind: "volume" // "volume" | "brightness"
    property int osdValue: 50
    property bool osdMuted: false

    readonly property string osdIcon: {
        if (osdKind === "brightness") return "󰃠"
        if (osdMuted || osdValue === 0) return "󰝟"
        if (osdValue < 35) return "󰕿"
        if (osdValue < 70) return "󰖀"
        return "󰕾"
    }

    readonly property string osdLabel: osdKind === "brightness" ? "Brilho" : (osdMuted ? "Mudo" : "Volume")

    function show(kind, value, muted) {
        var focusedName = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "HDMI-A-1"
        var list = Quickshell.screens
        for (var i = 0; i < list.length; i++) {
            if (list[i].name === focusedName) {
                screen = list[i]
                break
            }
        }
        osdKind = kind || "volume"
        osdValue = Math.max(0, Math.min(150, value))
        osdMuted = !!muted
        visible = true
        hideTimer.restart()
    }

    Timer {
        id: hideTimer
        interval: 1600
        repeat: false
        onTriggered: osdPopup.visible = false
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: 2
        radius: 22
        color: "#f00a0b10"
        border.color: osdPopup.osdMuted ? "#64748b" : CyberTheme.crimson
        border.width: 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            spacing: 12

            Text {
                text: osdPopup.osdIcon
                font.family: CyberTheme.fontFamily
                font.pixelSize: 17
                color: osdPopup.osdMuted ? CyberTheme.textMuted : CyberTheme.crimsonBright
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: osdPopup.osdLabel
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 10
                        font.bold: true
                        color: CyberTheme.textDim
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: osdPopup.osdMuted ? "MUTE" : (osdPopup.osdValue + "%")
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                        color: osdPopup.osdValue > 100 ? "#f59e0b" : "#ffffff"
                    }
                }

                // Barra animada
                Rectangle {
                    Layout.fillWidth: true
                    height: 6
                    radius: 3
                    color: "#1e2230"

                    Rectangle {
                        width: parent.width * Math.min(1.0, osdPopup.osdValue / (osdPopup.osdKind === "volume" && osdPopup.osdValue > 100 ? 150.0 : 100.0))
                        height: parent.height
                        radius: 3
                        color: osdPopup.osdMuted ? "#64748b" : (osdPopup.osdValue > 100 ? "#f59e0b" : CyberTheme.crimsonBright)
                        Behavior on width { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
                    }
                }
            }
        }
    }
}

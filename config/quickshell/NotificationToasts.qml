import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Notifications

PanelWindow {
    id: toastsWindow

    screen: {
        var focusedName = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "HDMI-A-1"
        var list = Quickshell.screens
        for (var i = 0; i < list.length; i++) {
            if (list[i].name === focusedName) return list[i]
        }
        return list.length > 0 ? list[0] : null
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        right: true
    }

    margins {
        top: 58
        right: 14
    }

    implicitWidth: 376
    implicitHeight: Math.max(1, Math.min(900, toastsCol.implicitHeight + 4))
    color: "transparent"
    visible: notifManager.visibleToasts.length > 0

    ColumnLayout {
        id: toastsCol
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 10

        Repeater {
            model: notifManager.visibleToasts

            Rectangle {
                id: toastCard
                required property var modelData

                Layout.fillWidth: true
                implicitHeight: cardInner.implicitHeight + 22
                radius: 10
                color: "#f20c0716"
                border.color: modelData.urgency === NotificationUrgency.Critical
                              ? "#ff2e97"
                              : (cardHover.hovered ? CyberTheme.viceCyan : Qt.rgba(CyberTheme.crimson.r, CyberTheme.crimson.g, CyberTheme.crimson.b, 0.55))
                border.width: modelData.urgency === NotificationUrgency.Critical ? 2 : 1

                // Tarja lateral Vice City Sunset (estilo Feed / iFruit do GTA)
                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.topMargin: 6
                    anchors.bottomMargin: 6
                    anchors.leftMargin: 3
                    width: 3
                    radius: 2
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: CyberTheme.crimson }
                        GradientStop { position: 0.5; color: CyberTheme.viceSunset }
                        GradientStop { position: 1.0; color: CyberTheme.viceCyan }
                    }
                }

                readonly property int timeoutMs: {
                    if (modelData.urgency === NotificationUrgency.Critical) return 0
                    if (modelData.expireTimeout > 0) return Math.round(modelData.expireTimeout * 1000)
                    return 6000
                }
                property real remainingRatio: 1.0

                HoverHandler {
                    id: cardHover
                }

                // Temporizador de auto-ocultação (pausa ao passar o mouse)
                Timer {
                    interval: 50
                    running: toastCard.timeoutMs > 0 && !cardHover.hovered && toastsWindow.visible
                    repeat: true
                    onTriggered: {
                        toastCard.remainingRatio = Math.max(0, toastCard.remainingRatio - (50.0 / toastCard.timeoutMs))
                        if (toastCard.remainingRatio <= 0) {
                            notifManager.hideToast(toastCard.modelData.id)
                        }
                    }
                }

                // Clique no corpo do toast oculta e executa ação padrão se houver
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            notifManager.dismissNotification(toastCard.modelData)
                        } else {
                            var acts = toastCard.modelData.actions
                            if (acts && acts.length > 0) {
                                for (var i = 0; i < acts.length; i++) {
                                    if (acts[i].identifier === "default") {
                                        acts[i].invoke()
                                        break
                                    }
                                }
                            }
                            notifManager.hideToast(toastCard.modelData.id)
                        }
                    }
                }

                ColumnLayout {
                    id: cardInner
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: 12
                    spacing: 8

                    // 1. CABEÇALHO: Ícone do App + Título + Botão Fechar (✕)
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        readonly property string resolvedAppIcon: {
                            if (toastCard.modelData.appIcon) {
                                var p1 = Quickshell.iconPath(toastCard.modelData.appIcon, true)
                                if (p1 !== "") return p1
                            }
                            if (toastCard.modelData.desktopEntry) {
                                var p2 = Quickshell.iconPath(toastCard.modelData.desktopEntry, true)
                                if (p2 !== "") return p2
                            }
                            if (toastCard.modelData.appName) {
                                var p3 = Quickshell.iconPath(toastCard.modelData.appName.toLowerCase(), true)
                                if (p3 !== "") return p3
                            }
                            return ""
                        }

                        // Ícone do App
                        Rectangle {
                            width: 24
                            height: 24
                            radius: 6
                            color: "#22ff003c"
                            border.color: CyberTheme.borderDim
                            border.width: 1

                            IconImage {
                                anchors.centerIn: parent
                                width: 16
                                height: 16
                                source: parent.parent.resolvedAppIcon
                                visible: source !== ""
                            }

                            Text {
                                anchors.centerIn: parent
                                text: "󰂚"
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 13
                                color: CyberTheme.crimsonBright
                                visible: parent.parent.resolvedAppIcon === ""
                            }
                        }

                        // Título da Notificação
                        Text {
                            Layout.fillWidth: true
                            text: toastCard.modelData.summary || toastCard.modelData.appName || "Notificação"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 13
                            font.bold: true
                            color: "#ffffff"
                            elide: Text.ElideRight
                        }

                        // Botão Fechar (✕)
                        Rectangle {
                            width: 22
                            height: 22
                            radius: 11
                            color: closeBtnMouse.containsMouse ? CyberTheme.crimson : "#1c1f2b"

                            Text {
                                anchors.centerIn: parent
                                text: "✕"
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 11
                                color: "#ffffff"
                            }

                            MouseArea {
                                id: closeBtnMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: notifManager.dismissNotification(toastCard.modelData)
                            }
                        }
                    }

                    // 2. CORPO: Imagem Grande à Esquerda + Texto Completo à Direita
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        visible: (toastCard.modelData.image && toastCard.modelData.image !== "") || (toastCard.modelData.body && toastCard.modelData.body !== "")

                        // Imagem associada (Avatar / Foto / Capa)
                        ClippingRectangle {
                            Layout.alignment: Qt.AlignTop
                            width: 58
                            height: 58
                            radius: 8
                            color: "#180a12"
                            border.color: CyberTheme.borderDim
                            border.width: 1
                            visible: toastCard.modelData.image !== ""

                            Image {
                                anchors.fill: parent
                                source: toastCard.modelData.image
                                fillMode: Image.PreserveAspectCrop
                            }
                        }

                        // Texto da mensagem com quebra de linha
                        Text {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignTop
                            text: toastCard.modelData.body || ""
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 11
                            color: CyberTheme.text
                            wrapMode: Text.WordWrap
                            maximumLineCount: 6
                            elide: Text.ElideRight
                            lineHeight: 1.2
                            visible: text !== ""
                        }
                    }

                    // 3. BOTÕES DE AÇÃO (se o app enviou ações extras)
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        visible: {
                            var a = toastCard.modelData.actions
                            if (!a || a.length === 0) return false
                            for (var i = 0; i < a.length; i++) {
                                if (a[i].identifier !== "default") return true
                            }
                            return false
                        }

                        Repeater {
                            model: toastCard.modelData.actions

                            Rectangle {
                                id: actBtn
                                required property var modelData
                                visible: modelData.identifier !== "default"
                                Layout.fillWidth: true
                                height: 26
                                radius: 6
                                color: actMouse.containsMouse ? CyberTheme.crimson : "#1c1f2b"
                                border.color: CyberTheme.borderDim
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: actBtn.modelData.text || actBtn.modelData.identifier
                                    font.family: CyberTheme.fontFamily
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: "#ffffff"
                                    elide: Text.ElideRight
                                }

                                MouseArea {
                                    id: actMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        actBtn.modelData.invoke()
                                        notifManager.hideToast(toastCard.modelData.id)
                                    }
                                }
                            }
                        }
                    }
                }

                // Barra de progresso regressiva de timeout na base do card
                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    anchors.bottomMargin: 2
                    width: Math.max(0, (parent.width - 20) * toastCard.remainingRatio)
                    height: 2
                    radius: 1
                    color: CyberTheme.crimsonBright
                    visible: toastCard.timeoutMs > 0
                }
            }
        }
    }
}

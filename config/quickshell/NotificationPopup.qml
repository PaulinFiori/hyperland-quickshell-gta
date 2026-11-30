import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Wayland
import Quickshell.Services.Notifications

PanelWindow {
    id: notificationPopup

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

    function toggle(targetScreen) {
        if (visible && (!targetScreen || screen === targetScreen)) {
            visible = false
            return
        }
        if (targetScreen) {
            screen = targetScreen
        }
        visible = true
        focusCatcher.forceActiveFocus()
    }

    function close() {
        visible = false
    }

    FocusScope {
        id: focusCatcher
        anchors.fill: parent
        Keys.onEscapePressed: notificationPopup.close()

        // Clique fora fecha o painel
        MouseArea {
            anchors.fill: parent
            onClicked: notificationPopup.close()
        }

        // Card Principal Vice City (Central de Notificações Nativa — Borda Gradiente #FF4D8D -> #00F0FF)
        Rectangle {
            id: notifPanel
            width: 430
            height: 490
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.rightMargin: 148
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
                    Layout.preferredHeight: 34
                    Layout.maximumHeight: 34
                    spacing: 8

                    Text {
                        text: notifManager.dndEnabled ? "󰂛" : "󰂚"
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 18
                        color: CyberTheme.crimsonBright
                    }

                    Text {
                        text: "Notificações"
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 14
                        font.bold: true
                        color: "#ffffff"
                    }

                    Rectangle {
                        height: 20
                        implicitWidth: Math.max(24, countLbl.implicitWidth + 10)
                        radius: 10
                        color: notifManager.totalCount > 0 ? CyberTheme.crimson : CyberTheme.bgCard
                        border.color: CyberTheme.borderDim
                        border.width: 1

                        Text {
                            id: countLbl
                            anchors.centerIn: parent
                            text: notifManager.totalCount.toString()
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 10
                            font.bold: true
                            color: "#ffffff"
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Botão DND
                    Rectangle {
                        height: 28
                        implicitWidth: dndRow.implicitWidth + 14
                        radius: 7
                        color: notifManager.dndEnabled
                               ? CyberTheme.crimsonDark
                               : (dndMouse.containsMouse ? CyberTheme.bgCardHover : CyberTheme.bgCard)
                        border.color: notifManager.dndEnabled ? CyberTheme.crimsonBright : CyberTheme.borderDim
                        border.width: 1

                        RowLayout {
                            id: dndRow
                            anchors.centerIn: parent
                            spacing: 5

                            Text {
                                text: notifManager.dndEnabled ? "󰂛" : "󰂚"
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 12
                                color: notifManager.dndEnabled ? "#ffffff" : CyberTheme.textDim
                            }
                            Text {
                                text: "DND"
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 10
                                font.bold: true
                                color: notifManager.dndEnabled ? "#ffffff" : CyberTheme.textDim
                            }
                        }

                        MouseArea {
                            id: dndMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: notifManager.toggleDnd()
                        }
                    }

                    // Botão Limpar Tudo
                    Rectangle {
                        height: 28
                        implicitWidth: clearRow.implicitWidth + 14
                        radius: 7
                        color: clearMouse.containsMouse ? CyberTheme.crimson : CyberTheme.bgCard
                        border.color: clearMouse.containsMouse ? CyberTheme.crimsonBright : CyberTheme.borderDim
                        border.width: 1

                        RowLayout {
                            id: clearRow
                            anchors.centerIn: parent
                            spacing: 5

                            Text {
                                text: "󰎟"
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 12
                                color: clearMouse.containsMouse ? "#ffffff" : CyberTheme.crimsonBright
                            }
                            Text {
                                text: "Limpar"
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 10
                                font.bold: true
                                color: clearMouse.containsMouse ? "#ffffff" : CyberTheme.text
                            }
                        }

                        MouseArea {
                            id: clearMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: notifManager.clearAll()
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: CyberTheme.borderDim
                }

                // LISTA OU ESTADO VAZIO
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 10
                        visible: notifManager.totalCount === 0

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: notifManager.dndEnabled ? "󰂛" : "󰂜"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 44
                            color: CyberTheme.borderDim
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: notifManager.dndEnabled ? "Modo Não Perturbe ativo" : "Tudo limpo por aqui"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 13
                            font.bold: true
                            color: CyberTheme.textDim
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "Nenhuma notificação pendente"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 11
                            color: CyberTheme.textMuted
                        }
                    }

                    ListView {
                        id: notifListView
                        anchors.fill: parent
                        clip: true
                        spacing: 10
                        visible: notifManager.totalCount > 0
                        model: notifManager.trackedList

                        delegate: Rectangle {
                            id: histCard
                            required property var modelData

                            width: notifListView.width
                            implicitHeight: histInner.implicitHeight + 20
                            radius: 10
                            color: histHover.hovered ? CyberTheme.bgCardHover : CyberTheme.bgCard
                            border.color: modelData.urgency === NotificationUrgency.Critical ? "#ff003c" : CyberTheme.borderDim
                            border.width: 1

                            HoverHandler { id: histHover }

                            ColumnLayout {
                                id: histInner
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.margins: 10
                                spacing: 6

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    readonly property string appIconUrl: {
                                        if (histCard.modelData.appIcon) {
                                            var p1 = Quickshell.iconPath(histCard.modelData.appIcon, true)
                                            if (p1 !== "") return p1
                                        }
                                        if (histCard.modelData.desktopEntry) {
                                            var p2 = Quickshell.iconPath(histCard.modelData.desktopEntry, true)
                                            if (p2 !== "") return p2
                                        }
                                        return ""
                                    }

                                    IconImage {
                                        width: 18
                                        height: 18
                                        source: parent.appIconUrl
                                        visible: source !== ""
                                    }

                                    Text {
                                        text: "󰂚"
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 13
                                        color: CyberTheme.crimsonBright
                                        visible: parent.appIconUrl === ""
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: histCard.modelData.summary || histCard.modelData.appName || "Notificação"
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: "#ffffff"
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        text: histCard.modelData.appName || ""
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 10
                                        color: CyberTheme.crimsonBright
                                    }

                                    Rectangle {
                                        width: 22
                                        height: 22
                                        radius: 6
                                        color: delMouse.containsMouse ? CyberTheme.crimson : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            text: "✕"
                                            font.family: CyberTheme.fontFamily
                                            font.pixelSize: 11
                                            color: delMouse.containsMouse ? "#ffffff" : CyberTheme.textDim
                                        }

                                        MouseArea {
                                            id: delMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: notifManager.dismissNotification(histCard.modelData)
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10
                                    visible: (histCard.modelData.image && histCard.modelData.image !== "") || (histCard.modelData.body && histCard.modelData.body !== "")

                                    ClippingRectangle {
                                        Layout.alignment: Qt.AlignTop
                                        width: 48
                                        height: 48
                                        radius: 8
                                        color: "#180a12"
                                        visible: histCard.modelData.image !== ""

                                        Image {
                                            anchors.fill: parent
                                            source: histCard.modelData.image
                                            fillMode: Image.PreserveAspectCrop
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        Layout.alignment: Qt.AlignTop
                                        text: histCard.modelData.body || ""
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 11
                                        color: CyberTheme.textDim
                                        wrapMode: Text.WordWrap
                                        maximumLineCount: 4
                                        elide: Text.ElideRight
                                        visible: text !== ""
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

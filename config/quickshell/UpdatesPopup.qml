import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io

PanelWindow {
    id: updatesPopup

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

    readonly property string checkerScript: "/home/paulo/.config/hypr/scripts/check-updates.py"
    readonly property string updaterScript: "/home/paulo/.config/hypr/scripts/auto-update.sh"

    property bool loading: false
    property var allItems: []
    property int totalCount: 0
    property int aptCount: 0
    property int snapCount: 0
    property int appsCount: 0
    property int criticalCount: 0
    property string checkedAt: ""
    // "all" | "apt" | "snap" | "app"
    property string activeTab: "all"
    property string searchQuery: ""

    readonly property var filteredItems: {
        var q = searchQuery.toLowerCase().trim()
        return allItems.filter(function(item) {
            if (activeTab !== "all" && item.source !== activeTab) return false
            if (q !== "" && item.name.toLowerCase().indexOf(q) === -1 && (item.repo || "").toLowerCase().indexOf(q) === -1) return false
            return true
        })
    }

    function open() {
        launcherWindow.close()
        dashboardWindow.close()
        volumePopup.close()
        notificationPopup.close()
        settingsPopup.close()
        settingsWindow.close()
        clipboardPopup.close()
        wifiPopup.close()
        bluetoothPopup.close()
        powerMenuPopup.close()
        weaponWheel.close()
        wallpaperCarousel.close()
        cheatSheetPopup.close()

        activeTab = "all"
        searchQuery = ""
        searchField.text = ""
        visible = true
        refresh()
    }

    function close() {
        visible = false
    }

    function toggle() {
        if (visible) close()
        else open()
    }

    function refresh() {
        if (checkProc.running) return
        loading = true
        checkBuffer = ""
        checkProc.running = true
    }

    function launchUpdate(mode) {
        var title = "Vice City System Updater"
        if (mode === "apt") title = "Vice City Updater — APT"
        else if (mode === "snap") title = "Vice City Updater — Snap"
        else if (mode === "antigravity") title = "Vice City Updater — Antigravity App"

        Hyprland.dispatch("exec kitty --title \"" + title + "\" -e /bin/bash " + updaterScript + " " + mode)
        close()
    }

    property string checkBuffer: ""

    Process {
        id: checkProc
        command: ["python3", updatesPopup.checkerScript]
        stdout: SplitParser {
            splitMarker: ""
            onRead: data => {
                updatesPopup.checkBuffer += data
            }
        }
        onExited: code => {
            updatesPopup.loading = false
            try {
                var parsed = JSON.parse(updatesPopup.checkBuffer.trim())
                updatesPopup.allItems = parsed.items || []
                var c = parsed.counts || {}
                updatesPopup.totalCount = c.total || 0
                updatesPopup.aptCount = c.apt || 0
                updatesPopup.snapCount = c.snap || 0
                updatesPopup.appsCount = c.apps || 0
                updatesPopup.criticalCount = c.critical || 0
                updatesPopup.checkedAt = parsed.checkedAt || ""
            } catch (e) {
                updatesPopup.allItems = []
                updatesPopup.totalCount = 0
                updatesPopup.aptCount = 0
                updatesPopup.snapCount = 0
                updatesPopup.appsCount = 0
                updatesPopup.criticalCount = 0
            }
        }
    }

    HyprlandFocusGrab {
        windows: [ updatesPopup ]
        active: updatesPopup.visible
        onCleared: updatesPopup.close()
    }

    // Backdrop escuro clicável para fechar
    Rectangle {
        anchors.fill: parent
        color: "#88080512"

        MouseArea {
            anchors.fill: parent
            onClicked: updatesPopup.close()
        }
    }

    // Card central com borda gradiente Vice City (Rosa Neon → Ciano)
    Item {
        id: modalRoot
        anchors.centerIn: parent
        width: 700
        height: 560

        scale: updatesPopup.visible ? 1.0 : 0.96
        opacity: updatesPopup.visible ? 1.0 : 0.0
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 150 } }

        Keys.onEscapePressed: updatesPopup.close()

        // Borda gradiente neon
        Rectangle {
            anchors.fill: parent
            radius: 16
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: CyberTheme.crimson }
                GradientStop { position: 1.0; color: CyberTheme.viceCyan }
            }
        }

        // Corpo interno escuro
        Rectangle {
            anchors.fill: parent
            anchors.margins: 2
            radius: 14
            color: "#f20d0818"

            // Absorve cliques dentro do modal
            MouseArea {
                anchors.fill: parent
                onClicked: {}
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 12

                // =============================================================
                // CABEÇALHO
                // =============================================================
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Rectangle {
                        width: 40
                        height: 40
                        radius: 10
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "#44ff2e97" }
                            GradientStop { position: 1.0; color: "#3300f5ff" }
                        }
                        border.color: CyberTheme.crimson
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "󰏗"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 20
                            color: CyberTheme.viceCyan
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        RowLayout {
                            spacing: 8
                            Text {
                                text: "CENTRAL DE ATUALIZAÇÕES"
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 15
                                font.bold: true
                                font.letterSpacing: 1
                                color: "#ffffff"
                            }

                            Rectangle {
                                visible: !updatesPopup.loading
                                Layout.preferredHeight: 22
                                Layout.preferredWidth: countPillTxt.implicitWidth + 18
                                radius: 11
                                color: updatesPopup.totalCount > 0 ? "#33ff2e97" : "#3300f5ff"
                                border.color: updatesPopup.totalCount > 0 ? CyberTheme.crimson : CyberTheme.viceCyan
                                border.width: 1

                                Text {
                                    id: countPillTxt
                                    anchors.centerIn: parent
                                    text: updatesPopup.totalCount > 0
                                          ? (updatesPopup.totalCount + (updatesPopup.totalCount === 1 ? " pendente" : " pendentes"))
                                          : "Em dia"
                                    font.family: CyberTheme.fontFamily
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: "#ffffff"
                                }
                            }
                        }

                        Text {
                            text: updatesPopup.loading
                                  ? "Consultando APT, Snap e Antigravity App..."
                                  : (updatesPopup.checkedAt !== ""
                                     ? ("Última verificação às " + updatesPopup.checkedAt + " · Preview sem senha")
                                     : "Preview de pacotes antes de atualizar")
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 11
                            color: CyberTheme.textDim
                        }
                    }

                    // Botão Recarregar
                    Rectangle {
                        width: 104
                        height: 32
                        radius: 8
                        color: reloadBtnM.containsMouse ? CyberTheme.bgCardHover : CyberTheme.bgCard
                        border.color: reloadBtnM.containsMouse ? CyberTheme.viceCyan : CyberTheme.borderDim
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: updatesPopup.loading ? "󰑐 ..." : "󰑐 Recarregar"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 11
                            font.bold: true
                            color: CyberTheme.viceCyan
                        }

                        MouseArea {
                            id: reloadBtnM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            enabled: !updatesPopup.loading
                            onClicked: updatesPopup.refresh()
                        }
                    }

                    // Botão Fechar
                    Rectangle {
                        width: 32
                        height: 32
                        radius: 8
                        color: closeBtnM.containsMouse ? "#44ff2e97" : CyberTheme.bgCard
                        border.color: closeBtnM.containsMouse ? CyberTheme.crimson : CyberTheme.borderDim
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "✕"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 13
                            font.bold: true
                            color: "#ffffff"
                        }

                        MouseArea {
                            id: closeBtnM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: updatesPopup.close()
                        }
                    }
                }

                // =============================================================
                // ALERTA DE PACOTES CRÍTICOS (KERNEL / GPU / HYPRLAND)
                // =============================================================
                Rectangle {
                    visible: !updatesPopup.loading && updatesPopup.criticalCount > 0
                    Layout.fillWidth: true
                    height: 34
                    radius: 8
                    color: "#28ffb800"
                    border.color: "#99ffb800"
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 8

                        Text {
                            text: "󰀦"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 15
                            color: "#ffd166"
                        }

                        Text {
                            Layout.fillWidth: true
                            text: updatesPopup.criticalCount + " pacote(s) de sistema/kernel/GPU — pode exigir reinício após atualizar."
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 11
                            font.bold: true
                            color: "#ffe49e"
                            elide: Text.ElideRight
                        }
                    }
                }

                // =============================================================
                // ABAS DE FILTRO + BUSCA
                // =============================================================
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Repeater {
                        model: [
                            { key: "all",  label: "Todos", count: updatesPopup.totalCount },
                            { key: "apt",  label: "APT",   count: updatesPopup.aptCount },
                            { key: "snap", label: "Snap",  count: updatesPopup.snapCount },
                            { key: "app",  label: "Apps",  count: updatesPopup.appsCount }
                        ]

                        Rectangle {
                            required property var modelData
                            readonly property bool isActive: updatesPopup.activeTab === modelData.key
                            height: 30
                            width: tabLbl.implicitWidth + 22
                            radius: 8
                            color: isActive ? "#33ff2e97" : (tabM.containsMouse ? CyberTheme.bgCardHover : CyberTheme.bgCard)
                            border.color: isActive ? CyberTheme.crimson : CyberTheme.borderDim
                            border.width: 1

                            Text {
                                id: tabLbl
                                anchors.centerIn: parent
                                text: modelData.label + " (" + modelData.count + ")"
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 11
                                font.bold: isActive
                                color: isActive ? "#ffffff" : CyberTheme.text
                            }

                            MouseArea {
                                id: tabM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: updatesPopup.activeTab = modelData.key
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Campo de busca
                    Rectangle {
                        width: 210
                        height: 30
                        radius: 8
                        color: "#cc140c24"
                        border.color: searchField.activeFocus ? CyberTheme.viceCyan : CyberTheme.borderDim
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 6

                            Text {
                                text: "󰍉"
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 13
                                color: CyberTheme.textDim
                            }

                            TextInput {
                                id: searchField
                                Layout.fillWidth: true
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 11
                                color: "#ffffff"
                                clip: true
                                selectByMouse: true
                                onTextChanged: updatesPopup.searchQuery = text
                                Keys.onEscapePressed: updatesPopup.close()

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Filtrar pacote..."
                                    font.family: CyberTheme.fontFamily
                                    font.pixelSize: 11
                                    color: CyberTheme.textDim
                                    visible: searchField.text.length === 0
                                }
                            }
                        }
                    }
                }

                // =============================================================
                // LISTA DE ATUALIZAÇÕES PENDENTES
                // =============================================================
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 10
                    color: "#990a0614"
                    border.color: CyberTheme.borderDim
                    border.width: 1
                    clip: true

                    // Estado: Carregando
                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 10
                        visible: updatesPopup.loading

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "󰑐"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 34
                            color: CyberTheme.viceCyan

                            RotationAnimation on rotation {
                                running: updatesPopup.loading
                                from: 0
                                to: 360
                                duration: 900
                                loops: Animation.Infinite
                            }
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "Verificando pacotes pendentes..."
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 13
                            font.bold: true
                            color: "#ffffff"
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "APT (.deb) · Snap · Antigravity App"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 11
                            color: CyberTheme.textDim
                        }
                    }

                    // Estado: Tudo atualizado ou filtro vazio
                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 8
                        visible: !updatesPopup.loading && updatesPopup.filteredItems.length === 0

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: updatesPopup.totalCount === 0 ? "󰄬" : "󰍉"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 36
                            color: updatesPopup.totalCount === 0 ? CyberTheme.viceCyan : CyberTheme.textDim
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: updatesPopup.totalCount === 0
                                  ? "Sistema 100% atualizado!"
                                  : "Nenhum pacote encontrado neste filtro"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 14
                            font.bold: true
                            color: "#ffffff"
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: updatesPopup.totalCount === 0
                                  ? "Você ainda pode rodar \"Atualizar Índices APT\" abaixo para checar novos pacotes com sudo."
                                  : "Tente limpar a busca ou trocar para a aba Todos."
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 11
                            color: CyberTheme.textDim
                        }
                    }

                    // Lista rolável
                    ListView {
                        id: updatesList
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 6
                        clip: true
                        visible: !updatesPopup.loading && updatesPopup.filteredItems.length > 0
                        model: updatesPopup.filteredItems

                        delegate: Rectangle {
                            required property var modelData
                            width: updatesList.width
                            height: 50
                            radius: 8
                            color: rowM.containsMouse ? "#28ff2e97" : "#18ffffff"
                            border.color: modelData.critical
                                          ? "#88ffb800"
                                          : (rowM.containsMouse ? "#6600f5ff" : "#22ffffff")
                            border.width: 1

                            MouseArea {
                                id: rowM
                                anchors.fill: parent
                                hoverEnabled: true
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 10

                                // Badge da fonte (APT / SNAP / APP)
                                Rectangle {
                                    width: 48
                                    height: 22
                                    radius: 6
                                    color: modelData.source === "apt"
                                           ? "#2a00f5ff"
                                           : (modelData.source === "snap" ? "#2aff9e00" : "#33ff2e97")
                                    border.color: modelData.source === "apt"
                                                  ? CyberTheme.viceCyan
                                                  : (modelData.source === "snap" ? "#ffae42" : CyberTheme.crimson)
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.sourceLabel || "PKG"
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: "#ffffff"
                                    }
                                }

                                // Nome do pacote + repo/tamanho
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                    spacing: 1

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6
                                        Text {
                                            text: modelData.name || ""
                                            font.family: CyberTheme.fontFamily
                                            font.pixelSize: 12
                                            font.bold: true
                                            color: "#ffffff"
                                            elide: Text.ElideRight
                                            Layout.maximumWidth: 270
                                        }

                                        Rectangle {
                                            visible: !!modelData.critical
                                            Layout.preferredHeight: 16
                                            Layout.preferredWidth: critTxt.implicitWidth + 10
                                            radius: 4
                                            color: "#44ffb800"
                                            border.color: "#ffb800"
                                            border.width: 1

                                            Text {
                                                id: critTxt
                                                anchors.centerIn: parent
                                                text: "SISTEMA"
                                                font.family: CyberTheme.fontFamily
                                                font.pixelSize: 8
                                                font.bold: true
                                                color: "#ffe49e"
                                            }
                                        }

                                        Item { Layout.fillWidth: true }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.repo || ""
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 10
                                        color: CyberTheme.textDim
                                        elide: Text.ElideRight
                                    }
                                }

                                // Versão antiga → nova
                                RowLayout {
                                    spacing: 6
                                    Text {
                                        text: modelData.oldVer || ""
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 10
                                        color: CyberTheme.textDim
                                        elide: Text.ElideRight
                                        Layout.maximumWidth: 110
                                    }

                                    Text {
                                        text: "→"
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: CyberTheme.crimson
                                    }

                                    Text {
                                        text: modelData.newVer || ""
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: CyberTheme.viceCyan
                                        elide: Text.ElideRight
                                        Layout.maximumWidth: 130
                                    }
                                }
                            }
                        }
                    }
                }

                // =============================================================
                // RODAPÉ COM AÇÕES SELETIVAS + ATUALIZAR TUDO
                // =============================================================
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    // Só APT
                    Rectangle {
                        visible: updatesPopup.aptCount > 0 || updatesPopup.totalCount === 0
                        height: 36
                        width: aptBtnTxt.implicitWidth + 24
                        radius: 8
                        color: aptBtnM.containsMouse ? "#3300f5ff" : CyberTheme.bgCard
                        border.color: aptBtnM.containsMouse ? CyberTheme.viceCyan : CyberTheme.borderDim
                        border.width: 1

                        Text {
                            id: aptBtnTxt
                            anchors.centerIn: parent
                            text: updatesPopup.aptCount > 0
                                  ? ("Só APT (" + updatesPopup.aptCount + ")")
                                  : "Atualizar Índices APT"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 11
                            font.bold: true
                            color: CyberTheme.viceCyan
                        }

                        MouseArea {
                            id: aptBtnM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: updatesPopup.launchUpdate("apt")
                        }
                    }

                    // Só Snap
                    Rectangle {
                        visible: updatesPopup.snapCount > 0
                        height: 36
                        width: snapBtnTxt.implicitWidth + 24
                        radius: 8
                        color: snapBtnM.containsMouse ? "#33ff9e00" : CyberTheme.bgCard
                        border.color: snapBtnM.containsMouse ? "#ffae42" : CyberTheme.borderDim
                        border.width: 1

                        Text {
                            id: snapBtnTxt
                            anchors.centerIn: parent
                            text: "Só Snap (" + updatesPopup.snapCount + ")"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 11
                            font.bold: true
                            color: "#ffd166"
                        }

                        MouseArea {
                            id: snapBtnM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: updatesPopup.launchUpdate("snap")
                        }
                    }

                    // Só Antigravity App
                    Rectangle {
                        visible: updatesPopup.appsCount > 0
                        height: 36
                        width: appBtnTxt.implicitWidth + 24
                        radius: 8
                        color: appBtnM.containsMouse ? "#33ff2e97" : CyberTheme.bgCard
                        border.color: appBtnM.containsMouse ? CyberTheme.crimson : CyberTheme.borderDim
                        border.width: 1

                        Text {
                            id: appBtnTxt
                            anchors.centerIn: parent
                            text: "Só Antigravity"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 11
                            font.bold: true
                            color: CyberTheme.crimsonBright
                        }

                        MouseArea {
                            id: appBtnM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: updatesPopup.launchUpdate("antigravity")
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Botão Principal: Atualizar Tudo
                    Rectangle {
                        height: 36
                        width: allBtnTxt.implicitWidth + 32
                        radius: 8
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: allBtnM.containsMouse ? "#ff4da6" : CyberTheme.crimson }
                            GradientStop { position: 1.0; color: allBtnM.containsMouse ? "#33f7ff" : "#00c8d6" }
                        }

                        Text {
                            id: allBtnTxt
                            anchors.centerIn: parent
                            text: updatesPopup.totalCount > 0
                                  ? ("󰏗  Atualizar Tudo (" + updatesPopup.totalCount + ")")
                                  : "󰏗  Atualizar Sistema"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                            color: "#ffffff"
                        }

                        MouseArea {
                            id: allBtnM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: updatesPopup.launchUpdate("all")
                        }
                    }
                }
            }
        }
    }
}

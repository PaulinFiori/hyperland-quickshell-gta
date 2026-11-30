import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io

PanelWindow {
    id: clipboardPopup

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

    readonly property string backendScript: "/home/paulo/.config/hypr/scripts/clipboard-manager.py"

    property var allItems: []
    // 0: Todos | 1: Fixados | 2: Texto | 3: Imagens
    property int activeFilter: 0
    property int selectedIndex: 0

    // Dados completos do item em pré-visualização na coluna direita
    property string previewUid: ""
    property bool previewIsImage: false
    property string previewFullText: ""
    property string previewImgUrl: ""
    property string previewDims: ""
    property int previewChars: 0
    property int previewLines: 0

    readonly property var filterTabs: [
        { id: 0, label: "Todos",   icon: "󰅍" },
        { id: 1, label: "Fixados", icon: "󰐃" },
        { id: 2, label: "Texto",   icon: "󰈚" },
        { id: 3, label: "Imagens", icon: "󰋩" }
    ]

    readonly property var filteredItems: {
        var q = searchField.text.toLowerCase().trim()
        return allItems.filter(function(item) {
            if (activeFilter === 1 && !item.pinned) return false
            if (activeFilter === 2 && item.isImage) return false
            if (activeFilter === 3 && !item.isImage) return false
            if (q !== "" && item.preview.toLowerCase().indexOf(q) === -1) return false
            return true
        })
    }

    readonly property var currentItem: {
        var list = filteredItems
        if (list.length === 0) return null
        var idx = Math.max(0, Math.min(selectedIndex, list.length - 1))
        return list[idx]
    }

    onCurrentItemChanged: requestPreview()
    onActiveFilterChanged: {
        selectedIndex = 0
        clipList.currentIndex = 0
        requestPreview()
    }

    function requestPreview() {
        var it = currentItem
        if (!it) {
            previewUid = ""
            previewIsImage = false
            previewFullText = ""
            previewImgUrl = ""
            previewDims = ""
            previewChars = 0
            previewLines = 0
            return
        }
        if (it.isImage) {
            previewUid = it.uid
            previewIsImage = true
            previewImgUrl = it.thumb
            previewDims = it.dims || ""
            previewFullText = ""
            previewChars = 0
            previewLines = 0
        }
        if (decodeProc.running) decodeProc.running = false
        decodeProc.command = ["python3", backendScript, "decode", it.uid, it.raw || ""]
        decodeProc.running = true
    }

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
        searchField.text = ""
        activeFilter = 0
        selectedIndex = 0
        reloadList()
        visible = true
        searchField.forceActiveFocus()
    }

    function close() {
        visible = false
    }

    function reloadList() {
        if (listProc.running) listProc.running = false
        listProc.command = ["python3", backendScript, "list"]
        listProc.running = true
    }

    function copyAndClose(item) {
        if (!item) return
        if (copyProc.running) copyProc.running = false
        copyProc.command = ["python3", backendScript, "copy", item.uid, item.raw || ""]
        copyProc.running = true
        close()
    }

    function togglePin(item) {
        if (!item) return
        if (listProc.running) listProc.running = false
        listProc.command = ["python3", backendScript, "pin", item.uid, item.raw || "", item.isImage ? "true" : "false"]
        listProc.running = true
    }

    function deleteItem(item) {
        if (!item) return
        if (listProc.running) listProc.running = false
        listProc.command = ["python3", backendScript, "delete", item.uid, item.raw || ""]
        listProc.running = true
    }

    function clearUnpinnedHistory() {
        if (listProc.running) listProc.running = false
        listProc.command = ["python3", backendScript, "wipe"]
        listProc.running = true
    }

    function moveSelection(delta) {
        var count = filteredItems.length
        if (count === 0) return
        selectedIndex = Math.max(0, Math.min(count - 1, selectedIndex + delta))
        clipList.currentIndex = selectedIndex
        clipList.positionViewAtIndex(selectedIndex, ListView.Contain)
    }

    Process {
        id: listProc
        stdout: SplitParser {
            onRead: data => {
                try {
                    var parsed = JSON.parse(data.trim())
                    if (Array.isArray(parsed)) {
                        clipboardPopup.allItems = parsed
                        var maxIdx = Math.max(0, clipboardPopup.filteredItems.length - 1)
                        clipboardPopup.selectedIndex = Math.min(clipboardPopup.selectedIndex, maxIdx)
                        clipList.currentIndex = clipboardPopup.selectedIndex
                        clipboardPopup.requestPreview()
                    }
                } catch(e) {}
            }
        }
    }

    Process {
        id: decodeProc
        stdout: SplitParser {
            onRead: data => {
                try {
                    var obj = JSON.parse(data.trim())
                    if (!clipboardPopup.currentItem || obj.uid !== clipboardPopup.currentItem.uid) return
                    clipboardPopup.previewUid = obj.uid || ""
                    clipboardPopup.previewIsImage = !!obj.isImage
                    clipboardPopup.previewFullText = obj.fullText || ""
                    clipboardPopup.previewImgUrl = obj.imgUrl || clipboardPopup.currentItem.thumb || ""
                    clipboardPopup.previewDims = obj.dims || ""
                    clipboardPopup.previewChars = obj.chars || 0
                    clipboardPopup.previewLines = obj.lines || 0
                } catch(e) {}
            }
        }
    }

    Process {
        id: copyProc
    }

    // Clique fora fecha o gerenciador
    MouseArea {
        anchors.fill: parent
        onClicked: clipboardPopup.close()
    }

    // Container Principal 2 Colunas (Vice City Gradiente #FF4D8D -> #00F0FF)
    Rectangle {
        width: 960
        height: 560
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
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

        // Bloqueia cliques internos de fecharem o popup
        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 14

            // =================================================================
            // COLUNA ESQUERDA (~44%): BUSCA + ABAS + LIMPAR + LISTA
            // =================================================================
            ColumnLayout {
                Layout.preferredWidth: 416
                Layout.fillHeight: true
                spacing: 10

                // Cabeçalho + Botão Limpar (apenas histórico não-fixado)
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.preferredHeight: 30
                    spacing: 8

                    Text {
                        text: "󰅍"
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 18
                        color: "#00F0FF"
                    }

                    Text {
                        text: "CLIPBOARD"
                        font.family: "Nimbus Sans Narrow"
                        font.pixelSize: 18
                        font.weight: Font.Black
                        font.letterSpacing: 1.2
                        color: "#ffffff"
                    }

                    Rectangle {
                        height: 20
                        implicitWidth: Math.max(24, totalBadge.implicitWidth + 10)
                        radius: 10
                        color: "#22FF4D8D"
                        border.color: "#66FF4D8D"
                        border.width: 1
                        Text {
                            id: totalBadge
                            anchors.centerIn: parent
                            text: clipboardPopup.filteredItems.length.toString()
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 10
                            font.bold: true
                            color: "#FF4D8D"
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        height: 26
                        implicitWidth: wipeRow.implicitWidth + 12
                        radius: 7
                        color: wipeMouse.containsMouse ? "#FF4D8D" : CyberTheme.bgCard
                        border.color: wipeMouse.containsMouse ? "#00F0FF" : CyberTheme.borderDim
                        border.width: 1

                        RowLayout {
                            id: wipeRow
                            anchors.centerIn: parent
                            spacing: 4
                            Text { text: "󰎟"; font.family: CyberTheme.fontFamily; font.pixelSize: 12; color: "#ffffff" }
                            Text { text: "Limpar"; font.family: CyberTheme.fontFamily; font.pixelSize: 10; font.bold: true; color: "#ffffff" }
                        }

                        MouseArea {
                            id: wipeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: clipboardPopup.clearUnpinnedHistory()
                        }
                    }
                }

                // Campo de Busca com todos os atalhos de teclado integrados
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.preferredHeight: 36
                    radius: 9
                    color: CyberTheme.bgCard
                    border.color: searchField.activeFocus ? "#00F0FF" : CyberTheme.borderDim
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Text { text: ""; font.family: CyberTheme.fontFamily; font.pixelSize: 13; color: "#FF4D8D" }

                        TextInput {
                            id: searchField
                            Layout.fillWidth: true
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 12
                            color: "#ffffff"
                            selectionColor: "#FF4D8D"
                            clip: true

                            onTextChanged: {
                                clipboardPopup.selectedIndex = 0
                                clipList.currentIndex = 0
                            }

                            Text {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                text: "Buscar histórico... (↑↓ • Enter • Ctrl+P • Del • Tab)"
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 10
                                color: CyberTheme.textMuted
                                visible: !searchField.text
                            }

                            Keys.onEscapePressed: clipboardPopup.close()
                            Keys.onDownPressed: clipboardPopup.moveSelection(1)
                            Keys.onUpPressed: clipboardPopup.moveSelection(-1)
                            Keys.onReturnPressed: clipboardPopup.copyAndClose(clipboardPopup.currentItem)
                            Keys.onEnterPressed: clipboardPopup.copyAndClose(clipboardPopup.currentItem)
                            Keys.onTabPressed: event => {
                                event.accepted = true
                                clipboardPopup.activeFilter = (clipboardPopup.activeFilter + 1) % 4
                            }
                            Keys.onPressed: event => {
                                if (event.key === Qt.Key_Delete && searchField.text.length === 0) {
                                    event.accepted = true
                                    clipboardPopup.deleteItem(clipboardPopup.currentItem)
                                } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_P) {
                                    event.accepted = true
                                    clipboardPopup.togglePin(clipboardPopup.currentItem)
                                } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_1) {
                                    event.accepted = true; clipboardPopup.activeFilter = 0
                                } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_2) {
                                    event.accepted = true; clipboardPopup.activeFilter = 1
                                } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_3) {
                                    event.accepted = true; clipboardPopup.activeFilter = 2
                                } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_4) {
                                    event.accepted = true; clipboardPopup.activeFilter = 3
                                } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_Delete) {
                                    event.accepted = true
                                    clipboardPopup.deleteItem(clipboardPopup.currentItem)
                                }
                            }
                        }
                    }
                }

                // 4 Abas de Filtro Neon: Todos | Fixados | Texto | Imagens
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.preferredHeight: 30
                    spacing: 6

                    Repeater {
                        model: clipboardPopup.filterTabs

                        Rectangle {
                            id: fTab
                            required property var modelData
                            readonly property bool isAct: clipboardPopup.activeFilter === modelData.id
                            Layout.fillWidth: true
                            height: 28
                            radius: 7
                            color: isAct ? "#2EFF4D8D" : (fMouse.containsMouse ? CyberTheme.bgCardHover : CyberTheme.bgCard)
                            border.color: isAct ? "#00F0FF" : CyberTheme.borderDim
                            border.width: 1

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 4
                                Text {
                                    text: fTab.modelData.icon
                                    font.family: CyberTheme.fontFamily
                                    font.pixelSize: 11
                                    color: fTab.isAct ? "#00F0FF" : CyberTheme.textDim
                                }
                                Text {
                                    text: fTab.modelData.label
                                    font.family: CyberTheme.fontFamily
                                    font.pixelSize: 10
                                    font.bold: fTab.isAct
                                    color: fTab.isAct ? "#ffffff" : CyberTheme.textDim
                                }
                            }

                            MouseArea {
                                id: fMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    clipboardPopup.activeFilter = fTab.modelData.id
                                    searchField.forceActiveFocus()
                                }
                            }
                        }
                    }
                }

                // Lista Rolável de Itens
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Text {
                        anchors.centerIn: parent
                        visible: clipboardPopup.filteredItems.length === 0
                        text: clipboardPopup.activeFilter === 1
                              ? "Nenhum item fixado (use Ctrl+P ou o ícone 󰐃)"
                              : "Nenhum item encontrado"
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 11
                        color: CyberTheme.textMuted
                    }

                    ListView {
                        id: clipList
                        anchors.fill: parent
                        clip: true
                        spacing: 6
                        model: clipboardPopup.filteredItems

                        delegate: Rectangle {
                            id: cItem
                            required property var modelData
                            required property int index

                            readonly property bool isSel: clipboardPopup.selectedIndex === index
                            width: clipList.width
                            height: modelData.isImage && modelData.thumb !== "" ? 68 : 48
                            radius: 9
                            color: isSel
                                   ? "#36FF4D8D"
                                   : (cMouse.containsMouse ? CyberTheme.bgCardHover : CyberTheme.bgCard)
                            border.color: isSel
                                          ? "#00F0FF"
                                          : (modelData.pinned ? "#88FFD166" : CyberTheme.borderDim)
                            border.width: isSel ? 1 : 1

                            MouseArea {
                                id: cMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    clipboardPopup.selectedIndex = cItem.index
                                    clipList.currentIndex = cItem.index
                                    searchField.forceActiveFocus()
                                }
                                onDoubleClicked: clipboardPopup.copyAndClose(cItem.modelData)
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 6
                                anchors.topMargin: 6
                                anchors.bottomMargin: 6
                                spacing: 8

                                // Miniatura se for imagem
                                ClippingRectangle {
                                    visible: cItem.modelData.isImage && cItem.modelData.thumb !== ""
                                    width: 72
                                    height: 52
                                    radius: 6
                                    color: "#160e26"
                                    border.color: "#4400F0FF"
                                    border.width: 1
                                    Image {
                                        anchors.fill: parent
                                        source: cItem.modelData.thumb
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                    }
                                }

                                // Ícone se for texto
                                Text {
                                    visible: !cItem.modelData.isImage
                                    text: cItem.modelData.pinned ? "󰐃" : "󰈚"
                                    font.family: CyberTheme.fontFamily
                                    font.pixelSize: 14
                                    color: cItem.modelData.pinned ? "#FFD166" : (cItem.isSel ? "#00F0FF" : "#FF4D8D")
                                }

                                // Texto preview
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1
                                    Text {
                                        Layout.fillWidth: true
                                        text: cItem.modelData.isImage
                                              ? ("Imagem" + (cItem.modelData.dims ? (" • " + cItem.modelData.dims) : ""))
                                              : cItem.modelData.preview
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 11
                                        font.bold: cItem.isSel || cItem.modelData.pinned
                                        color: "#ffffff"
                                        elide: Text.ElideRight
                                        maximumLineCount: 2
                                        wrapMode: Text.WordWrap
                                    }
                                    Text {
                                        visible: cItem.modelData.pinned
                                        text: "FIXADO"
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: "#FFD166"
                                    }
                                }

                                // Botão Fixar / Desafixar (Pin)
                                Rectangle {
                                    width: 24
                                    height: 24
                                    radius: 6
                                    color: pinRowMouse.containsMouse ? "#38FFD166" : "transparent"
                                    Text {
                                        anchors.centerIn: parent
                                        text: cItem.modelData.pinned ? "󰐃" : "󰐄"
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 13
                                        color: cItem.modelData.pinned ? "#FFD166" : (pinRowMouse.containsMouse ? "#ffffff" : CyberTheme.textMuted)
                                    }
                                    MouseArea {
                                        id: pinRowMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: clipboardPopup.togglePin(cItem.modelData)
                                    }
                                }

                                // Botão Deletar item específico
                                Rectangle {
                                    width: 24
                                    height: 24
                                    radius: 6
                                    color: delRowMouse.containsMouse ? "#38FF4D8D" : "transparent"
                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰆴"
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 12
                                        color: delRowMouse.containsMouse ? "#FF4D8D" : CyberTheme.textMuted
                                    }
                                    MouseArea {
                                        id: delRowMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: clipboardPopup.deleteItem(cItem.modelData)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Divisor vertical neon sutil entre as 2 colunas
            Rectangle {
                Layout.fillHeight: true
                width: 1
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#55FF4D8D" }
                    GradientStop { position: 1.0; color: "#5500F0FF" }
                }
            }

            // =================================================================
            // COLUNA DIREITA (~56%): PAINEL FIXO DE PREVIEW COMPLETO
            // =================================================================
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 10

                // Cabeçalho do Preview
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.preferredHeight: 30
                    spacing: 8

                    Text {
                        text: clipboardPopup.previewIsImage ? "󰋩  PRÉ-VISUALIZAÇÃO DE IMAGEM" : "󰈚  PRÉ-VISUALIZAÇÃO DE TEXTO"
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                        font.letterSpacing: 1
                        color: "#00F0FF"
                    }

                    Rectangle {
                        visible: clipboardPopup.currentItem !== null && clipboardPopup.currentItem.pinned
                        height: 20
                        implicitWidth: pinTagTxt.implicitWidth + 12
                        radius: 6
                        color: "#28FFD166"
                        border.color: "#FFD166"
                        border.width: 1
                        Text {
                            id: pinTagTxt
                            anchors.centerIn: parent
                            text: "󰐃 FIXADO"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 9
                            font.bold: true
                            color: "#FFD166"
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        visible: clipboardPopup.currentItem !== null
                        text: "Duplo clique ou Enter para copiar"
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 9
                        color: CyberTheme.textMuted
                    }
                }

                // Corpo do Preview (Texto completo selecionável OU Imagem em tamanho grande)
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 12
                    color: "#99160e26"
                    border.color: "#3800F0FF"
                    border.width: 1
                    clip: true

                    // Estado vazio
                    Text {
                        anchors.centerIn: parent
                        visible: clipboardPopup.currentItem === null
                        text: "Selecione um item à esquerda para pré-visualizar"
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 12
                        color: CyberTheme.textMuted
                    }

                    // Preview de IMAGEM em tamanho grande
                    Image {
                        anchors.fill: parent
                        anchors.margins: 12
                        visible: clipboardPopup.currentItem !== null && clipboardPopup.previewIsImage
                        source: clipboardPopup.previewImgUrl
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        asynchronous: true
                    }

                    // Preview de TEXTO completo com rolagem e seleção de trechos
                    Flickable {
                        id: textPreviewFlick
                        anchors.fill: parent
                        anchors.margins: 14
                        visible: clipboardPopup.currentItem !== null && !clipboardPopup.previewIsImage
                        contentWidth: width
                        contentHeight: fullTextEdit.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        TextEdit {
                            id: fullTextEdit
                            width: textPreviewFlick.width
                            text: clipboardPopup.previewFullText
                            readOnly: true
                            selectByMouse: true
                            wrapMode: TextEdit.Wrap
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 12
                            color: "#f8fafc"
                            selectionColor: "#FF4D8D"
                            selectedTextColor: "#ffffff"
                        }
                    }
                }

                // Rodapé do Preview: Metadados (chars/linhas ou dimensões) + Botões Fixar e Copiar
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.preferredHeight: 34
                    spacing: 10

                    Text {
                        Layout.fillWidth: true
                        text: {
                            if (!clipboardPopup.currentItem) return ""
                            if (clipboardPopup.previewIsImage) {
                                return clipboardPopup.previewDims !== ""
                                       ? ("󰩭  Dimensões: " + clipboardPopup.previewDims)
                                       : "󰋩  Imagem PNG"
                            }
                            return "󰊄  " + clipboardPopup.previewChars + " caracteres  •  " + clipboardPopup.previewLines + (clipboardPopup.previewLines === 1 ? " linha" : " linhas")
                        }
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 11
                        color: CyberTheme.textDim
                        elide: Text.ElideRight
                    }

                    // Botão rápido Fixar / Desafixar
                    Rectangle {
                        visible: clipboardPopup.currentItem !== null
                        height: 32
                        implicitWidth: pinBtnRow.implicitWidth + 18
                        radius: 8
                        color: pinBtnMouse.containsMouse ? "#38FFD166" : CyberTheme.bgCard
                        border.color: (clipboardPopup.currentItem && clipboardPopup.currentItem.pinned) ? "#FFD166" : CyberTheme.borderDim
                        border.width: 1

                        RowLayout {
                            id: pinBtnRow
                            anchors.centerIn: parent
                            spacing: 6
                            Text {
                                text: (clipboardPopup.currentItem && clipboardPopup.currentItem.pinned) ? "󰐃" : "󰐄"
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 13
                                color: "#FFD166"
                            }
                            Text {
                                text: (clipboardPopup.currentItem && clipboardPopup.currentItem.pinned) ? "Desafixar" : "Fixar"
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 11
                                font.bold: true
                                color: "#ffffff"
                            }
                        }

                        MouseArea {
                            id: pinBtnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: clipboardPopup.togglePin(clipboardPopup.currentItem)
                        }
                    }

                    // Botão rápido Copiar (Gradiente Vice City)
                    Rectangle {
                        visible: clipboardPopup.currentItem !== null
                        height: 32
                        implicitWidth: copyBtnRow.implicitWidth + 22
                        radius: 8
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: "#FF4D8D" }
                            GradientStop { position: 1.0; color: "#00F0FF" }
                        }

                        RowLayout {
                            id: copyBtnRow
                            anchors.centerIn: parent
                            spacing: 6
                            Text { text: "󰆏"; font.family: CyberTheme.fontFamily; font.pixelSize: 13; color: "#0e0a18" }
                            Text { text: "Copiar"; font.family: CyberTheme.fontFamily; font.pixelSize: 11; font.bold: true; color: "#0e0a18" }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: clipboardPopup.copyAndClose(clipboardPopup.currentItem)
                        }
                    }
                }
            }
        }
    }
}

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Widgets
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io

PanelWindow {
    id: launcherWindow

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

    // Modos: "apps" | "commands" | "wallpapers" | "calc" | "emojis"
    property string mode: "apps"
    property var wallpaperItems: []
    property int selectedWallIdx: 0

    // Resultado ao vivo da calculadora (quando digitar "= 2 + 2")
    readonly property string calcResult: {
        var raw = searchInput.text.trim()
        if (!raw.startsWith("=")) return ""
        var expr = raw.substring(1).trim().replace(/,/g, ".").replace(/\^/g, "**")
        if (expr === "" || !/^[0-9+\-*/().%\s*]+$/.test(expr)) return ""
        try {
            var val = Function("\"use strict\"; return (" + expr + ")")()
            if (typeof val === "number" && isFinite(val)) {
                return Number.isInteger(val) ? val.toString() : parseFloat(val.toFixed(6)).toString()
            }
        } catch(e) {}
        return ""
    }

    // Catálogo de Emojis pesquisável em PT/EN
    readonly property var emojiCatalog: [
        { e: "🔥", k: "fogo fire top brabo" }, { e: "🚀", k: "foguete rocket launch deploy" },
        { e: "⚡", k: "raio energia fast cyberpunk" }, { e: "💻", k: "computador pc dev code" },
        { e: "☕", k: "cafe coffee foco" }, { e: "✅", k: "check ok feito sucesso" },
        { e: "❌", k: "erro nao x cancelar" }, { e: "⚠️", k: "alerta aviso warning" },
        { e: "🎉", k: "festa parabens party" }, { e: "😂", k: "riso haha lol" },
        { e: "😎", k: "oculos legal cool" }, { e: "🤔", k: "pensando duvida hmm" },
        { e: "❤️", k: "coracao amor love" }, { e: "👍", k: "joinha like ok" },
        { e: "👏", k: "palmas parabens" }, { e: "🙏", k: "obrigado por favor" },
        { e: "👀", k: "olhos olhando ver" }, { e: "🧠", k: "cerebro ideia ia ai" },
        { e: "🔒", k: "cadeado lock senha seguranca" }, { e: "🔑", k: "chave key token" },
        { e: "📦", k: "pacote box build deploy" }, { e: "🐛", k: "bug inseto erro debug" },
        { e: "🛠️", k: "ferramentas config fix" }, { e: "📁", k: "pasta arquivo folder" },
        { e: "🎵", k: "musica som audio" }, { e: "🎧", k: "fone musica" },
        { e: "📅", k: "calendario data agenda" }, { e: "⏰", k: "relogio tempo hora" },
        { e: "🔔", k: "sino notificacao alerta" }, { e: "📸", k: "camera print foto" },
        { e: "💰", k: "dinheiro grana pago" }, { e: "⭐", k: "estrela favorito" },
        { e: "💀", k: "caveira skull cyber" }, { e: "🤖", k: "robo bot ia" },
        { e: "👾", k: "alien game cyber" }, { e: "🌐", k: "web internet rede" }
    ]

    readonly property var filteredEmojis: {
        var q = searchInput.text.toLowerCase().trim()
        if (q.startsWith(">emoji")) q = q.substring(6).trim()
        else if (q.startsWith(">")) q = ""
        if (q === "") return emojiCatalog
        return emojiCatalog.filter(function(item) {
            return item.k.indexOf(q) !== -1 || item.e === q
        })
    }

    function copyTextAndClose(txt, label) {
        if (!txt) return
        execProc.command = ["bash", "-c", "printf '%s' \"$1\" | wl-copy && notify-send -a 'Launcher' -t 1800 '📋 Copiado' \"$2\"", "_", txt, label || txt]
        execProc.running = true
        close()
    }

    // Lista de comandos rápidos (acessíveis digitando ">" ou clicando nos botões)
    readonly property var builtInCommands: [
        { id: "wallpaper", icon: "󰸉", title: "Wallpapers", desc: "Abrir carrossel visual de papéis de parede", cmd: ">wallpaper" },
        { id: "emoji", icon: "󰞅", title: "Emojis", desc: "Buscar e copiar emojis rapidamente", cmd: ">emoji" },
        { id: "random-wall", icon: "󰒟", title: "Wallpaper Aleatório", desc: "Aplicar um papel de parede aleatório", cmd: ">random" },
        { id: "lock", icon: "󰌾", title: "Bloquear Tela", desc: "Acionar o Cyberlock com vídeo e holograma", cmd: ">lock" },
        { id: "screenshot", icon: "󰄄", title: "Captura de Tela", desc: "Abrir recorte congelado ScreencopyView", cmd: ">screenshot" },
        { id: "clipboard", icon: "󰅍", title: "Histórico Clipboard", desc: "Abrir histórico de itens copiados", cmd: ">clipboard" },
        { id: "reload", icon: "󰑐", title: "Recarregar Hyprland", desc: "Aplicar configurações do Hyprland", cmd: ">reload" },
        { id: "power", icon: "⏻", title: "Menu de Energia", desc: "Desligar, reiniciar ou suspender", cmd: ">power" }
    ]

    readonly property var filteredWallpapers: {
        var q = searchInput.text.toLowerCase().trim()
        if (q.startsWith(">wallpaper")) {
            q = q.substring(10).trim()
        } else if (q.startsWith(">")) {
            q = ""
        }
        if (q === "") return wallpaperItems
        return wallpaperItems.filter(function(w) {
            return w.name.toLowerCase().indexOf(q) !== -1
        })
    }

    readonly property var filteredCommands: {
        var q = searchInput.text.toLowerCase().trim()
        if (q.startsWith(">")) q = q.substring(1).trim()
        if (q === "") return builtInCommands
        return builtInCommands.filter(function(c) {
            return c.title.toLowerCase().indexOf(q) !== -1 ||
                   c.id.toLowerCase().indexOf(q) !== -1 ||
                   c.desc.toLowerCase().indexOf(q) !== -1
        })
    }

    function selectFocusedScreen() {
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
        } else {
            openApps(targetScreen)
        }
    }

    function openApps(targetScreen) {
        if (targetScreen) {
            screen = targetScreen
        } else {
            selectFocusedScreen()
        }
        mode = "apps"
        searchInput.text = ""
        visible = true
        searchInput.forceActiveFocus()
    }

    function openWallpapers() {
        selectFocusedScreen()
        mode = "wallpapers"
        searchInput.text = ">wallpaper "
        selectedWallIdx = 0
        wallListProc.running = true
        visible = true
        searchInput.forceActiveFocus()
    }

    function close() {
        visible = false
    }

    function runCommand(cmdId) {
        if (cmdId === "wallpaper") {
            openWallpapers()
            return
        } else if (cmdId === "emoji") {
            mode = "emojis"
            searchInput.text = ">emoji "
            searchInput.forceActiveFocus()
            return
        } else if (cmdId === "random-wall") {
            execProc.command = ["/home/paulo/.local/bin/wallpaperctl", "random"]
            execProc.running = true
            if (CyberTheme.dynamicTheme) themeRefreshTimer.restart()
        } else if (cmdId === "lock") {
            close()
            cyberLock.lock()
            return
        } else if (cmdId === "screenshot") {
            close()
            screenshotOverlay.open()
            return
        } else if (cmdId === "clipboard") {
            close()
            clipboardPopup.toggle()
            return
        } else if (cmdId === "reload") {
            execProc.command = ["hyprctl", "reload"]
            execProc.running = true
        } else if (cmdId === "power") {
            close()
            powerMenuPopup.toggle()
            return
        }
        close()
    }

    function applyWallpaper(path) {
        if (!path) return
        execProc.command = ["/home/paulo/.local/bin/wallpaperctl", "set", path]
        execProc.running = true
        if (CyberTheme.dynamicTheme) {
            themeRefreshTimer.restart()
        }
    }

    Timer {
        id: themeRefreshTimer
        interval: 600
        repeat: false
        onTriggered: CyberTheme.reloadWallpaperColor()
    }

    // Carrega wallpapers do diretório do usuário
    Process {
        id: wallListProc
        command: [
            "python3", "-c",
            "import json, os, glob\n" +
            "d = os.path.expanduser('~/Pictures/Wallpapers')\n" +
            "exts = ('.png', '.jpg', '.jpeg', '.webp')\n" +
            "items = []\n" +
            "cur = os.path.realpath(os.path.expanduser('~/.config/hypr/current-wallpaper'))\n" +
            "if os.path.isdir(d):\n" +
            "  for f in sorted(os.listdir(d)):\n" +
            "    p = os.path.join(d, f)\n" +
            "    if f.startswith('.') or os.path.islink(p) or not os.path.isfile(p): continue\n" +
            "    if f.lower().endswith(exts):\n" +
            "      items.append({'name': os.path.splitext(f)[0], 'path': p, 'current': os.path.realpath(p) == cur})\n" +
            "print(json.dumps(items, ensure_ascii=False))\n"
        ]
        stdout: SplitParser {
            onRead: data => {
                try {
                    var parsed = JSON.parse(data.trim())
                    launcherWindow.wallpaperItems = parsed
                    for (var i = 0; i < parsed.length; i++) {
                        if (parsed[i].current) {
                            launcherWindow.selectedWallIdx = i
                            wallCarousel.currentIndex = i
                            break
                        }
                    }
                } catch(e) {}
            }
        }
    }

    Process {
        id: execProc
    }

    // Backdrop clicável para fechar
    MouseArea {
        anchors.fill: parent
        onClicked: launcherWindow.close()
    }

    // Card Principal Estilo Caelestia (Canto Esquerdo acima do botão Menu | Centralizado no Carrossel de Wallpapers)
    Rectangle {
        id: modalCard
        width: launcherWindow.mode === "wallpapers" ? 940 : 500
        height: launcherWindow.mode === "wallpapers" ? 270 : 480
        x: launcherWindow.mode === "wallpapers" ? Math.round((parent.width - width) / 2) : 10
        anchors.top: parent.top
        anchors.topMargin: 56
        color: "#f20a0b10"
        border.color: CyberTheme.crimson
        border.width: 2
        radius: 16

        Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        // Glow externo sutil
        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            color: "transparent"
            border.color: "#38ff003c"
            border.width: 2
            radius: 18
            z: -1
        }

        // Bloqueia cliques internos de fecharem a janela
        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            // =====================================================
            // 1. BARRA DE ATALHOS RÁPIDOS (Apps | Wallpapers | Comandos)
            // =====================================================
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: 30
                Layout.maximumHeight: 30
                spacing: 6

                // Botão Apps
                Rectangle {
                    height: 28
                    implicitWidth: appsTabRow.implicitWidth + 14
                    radius: 7
                    color: launcherWindow.mode === "apps" ? CyberTheme.crimson : (appsTabMouse.containsMouse ? CyberTheme.bgCardHover : CyberTheme.bgCard)
                    border.color: launcherWindow.mode === "apps" ? CyberTheme.crimsonBright : CyberTheme.borderDim
                    border.width: 1

                    RowLayout {
                        id: appsTabRow
                        anchors.centerIn: parent
                        spacing: 5
                        Text { text: "󰀻"; font.family: CyberTheme.fontFamily; font.pixelSize: 12; color: "#ffffff" }
                        Text { text: "Apps"; font.family: CyberTheme.fontFamily; font.pixelSize: 10; font.bold: true; color: "#ffffff" }
                    }
                    MouseArea {
                        id: appsTabMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            launcherWindow.mode = "apps"
                            searchInput.text = ""
                            searchInput.forceActiveFocus()
                        }
                    }
                }

                // Botão Wallpapers (Carrossel Visual)
                Rectangle {
                    height: 28
                    implicitWidth: wallTabRow.implicitWidth + 14
                    radius: 7
                    color: launcherWindow.mode === "wallpapers" ? CyberTheme.crimson : (wallTabMouse.containsMouse ? CyberTheme.bgCardHover : CyberTheme.bgCard)
                    border.color: launcherWindow.mode === "wallpapers" ? CyberTheme.crimsonBright : CyberTheme.borderDim
                    border.width: 1

                    RowLayout {
                        id: wallTabRow
                        anchors.centerIn: parent
                        spacing: 5
                        Text { text: "󰸉"; font.family: CyberTheme.fontFamily; font.pixelSize: 12; color: "#ffffff" }
                        Text { text: "Wallpapers"; font.family: CyberTheme.fontFamily; font.pixelSize: 10; font.bold: true; color: "#ffffff" }
                    }
                    MouseArea {
                        id: wallTabMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: launcherWindow.openWallpapers()
                    }
                }

                // Botão Comandos (>)
                Rectangle {
                    height: 28
                    implicitWidth: cmdTabRow.implicitWidth + 14
                    radius: 7
                    color: launcherWindow.mode === "commands" ? CyberTheme.crimson : (cmdTabMouse.containsMouse ? CyberTheme.bgCardHover : CyberTheme.bgCard)
                    border.color: launcherWindow.mode === "commands" ? CyberTheme.crimsonBright : CyberTheme.borderDim
                    border.width: 1

                    RowLayout {
                        id: cmdTabRow
                        anchors.centerIn: parent
                        spacing: 5
                        Text { text: "󰆍"; font.family: CyberTheme.fontFamily; font.pixelSize: 12; color: "#ffffff" }
                        Text { text: "Comandos"; font.family: CyberTheme.fontFamily; font.pixelSize: 10; font.bold: true; color: "#ffffff" }
                    }
                    MouseArea {
                        id: cmdTabMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            launcherWindow.mode = "commands"
                            searchInput.text = ">"
                            searchInput.forceActiveFocus()
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // Botão Wallpaper Aleatório (visível no modo wallpapers)
                Rectangle {
                    visible: launcherWindow.mode === "wallpapers"
                    height: 28
                    implicitWidth: randRow.implicitWidth + 14
                    radius: 7
                    color: randMouse.containsMouse ? CyberTheme.crimsonDark : CyberTheme.bgCard
                    border.color: CyberTheme.borderDim
                    border.width: 1

                    RowLayout {
                        id: randRow
                        anchors.centerIn: parent
                        spacing: 5
                        Text { text: "󰒟"; font.family: CyberTheme.fontFamily; font.pixelSize: 12; color: CyberTheme.crimsonBright }
                        Text { text: "Aleatório"; font.family: CyberTheme.fontFamily; font.pixelSize: 10; font.bold: true; color: CyberTheme.text }
                    }
                    MouseArea {
                        id: randMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: launcherWindow.runCommand("random-wall")
                    }
                }
            }

            // =====================================================
            // 2. CONTEÚDO CENTRAL (Apps | Comandos | Carrossel de Wallpapers)
            // =====================================================
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                // ----- MODO APPS -----
                ScriptModel {
                    id: appModel
                    values: {
                        var query = searchInput.text.toLowerCase().trim()
                        if (query.startsWith(">")) return []
                        var apps = DesktopEntries.applications.values.filter(function(app) {
                            if (!app || app.noDisplay) return false
                            if (query === "") return true
                            return (app.name && app.name.toLowerCase().indexOf(query) !== -1) ||
                                   (app.comment && app.comment.toLowerCase().indexOf(query) !== -1)
                        })
                        return apps.sort(function(a, b) {
                            return (a.name || "").localeCompare(b.name || "")
                        })
                    }
                }

                ListView {
                    id: appList
                    anchors.fill: parent
                    clip: true
                    visible: launcherWindow.mode === "apps"
                    model: appModel
                    spacing: 4

                    delegate: Rectangle {
                        id: delegateItem
                        required property var modelData
                        required property int index

                        width: appList.width
                        height: 44
                        radius: 8

                        readonly property bool isSelected: appList.currentIndex === index
                        color: isSelected ? CyberTheme.crimsonDark : (itemMouse.containsMouse ? CyberTheme.bgCardHover : "transparent")
                        border.color: isSelected ? CyberTheme.crimsonBright : "transparent"
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 12

                            IconImage {
                                width: 24
                                height: 24
                                source: modelData && modelData.icon ? Quickshell.iconPath(modelData.icon, true) : ""
                                visible: source !== ""
                            }

                            Text {
                                text: "󰵆"
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 18
                                color: CyberTheme.crimsonBright
                                visible: !modelData || !modelData.icon
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    text: modelData ? modelData.name : ""
                                    font.family: CyberTheme.fontFamily
                                    font.bold: delegateItem.isSelected
                                    font.pixelSize: 13
                                    color: delegateItem.isSelected ? "#ffffff" : CyberTheme.text
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                Text {
                                    text: modelData && modelData.comment ? modelData.comment : ""
                                    font.family: CyberTheme.fontFamily
                                    font.pixelSize: 10
                                    color: delegateItem.isSelected ? "#fecdd3" : CyberTheme.textMuted
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                    visible: text !== ""
                                }
                            }
                        }

                        MouseArea {
                            id: itemMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                modelData.execute()
                                launcherWindow.close()
                            }
                        }
                    }
                }

                // ----- MODO COMANDOS (>) -----
                ListView {
                    id: cmdList
                    anchors.fill: parent
                    clip: true
                    visible: launcherWindow.mode === "commands"
                    model: launcherWindow.filteredCommands
                    spacing: 6

                    delegate: Rectangle {
                        id: cmdItem
                        required property var modelData
                        required property int index

                        width: cmdList.width
                        height: 48
                        radius: 8
                        readonly property bool isSelected: cmdList.currentIndex === index
                        color: isSelected ? CyberTheme.crimsonDark : (cmdMouse.containsMouse ? CyberTheme.bgCardHover : CyberTheme.bgCard)
                        border.color: isSelected ? CyberTheme.crimsonBright : CyberTheme.borderDim
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 12

                            Text {
                                text: cmdItem.modelData.icon
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 18
                                color: cmdItem.isSelected ? "#ffffff" : CyberTheme.crimsonBright
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    text: cmdItem.modelData.title
                                    font.family: CyberTheme.fontFamily
                                    font.pixelSize: 13
                                    font.bold: true
                                    color: "#ffffff"
                                }
                                Text {
                                    text: cmdItem.modelData.desc
                                    font.family: CyberTheme.fontFamily
                                    font.pixelSize: 10
                                    color: cmdItem.isSelected ? "#fecdd3" : CyberTheme.textDim
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            Text {
                                text: cmdItem.modelData.cmd
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 10
                                color: CyberTheme.textMuted
                            }
                        }

                        MouseArea {
                            id: cmdMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: launcherWindow.runCommand(cmdItem.modelData.id)
                        }
                    }
                }

                // ----- MODO CALCULADORA (= expressão) -----
                Rectangle {
                    anchors.fill: parent
                    visible: launcherWindow.mode === "calc"
                    radius: 12
                    color: CyberTheme.bgCard
                    border.color: CyberTheme.crimson
                    border.width: 1

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 12

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "󰃬  CALCULADORA RÁPIDA"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 11
                            font.bold: true
                            font.letterSpacing: 2
                            color: CyberTheme.crimsonBright
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: launcherWindow.calcResult !== "" ? ("= " + launcherWindow.calcResult) : "Digite uma expressão (ex: = 250 * 1.15)"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: launcherWindow.calcResult !== "" ? 36 : 13
                            font.bold: true
                            color: launcherWindow.calcResult !== "" ? "#ffffff" : CyberTheme.textMuted
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            visible: launcherWindow.calcResult !== ""
                            text: "Pressione Enter ou clique para copiar o resultado"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 11
                            color: CyberTheme.textDim
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: launcherWindow.calcResult !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            if (launcherWindow.calcResult !== "") {
                                launcherWindow.copyTextAndClose(launcherWindow.calcResult, "Resultado: " + launcherWindow.calcResult)
                            }
                        }
                    }
                }

                // ----- MODO EMOJIS (>emoji) -----
                GridView {
                    id: emojiGrid
                    anchors.fill: parent
                    clip: true
                    visible: launcherWindow.mode === "emojis"
                    cellWidth: Math.floor(width / 6)
                    cellHeight: 62
                    model: launcherWindow.filteredEmojis

                    delegate: Item {
                        id: emWrap
                        required property var modelData
                        width: emojiGrid.cellWidth
                        height: emojiGrid.cellHeight

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 4
                            radius: 8
                            color: emMouse.containsMouse ? CyberTheme.crimsonDark : CyberTheme.bgCard
                            border.color: emMouse.containsMouse ? CyberTheme.crimsonBright : CyberTheme.borderDim
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: emWrap.modelData.e
                                font.pixelSize: 24
                            }

                            MouseArea {
                                id: emMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: launcherWindow.copyTextAndClose(emWrap.modelData.e, "Emoji " + emWrap.modelData.e + " copiado!")
                            }
                        }
                    }
                }

                // ----- MODO CARROSSEL VISUAL DE WALLPAPERS -----
                ListView {
                    id: wallCarousel
                    anchors.fill: parent
                    orientation: ListView.Horizontal
                    spacing: 14
                    clip: true
                    visible: launcherWindow.mode === "wallpapers"
                    model: launcherWindow.filteredWallpapers
                    highlightRangeMode: ListView.ApplyRange
                    preferredHighlightBegin: width / 2 - 110
                    preferredHighlightEnd: width / 2 + 110
                    highlightMoveDuration: 200

                    MouseArea {
                        anchors.fill: parent
                        propagateComposedEvents: true
                        onWheel: wheel => {
                            if (wheel.angleDelta.y > 0 || wheel.angleDelta.x > 0) {
                                wallCarousel.currentIndex = Math.max(0, wallCarousel.currentIndex - 1)
                            } else {
                                wallCarousel.currentIndex = Math.min(wallCarousel.count - 1, wallCarousel.currentIndex + 1)
                            }
                        }
                        onPressed: mouse => { mouse.accepted = false }
                    }

                    delegate: Item {
                        id: wallCard
                        required property var modelData
                        required property int index

                        readonly property bool isCurrent: wallCarousel.currentIndex === index
                        width: isCurrent ? 210 : 168
                        height: wallCarousel.height
                        z: isCurrent ? 10 : 1

                        Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                        ColumnLayout {
                            anchors.centerIn: parent
                            width: parent.width
                            spacing: 6

                            ClippingRectangle {
                                Layout.alignment: Qt.AlignHCenter
                                width: wallCard.isCurrent ? 204 : 162
                                height: wallCard.isCurrent ? 124 : 100
                                radius: 10
                                color: "#141620"
                                border.color: wallCard.isCurrent
                                              ? CyberTheme.crimsonBright
                                              : (wallMouse.containsMouse ? CyberTheme.crimson : CyberTheme.borderDim)
                                border.width: wallCard.isCurrent ? 2 : 1

                                Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                                Image {
                                    anchors.fill: parent
                                    source: "file://" + wallCard.modelData.path
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    sourceSize.width: 420
                                    sourceSize.height: 240
                                }

                                // Badge "ATUAL" se for o wallpaper ativo
                                Rectangle {
                                    visible: wallCard.modelData.current
                                    anchors.top: parent.top
                                    anchors.right: parent.right
                                    anchors.margins: 6
                                    height: 16
                                    implicitWidth: curTxt.implicitWidth + 8
                                    radius: 4
                                    color: "#ddff003c"
                                    Text {
                                        id: curTxt
                                        anchors.centerIn: parent
                                        text: "ATUAL"
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: "#ffffff"
                                    }
                                }

                                MouseArea {
                                    id: wallMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        wallCarousel.currentIndex = wallCard.index
                                        launcherWindow.applyWallpaper(wallCard.modelData.path)
                                    }
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: wallCard.modelData.name
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: wallCard.isCurrent ? 11 : 10
                                font.bold: wallCard.isCurrent
                                color: wallCard.isCurrent ? "#ffffff" : CyberTheme.textDim
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }

            // =====================================================
            // 3. CAMPO DE BUSCA NA BASE (Estilo Caelestia: "🔍 >wallpaper")
            // =====================================================
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: 38
                Layout.maximumHeight: 38
                radius: 8
                color: CyberTheme.bgCard
                border.color: searchInput.activeFocus ? CyberTheme.crimson : CyberTheme.borderDim
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 8

                    Text {
                        text: launcherWindow.mode === "wallpapers" ? "󰸉" : (launcherWindow.mode === "calc" ? "󰃬" : (launcherWindow.mode === "emojis" ? "󰞅" : (launcherWindow.mode === "commands" ? "󰆍" : "")))
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 14
                        color: CyberTheme.crimsonBright
                    }

                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 13
                        color: "#ffffff"
                        selectByMouse: true
                        clip: true

                        onTextChanged: {
                            var t = text.toLowerCase().trim()
                            if (t.startsWith("=")) {
                                launcherWindow.mode = "calc"
                            } else if (t.startsWith(">wallpaper")) {
                                if (launcherWindow.mode !== "wallpapers") {
                                    launcherWindow.mode = "wallpapers"
                                    wallListProc.running = true
                                }
                            } else if (t.startsWith(">emoji")) {
                                launcherWindow.mode = "emojis"
                            } else if (t.startsWith(">")) {
                                launcherWindow.mode = "commands"
                                cmdList.currentIndex = 0
                            } else {
                                launcherWindow.mode = "apps"
                                appList.currentIndex = 0
                            }
                        }

                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            text: "Buscar app, '= conta', '>emoji' ou '>wallpaper'..."
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 12
                            color: CyberTheme.textMuted
                            visible: !searchInput.text && !searchInput.activeFocus
                        }

                        Keys.onEscapePressed: launcherWindow.close()

                        Keys.onLeftPressed: event => {
                            if (launcherWindow.mode === "wallpapers" && wallCarousel.count > 0) {
                                wallCarousel.currentIndex = Math.max(0, wallCarousel.currentIndex - 1)
                                event.accepted = true
                            }
                        }

                        Keys.onRightPressed: event => {
                            if (launcherWindow.mode === "wallpapers" && wallCarousel.count > 0) {
                                wallCarousel.currentIndex = Math.min(wallCarousel.count - 1, wallCarousel.currentIndex + 1)
                                event.accepted = true
                            }
                        }

                        Keys.onDownPressed: {
                            if (launcherWindow.mode === "apps" && appList.count > 0) {
                                appList.currentIndex = Math.min(appList.currentIndex + 1, appList.count - 1)
                            } else if (launcherWindow.mode === "commands" && cmdList.count > 0) {
                                cmdList.currentIndex = Math.min(cmdList.currentIndex + 1, cmdList.count - 1)
                            }
                        }

                        Keys.onUpPressed: {
                            if (launcherWindow.mode === "apps" && appList.count > 0) {
                                appList.currentIndex = Math.max(appList.currentIndex - 1, 0)
                            } else if (launcherWindow.mode === "commands" && cmdList.count > 0) {
                                cmdList.currentIndex = Math.max(cmdList.currentIndex - 1, 0)
                            }
                        }

                        Keys.onReturnPressed: {
                            if (launcherWindow.mode === "calc") {
                                if (launcherWindow.calcResult !== "") {
                                    launcherWindow.copyTextAndClose(launcherWindow.calcResult, "Resultado: " + launcherWindow.calcResult)
                                }
                            } else if (launcherWindow.mode === "emojis") {
                                if (launcherWindow.filteredEmojis.length > 0) {
                                    var em = launcherWindow.filteredEmojis[0].e
                                    launcherWindow.copyTextAndClose(em, "Emoji " + em + " copiado!")
                                }
                            } else if (launcherWindow.mode === "wallpapers") {
                                var list = launcherWindow.filteredWallpapers
                                if (list.length > 0 && wallCarousel.currentIndex >= 0 && wallCarousel.currentIndex < list.length) {
                                    launcherWindow.applyWallpaper(list[wallCarousel.currentIndex].path)
                                }
                            } else if (launcherWindow.mode === "commands") {
                                var clist = launcherWindow.filteredCommands
                                if (clist.length > 0 && cmdList.currentIndex >= 0 && cmdList.currentIndex < clist.length) {
                                    launcherWindow.runCommand(clist[cmdList.currentIndex].id)
                                }
                            } else {
                                if (appList.count > 0) {
                                    var entry = appModel.values[appList.currentIndex]
                                    if (entry) {
                                        entry.execute()
                                        launcherWindow.close()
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

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io

PanelWindow {
    id: wpCarousel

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

    property var wallpapers: []
    property int currentIndex: 0
    property string activeWallpaperPath: ""

    readonly property var currentWp: (wallpapers.length > 0 && currentIndex >= 0 && currentIndex < wallpapers.length)
                                     ? wallpapers[currentIndex]
                                     : null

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
        open(targetScreen)
    }

    function open(targetScreen) {
        selectTargetScreen(targetScreen)
        if (scanProc.running) scanProc.running = false
        scanProc.running = true
        visible = true
        focusCatcher.forceActiveFocus()
    }

    function close() {
        visible = false
    }

    function step(delta) {
        if (wallpapers.length === 0) return
        currentIndex = (currentIndex + delta + wallpapers.length) % wallpapers.length
    }

    function applyWallpaper(wp) {
        if (!wp || !wp.path) return
        activeWallpaperPath = wp.path
        applyProc.command = [
            "bash", "-c",
            "/home/paulo/.local/bin/wallpaperctl set \"$1\" >/dev/null 2>&1",
            "_", wp.path
        ]
        applyProc.running = true
        close()
    }

    function applyRandom() {
        if (wallpapers.length === 0) return
        var idx = Math.floor(Math.random() * wallpapers.length)
        if (wallpapers.length > 1 && idx === currentIndex) {
            idx = (idx + 1) % wallpapers.length
        }
        currentIndex = idx
        applyWallpaper(wallpapers[idx])
    }

    Process {
        id: scanProc
        command: [
            "python3", "-c",
            "import json, os\n" +
            "d = os.path.expanduser('~/Pictures/Wallpapers')\n" +
            "cur = os.path.realpath(os.path.expanduser('~/.config/hypr/current-wallpaper')) if os.path.exists(os.path.expanduser('~/.config/hypr/current-wallpaper')) else ''\n" +
            "exts = ('.png', '.jpg', '.jpeg', '.webp')\n" +
            "items = []\n" +
            "if os.path.isdir(d):\n" +
            "  for f in sorted(os.listdir(d)):\n" +
            "    p = os.path.join(d, f)\n" +
            "    if os.path.isfile(p) and not os.path.islink(p) and f.lower().endswith(exts):\n" +
            "      nice = os.path.splitext(f)[0].replace('-', ' ').replace('_', ' ').title()\n" +
            "      items.append({'name': nice, 'file': f, 'path': p, 'url': 'file://' + p, 'isCurrent': os.path.realpath(p) == cur})\n" +
            "print(json.dumps({'current': cur, 'items': items}, ensure_ascii=False))\n"
        ]
        stdout: SplitParser {
            onRead: data => {
                try {
                    var obj = JSON.parse(data.trim())
                    wpCarousel.activeWallpaperPath = obj.current || ""
                    wpCarousel.wallpapers = obj.items || []
                    var found = 0
                    for (var i = 0; i < wpCarousel.wallpapers.length; i++) {
                        if (wpCarousel.wallpapers[i].isCurrent) {
                            found = i
                            break
                        }
                    }
                    wpCarousel.currentIndex = found
                } catch(e) {}
            }
        }
    }

    Process {
        id: applyProc
        onExited: {
            if (CyberTheme.dynamicTheme) CyberTheme.reloadWallpaperColor()
        }
    }

    FocusScope {
        id: focusCatcher
        anchors.fill: parent

        Keys.onEscapePressed: wpCarousel.close()
        Keys.onLeftPressed: wpCarousel.step(-1)
        Keys.onRightPressed: wpCarousel.step(1)
        Keys.onReturnPressed: wpCarousel.applyWallpaper(wpCarousel.currentWp)
        Keys.onEnterPressed: wpCarousel.applyWallpaper(wpCarousel.currentWp)
        Keys.onPressed: event => {
            if (event.key === Qt.Key_R) wpCarousel.applyRandom()
        }

        // Backdrop escuro translúcido sobre o desktop
        Rectangle {
            anchors.fill: parent
            color: "#8c080412"
            MouseArea {
                anchors.fill: parent
                onClicked: wpCarousel.close()
            }
        }

        // Scroll do mouse em qualquer lugar da tela navega no carrossel
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                if (event.angleDelta.y > 0 || event.angleDelta.x > 0) wpCarousel.step(-1)
                else wpCarousel.step(1)
            }
        }

        // =====================================================================
        // CARROSSEL DE CARDS PARALELOGRAMO INCLINADOS (GTA VI / VICE CITY)
        // =====================================================================
        Item {
            id: carouselStage
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -12
            height: 400

            Repeater {
                model: wpCarousel.wallpapers

                Item {
                    id: slantCard
                    required property var modelData
                    required property int index

                    readonly property int relOffset: index - wpCarousel.currentIndex
                    readonly property bool isCenter: index === wpCarousel.currentIndex
                    readonly property real absOff: Math.abs(relOffset)

                    // Largura e altura estilo fatia inclinada panorâmica
                    width: isCenter ? 310 : 215
                    height: isCenter ? 355 : 272

                    x: carouselStage.width / 2 - width / 2 + relOffset * 252 + (relOffset > 0 ? 44 : (relOffset < 0 ? -44 : 0))
                    y: (carouselStage.height - height) / 2
                    z: isCenter ? 20 : Math.max(1, 15 - absOff)
                    opacity: absOff > 3 ? 0.0 : (isCenter ? 1.0 : Math.max(0.45, 0.84 - absOff * 0.14))
                    visible: absOff <= 3

                    Behavior on x { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                    Behavior on y { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                    Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                    Behavior on height { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 200 } }

                    // Transformação de cisalhamento (shear horizontal = paralelogramo!)
                    transform: Matrix4x4 {
                        matrix: Qt.matrix4x4(
                            1, -0.28, 0, 0,
                            0,  1,    0, 0,
                            0,  0,    1, 0,
                            0,  0,    0, 1
                        )
                    }

                    // Halo neon externo no card central selecionado
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: -4
                        color: "transparent"
                        border.color: "#7700F0FF"
                        border.width: 4
                        opacity: slantCard.isCenter ? 1.0 : 0.0
                        Behavior on opacity { NumberAnimation { duration: 180 } }
                    }

                    // Moldura Gradiente Rosa → Ciano
                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            orientation: Gradient.Vertical
                            GradientStop { position: 0.0; color: slantCard.isCenter ? "#FF4D8D" : "#55FF4D8D" }
                            GradientStop { position: 1.0; color: slantCard.isCenter ? "#00F0FF" : "#5500F0FF" }
                        }

                        // Container interno com clip para a imagem permanecer reta (contra-cisalhada)
                        Item {
                            anchors.fill: parent
                            anchors.margins: slantCard.isCenter ? 3 : 1.5
                            clip: true

                            Image {
                                anchors.centerIn: parent
                                width: parent.width + 130
                                height: parent.height + 24
                                source: slantCard.modelData.url
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                smooth: true

                                // Contra-cisalhamento: mantém o wallpaper 100% reto dentro do paralelogramo!
                                transform: Matrix4x4 {
                                    matrix: Qt.matrix4x4(
                                        1, 0.28, 0, 0,
                                        0, 1,    0, 0,
                                        0, 0,    1, 0,
                                        0, 0,    0, 1
                                    )
                                }
                            }

                            // Escurecimento leve nos cards laterais para dar foco absoluto ao central
                            Rectangle {
                                anchors.fill: parent
                                color: slantCard.isCenter ? "transparent" : "#58080412"
                                Behavior on color { ColorAnimation { duration: 200 } }
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (slantCard.isCenter) {
                                wpCarousel.applyWallpaper(slantCard.modelData)
                            } else {
                                wpCarousel.currentIndex = slantCard.index
                            }
                        }
                    }
                }
            }
        }

        // =====================================================================
        // PÍLULA INFERIOR VICE CITY: NOME DO WALLPAPER + CONTROLES
        // =====================================================================
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: carouselStage.bottom
            anchors.topMargin: 28
            height: 52
            width: Math.max(460, infoRow.implicitWidth + 36)
            radius: 14
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "#FF4D8D" }
                GradientStop { position: 1.0; color: "#00F0FF" }
            }

            Rectangle {
                anchors.fill: parent
                anchors.margins: 1.5
                radius: 12.5
                color: "#e00e0a18"
            }

            RowLayout {
                id: infoRow
                anchors.centerIn: parent
                spacing: 14

                Text {
                    text: "󰸉"
                    font.family: CyberTheme.fontFamily
                    font.pixelSize: 18
                    color: "#00F0FF"
                }

                ColumnLayout {
                    spacing: 1
                    Text {
                        text: wpCarousel.currentWp ? wpCarousel.currentWp.name.toUpperCase() : "WALLPAPERS"
                        font.family: "Nimbus Sans Narrow"
                        font.pixelSize: 17
                        font.weight: Font.Black
                        font.letterSpacing: 1.2
                        color: "#ffffff"
                    }
                    Text {
                        text: (wpCarousel.currentIndex + 1) + " / " + wpCarousel.wallpapers.length + "   •   ← → ou Scroll   •   [Enter] Aplicar   •   [R] Aleatório   •   [Esc] Fechar"
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 9
                        color: CyberTheme.textDim
                    }
                }
            }
        }
    }
}

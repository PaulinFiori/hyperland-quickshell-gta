import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Wayland
import Quickshell.Services.Pam
import Quickshell.Services.Mpris
import Quickshell.Io

Scope {
    id: lockRoot

    property bool isLocked: false
    property string passwordBuffer: ""
    property string statusText: ""
    property bool hasError: false
    property bool authenticating: false
    property int shakeCounter: 0
    property int failedAttempts: 0

    // Vídeo Miami convertido para loop nativo Qt (sem GStreamer/QtMultimedia — zero crash!)
    readonly property string lockBgGif: "file:///home/paulo/Pictures/Lockscreens/miami-lock.gif"
    readonly property string lockBgImage: "file:///home/paulo/Pictures/Wallpapers/vice-ocean-drive-sunset.jpg"
    readonly property string avatarPath: "file:///home/paulo/.config/quickshell/assets/vice-avatar.png"

    // Telemetria real para a pílula superior direita
    property bool netConnected: true
    property int memPct: 42
    property int batPct: -1

    readonly property var dayNames: [
        "domingo", "segunda-feira", "terça-feira", "quarta-feira",
        "quinta-feira", "sexta-feira", "sábado"
    ]
    readonly property var monthNames: [
        "janeiro", "fevereiro", "março", "abril", "maio", "junho",
        "julho", "agosto", "setembro", "outubro", "novembro", "dezembro"
    ]

    Process {
        id: telemetryProc
        command: [
            "python3", "-c",
            "import json, subprocess, glob\n" +
            "res = {'net': True, 'mem': 40, 'bat': -1}\n" +
            "try:\n" +
            "  out = subprocess.check_output(['nmcli', '-t', '-f', 'STATE', 'general'], text=True, stderr=subprocess.DEVNULL).strip()\n" +
            "  res['net'] = ('connected' in out.lower())\n" +
            "except Exception: pass\n" +
            "try:\n" +
            "  mem = {}\n" +
            "  with open('/proc/meminfo') as f:\n" +
            "    for line in f:\n" +
            "      p = line.split()\n" +
            "      if len(p) >= 2: mem[p[0].rstrip(':')] = int(p[1])\n" +
            "  tot = mem.get('MemTotal', 1)\n" +
            "  avail = mem.get('MemAvailable', tot)\n" +
            "  res['mem'] = max(1, min(100, int(((tot - avail) / tot) * 100)))\n" +
            "except Exception: pass\n" +
            "bats = glob.glob('/sys/class/power_supply/BAT*/capacity')\n" +
            "if bats:\n" +
            "  try:\n" +
            "    with open(bats[0]) as f: res['bat'] = int(f.read().strip())\n" +
            "  except Exception: pass\n" +
            "print(json.dumps(res))\n"
        ]
        stdout: SplitParser {
            onRead: data => {
                try {
                    var obj = JSON.parse(data.trim())
                    lockRoot.netConnected = !!obj.net
                    if (typeof obj.mem === "number") lockRoot.memPct = obj.mem
                    if (typeof obj.bat === "number") lockRoot.batPct = obj.bat
                } catch(e) {}
            }
        }
    }

    Timer {
        interval: 60000
        running: lockRoot.isLocked
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!telemetryProc.running) telemetryProc.running = true
        }
    }

    function lock() {
        if (isLocked) return

        launcherWindow.close()
        dashboardWindow.close()
        volumePopup.close()
        notificationPopup.close()
        mediaPopup.close()
        screenshotOverlay.close()
        settingsPopup.close()
        bluetoothPopup.close()
        weaponWheel.close()
        cheatSheetPopup.close()
        notifManager.setLocked(true)

        passwordBuffer = ""
        statusText = ""
        hasError = false
        authenticating = false
        failedAttempts = 0
        isLocked = true
    }

    function unlock() {
        isLocked = false
        passwordBuffer = ""
        statusText = ""
        hasError = false
        authenticating = false
        failedAttempts = 0
        notifManager.setLocked(false)
    }

    function submitPassword() {
        if (authenticating) return
        if (passwordBuffer.length === 0) {
            hasError = true
            statusText = "Digite sua senha"
            shakeCounter += 1
            return
        }
        authenticating = true
        hasError = false
        statusText = "Autenticando..."
        pam.start()
    }

    SystemClock {
        id: lockClock
        precision: SystemClock.Minutes
    }

    PamContext {
        id: pam
        config: "login"
        user: "paulo"

        onPamMessage: {
            if (responseRequired) {
                respond(lockRoot.passwordBuffer)
            }
        }

        onCompleted: result => {
            lockRoot.authenticating = false
            if (result === PamResult.Success) {
                lockRoot.unlock()
            } else {
                lockRoot.passwordBuffer = ""
                lockRoot.hasError = true
                lockRoot.failedAttempts = Math.min(6, lockRoot.failedAttempts + 1)
                lockRoot.statusText = "Senha incorreta"
                lockRoot.shakeCounter += 1
            }
        }

        onError: err => {
            lockRoot.authenticating = false
            lockRoot.passwordBuffer = ""
            lockRoot.hasError = true
            lockRoot.statusText = "Erro de autenticação PAM"
            lockRoot.shakeCounter += 1
        }
    }

    WlSessionLock {
        id: sessionLock
        locked: lockRoot.isLocked

        WlSessionLockSurface {
            id: surface
            color: "#0c0716"

            readonly property var activePlayer: Mpris.players.values.length > 0 ? Mpris.players.values[0] : null
            readonly property int activeStars: Math.max(1, Math.min(6, lockRoot.failedAttempts + (notifManager.totalCount > 0 ? Math.min(5, notifManager.totalCount) : 1)))

            // Fallback instantâneo enquanto o 1º frame carrega
            Image {
                anchors.fill: parent
                source: lockRoot.lockBgImage
                fillMode: Image.PreserveAspectCrop
                smooth: true
            }

            // Animação Miami em loop infinito via Qt AnimatedImage (100% estável, sem GStreamer)
            AnimatedImage {
                anchors.fill: parent
                source: lockRoot.lockBgGif
                fillMode: Image.PreserveAspectCrop
                playing: lockRoot.isLocked
                cache: false
                asynchronous: true
                smooth: true
            }

            // Vinheta suave apenas nas bordas para destacar o relógio e o card
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#550c0716" }
                    GradientStop { position: 0.45; color: "#140c0716" }
                    GradientStop { position: 1.0; color: "#700c0716" }
                }
            }

            // Captura cliques no fundo para manter foco no campo de senha
            MouseArea {
                anchors.fill: parent
                onClicked: passInput.forceActiveFocus()
            }

            // =========================================================================
            // TOPO ESQUERDO: RELÓGIO GIGANTE GTA + DATA POR EXTENSO
            // =========================================================================
            ColumnLayout {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.topMargin: 56
                anchors.leftMargin: 56
                spacing: 2

                // Hora gigante estilo GTA (com sombra suave)
                Item {
                    Layout.preferredWidth: clockTxt.implicitWidth
                    Layout.preferredHeight: clockTxt.implicitHeight

                    Text {
                        x: 4
                        y: 4
                        text: Qt.formatDateTime(lockClock.date, "HH:mm")
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 96
                        font.weight: Font.Black
                        font.letterSpacing: -2
                        color: "#88000000"
                    }

                    Text {
                        id: clockTxt
                        text: Qt.formatDateTime(lockClock.date, "HH:mm")
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 96
                        font.weight: Font.Black
                        font.letterSpacing: -2
                        color: "#ffffff"
                    }
                }

                // Data por extenso (ex: quarta-feira, 25 de novembro)
                Item {
                    Layout.preferredWidth: dateTxt.implicitWidth
                    Layout.preferredHeight: dateTxt.implicitHeight

                    readonly property string formattedDate: {
                        var d = lockClock.date
                        return lockRoot.dayNames[d.getDay()] + ", " + d.getDate() + " de " + lockRoot.monthNames[d.getMonth()]
                    }

                    Text {
                        x: 2
                        y: 2
                        text: parent.formattedDate
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 22
                        font.bold: true
                        color: "#99000000"
                    }

                    Text {
                        id: dateTxt
                        text: parent.formattedDate
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 22
                        font.bold: true
                        color: "#f8fafc"
                    }
                }
            }

            // =========================================================================
            // TOPO DIREITO: PÍLULA DE STATUS NEON + 6 ESTRELAS DE PROCURADO GTA
            // =========================================================================
            ColumnLayout {
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: 18
                anchors.rightMargin: 24
                spacing: 14

                // Pílula de status (Wi-Fi | RAM/Bateria | Som) + Emblema Vice
                RowLayout {
                    Layout.alignment: Qt.AlignRight
                    spacing: 8

                    Rectangle {
                        height: 30
                        implicitWidth: topStatusRow.implicitWidth + 20
                        radius: 8
                        color: "#990c0716"
                        border.color: CyberTheme.crimsonBright
                        border.width: 1

                        RowLayout {
                            id: topStatusRow
                            anchors.centerIn: parent
                            spacing: 12

                            Text {
                                text: lockRoot.netConnected ? "󰤨" : "󰤭"
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 14
                                color: lockRoot.netConnected ? "#ffffff" : CyberTheme.textMuted
                            }

                            Text {
                                text: lockRoot.batPct >= 0 ? ("󰁹 " + lockRoot.batPct + "%") : ("󰍛 " + lockRoot.memPct + "%")
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 12
                                font.bold: true
                                color: "#ffffff"
                            }

                            Text {
                                text: volumePopup.muted ? "󰝟" : "󰕾"
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 14
                                color: volumePopup.muted ? CyberTheme.textMuted : "#ffffff"
                            }
                        }
                    }

                    Rectangle {
                        width: 30
                        height: 30
                        radius: 8
                        color: "#990c0716"
                        border.color: CyberTheme.viceCyan
                        border.width: 1

                        Image {
                            anchors.centerIn: parent
                            width: 20
                            height: 20
                            source: "file:///home/paulo/.config/quickshell/assets/vice-menu.svg"
                            sourceSize: Qt.size(40, 40)
                            smooth: true
                        }
                    }
                }

                // 6 Estrelas de Procurado GTA (☆ ☆ ☆ ☆ ☆ ★)
                RowLayout {
                    Layout.alignment: Qt.AlignRight
                    spacing: 6

                    Repeater {
                        model: 6
                        Text {
                            required property int index
                            // Acende da direita para a esquerda igual na referência
                            readonly property bool lit: (5 - index) < surface.activeStars
                            text: lit ? "★" : "☆"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 28
                            color: lit
                                   ? (lockRoot.failedAttempts > 0 ? "#ff2e97" : "#ffffff")
                                   : "#99120b1e"
                        }
                    }
                }
            }

            // =========================================================================
            // CARD CENTRAL INFERIOR DE LOGIN (Glassmorphism + Borda Rosa → Ciano)
            // =========================================================================
            Item {
                id: loginCardHolder
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 64
                width: 400
                height: 222

                property real shakeX: 0

                SequentialAnimation {
                    id: shakeAnim
                    NumberAnimation { target: loginCardHolder; property: "shakeX"; to: -14; duration: 42 }
                    NumberAnimation { target: loginCardHolder; property: "shakeX"; to: 14; duration: 42 }
                    NumberAnimation { target: loginCardHolder; property: "shakeX"; to: -9; duration: 42 }
                    NumberAnimation { target: loginCardHolder; property: "shakeX"; to: 9; duration: 42 }
                    NumberAnimation { target: loginCardHolder; property: "shakeX"; to: 0; duration: 42 }
                }

                Connections {
                    target: lockRoot
                    function onShakeCounterChanged() {
                        shakeAnim.restart()
                    }
                }

                Item {
                    anchors.fill: parent
                    transform: Translate { x: loginCardHolder.shakeX }

                    // Borda gradiente Rosa → Ciano nativa (sem Canvas FBO, 100% estável em DPMS/idle)
                    Rectangle {
                        anchors.fill: parent
                        radius: 16
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: lockRoot.hasError ? "#ff003c" : "#ff2e97" }
                            GradientStop { position: 0.5; color: lockRoot.hasError ? "#ff7b54" : "#a855f7" }
                            GradientStop { position: 1.0; color: lockRoot.hasError ? "#ff003c" : "#00f5ff" }
                        }

                        // Fundo vidro escuro fosco interno
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 2
                            radius: 14
                            color: lockRoot.hasError ? "#d92a0816" : "#cc0e0918"
                        }
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 22
                        spacing: 12

                        // Avatar Circular com anel gradiente Rosa → Ciano
                        Item {
                            Layout.alignment: Qt.AlignHCenter
                            width: 78
                            height: 78

                            Rectangle {
                                anchors.fill: parent
                                radius: 39
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: "#ff2e97" }
                                    GradientStop { position: 1.0; color: "#00f5ff" }
                                }
                            }

                            ClippingRectangle {
                                anchors.fill: parent
                                anchors.margins: 3
                                radius: 36
                                color: "#160e26"

                                Image {
                                    anchors.fill: parent
                                    source: lockRoot.avatarPath
                                    fillMode: Image.PreserveAspectCrop
                                    smooth: true
                                }
                            }
                        }

                        // Nome do Usuário (paulo@hyprland)
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "paulo@hyprland"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 16
                            font.bold: true
                            color: "#ffffff"
                        }

                        // Campo de Senha com borda neon Rosa → Ciano + cadeado à direita
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 42
                            radius: 10
                            color: "#b00c0716"
                            border.color: lockRoot.hasError
                                          ? "#ff003c"
                                          : (passInput.activeFocus ? "#00f5ff" : "#ff2e97")
                            border.width: 2

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 14
                                anchors.rightMargin: 12
                                spacing: 8

                                TextInput {
                                    id: passInput
                                    Layout.fillWidth: true
                                    echoMode: TextInput.Password
                                    passwordCharacter: "•"
                                    font.family: CyberTheme.fontFamily
                                    font.pixelSize: 14
                                    font.letterSpacing: 2
                                    color: "#ffffff"
                                    selectionColor: CyberTheme.crimson
                                    enabled: !lockRoot.authenticating
                                    text: lockRoot.passwordBuffer
                                    focus: true

                                    Component.onCompleted: forceActiveFocus()

                                    onTextEdited: {
                                        lockRoot.passwordBuffer = text
                                        if (lockRoot.hasError) {
                                            lockRoot.hasError = false
                                            lockRoot.statusText = ""
                                        }
                                    }

                                    Keys.onReturnPressed: lockRoot.submitPassword()
                                    Keys.onEnterPressed: lockRoot.submitPassword()
                                    Keys.onEscapePressed: {
                                        lockRoot.passwordBuffer = ""
                                        lockRoot.hasError = false
                                        lockRoot.statusText = ""
                                    }

                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        text: "Digite a senha..."
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 13
                                        color: "#cbd5e1"
                                        opacity: 0.72
                                        visible: passInput.text.length === 0
                                    }
                                }

                                // Ícone de cadeado clicável para enviar
                                Text {
                                    text: lockRoot.authenticating ? "󰦖" : "󰌾"
                                    font.family: CyberTheme.fontFamily
                                    font.pixelSize: 17
                                    color: lockRoot.hasError ? "#ff003c" : "#ff6ec7"

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: lockRoot.submitPassword()
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Mensagem de status/erro discreta abaixo do card
            Text {
                visible: lockRoot.statusText.length > 0
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: loginCardHolder.bottom
                anchors.topMargin: 10
                text: lockRoot.statusText
                font.family: CyberTheme.fontFamily
                font.pixelSize: 12
                font.bold: true
                color: lockRoot.hasError ? "#ff6ec7" : "#00f5ff"
            }

            // Pílula de mídia discreta no canto inferior esquerdo (se houver música tocando)
            Rectangle {
                visible: surface.activePlayer !== null && surface.activePlayer.trackTitle !== ""
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.margins: 24
                height: 32
                implicitWidth: Math.min(340, mediaRow.implicitWidth + 22)
                radius: 16
                color: "#990c0716"
                border.color: CyberTheme.viceCyan
                border.width: 1

                RowLayout {
                    id: mediaRow
                    anchors.centerIn: parent
                    spacing: 8
                    Text {
                        text: "󰎈"
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 13
                        color: CyberTheme.crimsonBright
                    }
                    Text {
                        text: surface.activePlayer ? (surface.activePlayer.trackTitle + (surface.activePlayer.trackArtist ? (" — " + surface.activePlayer.trackArtist) : "")) : ""
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 11
                        color: "#ffffff"
                        elide: Text.ElideRight
                        Layout.maximumWidth: 290
                    }
                }
            }
        }
    }
}

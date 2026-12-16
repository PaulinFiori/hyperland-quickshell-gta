import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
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
    property bool loginExpanded: false

    // Recolhe o card de volta para o modo minimalista após 10s sem digitar nada
    Timer {
        id: autoCollapseTimer
        interval: 10000
        repeat: false
        onTriggered: {
            if (lockRoot.passwordBuffer.length === 0 && !lockRoot.authenticating) {
                lockRoot.loginExpanded = false
                lockRoot.hasError = false
                lockRoot.statusText = ""
            }
        }
    }

    function expandLogin() {
        if (!lockRoot.isLocked) return
        lockRoot.loginExpanded = true
        autoCollapseTimer.restart()
    }

    // Wallpaper atual do workspace (resolvido via symlink do wallpaperctl)
    readonly property string fallbackBgImage: "file:///home/paulo/Pictures/Wallpapers/anime-citypop-sunset.jpg"
    property string lockBgImage: fallbackBgImage
    readonly property string avatarPath: "file:///home/paulo/.config/quickshell/assets/vice-avatar.png"
    readonly property string avatarGif: "file:///home/paulo/.config/quickshell/assets/vice-avatar.gif"

    Process {
        id: wallpaperProc
        command: ["readlink", "-f", "/home/paulo/.config/hypr/current-wallpaper"]
        stdout: SplitParser {
            onRead: data => {
                var p = data.trim()
                if (p.length > 0) {
                    lockRoot.lockBgImage = "file://" + p
                }
            }
        }
    }

    Component.onCompleted: wallpaperProc.running = true

    readonly property var dayNames: [
        "domingo", "segunda-feira", "terça-feira", "quarta-feira",
        "quinta-feira", "sexta-feira", "sábado"
    ]
    readonly property var monthNames: [
        "janeiro", "fevereiro", "março", "abril", "maio", "junho",
        "julho", "agosto", "setembro", "outubro", "novembro", "dezembro"
    ]

    function lock() {
        if (isLocked) return

        launcherWindow.close()
        dashboardWindow.close()
        volumePopup.close()
        notificationPopup.close()
        mediaPopup.close()
        screenshotOverlay.close()
        settingsPopup.close()
        updatesPopup.close()
        bluetoothPopup.close()
        weaponWheel.close()
        cheatSheetPopup.close()
        notifManager.setLocked(true)

        passwordBuffer = ""
        statusText = ""
        hasError = false
        authenticating = false
        failedAttempts = 0
        loginExpanded = false
        autoCollapseTimer.stop()
        if (!wallpaperProc.running) wallpaperProc.running = true
        isLocked = true
    }

    function unlock() {
        autoCollapseTimer.stop()
        loginExpanded = false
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

            // Wallpaper atual do workspace com efeito vidro fosco (blur suave + vinheta)
            Image {
                id: bgSource
                anchors.fill: parent
                source: lockRoot.lockBgImage
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: true
                visible: false
            }

            MultiEffect {
                anchors.fill: parent
                source: bgSource
                blurEnabled: true
                blurMax: 32
                blur: 0.42
                saturation: 0.08
                brightness: -0.06
            }

            // Vinheta suave nas bordas para destacar o relógio e o card
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#480c0716" }
                    GradientStop { position: 0.45; color: "#120c0716" }
                    GradientStop { position: 1.0; color: "#680c0716" }
                }
            }

            // Captura cliques no fundo para expandir o login e focar o campo de senha
            MouseArea {
                anchors.fill: parent
                onClicked: {
                    lockRoot.expandLogin()
                    passInput.forceActiveFocus()
                }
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
            // CARD CENTRAL INFERIOR DE LOGIN (Minimalista quando ocioso → Expande ao digitar/clicar)
            // =========================================================================
            Item {
                id: loginCardHolder
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 64
                width: lockRoot.loginExpanded ? 380 : 180
                height: lockRoot.loginExpanded ? 216 : 124

                Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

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

                    // Borda gradiente Rosa → Ciano nativa (só aparece ao expandir)
                    Rectangle {
                        anchors.fill: parent
                        radius: 16
                        opacity: lockRoot.loginExpanded ? 1.0 : 0.0
                        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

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
                        anchors.margins: lockRoot.loginExpanded ? 22 : 8
                        spacing: lockRoot.loginExpanded ? 12 : 8

                        // Avatar Circular com anel gradiente Rosa → Ciano
                        Item {
                            Layout.alignment: Qt.AlignHCenter
                            width: lockRoot.loginExpanded ? 86 : 76
                            height: lockRoot.loginExpanded ? 86 : 76
                            Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                            Behavior on height { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                            Rectangle {
                                anchors.fill: parent
                                radius: width / 2
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: "#ff2e97" }
                                    GradientStop { position: 1.0; color: "#00f5ff" }
                                }
                            }

                            ClippingRectangle {
                                anchors.fill: parent
                                anchors.margins: 3
                                radius: width / 2
                                color: "#160e26"

                                Image {
                                    anchors.fill: parent
                                    source: lockRoot.avatarPath
                                    fillMode: Image.PreserveAspectCrop
                                    smooth: true
                                }

                                AnimatedImage {
                                    anchors.fill: parent
                                    source: lockRoot.avatarGif
                                    fillMode: Image.PreserveAspectCrop
                                    playing: lockRoot.isLocked
                                    cache: false
                                    smooth: true
                                }
                            }
                        }

                        // Nome do Usuário com sombra suave (legível mesmo sem o fundo do card)
                        Item {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: userNameTxt.implicitWidth
                            Layout.preferredHeight: userNameTxt.implicitHeight

                            Text {
                                x: 1
                                y: 2
                                text: "Paulo"
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 16
                                font.bold: true
                                color: "#aa000000"
                            }

                            Text {
                                id: userNameTxt
                                text: "Paulo"
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 16
                                font.bold: true
                                color: "#ffffff"
                            }
                        }

                        // Campo de Senha com borda neon Rosa → Ciano (expande ao começar a digitar ou clicar)
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: lockRoot.loginExpanded ? 42 : 0
                            opacity: lockRoot.loginExpanded ? 1.0 : 0.0
                            clip: true
                            radius: 10
                            color: "#b00c0716"
                            border.color: lockRoot.hasError
                                          ? "#ff003c"
                                          : (passInput.activeFocus ? "#00f5ff" : "#ff2e97")
                            border.width: lockRoot.loginExpanded ? 2 : 0

                            Behavior on Layout.preferredHeight { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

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
                                        if (text.length > 0) {
                                            lockRoot.expandLogin()
                                        } else {
                                            autoCollapseTimer.restart()
                                        }
                                        if (lockRoot.hasError) {
                                            lockRoot.hasError = false
                                            lockRoot.statusText = ""
                                        }
                                    }

                                    Keys.onReturnPressed: {
                                        if (!lockRoot.loginExpanded) lockRoot.expandLogin()
                                        else lockRoot.submitPassword()
                                    }
                                    Keys.onEnterPressed: {
                                        if (!lockRoot.loginExpanded) lockRoot.expandLogin()
                                        else lockRoot.submitPassword()
                                    }
                                    Keys.onEscapePressed: {
                                        lockRoot.passwordBuffer = ""
                                        lockRoot.hasError = false
                                        lockRoot.statusText = ""
                                        lockRoot.loginExpanded = false
                                        autoCollapseTimer.stop()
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

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Wayland
import Quickshell.Services.Mpris

PanelWindow {
    id: mediaPopup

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

    property int selectedIndex: 0

    readonly property var playersList: Mpris.players ? Mpris.players.values : []
    readonly property var activePlayer: {
        if (!playersList || playersList.length === 0) return null
        var idx = Math.min(selectedIndex, playersList.length - 1)
        return playersList[idx]
    }

    function toggle(targetScreen) {
        if (visible && (!targetScreen || screen === targetScreen)) {
            close()
            return
        }
        showOn(targetScreen)
    }

    function showOn(targetScreen) {
        closeTimer.stop()
        if (playersList.length === 0) return
        if (targetScreen) {
            screen = targetScreen
        }
        visible = true
        mediaFocusCatcher.forceActiveFocus()
    }

    function keepOpen() {
        closeTimer.stop()
    }

    function scheduleClose() {
        closeTimer.restart()
    }

    function close() {
        closeTimer.stop()
        visible = false
    }

    function formatTime(seconds) {
        if (!seconds || isNaN(seconds) || seconds < 0) return "0:00"
        var total = Math.floor(seconds)
        var mins = Math.floor(total / 60)
        var secs = total % 60
        return mins + ":" + (secs < 10 ? "0" + secs : secs)
    }

    // Fecha suavemente após 300ms se o mouse sair tanto da barra quanto do card
    Timer {
        id: closeTimer
        interval: 300
        repeat: false
        onTriggered: mediaPopup.visible = false
    }

    // Atualiza a barra de progresso ao vivo enquanto o popup estiver visível
    Timer {
        interval: 500
        running: mediaPopup.visible && mediaPopup.activePlayer !== null && mediaPopup.activePlayer.playbackState === MprisPlaybackState.Playing
        repeat: true
        onTriggered: {
            if (mediaPopup.activePlayer) {
                mediaPopup.activePlayer.positionChanged()
            }
        }
    }

    FocusScope {
        id: mediaFocusCatcher
        anchors.fill: parent
        Keys.onEscapePressed: mediaPopup.close()

        // Clique fora fecha o card de mídia
        MouseArea {
            anchors.fill: parent
            onClicked: mediaPopup.close()
        }

        // Borda Gradiente Vice City (#FF4D8D -> #00F0FF) ancorada abaixo da pílula de mídia no topo
        Rectangle {
            width: 318
            height: 404
            anchors.top: parent.top
            anchors.topMargin: 56
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.horizontalCenterOffset: 185
            radius: 16
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "#FF4D8D" }
                GradientStop { position: 1.0; color: "#00F0FF" }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: {}
            }

            // Card Principal com Fundo da Capa
            ClippingRectangle {
                id: cardRoot
                anchors.fill: parent
                anchors.margins: 2
                radius: 14
                color: "#f20e0a18"

        // Fundo ambiente sutil usando a própria capa do álbum escurecida
        Image {
            anchors.fill: parent
            source: mediaPopup.activePlayer && mediaPopup.activePlayer.trackArtUrl
                    ? mediaPopup.activePlayer.trackArtUrl
                    : ""
            fillMode: Image.PreserveAspectCrop
            opacity: 0.22
            visible: source !== ""
        }

        // Gradiente escuro por cima da capa para garantir leitura perfeita
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#cc0a0b10" }
                GradientStop { position: 0.5; color: "#a80a0b10" }
                GradientStop { position: 1.0; color: "#ec0a0b10" }
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            // ==========================================
            // 1. SELETOR DE PLAYERS ATIVOS (Ícones + Nome)
            // ==========================================
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4

                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 8

                    Repeater {
                        model: mediaPopup.playersList

                        Rectangle {
                            id: pBtn
                            required property var modelData
                            required property int index

                            width: 30
                            height: 30
                            radius: 8
                            color: mediaPopup.selectedIndex === index
                                   ? "#40ff003c"
                                   : (pMouse.containsMouse ? "#28ffffff" : "transparent")
                            border.color: mediaPopup.selectedIndex === index ? CyberTheme.crimsonBright : "transparent"
                            border.width: 1

                            readonly property string appIconPath: {
                                var d = modelData && modelData.desktopEntry ? modelData.desktopEntry : ""
                                if (d) {
                                    var resolved = Quickshell.iconPath(d, true)
                                    if (resolved !== "") return resolved
                                }
                                var idLower = modelData && modelData.identity ? modelData.identity.toLowerCase() : ""
                                if (idLower.indexOf("spotify") !== -1) return Quickshell.iconPath("spotify", true)
                                if (idLower.indexOf("chrome") !== -1) return Quickshell.iconPath("google-chrome", true)
                                if (idLower.indexOf("firefox") !== -1) return Quickshell.iconPath("firefox", true)
                                if (idLower.indexOf("vlc") !== -1) return Quickshell.iconPath("vlc", true)
                                return ""
                            }

                            IconImage {
                                anchors.centerIn: parent
                                width: 20
                                height: 20
                                source: pBtn.appIconPath
                                visible: source !== ""
                            }

                            Text {
                                anchors.centerIn: parent
                                text: "󰎈"
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 15
                                color: CyberTheme.crimsonBright
                                visible: pBtn.appIconPath === ""
                            }

                            MouseArea {
                                id: pMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: mediaPopup.selectedIndex = pBtn.index
                            }
                        }
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: mediaPopup.activePlayer ? (mediaPopup.activePlayer.identity || "Player") : "Sem Player"
                    font.family: CyberTheme.fontFamily
                    font.pixelSize: 11
                    color: CyberTheme.textDim
                }
            }

            // ==========================================
            // 2. CAPA QUADRADA DO ÁLBUM COM GESTO DE ARRASTE (ESQ = ANTERIOR | DIR = PRÓXIMA)
            // ==========================================
            Item {
                id: albumDragZone
                Layout.fillWidth: true
                Layout.preferredHeight: 176

                property real dragOffset: 0
                property bool isDragging: false
                readonly property int swipeThreshold: 40

                Behavior on dragOffset {
                    enabled: !albumDragZone.isDragging
                    NumberAnimation { duration: 220; easing.type: Easing.OutBack }
                }

                // Indicador visual "Anterior" (aparece ao arrastar para a esquerda)
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: parent.right
                    anchors.rightMargin: 6
                    height: 28
                    implicitWidth: prevHintTxt.implicitWidth + 14
                    radius: 8
                    color: "#e6ff003c"
                    opacity: albumDragZone.dragOffset <= -24 ? Math.min(1.0, Math.abs(albumDragZone.dragOffset) / 45.0) : 0
                    visible: opacity > 0.05
                    z: 2

                    Text {
                        id: prevHintTxt
                        anchors.centerIn: parent
                        text: "󰒮 Anterior"
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 10
                        font.bold: true
                        color: "#ffffff"
                    }
                }

                // Indicador visual "Próxima" (aparece ao arrastar para a direita)
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: 6
                    height: 28
                    implicitWidth: nextHintTxt.implicitWidth + 14
                    radius: 8
                    color: "#e6ff003c"
                    opacity: albumDragZone.dragOffset >= 24 ? Math.min(1.0, albumDragZone.dragOffset / 45.0) : 0
                    visible: opacity > 0.05
                    z: 2

                    Text {
                        id: nextHintTxt
                        anchors.centerIn: parent
                        text: "Próxima 󰒭"
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 10
                        font.bold: true
                        color: "#ffffff"
                    }
                }

                ClippingRectangle {
                    id: albumArtCard
                    anchors.centerIn: parent
                    width: 176
                    height: 176
                    radius: 10
                    color: "#141620"
                    border.color: Math.abs(albumDragZone.dragOffset) >= albumDragZone.swipeThreshold
                                  ? CyberTheme.crimsonBright
                                  : CyberTheme.borderDim
                    border.width: Math.abs(albumDragZone.dragOffset) >= albumDragZone.swipeThreshold ? 2 : 1

                    transform: [
                        Translate { x: albumDragZone.dragOffset },
                        Rotation {
                            origin.x: albumArtCard.width / 2
                            origin.y: albumArtCard.height / 2
                            angle: albumDragZone.dragOffset * 0.08
                        }
                    ]

                    Image {
                        anchors.fill: parent
                        source: mediaPopup.activePlayer && mediaPopup.activePlayer.trackArtUrl
                                ? mediaPopup.activePlayer.trackArtUrl
                                : ""
                        fillMode: Image.PreserveAspectCrop
                        visible: source !== ""
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "󰎆"
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 54
                        color: CyberTheme.crimsonBright
                        visible: !mediaPopup.activePlayer || !mediaPopup.activePlayer.trackArtUrl
                    }
                }

                MouseArea {
                    id: swipeMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    property real startX: 0

                    onPressed: mouse => {
                        mediaPopup.keepOpen()
                        albumDragZone.isDragging = true
                        startX = mouse.x
                        albumDragZone.dragOffset = 0
                    }

                    onPositionChanged: mouse => {
                        if (pressed) {
                            mediaPopup.keepOpen()
                            var dx = mouse.x - startX
                            albumDragZone.dragOffset = Math.max(-70, Math.min(70, dx))
                        }
                    }

                    onReleased: {
                        if (albumDragZone.dragOffset >= albumDragZone.swipeThreshold) {
                            if (mediaPopup.activePlayer) mediaPopup.activePlayer.next()
                        } else if (albumDragZone.dragOffset <= -albumDragZone.swipeThreshold) {
                            if (mediaPopup.activePlayer) mediaPopup.activePlayer.previous()
                        }
                        albumDragZone.isDragging = false
                        albumDragZone.dragOffset = 0
                    }

                    onCanceled: {
                        albumDragZone.isDragging = false
                        albumDragZone.dragOffset = 0
                    }
                }
            }

            // ==========================================
            // 3. TÍTULO, ÁLBUM E ARTISTA
            // ==========================================
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: mediaPopup.activePlayer ? (mediaPopup.activePlayer.trackTitle || "Sem título") : "Nenhuma mídia"
                    font.family: CyberTheme.fontFamily
                    font.pixelSize: 13
                    font.bold: true
                    color: "#ffffff"
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: mediaPopup.activePlayer && mediaPopup.activePlayer.trackAlbum ? mediaPopup.activePlayer.trackAlbum : ""
                    font.family: CyberTheme.fontFamily
                    font.pixelSize: 11
                    color: CyberTheme.textDim
                    elide: Text.ElideRight
                    visible: text !== ""
                }

                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: mediaPopup.activePlayer ? (mediaPopup.activePlayer.trackArtist || "") : ""
                    font.family: CyberTheme.fontFamily
                    font.pixelSize: 11
                    color: CyberTheme.crimsonBright
                    elide: Text.ElideRight
                    visible: text !== ""
                }
            }

            // ==========================================
            // 4. CONTROLES COMPLETOS (Loop | Prev | Play/Pause | Next | Shuffle)
            // ==========================================
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 16

                // Loop
                Text {
                    readonly property int lState: mediaPopup.activePlayer ? mediaPopup.activePlayer.loopState : MprisLoopState.None
                    text: lState === MprisLoopState.Track ? "󰑘" : "󰑖"
                    font.family: CyberTheme.fontFamily
                    font.pixelSize: 17
                    color: lState !== MprisLoopState.None
                           ? CyberTheme.crimsonBright
                           : (loopMouse.containsMouse ? "#ffffff" : CyberTheme.textDim)
                    opacity: mediaPopup.activePlayer && mediaPopup.activePlayer.loopSupported ? 1.0 : 0.4

                    MouseArea {
                        id: loopMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            var p = mediaPopup.activePlayer
                            if (p && p.canControl && p.loopSupported) {
                                if (p.loopState === MprisLoopState.None) p.loopState = MprisLoopState.Playlist
                                else if (p.loopState === MprisLoopState.Playlist) p.loopState = MprisLoopState.Track
                                else p.loopState = MprisLoopState.None
                            }
                        }
                    }
                }

                // Anterior
                Text {
                    text: "󰒮"
                    font.family: CyberTheme.fontFamily
                    font.pixelSize: 22
                    color: prevMouse.containsMouse ? "#ffffff" : CyberTheme.text
                    MouseArea {
                        id: prevMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (mediaPopup.activePlayer) mediaPopup.activePlayer.previous()
                    }
                }

                // Play / Pause em destaque
                Rectangle {
                    width: 40
                    height: 40
                    radius: 20
                    color: playPauseMouse.containsMouse ? CyberTheme.crimsonBright : CyberTheme.crimson

                    Text {
                        anchors.centerIn: parent
                        text: mediaPopup.activePlayer && mediaPopup.activePlayer.playbackState === MprisPlaybackState.Playing ? "󰏤" : "󰐊"
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 20
                        color: "#ffffff"
                    }

                    MouseArea {
                        id: playPauseMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (mediaPopup.activePlayer) mediaPopup.activePlayer.togglePlaying()
                    }
                }

                // Próxima
                Text {
                    text: "󰒭"
                    font.family: CyberTheme.fontFamily
                    font.pixelSize: 22
                    color: nextMouse.containsMouse ? "#ffffff" : CyberTheme.text
                    MouseArea {
                        id: nextMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (mediaPopup.activePlayer) mediaPopup.activePlayer.next()
                    }
                }

                // Shuffle
                Text {
                    readonly property bool isShuffled: mediaPopup.activePlayer ? mediaPopup.activePlayer.shuffle : false
                    text: "󰒝"
                    font.family: CyberTheme.fontFamily
                    font.pixelSize: 17
                    color: isShuffled
                           ? CyberTheme.crimsonBright
                           : (shufMouse.containsMouse ? "#ffffff" : CyberTheme.textDim)
                    opacity: mediaPopup.activePlayer && mediaPopup.activePlayer.shuffleSupported ? 1.0 : 0.4

                    MouseArea {
                        id: shufMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            var p = mediaPopup.activePlayer
                            if (p && p.canControl && p.shuffleSupported) {
                                p.shuffle = !p.shuffle
                            }
                        }
                    }
                }
            }

            // ==========================================
            // 5. BARRA DE PROGRESSO / SEEK COM TEMPO
            // ==========================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                readonly property real pos: mediaPopup.activePlayer ? mediaPopup.activePlayer.position : 0
                readonly property real len: mediaPopup.activePlayer ? mediaPopup.activePlayer.length : 0
                readonly property real ratio: len > 0 ? Math.max(0, Math.min(1, pos / len)) : 0

                Text {
                    text: mediaPopup.formatTime(parent.pos)
                    font.family: CyberTheme.fontFamily
                    font.pixelSize: 10
                    color: CyberTheme.textDim
                }

                Item {
                    id: seekBar
                    Layout.fillWidth: true
                    height: 18

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 4
                        radius: 2
                        color: "#30ffffff"

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            width: parent.width * seekBar.parent.ratio
                            height: parent.height
                            radius: 2
                            color: CyberTheme.crimsonBright
                        }
                    }

                    Rectangle {
                        width: 11
                        height: 11
                        radius: 6
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.max(0, Math.min(parent.width - width, seekBar.parent.ratio * parent.width - width / 2))
                        color: "#ffffff"
                        border.color: CyberTheme.crimsonBright
                        border.width: 2
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor

                        function seekTo(mouseX) {
                            var p = mediaPopup.activePlayer
                            if (p && p.canSeek && p.positionSupported && p.length > 0) {
                                var r = Math.max(0, Math.min(1, mouseX / width))
                                p.position = r * p.length
                            }
                        }

                        onPressed: mouse => seekTo(mouse.x)
                        onPositionChanged: mouse => {
                            if (pressed) seekTo(mouse.x)
                        }
                    }
                }

                Text {
                    text: mediaPopup.formatTime(parent.len)
                    font.family: CyberTheme.fontFamily
                    font.pixelSize: 10
                    color: CyberTheme.textDim
                }
            }
        }
            }
        }
    }
}

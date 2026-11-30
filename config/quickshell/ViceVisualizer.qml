import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Mpris

PanelWindow {
    id: vizRoot

    property var modelData
    screen: modelData

    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        bottom: true
    }

    margins {
        bottom: 14
    }

    implicitWidth: 460
    implicitHeight: 96
    color: "transparent"

    readonly property var activePlayer: Mpris.players.values.length > 0 ? Mpris.players.values[0] : null
    readonly property bool isPlaying: activePlayer !== null && activePlayer.playbackState === MprisPlaybackState.Playing

    // Fica visível quando há mídia ativa (fica na camada Bottom, atrás das janelas abertas!)
    visible: activePlayer !== null && activePlayer.trackTitle !== ""

    Item {
        anchors.fill: parent

        // Moldura glassmorphism Vice City com borda gradiente Rosa → Ciano (1.5px)
        Canvas {
            anchors.fill: parent
            onPaint: {
                var ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)
                var r = 12, x = 1.25, y = 1.25, w = width - 2.5, h = height - 2.5

                ctx.beginPath()
                ctx.moveTo(x + r, y)
                ctx.lineTo(x + w - r, y)
                ctx.quadraticCurveTo(x + w, y, x + w, y + r)
                ctx.lineTo(x + w, y + h - r)
                ctx.quadraticCurveTo(x + w, y + h, x + w - r, y + h)
                ctx.lineTo(x + r, y + h)
                ctx.quadraticCurveTo(x, y + h, x, y + h - r)
                ctx.lineTo(x, y + r)
                ctx.quadraticCurveTo(x, y, x + r, y)
                ctx.closePath()

                ctx.fillStyle = "rgba(14, 10, 24, 0.78)"
                ctx.fill()

                var grad = ctx.createLinearGradient(0, 0, width, 0)
                grad.addColorStop(0.0, "#FF4D8D")
                grad.addColorStop(1.0, "#00F0FF")
                ctx.strokeStyle = grad
                ctx.lineWidth = 1.5
                ctx.stroke()
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            anchors.topMargin: 10
            anchors.bottomMargin: 10
            spacing: 6

            // Nome da música + artista centralizado (igual à referência)
            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: {
                    if (!vizRoot.activePlayer) return ""
                    var t = vizRoot.activePlayer.trackTitle || ""
                    var a = vizRoot.activePlayer.trackArtist ? (" - " + vizRoot.activePlayer.trackArtist) : ""
                    return t + a
                }
                font.family: CyberTheme.fontFamily
                font.pixelSize: 12
                font.bold: true
                color: "#f8fafc"
            }

            // Equalizador Neon Ciano & Rosa animado
            Canvas {
                id: eqCanvas
                Layout.fillWidth: true
                Layout.fillHeight: true

                property real phase: 0.0

                Timer {
                    interval: 55
                    running: vizRoot.visible && vizRoot.isPlaying
                    repeat: true
                    onTriggered: {
                        eqCanvas.phase += 0.28
                        eqCanvas.requestPaint()
                    }
                }

                onPaint: {
                    var ctx = getContext("2d")
                    ctx.clearRect(0, 0, width, height)
                    var bars = 42
                    var gap = 4
                    var bw = Math.max(3, (width - (bars - 1) * gap) / bars)

                    for (var i = 0; i < bars; i++) {
                        var norm = i / bars
                        var env = 0.35 + 0.65 * Math.sin(norm * Math.PI)
                        var energy = vizRoot.isPlaying
                            ? Math.abs(
                                Math.sin(i * 0.48 + phase) * 0.55 +
                                Math.cos(i * 1.15 - phase * 1.5) * 0.30 +
                                Math.sin(i * 2.1 + phase * 2.1) * 0.15
                              )
                            : 0.12
                        var bh = Math.max(4, height * energy * env)
                        var bx = i * (bw + gap)
                        var by = height - bh

                        // Alterna colunas entre Ciano (#00f5ff) e Rosa (#ff2e97) igual à referência
                        var isPink = (i % 3 === 1) || (i % 5 === 0)
                        var grad = ctx.createLinearGradient(bx, by, bx, height)
                        if (isPink) {
                            grad.addColorStop(0.0, "#ff6ec7")
                            grad.addColorStop(1.0, "#ff2e97")
                        } else {
                            grad.addColorStop(0.0, "#67f7ff")
                            grad.addColorStop(1.0, "#00d4ff")
                        }

                        ctx.fillStyle = grad
                        ctx.fillRect(bx, by, bw, bh)
                    }
                }
            }
        }

        // Clique para play/pause ou botão direito para próxima faixa
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => {
                if (!vizRoot.activePlayer) return
                if (mouse.button === Qt.RightButton) vizRoot.activePlayer.next()
                else vizRoot.activePlayer.togglePlaying()
            }
        }
    }
}

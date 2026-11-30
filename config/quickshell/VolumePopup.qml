import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pipewire
import Quickshell.Io

PanelWindow {
    id: volumePopup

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

    // Estado sincronizado de áudio (compartilhado com a Bar e SettingsPopup)
    property int volumePercent: 50
    property bool muted: false
    readonly property int maxPercent: 150
    property bool showOutputs: false

    // Nós PipeWire filtrados (Saídas e Streams de Apps)
    readonly property var outputSinks: {
        if (!Pipewire.nodes || !Pipewire.nodes.values) return []
        return Pipewire.nodes.values.filter(function(n) {
            return n && n.isSink && !n.isStream && n.audio !== null
        })
    }

    readonly property var appStreams: {
        if (!Pipewire.nodes || !Pipewire.nodes.values) return []
        return Pipewire.nodes.values.filter(function(n) {
            return n && n.isStream && !n.isSink && n.audio !== null
        })
    }

    // Vincula os nós PipeWire para leitura/escrita reativa de volume e mute
    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink].concat(volumePopup.appStreams).concat(volumePopup.outputSinks)
    }

    readonly property string volumeIcon: {
        if (muted || volumePercent === 0) return "󰝟"
        if (volumePercent < 35) return "󰕿"
        if (volumePercent < 70) return "󰖀"
        return "󰕾"
    }

    function refresh() {
        if (!queryProc.running) {
            queryProc.running = true
        }
    }

    function setVolume(pct) {
        var clamped = Math.max(0, Math.min(maxPercent, Math.round(pct)))
        volumePercent = clamped
        if (clamped > 0 && muted) {
            muted = false
            setProc.command = ["bash", "-c", "wpctl set-mute @DEFAULT_AUDIO_SINK@ 0 && wpctl set-volume @DEFAULT_AUDIO_SINK@ " + clamped + "%"]
        } else {
            setProc.command = ["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", clamped + "%"]
        }
        setProc.running = true
    }

    function stepVolume(delta) {
        setVolume(volumePercent + delta)
    }

    function toggleMute() {
        muted = !muted
        setProc.command = ["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]
        setProc.running = true
    }

    function toggle(targetScreen) {
        if (visible && (!targetScreen || screen === targetScreen)) {
            visible = false
            return
        }
        if (targetScreen) {
            screen = targetScreen
        }
        refresh()
        visible = true
        focusCatcher.forceActiveFocus()
    }

    function close() {
        visible = false
    }

    Timer {
        interval: 1500
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: volumePopup.refresh()
    }

    Process {
        id: queryProc
        command: ["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"]
        stdout: SplitParser {
            onRead: data => {
                var line = data.trim()
                if (!line) return
                var isMuted = line.indexOf("[MUTED]") !== -1
                var match = line.match(/Volume:\s*([0-9.]+)/)
                if (match) {
                    var pct = Math.round(parseFloat(match[1]) * 100)
                    if (!sliderArea.pressed) {
                        volumePopup.volumePercent = pct
                    }
                    volumePopup.muted = isMuted
                }
            }
        }
    }

    Process {
        id: setProc
    }

    FocusScope {
        id: focusCatcher
        anchors.fill: parent
        Keys.onEscapePressed: volumePopup.close()

        MouseArea {
            anchors.fill: parent
            onClicked: volumePopup.close()
        }

        // Card Expansível: Slider Master + Mixer por App + Seletor de Saída
        Rectangle {
            id: mixerCard
            width: 320
            height: Math.min(460, mixerCol.implicitHeight + 24)
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.rightMargin: 60
            anchors.topMargin: 56
            radius: 14
            color: "#f20a0b10"
            border.color: CyberTheme.crimson
            border.width: 2

            Behavior on height { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

            Rectangle {
                anchors.fill: parent
                anchors.margins: -3
                radius: 16
                color: "transparent"
                border.color: CyberTheme.borderDim
                border.width: 2
                z: -1
            }

            MouseArea {
                anchors.fill: parent
                onClicked: {}
                onWheel: wheel => volumePopup.stepVolume(wheel.angleDelta.y > 0 ? 5 : -5)
            }

            ColumnLayout {
                id: mixerCol
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 12
                spacing: 10

                // 1. SLIDER MASTER (0% – 100% Crimson | 100% – 150% Overdrive)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Rectangle {
                        width: 26; height: 26; radius: 6
                        color: muteMouse.containsMouse ? CyberTheme.bgCardHover : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: volumePopup.volumeIcon
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 16
                            color: volumePopup.muted ? CyberTheme.textMuted : CyberTheme.crimsonBright
                        }
                        MouseArea {
                            id: muteMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: volumePopup.toggleMute()
                        }
                    }

                    Item {
                        id: sliderTrackContainer
                        Layout.fillWidth: true
                        height: 24
                        readonly property real normalRatio: 100.0 / volumePopup.maxPercent
                        readonly property real currentRatio: Math.max(0, Math.min(1, volumePopup.volumePercent / volumePopup.maxPercent))

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 6; radius: 3
                            color: "#1e2230"

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                x: parent.width * sliderTrackContainer.normalRatio
                                width: parent.width * (1.0 - sliderTrackContainer.normalRatio)
                                height: parent.height; radius: 3
                                color: "#45f59e0b"
                            }

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                width: parent.width * Math.min(sliderTrackContainer.currentRatio, sliderTrackContainer.normalRatio)
                                height: parent.height; radius: 3
                                color: volumePopup.muted ? "#64748b" : CyberTheme.crimson
                            }

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                x: parent.width * sliderTrackContainer.normalRatio
                                width: Math.max(0, parent.width * (sliderTrackContainer.currentRatio - sliderTrackContainer.normalRatio))
                                height: parent.height; radius: 3
                                color: volumePopup.muted ? "#64748b" : "#f59e0b"
                                visible: sliderTrackContainer.currentRatio > sliderTrackContainer.normalRatio
                            }
                        }

                        Rectangle {
                            width: 14; height: 14; radius: 7
                            anchors.verticalCenter: parent.verticalCenter
                            x: Math.max(0, Math.min(parent.width - width, sliderTrackContainer.currentRatio * parent.width - width / 2))
                            color: "#ffffff"
                            border.color: volumePopup.muted ? "#64748b" : (volumePopup.volumePercent > 100 ? "#f59e0b" : CyberTheme.crimsonBright)
                            border.width: 2
                        }

                        MouseArea {
                            id: sliderArea
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            function updateFromMouse(mx) {
                                volumePopup.setVolume(Math.max(0, Math.min(1, mx / width)) * volumePopup.maxPercent)
                            }
                            onPressed: mouse => updateFromMouse(mouse.x)
                            onPositionChanged: mouse => { if (pressed) updateFromMouse(mouse.x) }
                            onWheel: wheel => volumePopup.stepVolume(wheel.angleDelta.y > 0 ? 5 : -5)
                        }
                    }

                    Text {
                        Layout.preferredWidth: 36
                        horizontalAlignment: Text.AlignRight
                        text: volumePopup.muted ? "MUTE" : (volumePopup.volumePercent + "%")
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                        color: volumePopup.muted ? CyberTheme.textMuted : (volumePopup.volumePercent > 100 ? "#f59e0b" : CyberTheme.text)
                    }

                    // Botão expandir saídas de áudio
                    Rectangle {
                        width: 24; height: 24; radius: 6
                        color: (volumePopup.showOutputs || outToggleMouse.containsMouse) ? CyberTheme.bgCardHover : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: volumePopup.showOutputs ? "󰅃" : "󰓃"
                            font.family: CyberTheme.fontFamily
                            font.pixelSize: 13
                            color: CyberTheme.crimsonBright
                        }
                        MouseArea {
                            id: outToggleMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: volumePopup.showOutputs = !volumePopup.showOutputs
                        }
                    }
                }

                // 2. SELETOR DE SAÍDAS DE ÁUDIO (Fone / Caixas / HDMI)
                ColumnLayout {
                    visible: volumePopup.showOutputs && volumePopup.outputSinks.length > 0
                    Layout.fillWidth: true
                    spacing: 4

                    Rectangle { Layout.fillWidth: true; height: 1; color: CyberTheme.borderDim }

                    Text {
                        text: "󰓃  Saída de Áudio"
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 10
                        font.bold: true
                        color: CyberTheme.crimsonBright
                    }

                    Repeater {
                        model: volumePopup.outputSinks

                        Rectangle {
                            id: sinkCard
                            required property var modelData
                            readonly property bool isDefault: Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.id === modelData.id
                            Layout.fillWidth: true
                            height: 28
                            radius: 6
                            color: isDefault ? "#28ff003c" : (sinkMouse.containsMouse ? CyberTheme.bgCardHover : CyberTheme.bgCard)
                            border.color: isDefault ? CyberTheme.crimsonBright : CyberTheme.borderDim
                            border.width: 1

                            Text {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                verticalAlignment: Text.AlignVCenter
                                text: (sinkCard.isDefault ? "● " : "○ ") + (sinkCard.modelData.description || sinkCard.modelData.nickname || sinkCard.modelData.name)
                                font.family: CyberTheme.fontFamily
                                font.pixelSize: 10
                                font.bold: sinkCard.isDefault
                                color: sinkCard.isDefault ? "#ffffff" : CyberTheme.textDim
                                elide: Text.ElideRight
                            }

                            MouseArea {
                                id: sinkMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Pipewire.preferredDefaultAudioSink = sinkCard.modelData
                                    volumePopup.refresh()
                                }
                            }
                        }
                    }
                }

                // 3. MIXER POR APLICATIVO (Streams PipeWire ativos)
                ColumnLayout {
                    visible: volumePopup.appStreams.length > 0
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle { Layout.fillWidth: true; height: 1; color: CyberTheme.borderDim }

                    Text {
                        text: "󰎈  Mixer por Aplicativo"
                        font.family: CyberTheme.fontFamily
                        font.pixelSize: 10
                        font.bold: true
                        color: CyberTheme.crimsonBright
                    }

                    Repeater {
                        model: volumePopup.appStreams

                        Rectangle {
                            id: streamRow
                            required property var modelData
                            readonly property real volVal: (modelData && modelData.audio && !isNaN(modelData.audio.volume)) ? modelData.audio.volume : 1.0
                            readonly property bool isStreamMuted: modelData && modelData.audio ? modelData.audio.muted : false

                            Layout.fillWidth: true
                            height: 44
                            radius: 8
                            color: CyberTheme.bgCard
                            border.color: CyberTheme.borderDim
                            border.width: 1

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                anchors.topMargin: 5
                                anchors.bottomMargin: 5
                                spacing: 3

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6
                                    Text {
                                        Layout.fillWidth: true
                                        text: streamRow.modelData.nickname || streamRow.modelData.name || "App"
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: "#ffffff"
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        text: streamRow.isStreamMuted ? "MUTE" : (Math.round(streamRow.volVal * 100) + "%")
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 10
                                        color: streamRow.isStreamMuted ? CyberTheme.textMuted : CyberTheme.crimsonBright
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Text {
                                        text: streamRow.isStreamMuted ? "󰝟" : "󰕾"
                                        font.family: CyberTheme.fontFamily
                                        font.pixelSize: 12
                                        color: streamRow.isStreamMuted ? CyberTheme.textMuted : CyberTheme.textDim
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (streamRow.modelData && streamRow.modelData.audio) {
                                                    streamRow.modelData.audio.muted = !streamRow.modelData.audio.muted
                                                }
                                            }
                                        }
                                    }

                                    Item {
                                        Layout.fillWidth: true
                                        height: 14
                                        readonly property real r: Math.max(0, Math.min(1, streamRow.volVal / 1.5))

                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            height: 4; radius: 2
                                            color: "#1e2230"
                                            Rectangle {
                                                anchors.verticalCenter: parent.verticalCenter
                                                anchors.left: parent.left
                                                width: parent.width * parent.parent.r
                                                height: parent.height; radius: 2
                                                color: streamRow.isStreamMuted ? "#64748b" : CyberTheme.crimsonBright
                                            }
                                        }

                                        Rectangle {
                                            width: 10; height: 10; radius: 5
                                            anchors.verticalCenter: parent.verticalCenter
                                            x: Math.max(0, Math.min(parent.width - width, parent.r * parent.width - width / 2))
                                            color: "#ffffff"
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            function setStreamVol(mx) {
                                                if (streamRow.modelData && streamRow.modelData.audio) {
                                                    streamRow.modelData.audio.volume = Math.max(0, Math.min(1.5, (mx / width) * 1.5))
                                                    if (streamRow.modelData.audio.muted) streamRow.modelData.audio.muted = false
                                                }
                                            }
                                            onPressed: mouse => setStreamVol(mouse.x)
                                            onPositionChanged: mouse => { if (pressed) setStreamVol(mouse.x) }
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
}

//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

ShellRoot {
    id: root

    // Estado global sincronizado do Modo Café (IdleInhibitor)
    property bool caffeineActive: false

    // Sincroniza workspaces e janelas no boot (corrige apps rápidos como Nautilus abrindo antes do socket do Quickshell)
    property int _startupSyncTicks: 0
    Timer {
        id: startupHyprSync
        interval: 1200
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            Hyprland.refreshWorkspaces()
            Hyprland.refreshToplevels()
            root._startupSyncTicks++
            if (root._startupSyncTicks >= 5) {
                startupHyprSync.stop()
            }
        }
    }

    // Servidor Nativo de Notificações (Quickshell.Services.Notifications)
    NotificationManager {
        id: notifManager
    }

    // Popups Flutuantes (Toasts) no Canto Superior Direito
    NotificationToasts {}

    // Barra instanciada em cada monitor conectado
    Variants {
        model: Quickshell.screens

        Bar {}
    }

    // Efeito de Fumaça Neon Vice City (click-through) ao abrir/fechar/mover janelas
    Variants {
        model: Quickshell.screens

        SmokeFxOverlay {}
    }

    // Janela do Menu de Aplicativos / Comandos / Carrossel de Wallpapers
    AppLauncher {
        id: launcherWindow
    }

    // Painel Bento de Calendário, Dashboard e Performance
    CalendarDashboard {
        id: dashboardWindow
    }

    // Slider Flutuante de Volume
    VolumePopup {
        id: volumePopup
    }

    // Popup de Mídia ao passar o mouse (com gesto de arraste)
    MediaPopup {
        id: mediaPopup
    }

    // Painel Central de Notificações
    NotificationPopup {
        id: notificationPopup
    }

    // Overlay de Captura de Tela com ScreencopyView
    ScreenshotOverlay {
        id: screenshotOverlay
    }

    // Painel de Configurações Rápidas
    SettingsPopup {
        id: settingsPopup
    }

    // Janela Completa de Configurações (Estilo Ubuntu Settings no Quickshell)
    SettingsWindow {
        id: settingsWindow
    }

    // Painel de Pré-visualização de Atualizações (APT + Snap + Antigravity App)
    UpdatesPopup {
        id: updatesPopup
    }

    // Cheat Sheet Visual de Atalhos
    CheatSheetPopup {
        id: cheatSheetPopup
    }

    // Tela de Bloqueio Nativa (WlSessionLock + PAM)
    CyberLock {
        id: cyberLock
    }

    // OSD Flutuante de Volume e Brilho
    OsdPopup {
        id: osdPopup
    }

    // Histórico Visual de Clipboard (com preview de imagens)
    ClipboardPopup {
        id: clipboardPopup
    }

    // Gerenciador Nativo de Wi-Fi
    WifiPopup {
        id: wifiPopup
    }

    // Gerenciador Nativo de Bluetooth
    BluetoothPopup {
        id: bluetoothPopup
    }

    // Menu Radial estilo GTA Weapon Wheel (Vice City)
    WeaponWheelPopup {
        id: weaponWheel
    }

    // Carrossel Inclinado de Wallpapers (Estilo Paralelogramo Vice City)
    WallpaperCarouselPopup {
        id: wallpaperCarousel
    }

    // Menu de Energia Nativo Cyberpunk
    PowerMenuPopup {
        id: powerMenuPopup
    }

    // Overview Visual de Janelas ao Vivo (Mission Control com ScreencopyView)
    WindowOverviewPopup {
        id: windowOverview
    }

    // Preview ao Vivo dos Workspaces ao passar o mouse na barra
    WorkspacePreviewPopup {
        id: wsPreview
    }

    // =====================================================
    // HANDLERS IPC PARA HYPRLAND / SCRIPTS
    // =====================================================
    IpcHandler {
        target: "launcher"
        function toggle() { launcherWindow.toggle() }
        function open() { launcherWindow.openApps() }
        function wallpapers() { wallpaperCarousel.toggle() }
        function close() { launcherWindow.close() }
    }

    IpcHandler {
        target: "updates"
        function toggle() { updatesPopup.toggle() }
        function open() { updatesPopup.open() }
        function close() { updatesPopup.close() }
    }

    IpcHandler {
        target: "wallpapers"
        function toggle() { wallpaperCarousel.toggle() }
        function close() { wallpaperCarousel.close() }
    }

    IpcHandler {
        target: "dashboard"
        function toggle() { dashboardWindow.toggle() }
        function open() { dashboardWindow.visible = true }
        function close() { dashboardWindow.close() }
    }

    IpcHandler {
        target: "volume"
        function toggle() { volumePopup.toggle() }
        function close() { volumePopup.close() }
    }

    IpcHandler {
        target: "media"
        function close() { mediaPopup.close() }
    }

    IpcHandler {
        target: "notifications"
        function toggle() { notificationPopup.toggle() }
        function close() { notificationPopup.close() }
        function setLocked(locked: bool) { notifManager.setLocked(locked) }
    }

    IpcHandler {
        target: "screenshot"
        function open() { screenshotOverlay.open() }
        function close() { screenshotOverlay.close() }
    }

    IpcHandler {
        target: "settings"
        function toggle() { settingsPopup.toggle() }
        function close() { settingsPopup.close() }
    }

    IpcHandler {
        target: "settingswindow"
        function toggle() { settingsWindow.toggle() }
        function close() { settingsWindow.close() }
    }

    IpcHandler {
        target: "cheatsheet"
        function toggle() { cheatSheetPopup.toggle() }
        function close() { cheatSheetPopup.close() }
    }

    IpcHandler {
        target: "lock"
        function lock() { cyberLock.lock() }
    }

    IpcHandler {
        target: "osd"
        function display(kind: string, value: int, muted: bool) {
            osdPopup.show(kind, value, muted)
        }
    }

    IpcHandler {
        target: "clipboard"
        function toggle() { clipboardPopup.toggle() }
        function close() { clipboardPopup.close() }
    }

    IpcHandler {
        target: "wifi"
        function toggle() { wifiPopup.toggle() }
        function close() { wifiPopup.close() }
    }

    IpcHandler {
        target: "bluetooth"
        function toggle() { bluetoothPopup.toggle() }
        function close() { bluetoothPopup.close() }
    }

    IpcHandler {
        target: "wheel"
        function toggle() { weaponWheel.toggle() }
        function close() { weaponWheel.close() }
    }

    IpcHandler {
        target: "powermenu"
        function toggle() { powerMenuPopup.toggle() }
        function close() { powerMenuPopup.close() }
    }

    IpcHandler {
        target: "overview"
        function toggle() { windowOverview.toggle() }
        function close() { windowOverview.close() }
    }

    // Atalho Global do Hyprland registrado diretamente no compositor
    GlobalShortcut {
        name: "toggleLauncher"
        description: "Abrir/Fechar CyberLauncher"
        onPressed: launcherWindow.toggle()
    }
}

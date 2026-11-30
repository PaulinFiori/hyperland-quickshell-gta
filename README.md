# 🌴 Hyprland + Quickshell — GTA VI / Vice City Desktop

Dotfiles completos de um ambiente **Hyprland** 100% unificado em **Quickshell (v0.3.2)** com estética **GTA VI / Vice City (Miami Neon)** — paleta `#FF4D8D → #00F0FF`, fundo vidro escuro `#0e0a18` com blur, **16 workspaces fixos**, **Weapon Wheel contextual**, **Flameshot nativo em QML**, **Carrossel inclinado de Wallpapers** e **Clipboard de 2 colunas com Pin & Preview**.

---

## ✨ Recursos Principais

### 🌴 Interface 100% Nativa em Quickshell (`config/quickshell/`)
- **Barra Superior em 4 Pílulas Flutuantes (`Bar.qml`):**
  - Fundo `rgba(14, 10, 24, 0.78)` com borda gradiente `#FF4D8D → #00F0FF` (1.5px).
  - **Esquerda:** 16 workspaces contínuos (`1–8` no `HDMI-A-1` e `9–16` no `DP-1`), preview ao vivo no hover, Launcher Vice, Weapon Wheel, Clipboard, Screenshot, Carrossel de Wallpapers e Modo Café (`IdleInhibitor`).
  - **Centro:** Relógio com números em fonte condensada pesada (`Nimbus Sans Narrow`) + data em português + radar tático.
  - **Pílula de Mídia:** mini equalizador neon Rosa/Ciano + faixa atual (clique abre `MediaPopup.qml` com arraste horizontal para trocar música).
  - **Direita:** **Wanted Level** (5 estrelas que acendem em branco/ciano por notificações pendentes ou carga elevada de CPU/GPU), `SystemTray` com menu de botão direito, Wi-Fi, Bluetooth, Volume PipeWire, Configurações e Pause Menu.
- **Menu Radial *Weapon Wheel* Contextual (`WeaponWheelPopup.qml`):**
  - Abre com **`SUPER + Espaço`** no monitor onde está o cursor (`1–8` no `HDMI-A-1` ou `9–16` no `DP-1`).
  - **3 sub-ações cicláveis por setor** (Scroll do mouse ou `←`/`→`, estilo troca de armas do GTA V): **Ir para WS**, **Mover janela p/ WS** e **Enviar em 2º plano**.
  - **`Tab` ou clique no centro** alterna instantaneamente entre os monitores dentro da roda.
- **Flameshot Nativo no Quickshell (`ScreenshotOverlay.qml` + `screenshot-render.py`):**
  - Captura congelada com `grim` + barra de edição ao vivo sobre o recorte: **Seta, Retângulo, Caneta, Marca-texto, Censura Pixelada real (Pillow), Texto inline, Marcadores numerados (1, 2, 3)**, 6 cores, espessura e `Ctrl+Z`.
- **Carrossel Inclinado de Wallpapers (`WallpaperCarouselPopup.qml`):**
  - Cards em paralelogramo inclinado (`SUPER + Ctrl + W` ou ícone `󰸉`) com imagem contra-cisalhada, navegação por setas/scroll e aplicação via `wallpaperctl`.
- **Clipboard 2 Colunas (`ClipboardPopup.qml` + `clipboard-manager.py`):**
  - Busca, 4 abas (**Todos / Fixados / Texto / Imagens**), persistência de itens fixados (`Ctrl+P`) preservados ao limpar histórico, e preview lateral completo de texto selecionável e imagens.
- **Dashboard Bento (`CalendarDashboard.qml`):**
  - Abas **Dashboard** (Clima, Avatar GTA VI, Calendário, Notícias Tech RSS, Vinil MPRIS), **Media** (seek bar interativa + ondas sonoras), **Performance** (anéis GPU/CPU/RAM + barra horizontal de Disco) e **Workspaces** (16 cartões com ícones e nomes dos apps abertos).
- **Tela de Bloqueio Vice City (`CyberLock.qml`):**
  - `WlSessionLock` + `PamContext` com animação `miami-lock.gif` via `AnimatedImage`, relógio gigante, 6 estrelas *Wanted Level*, avatar circular GTA VI e `hyprlock.conf` Vice City como failsafe.
- **Fumaça Neon Click-Through (`SmokeFxOverlay.qml`):**
  - Efeito sutil de fumaça escura + neon Vice City ao abrir, fechar ou mover janelas (`mask: Region {}`).
- **Gerenciadores Nativos:** `WifiPopup.qml`, `BluetoothPopup.qml` (com `rfkill unblock` automático), `VolumePopup.qml`, `SettingsPopup.qml`, `SettingsWindow.qml`, `NotificationToasts.qml`, `NotificationPopup.qml`, `PowerMenuPopup.qml` (*Vice City Pause Menu*), `WindowOverviewPopup.qml` e `CheatSheetPopup.qml`.

### 🎨 Tema Sincronizado (Hyprland + Kitty + GTK4 + GDM3)
- **Hyprland (`config/hypr/appearance.conf`):** borda ativa `rgba(ff4d8dff) rgba(00f0ffff) 45deg` (2px), inativa `rgba(2a1b3d88)`, opacidade `0.94 / 0.88`, blur `size=6 / passes=3`, `gaps_out = 0`.
- **Kitty (`config/kitty/`):** banner ASCII **VICE CITY**, prompt neon `PS1` e paleta Miami 16 cores.
- **GTK4 / Nautilus (`config/gtk-4.0/`):** tema escuro Miami sincronizado automaticamente via `cyber-accent.css` + ícones `Yaru-magenta-dark`.
- **GDM3 opcional (`config/hypr/scripts/gdm-vice-city.sh`):** aplica o wallpaper Ocean Drive e avatar GTA VI na tela de login do Ubuntu de forma segura via `update-alternatives` (com `--restore` incluso).

---

## 📁 Estrutura do Repositório

```text
.
├── config/
│   ├── gtk-4.0/       # Tema Vice City GTK4/Libadwaita (Nautilus + apps GNOME)
│   ├── hypr/          # Hyprland (16 workspaces, regras fixas, atalhos e scripts)
│   ├── kitty/         # Terminal Kitty + banner/prompt Vice City
│   └── quickshell/    # Toda a interface QML + assets SVG/PNG
├── wallpapers/        # 5 wallpapers exclusivos GTA VI / Vice City
├── lockscreen/        # miami-lock.gif (fundo animado da tela de bloqueio)
├── install.sh         # Instalador com backup automático
└── README.md
```

---

## 🚀 Instalação

```bash
git clone git@github.com:PaulinFiori/hyperland-quickshell-gta.git
cd hyperland-quickshell-gta
chmod +x install.sh
./install.sh
```

*(Opcional — personalizar a tela de login `gdm3` do Ubuntu com segurança:)*
```bash
sudo ~/.config/hypr/scripts/gdm-vice-city.sh
```

---

## ⌨️ Principais Atalhos

| Atalho | Ação |
| :--- | :--- |
| `SUPER + Espaço` | **Weapon Wheel** contextual de Workspaces (`Scroll`/`←→` sub-ações • `Tab` monitor) |
| `SUPER + 1..8` | Workspaces **1–8** (`HDMI-A-1`) |
| `SUPER + ALT + 1..8` | Workspaces **9–16** (`DP-1`) *(ou `SUPER + 9/0` para 9 e 10)* |
| `SUPER + Print` | **Flameshot Nativo** (recorte + setas, retângulos, censura pixelada, texto) |
| `SUPER + Ctrl + W` | **Carrossel Inclinado de Wallpapers** Vice City |
| `SUPER + C` | **Clipboard 2 Colunas** (busca, abas, fixar `Ctrl+P` e preview completo) |
| `SUPER + D` | **App Launcher** |
| `SUPER + Enter` | Terminal **Kitty** Vice City |
| `SUPER + L` | Tela de Bloqueio animada **Vice City** |
| `SUPER + Escape` | **Vice City Pause Menu** (`L / S / H / E / R / P`) |
| `SUPER + H` / `SUPER + F1` | **Cheat Sheet** visual de atalhos |
| `SUPER + Tab` / `SUPER + W` | **Window Overview** ao vivo |
| `SUPER + Shift + B` | Reiniciar **Quickshell** |

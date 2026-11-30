# 🌆 Sistema de Gerenciamento de Wallpapers - Hyprland

Sistema centralizado e modular para troca sequencial, aleatória e visual de papéis de parede com persistência de estado, aplicação simultânea em múltiplos monitores e sincronização dinâmica com o **Hyprlock**.

---

## 🏗️ 1. Arquitetura do Sistema

```mermaid
graph TD
    User["👤 Usuário (Atalhos / CLI / Wofi)"]
    WCTL["⚡ wallpaperctl (~/.local/bin/wallpaperctl)"]
    DIR["📁 ~/Pictures/Wallpapers/ (*.png, *.jpg, *.webp)"]
    SYMLINK["🔗 ~/.config/hypr/current-wallpaper"]
    DAEMON["🖥️ Daemon (swww / hyprpaper)"]
    MON1["📺 Monitor HDMI-A-1 (1080p)"]
    MON2["📺 Monitor DP-1 (1080p)"]
    HLOCK["🔒 Hyprlock (Tela de Bloqueio)"]

    User -->|"next / previous / random / select"| WCTL
    WCTL -->|"Escaneia imagens válidas"| DIR
    WCTL -->|"Atualiza symlink atômico"| SYMLINK
    WCTL -->|"Dispara transição animada"| DAEMON
    DAEMON --> MON1
    DAEMON --> MON2
    SYMLINK -->|"Lê background dinâmico"| HLOCK
```

---

## ⌨️ 2. Atalhos Rápidos de Teclado

| Atalho | Ação | Comando Executado |
| :--- | :--- | :--- |
| <kbd>SUPER</kbd> + <kbd>Ctrl</kbd> + <kbd>→</kbd> | **Próximo Wallpaper** | `wallpaperctl next` |
| <kbd>SUPER</kbd> + <kbd>Ctrl</kbd> + <kbd>←</kbd> | **Wallpaper Anterior** | `wallpaperctl previous` |
| <kbd>SUPER</kbd> + <kbd>Ctrl</kbd> + <kbd>R</kbd> | **Wallpaper Aleatório** *(não repete o atual)* | `wallpaperctl random` |
| <kbd>SUPER</kbd> + <kbd>Ctrl</kbd> + <kbd>W</kbd> | **Seletor Visual no Wofi** | `wallpaperctl select` |

---

## 🛠️ 3. Comandos do `wallpaperctl`

* `wallpaperctl current` : Exibe o nome, caminho completo e nome de exibição do wallpaper ativo.
* `wallpaperctl next` : Avança para o próximo wallpaper em ordem alfabética (faz loop do último para o primeiro).
* `wallpaperctl previous` : Retorna para o wallpaper anterior (faz loop do primeiro para o último).
* `wallpaperctl random` : Seleciona um wallpaper aleatoriamente garantindo que não repita o atual.
* `wallpaperctl select` : Abre o menu interativo no **Wofi** com os nomes amigáveis.
* `wallpaperctl set <arquivo>` : Define um wallpaper específico (valida se o arquivo existe e é suportado).
* `wallpaperctl reload` : Reaplica o wallpaper ativo nos dois monitores.
* `wallpaperctl init` : Executado no autostart (`autostart.conf`) para restaurar a sessão sem notificação.

---

## 📁 4. Como Adicionar Novos Wallpapers

1. Salve qualquer imagem nos formatos `.png`, `.jpg`, `.jpeg` ou `.webp` na pasta:
   ```
   ~/Pictures/Wallpapers/
   ```
2. O sistema detectará o novo arquivo **automaticamente**, sem necessidade de editar nenhum script ou configuração.
3. Arquivos ocultos (que começam com `.`) e links simbólicos são ignorados automaticamente.

---

## 🔒 5. Sincronização Dinâmica com o Hyprlock

O arquivo [`~/.config/hypr/hyprlock.conf`](file:///home/paulo/.config/hypr/hyprlock.conf) foi configurado para ler o caminho canônico:
```ini
background {
    monitor =
    path = /home/paulo/.config/hypr/current-wallpaper
    blur_passes = 2
    blur_size = 6
    ...
}
```
Sempre que você troca de wallpaper no desktop (via atalho, seletor ou terminal), o symlink `~/.config/hypr/current-wallpaper` é atualizado instantaneamente. Ao pressionar **<kbd>SUPER</kbd> + <kbd>L</kbd>**, o Hyprlock usará automaticamente a imagem mais recente com efeito de desfoque (*blur*).

---

## 🎨 6. Prompts de Geração dos 4 Novos Wallpapers (16:9 Full HD)

Para completar a coleção de 5 papéis de parede combinando com o `cyberpunk.png` original nos seus dois monitores (1920x1080, 16:9), utilize os seguintes prompts em qualquer ferramenta de geração de imagem de IA:

### 🌆 Wallpaper 2: `cyberpunk-city.png` (Megacidade Vista de Cima)
```text
A cinematic high-angle establishing shot looking down across a sprawling dark cyberpunk megacity at night during light rain. Massive brutalist black obsidian skyscrapers with glowing red linear LED strips, dark reflective wet rooftops, deep atmospheric shadows, misty red neon reflections in distant street canyons below. The upper quarter of the frame features dark moody overcast clouds and towering dark silhouettes to keep the desktop top bar area clean and uncluttered. Dominant palette: pitch black (#0a0b10), charcoal dark gray, with vivid crimson red (#ff003c, #b80020) neon highlights. Cinematic lighting, octane render, 8k wallpaper, 16:9 aspect ratio, no text, no logos, no watermark, no UI elements.
```

### 🛣️ Wallpaper 3: `cyberpunk-street.png` (Perspectiva ao Nível da Rua)
```text
A low-angle street-level perspective of a narrow futuristic alleyway in a cyberpunk metropolis at night after heavy rain. Glossy wet asphalt reflecting vivid crimson and blood-red neon light tubes, steam and smoke gently rising from dark underground ventilation grates, dense cables hanging between dark weathered monolithic buildings. Tiny distant atmospheric silhouetted figures walking away with umbrellas, no central focal character. The top third of the composition is dominated by dark shadowy vertical buildings against a deep dark black sky. High contrast, cinematic realism, dark cyberpunk aesthetic, 16:9 aspect ratio, 8k resolution, no watermark, no text, no branding.
```

### 🏭 Wallpaper 4: `cyberpunk-industrial.png` (Complexo Industrial Futurista)
```text
A dark, heavy futuristic cyberpunk industrial district and refinery complex at night. Gigantic metallic pipes, modular heavy machinery towers, coolant exhaust vents releasing subtle reddish-illuminated vapor plumes into the dark night sky. Accents of stark glowing neon red warning beacons and linear conduits cutting through deep matte black and graphite metal textures. Intricate mechanical engineering details, clean composition, upper section keeping a dark negative space for desktop readability. 16:9 aspect ratio, photorealistic sci-fi render, 8k resolution, no logos, no text, no watermark.
```

### 🏛️ Wallpaper 5: `cyberpunk-district.png` (Distrito Minimalista e Sofisticado)
```text
A minimalist and sophisticated dark cyberpunk architectural district. Clean brutalist black geometric structures, sharp angular monoliths, sleek dark glass facades with sharp minimalist red neon accent stripes. Subtle ground-level volumetric fog, atmospheric wet stone pavements, deep pitch-black negative space (#0a0b10) throughout the composition. Ultra-clean desktop wallpaper aesthetic with exceptional contrast that preserves window readability. 16:9 aspect ratio, 8k resolution, cinematic minimalist cyberpunk, no text, no watermark, no people.
```

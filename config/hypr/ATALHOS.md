# ⌨️ Guia Oficial de Atalhos - Hyprland 0.53.3

> **Nota:** Este documento é mantido e sincronizado automaticamente com as alterações realizadas em [`binds.conf`](file:///home/paulo/.config/hypr/binds.conf).  
> **Tecla Modificadora Principal (`$mainMod`):** <kbd>SUPER</kbd> (Tecla Windows / Super)

---

## 🚀 1. Aplicativos e Sistema

| Atalho | Ação | Descrição / Comando |
| :--- | :--- | :--- |
| <kbd>SUPER</kbd> + <kbd>Enter</kbd> | **Terminal** | Abre o terminal **Kitty** |
| <kbd>SUPER</kbd> + <kbd>D</kbd> | **Launcher / Comandos / Calc** | Abre o **Quickshell Launcher** (Apps, `= conta`, `>emoji`, `>wallpaper`) |
| <kbd>SUPER</kbd> + <kbd>E</kbd> | **Arquivos** | Abre o gerenciador de arquivos **Nautilus** |
| <kbd>SUPER</kbd> + <kbd>C</kbd> | **Clipboard Visual** | Histórico nativo do Quickshell com preview de imagens |
| <kbd>SUPER</kbd> + <kbd>N</kbd> | **Rede / Wi-Fi** | Gerenciador nativo de Wi-Fi no Quickshell |
| <kbd>SUPER</kbd> + <kbd>I</kbd> | **Configurações** | Abre o painel de configurações (**GNOME Settings**) |
| <kbd>SUPER</kbd> + <kbd>Q</kbd> / <kbd>Alt</kbd> + <kbd>F4</kbd> | **Fechar Janela** | Fecha a janela em foco (`killactive`) |
| <kbd>SUPER</kbd> + <kbd>L</kbd> | **Bloquear Tela** | Bloqueia a sessão com o **Cyberlock Nativo** (`WlSessionLock` + vídeo aleatório + PAM) |
| <kbd>SUPER</kbd> + <kbd>F1</kbd> | **Cheat Sheet de Atalhos** | Abre o painel visual de 4 colunas com todos os atalhos |
| <kbd>SUPER</kbd> + <kbd>Escape</kbd> | **Menu de Energia** | Abre o menu nativo de energia (Bloquear, Suspender, Hibernar, Logout, Reiniciar, Desligar) |
| <kbd>SUPER</kbd> + <kbd>Tab</kbd> / <kbd>SUPER</kbd> + <kbd>W</kbd> | **Overview de Janelas** | Abre a grade ao vivo (*Mission Control* com `ScreencopyView`) |
| <kbd>SUPER</kbd> + <kbd>Ctrl</kbd> + <kbd>W</kbd> | **Carrossel de Wallpapers** | Abre o seletor visual de papéis de parede no Quickshell |
| <kbd>SUPER</kbd> + <kbd>Shift</kbd> + <kbd>B</kbd> | **Reiniciar Quickshell** | Reinicia toda a interface Quickshell |

---

## 📸 2. Captura de Tela (Screenshots)

| Atalho | Ação | Descrição |
| :--- | :--- | :--- |
| <kbd>Print</kbd> | **Tela Inteira** | Captura todos os monitores, salva em `~/Pictures/Screenshots` e copia para o clipboard |
| <kbd>SUPER</kbd> + <kbd>Print</kbd> | **Região Selecionada** | Permite selecionar uma área retangular com o mouse |
| <kbd>SUPER</kbd> + <kbd>Shift</kbd> + <kbd>Print</kbd> | **Janela Atual** | Captura a janela que estiver com o foco ativo |

---

## 🔊 3. Controle de Áudio e Volume (com OSD Visual)

| Atalho Multimídia | Atalho Teclado | Ação | Feedback Visual |
| :--- | :--- | :--- | :--- |
| <kbd>XF86AudioRaiseVolume</kbd> | <kbd>SUPER</kbd> + <kbd>F12</kbd> | Aumentar Volume (+5%) | 🔊 ━━━━━━━━━━━ 72% |
| <kbd>XF86AudioLowerVolume</kbd> | <kbd>SUPER</kbd> + <kbd>F11</kbd> | Diminuir Volume (-5%) | 🔉 ━━━━━━━━━━━ 45% |
| <kbd>XF86AudioMute</kbd> | <kbd>SUPER</kbd> + <kbd>F10</kbd> | Alternar Mute do Áudio | 🔇 Áudio Mutado |
| <kbd>XF86AudioMicMute</kbd> | — | Alternar Mute do Microfone | 🎤 Microfone |

---

## ☀️ 4. Controle de Brilho da Tela (com OSD Visual)

| Atalho Multimídia | Atalho Teclado | Ação | Feedback Visual |
| :--- | :--- | :--- | :--- |
| <kbd>XF86MonBrightnessUp</kbd> | <kbd>SUPER</kbd> + <kbd>F6</kbd> | Aumentar Brilho (+5%) | ☀️ ━━━━━━━━━━━ 80% |
| <kbd>XF86MonBrightnessDown</kbd> | <kbd>SUPER</kbd> + <kbd>F5</kbd> | Diminuir Brilho (-5%) | 🌤️ ━━━━━━━━━━━ 50% |

---

## 🎵 5. Player / Reprodução de Mídia

| Atalho Multimídia | Atalho Teclado | Ação |
| :--- | :--- | :--- |
| <kbd>XF86AudioPlay</kbd> / <kbd>Pause</kbd> | <kbd>SUPER</kbd> + <kbd>F8</kbd> | Play / Pause da Mídia (Spotify, YouTube, etc.) |
| <kbd>XF86AudioNext</kbd> | <kbd>SUPER</kbd> + <kbd>F9</kbd> | Próxima Faixa |
| <kbd>XF86AudioPrev</kbd> | <kbd>SUPER</kbd> + <kbd>F7</kbd> | Faixa Anterior |

---

## 🎯 6. Foco e Alternância de Janelas (Alt+Tab & Menu Visual)

| Atalho | Ação | Descrição |
| :--- | :--- | :--- |
| <kbd>Alt</kbd> + <kbd>Tab</kbd> | **Alternar Workspace/App (Avançar)** | Cicla pelos workspaces ocupados que possuem aplicativos abertos |
| <kbd>Alt</kbd> + <kbd>Shift</kbd> + <kbd>Tab</kbd> | **Alternar Workspace/App (Voltar)** | Volta para o workspace ocupado anterior |
| <kbd>SUPER</kbd> + <kbd>Tab</kbd> / <kbd>SUPER</kbd> + <kbd>W</kbd> | **Menu Visual de Janelas** | Abre lista de todas as janelas abertas com pesquisa e ícones (**Task Switcher**) |
| <kbd>SUPER</kbd> + <kbd>← / → / ↑ / ↓</kbd> | **Foco Direcional** | Move o foco direcionalmente entre janelas e monitores |
| <kbd>SUPER</kbd> + <kbd>,</kbd> (vírgula) | **Focar Monitor Esquerdo** | Foca diretamente no monitor HDMI-A-1 |
| <kbd>SUPER</kbd> + <kbd>.</kbd> (ponto) | **Focar Monitor Direito** | Foca diretamente no monitor DP-1 |

---

## 📦 7. Movimento de Janelas e Monitores

| Atalho | Ação |
| :--- | :--- |
| <kbd>SUPER</kbd> + <kbd>Shift</kbd> + <kbd>← / → / ↑ / ↓</kbd> | Mover janela na grade |
| <kbd>SUPER</kbd> + <kbd>Shift</kbd> + <kbd>,</kbd> | Enviar janela ativa para o **Monitor Esquerdo** |
| <kbd>SUPER</kbd> + <kbd>Shift</kbd> + <kbd>.</kbd> | Enviar janela ativa para o **Monitor Direito** |
| <kbd>SUPER</kbd> + <kbd>Alt</kbd> + <kbd>,</kbd> | Mover o **Workspace inteiro** para o Monitor Esquerdo |
| <kbd>SUPER</kbd> + <kbd>Alt</kbd> + <kbd>.</kbd> | Mover o **Workspace inteiro** para o Monitor Direito |

---

## ↔️ 8. Redimensionamento de Janelas

| Atalho | Ação |
| :--- | :--- |
| <kbd>SUPER</kbd> + <kbd>Alt</kbd> + <kbd>→</kbd> | Aumenta largura horizontalmente (+30px) |
| <kbd>SUPER</kbd> + <kbd>Alt</kbd> + <kbd>←</kbd> | Reduz largura horizontalmente (-30px) |
| <kbd>SUPER</kbd> + <kbd>Alt</kbd> + <kbd>↑</kbd> | Reduz altura verticalmente (-30px) |
| <kbd>SUPER</kbd> + <kbd>Alt</kbd> + <kbd>↓</kbd> | Aumenta altura verticalmente (+30px) |

---

## 🪟 9. Modo Flutuante e Grupos em Abas (Floating / Tabs)

| Atalho | Ação |
| :--- | :--- |
| <kbd>SUPER</kbd> + <kbd>V</kbd> | Alternar janela ativa entre **Tiled** (grade) e **Floating** (flutuante) |
| <kbd>SUPER</kbd> + <kbd>G</kbd> | **Agrupar Janelas em Abas** (funde janelas da tela em abas superiores) |
| <kbd>SUPER</kbd> + <kbd>Alt</kbd> + <kbd>G</kbd> | **Desagrupar Janela** (tira a janela ativa de dentro do grupo de abas) |
| <kbd>SUPER</kbd> + <kbd>Ctrl</kbd> + <kbd>G</kbd> | **Travar Grupo** (impede que novas janelas entrem no grupo) |
| <kbd>SUPER</kbd> + <kbd>[</kbd> ou <kbd>]</kbd> | Alternar rapidamente entre as abas do grupo (anterior / próxima) |
| <kbd>SUPER</kbd> + <kbd>Ctrl</kbd> + <kbd>Tab</kbd> | Próxima aba dentro do grupo de janelas |
| <kbd>SUPER</kbd> + <kbd>Ctrl</kbd> + <kbd>Shift</kbd> + <kbd>Tab</kbd> | Aba anterior dentro do grupo de janelas |

---

## 🖥️ 10. Tela Cheia (Fullscreen)

| Atalho | Ação | Descrição |
| :--- | :--- | :--- |
| <kbd>SUPER</kbd> + <kbd>F</kbd> | **Fullscreen Total** | Cobre toda a tela do monitor (`fullscreen, 0`) |
| <kbd>SUPER</kbd> + <kbd>M</kbd> | **Maximize Produtivo** | Maximiza mantendo a Waybar e gaps úteis (`fullscreen, 1`) |

---

## 🔢 11. Workspaces Avançados e Dinâmicos

### 11.1 Monitor Esquerdo (`HDMI-A-1` - Workspaces 1 a 5)
* <kbd>SUPER</kbd> + <kbd>1</kbd> .. <kbd>5</kbd> : Ir para o Workspace 1 a 5
* <kbd>SUPER</kbd> + <kbd>Shift</kbd> + <kbd>1</kbd> .. <kbd>5</kbd> : Mover janela ativa para o Workspace 1 a 5

### 11.2 Monitor Direito (`DP-1` - Workspaces 6 a 10)
* <kbd>SUPER</kbd> + <kbd>6</kbd> .. <kbd>0</kbd> : Ir para o Workspace 6 a 10
* <kbd>SUPER</kbd> + <kbd>Shift</kbd> + <kbd>6</kbd> .. <kbd>0</kbd> : Mover janela ativa para o Workspace 6 a 10

### 11.3 Workspaces Vazios / Dinâmicos
* <kbd>SUPER</kbd> + <kbd>U</kbd> : Ir diretamente para o próximo **Workspace Vazio**
* <kbd>SUPER</kbd> + <kbd>Shift</kbd> + <kbd>U</kbd> : Mover a janela ativa para um **Workspace Vazio**

### 11.4 Navegação Relativa e Scroll do Mouse
* <kbd>SUPER</kbd> + <kbd>Scroll do Mouse (Cima/Baixo)</kbd> : Navegar sequencialmente entre os workspaces do monitor ativo.
* <kbd>SUPER</kbd> + <kbd>Page_Down</kbd> / <kbd>]</kbd> : Próximo workspace no monitor atual.
* <kbd>SUPER</kbd> + <kbd>Page_Up</kbd> / <kbd>[</kbd> : Workspace anterior no monitor atual.

---

## 🪄 12. Special Workspace (Scratchpad / Terminal Suspenso)

| Atalho | Ação | Descrição |
| :--- | :--- | :--- |
| <kbd>SUPER</kbd> + <kbd>S</kbd> | **Terminal Scratchpad** | Abre/oculta o terminal flutuante inteligente deslizando do topo |
| <kbd>SUPER</kbd> + <kbd>Shift</kbd> + <kbd>S</kbd> | **Enviar para Scratchpad** | Move qualquer janela ativa para dentro ou fora do scratchpad |

---

## 🌆 13. Gerenciamento de Wallpapers (wallpaperctl)

| Atalho | Ação | Descrição |
| :--- | :--- | :--- |
| <kbd>SUPER</kbd> + <kbd>Ctrl</kbd> + <kbd>→</kbd> | **Próximo Wallpaper** | Avança para a próxima imagem em ordem alfabética (`wallpaperctl next`) |
| <kbd>SUPER</kbd> + <kbd>Ctrl</kbd> + <kbd>←</kbd> | **Wallpaper Anterior** | Retorna para a imagem anterior (`wallpaperctl previous`) |
| <kbd>SUPER</kbd> + <kbd>Ctrl</kbd> + <kbd>R</kbd> | **Wallpaper Aleatório** | Seleciona aleatoriamente sem repetir o atual (`wallpaperctl random`) |
| <kbd>SUPER</kbd> + <kbd>Ctrl</kbd> + <kbd>W</kbd> | **Seletor Visual (Wofi)** | Abre o menu com a lista de wallpapers (`wallpaperctl select`) |

* **Localização dos Wallpapers:** `~/Pictures/Wallpapers/`
* **Formatos Suportados:** `.png`, `.jpg`, `.jpeg`, `.webp`
* **Wallpaper Atual no Terminal:** `wallpaperctl current`
* **Definir Arquivo Direto:** `wallpaperctl set <nome_ou_caminho>`
* **Modo Aleatório no Boot:** `wallpaperctl mode random` *(Sorteia wallpaper a cada inicialização)*
* **Modo Fixo no Boot:** `wallpaperctl mode fixed` *(Mantém o mesmo wallpaper salvo)*

---

## 🎬 14. Gerenciamento de Lockscreens (lockscreenctl)

| Atalho | Ação | Descrição |
| :--- | :--- | :--- |
| <kbd>SUPER</kbd> + <kbd>L</kbd> | **Bloquear Tela** | Executa a tela de bloqueio Cyberlock com o vídeo ativo (`lock.sh`) |
| <kbd>SUPER</kbd> + <kbd>Alt</kbd> + <kbd>L</kbd> | **Seletor de Lockscreen (Wofi)** | Abre menu para escolher vídeo, ativar modo aleatório ou testar |

* **Localização dos Vídeos de Lockscreen:** `~/Pictures/Lockscreens/`
* **Comandos no Terminal:**
  * `lockscreenctl select` : Abre o menu interativo no Wofi
  * `lockscreenctl next` : Avança para o próximo vídeo
  * `lockscreenctl prev` : Retorna ao vídeo anterior
  * `lockscreenctl random` : Escolhe um vídeo aleatório
  * `lockscreenctl mode random` : Ativa modo aleatório (muda o vídeo a cada bloqueio)
  * `lockscreenctl mode fixed` : Mantém o vídeo de lockscreen fixo
  * `lockscreenctl current` : Exibe o vídeo e modo ativo
  * `lockscreenctl list` : Lista todos os vídeos disponíveis

---

## 🖱️ 15. Atalhos com o Mouse

| Atalho | Ação |
| :--- | :--- |
| <kbd>SUPER</kbd> + <kbd>Botão Esquerdo (Arrastar)</kbd> | Mover janela pela tela |
| <kbd>SUPER</kbd> + <kbd>Botão Direito (Arrastar)</kbd> | Redimensionar qualquer janela interativamente |

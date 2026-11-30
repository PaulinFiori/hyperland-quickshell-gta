#!/usr/bin/env bash
# ============================================================
# GERENCIADOR DE LOCKSCREENS - HYPRLAND CYBERLOCK
# ============================================================
# Script utilitário para gerenciar e alternar telas de bloqueio
# animadas em vídeo (.mp4).

set -eo pipefail

LOCKSCREEN_DIR="${LOCKSCREEN_DIR:-$HOME/Pictures/Lockscreens}"
STATE_LINK="${STATE_LINK:-$HOME/.config/hypr/current-lockscreen}"
MODE_FILE="${MODE_FILE:-$HOME/.config/hypr/lockscreen-mode}"
LOCK_FILE="/tmp/lockscreenctl.lock"

# Garantir diretório de lockscreens
mkdir -p "$LOCKSCREEN_DIR"

# ------------------------------------------------------------
# 1. FUNÇÕES AUXILIARES
# ------------------------------------------------------------

acquire_lock() {
    exec 200>"$LOCK_FILE"
    if ! flock -n 200; then
        echo "Aviso: Outra operação de lockscreen já está em andamento." >&2
        exit 0
    fi
    trap 'flock -u 200 2>/dev/null || true; exec 200>&- 2>/dev/null || true' EXIT INT TERM
}

# Obter lista de vídeos válidos (.mp4, .webm)
get_lockscreens() {
    local list=()
    while IFS= read -r -d $'\0' file; do
        if [[ "$(basename "$file")" != .* ]] && [[ ! -L "$file" ]]; then
            list+=("$file")
        fi
    done < <(find "$LOCKSCREEN_DIR" -maxdepth 1 -type f \( -iname "*.mp4" -o -iname "*.webm" \) -print0 | sort -z)
    
    if [ ${#list[@]} -eq 0 ]; then
        echo "Erro: Nenhum vídeo de lockscreen encontrado em $LOCKSCREEN_DIR" >&2
        exit 1
    fi
    printf '%s\n' "${list[@]}"
}

# Obter lockscreen atual (do symlink ou primeiro da lista)
get_current_lockscreen() {
    if [ -L "$STATE_LINK" ] && [ -e "$STATE_LINK" ]; then
        readlink -f "$STATE_LINK"
    elif [ -L "$LOCKSCREEN_DIR/current.mp4" ] && [ -e "$LOCKSCREEN_DIR/current.mp4" ]; then
        readlink -f "$LOCKSCREEN_DIR/current.mp4"
    else
        get_lockscreens | head -n 1
    fi
}

# Obter modo atual (fixed ou random)
get_mode() {
    if [ -f "$MODE_FILE" ]; then
        cat "$MODE_FILE" | tr -d '[:space:]' | tr '[:upper:]' '[:lower:]'
    else
        echo "fixed"
    fi
}

# Nome amigável para exibição
format_title() {
    local base
    base=$(basename "$1")
    case "$base" in
        "cyberpunk_night_city_1440p.mp4")
            echo "Cyberpunk 2077 Night City (1440p)"
            ;;
        "blade_runner_street_1080p.mp4")
            echo "Blade Runner Street (1080p 60fps)"
            ;;
        "cyberpunk_corridor_1080p.mp4")
            echo "Cyberpunk Corridor (1080p)"
            ;;
        "cinematic_loop_720p.mp4")
            echo "Cinematic Neon Loop (720p)"
            ;;
        "city.mp4")
            echo "Cyber City (720p)"
            ;;
        "matrix_digital_rain_1080p.mp4"|"108813-681686688_small.mp4")
            echo "Matrix Digital Rain (1080p)"
            ;;
        "cyber_tunnel_loop_1080p.mp4"|"91913-631504055.mp4")
            echo "Cyber Motion Tunnel (1080p)"
            ;;
        *)
            local name="${base%.*}"
            name="${name//[-_]/ }"
            # Capitalizar palavras
            echo "$name" | awk '{for(i=1;i<=NF;i++) $i=toupper(substr($i,1,1)) tolower(substr($i,2))}1'
            ;;
    esac
}

# Aplicar lockscreen ativo
apply_lockscreen() {
    local target="$1"
    local notify="${2:-true}"

    if [ ! -f "$target" ]; then
        echo "Erro: Arquivo '$target' não encontrado." >&2
        exit 1
    fi

    # Resolver caminho absoluto
    local abs_target
    abs_target=$(readlink -f "$target")

    # Atualizar symlinks
    ln -sfn "$abs_target" "$STATE_LINK"
    ln -sfn "$abs_target" "$LOCKSCREEN_DIR/current.mp4"

    # Atualizar symlink legado para retrocompatibilidade
    mkdir -p "$HOME/Pictures/Wallpapers"
    ln -sfn "$LOCKSCREEN_DIR/current.mp4" "$HOME/Pictures/Wallpapers/lockscreen.mp4"

    local display_name
    display_name=$(format_title "$abs_target")

    # Notificação Cyberpunk
    if [ "$notify" = true ]; then
        local mode
        mode=$(get_mode)
        local mode_text="Fixo"
        [ "$mode" = "random" ] && mode_text="Aleatório a cada bloqueio"

        notify-send \
            -a "Cyberlock" \
            -u normal \
            -t 3500 \
            -i video-x-generic \
            -h string:x-canonical-private-synchronous:lockscreen_osd \
            "🎬 Lockscreen Ativo" \
            "Vídeo: <b>$display_name</b>\nModo: $mode_text"
    fi

    echo "Lockscreen definido para: $display_name ($abs_target)"
}

# ------------------------------------------------------------
# 2. COMANDOS PRINCIPAIS
# ------------------------------------------------------------

cmd_set() {
    local target="$1"
    if [ -z "$target" ]; then
        echo "Uso: lockscreenctl set <arquivo_ou_caminho>" >&2
        exit 1
    fi

    # Se for caminho relativo ou só o nome do arquivo dentro de $LOCKSCREEN_DIR
    if [ ! -f "$target" ] && [ -f "$LOCKSCREEN_DIR/$target" ]; then
        target="$LOCKSCREEN_DIR/$target"
    fi

    acquire_lock
    apply_lockscreen "$target" true
}

cmd_next() {
    acquire_lock
    local current
    current=$(get_current_lockscreen)
    
    local mapfile_vids=()
    while IFS= read -r line; do
        mapfile_vids+=("$line")
    done < <(get_lockscreens)

    local total=${#mapfile_vids[@]}
    local next_vid="${mapfile_vids[0]}"

    for i in "${!mapfile_vids[@]}"; do
        if [ "${mapfile_vids[$i]}" = "$current" ]; then
            local next_idx=$(( (i + 1) % total ))
            next_vid="${mapfile_vids[$next_idx]}"
            break
        fi
    done

    apply_lockscreen "$next_vid" true
}

cmd_previous() {
    acquire_lock
    local current
    current=$(get_current_lockscreen)

    local mapfile_vids=()
    while IFS= read -r line; do
        mapfile_vids+=("$line")
    done < <(get_lockscreens)

    local total=${#mapfile_vids[@]}
    local prev_vid="${mapfile_vids[$((total - 1))]}"

    for i in "${!mapfile_vids[@]}"; do
        if [ "${mapfile_vids[$i]}" = "$current" ]; then
            local prev_idx=$(( (i - 1 + total) % total ))
            prev_vid="${mapfile_vids[$prev_idx]}"
            break
        fi
    done

    apply_lockscreen "$prev_vid" true
}

cmd_random() {
    acquire_lock
    local current
    current=$(get_current_lockscreen)

    local mapfile_vids=()
    while IFS= read -r line; do
        mapfile_vids+=("$line")
    done < <(get_lockscreens)

    local total=${#mapfile_vids[@]}
    if [ "$total" -le 1 ]; then
        apply_lockscreen "${mapfile_vids[0]}" true
        return 0
    fi

    local available=()
    for v in "${mapfile_vids[@]}"; do
        if [ "$v" != "$current" ]; then
            available+=("$v")
        fi
    done

    local random_idx=$(( RANDOM % ${#available[@]} ))
    local chosen="${available[$random_idx]}"

    apply_lockscreen "$chosen" true
}

cmd_mode() {
    local target_mode="$1"
    if [ -z "$target_mode" ]; then
        echo "Modo atual de Lockscreen: $(get_mode)"
        echo "Opções: 'fixed' (usar vídeo selecionado) ou 'random' (alternar vídeo a cada bloqueio)"
        return 0
    fi

    case "$target_mode" in
        "random"|"aleatorio"|"aleatório")
            echo "random" > "$MODE_FILE"
            notify-send -a "Cyberlock" -i media-playlist-shuffle "🔀 Modo Lockscreen" "Modo Aleatório ATIVADO: Um vídeo diferente será exibido a cada bloqueio de tela!" -t 3500
            echo "Modo configurado para: random"
            ;;
        "fixed"|"fixo")
            echo "fixed" > "$MODE_FILE"
            local current
            current=$(get_current_lockscreen)
            local display_name
            display_name=$(format_title "$current")
            notify-send -a "Cyberlock" -i video-x-generic "📌 Modo Lockscreen" "Modo Fixo ATIVADO: Lockscreen fixado em: $display_name" -t 3500
            echo "Modo configurado para: fixed"
            ;;
        *)
            echo "Modo inválido. Escolha 'fixed' ou 'random'." >&2
            exit 1
            ;;
    esac
}

cmd_list() {
    local current
    current=$(get_current_lockscreen)
    local mode
    mode=$(get_mode)

    echo "=== Lockscreen Videos Disponíveis ($LOCKSCREEN_DIR) ==="
    echo "Modo de Bloqueio Atual: [ $mode ]"
    echo ""

    while IFS= read -r file; do
        local mark="  "
        if [ "$file" = "$current" ]; then
            mark="[*] (ATIVO)"
        fi
        local title
        title=$(format_title "$file")
        printf "%-12s %-36s (%s)\n" "$mark" "$title" "$(basename "$file")"
    done < <(get_lockscreens)
}

cmd_current() {
    local current
    current=$(get_current_lockscreen)
    local title
    title=$(format_title "$current")
    local mode
    mode=$(get_mode)

    echo "Título: $title"
    echo "Arquivo: $(basename "$current")"
    echo "Caminho: $current"
    echo "Modo: $mode"
}

cmd_select() {
    local current
    current=$(get_current_lockscreen)
    local current_mode
    current_mode=$(get_mode)

    local menu_items=()
    local files=()

    while IFS= read -r file; do
        local title
        title=$(format_title "$file")
        local prefix="🎬"
        if [ "$file" = "$current" ]; then
            prefix="⭐ [Ativo]"
        fi
        menu_items+=("$prefix $title")
        files+=("$file")
    done < <(get_lockscreens)

    # Adicionar opções de modo e teste
    local mode_toggle_label="🔀 Ativar Modo Aleatório a cada Bloqueio"
    if [ "$current_mode" = "random" ]; then
        mode_toggle_label="📌 Ativar Modo Fixo (Desativar Aleatório)"
    fi

    menu_items+=("────────────────────────────────")
    menu_items+=("$mode_toggle_label")
    menu_items+=("🔒 Testar Bloqueio de Tela Agora")

    local choice
    choice=$(printf '%s\n' "${menu_items[@]}" | wofi --dmenu --prompt "Escolher Lockscreen..." --width 500 --height 360)

    [ -z "$choice" ] && exit 0

    if [[ "$choice" == *"Ativar Modo Aleatório"* ]]; then
        cmd_mode "random"
    elif [[ "$choice" == *"Ativar Modo Fixo"* ]]; then
        cmd_mode "fixed"
    elif [[ "$choice" == *"Testar Bloqueio"* ]]; then
        /home/paulo/.config/hypr/scripts/lock.sh &
    else
        for i in "${!menu_items[@]}"; do
            if [ "${menu_items[$i]}" = "$choice" ]; then
                local selected_file="${files[$i]}"
                acquire_lock
                apply_lockscreen "$selected_file" true
                # Se o usuário escolheu um vídeo específico, garantir modo fixo
                echo "fixed" > "$MODE_FILE"
                break
            fi
        done
    fi
}

cmd_test() {
    /home/paulo/.config/hypr/scripts/lock.sh &
}

# ------------------------------------------------------------
# 3. DISPATCHER
# ------------------------------------------------------------

case "${1:-}" in
    "set")
        cmd_set "$2"
        ;;
    "next")
        cmd_next
        ;;
    "previous"|"prev")
        cmd_previous
        ;;
    "random")
        cmd_random
        ;;
    "select"|"menu")
        cmd_select
        ;;
    "mode")
        cmd_mode "${2:-}"
        ;;
    "list")
        cmd_list
        ;;
    "current")
        cmd_current
        ;;
    "test")
        cmd_test
        ;;
    *)
        echo "Gerenciador de Lockscreens - Hyprland Cyberlock"
        echo "Uso: lockscreenctl <comando>"
        echo ""
        echo "Comandos disponíveis:"
        echo "  select, menu   - Abre o seletor visual interativo (Wofi)"
        echo "  next           - Avança para o próximo lockscreen"
        echo "  previous, prev - Retorna para o lockscreen anterior"
        echo "  random         - Seleciona um lockscreen aleatório"
        echo "  mode [fixed|random] - Configura modo fixo ou rotação a cada lock"
        echo "  current        - Exibe o lockscreen atualmente ativo"
        echo "  list           - Lista todos os lockscreens disponíveis"
        echo "  set <video>    - Define um lockscreen específico"
        echo "  test           - Executa a tela de bloqueio para teste"
        exit 1
        ;;
esac

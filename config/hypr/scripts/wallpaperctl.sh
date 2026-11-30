#!/usr/bin/env bash
# ============================================================
# GERENCIADOR DE WALLPAPERS MODULAR - HYPRLAND & WAYLAND
# ============================================================
set -e

WALLPAPER_DIR="${WALLPAPER_DIR:-$HOME/Pictures/Wallpapers}"
STATE_LINK="${STATE_LINK:-$HOME/.config/hypr/current-wallpaper}"
MODE_FILE="${MODE_FILE:-$HOME/.config/hypr/wallpaper-mode}"
LOCK_FILE="/tmp/wallpaperctl.lock"

# Transições animadas suportadas pelo swww
TRANSITIONS=("fade" "wipe" "wave" "grow" "center" "outer" "top" "bottom" "left" "right")

# Garantir diretório de wallpapers
mkdir -p "$WALLPAPER_DIR"

# ------------------------------------------------------------
# 1. FUNÇÕES AUXILIARES
# ------------------------------------------------------------

# Concorrência: Impedir múltiplas execuções simultâneas
acquire_lock() {
    exec 200>"$LOCK_FILE"
    if ! flock -n 200; then
        echo "Aviso: Outra troca de wallpaper já está em andamento." >&2
        exit 0
    fi
    trap 'flock -u 200 2>/dev/null || true; exec 200>&- 2>/dev/null || true' EXIT INT TERM
}

# Obter lista de wallpapers válidos (.png, .jpg, .jpeg, .webp)
get_wallpapers() {
    local list=()
    while IFS= read -r -d $'\0' file; do
        # Ignorar arquivos ocultos e links simbólicos
        if [[ "$(basename "$file")" != .* ]] && [[ ! -L "$file" ]]; then
            list+=("$file")
        fi
    done < <(find "$WALLPAPER_DIR" -maxdepth 1 -type f \( -iname "*.png" -o -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.webp" \) -print0 | sort -z)
    
    if [ ${#list[@]} -eq 0 ]; then
        echo "Erro: Nenhum wallpaper encontrado em $WALLPAPER_DIR" >&2
        exit 1
    fi
    printf '%s\n' "${list[@]}"
}

# Obter wallpaper atual (a partir do symlink ou primeiro da lista)
get_current_wallpaper() {
    if [ -L "$STATE_LINK" ] && [ -f "$STATE_LINK" ]; then
        readlink -f "$STATE_LINK"
    else
        local first_wall
        first_wall=$(get_wallpapers | head -n 1)
        ln -sfn "$first_wall" "$STATE_LINK"
        echo "$first_wall"
    fi
}

# Obter modo de inicialização do wallpaper (random ou fixed)
get_mode() {
    if [ -f "$MODE_FILE" ]; then
        cat "$MODE_FILE" | tr -d '[:space:]' | tr '[:upper:]' '[:lower:]'
    else
        echo "random"
    fi
}

# Converter nome de arquivo para nome amigável de exibição
format_display_name() {
    local filename
    filename=$(basename "$1")
    case "$filename" in
        "cyberpunk.png"|"cyberpunk.jpg"|"cyberpunk.jpeg"|"cyberpunk.webp")
            echo "Cyberpunk Original"
            ;;
        "cyberpunk-city.png"|"cyberpunk-city.jpg"|"cyberpunk-city.jpeg"|"cyberpunk-city.webp")
            echo "Cyberpunk City"
            ;;
        "cyberpunk-street.png"|"cyberpunk-street.jpg"|"cyberpunk-street.jpeg"|"cyberpunk-street.webp")
            echo "Cyberpunk Street"
            ;;
        "cyberpunk-industrial.png"|"cyberpunk-industrial.jpg"|"cyberpunk-industrial.jpeg"|"cyberpunk-industrial.webp")
            echo "Cyberpunk Industrial"
            ;;
        "cyberpunk-district.png"|"cyberpunk-district.jpg"|"cyberpunk-district.jpeg"|"cyberpunk-district.webp")
            echo "Cyberpunk District"
            ;;
        *)
            # Formata "meu-wallpaper.png" para "Meu Wallpaper"
            local name="${filename%.*}"
            name="${name//[-_]/ }"
            echo "$name" | awk '{for(i=1;i<=NF;i++)sub(/./,toupper(substr($i,1,1)),$i)}1'
            ;;
    esac
}

# ------------------------------------------------------------
# 2. APLICAÇÃO DO WALLPAPER NOS MONITORES
# ------------------------------------------------------------

apply_wallpaper() {
    local target_file="$1"
    local send_notify="${2:-true}"

    if [ ! -f "$target_file" ]; then
        echo "Erro: O arquivo '$target_file' não existe." >&2
        return 1
    fi

    # Atualizar symlink atômico
    ln -sfn "$target_file" "$STATE_LINK"

    # Verificar se o swww está disponível (suporte a transições animadas)
    if command -v swww >/dev/null 2>&1; then
        # Garantir que o hyprpaper não esteja concorrendo
        pkill hyprpaper 2>/dev/null || true

        # Iniciar daemon do swww caso não esteja ativo
        if ! pgrep -x swww-daemon >/dev/null 2>&1; then
            swww-daemon --no-cache >/dev/null 2>&1 &
            sleep 0.2
        fi

        # Escolher transição aleatória
        local rand_idx=$(( RANDOM % ${#TRANSITIONS[@]} ))
        local trans="${TRANSITIONS[$rand_idx]}"

        # Aplicar com transição a 60fps em todos os monitores
        swww img "$target_file" \
            --transition-type "$trans" \
            --transition-duration 1.0 \
            --transition-fps 60 >/dev/null 2>&1 || true

    # Fallback: Hyprpaper
    elif command -v hyprpaper >/dev/null 2>&1; then
        # Obter lista de monitores conectados
        local monitors=()
        if command -v hyprctl >/dev/null 2>&1; then
            while IFS= read -r mon; do
                [ -n "$mon" ] && monitors+=("$mon")
            done < <(hyprctl monitors -j 2>/dev/null | jq -r '.[].name' 2>/dev/null || echo -e "HDMI-A-1\nDP-1")
        else
            monitors=("HDMI-A-1" "DP-1")
        fi

        # Atualizar hyprpaper.conf
        cat <<EOF > "$HOME/.config/hypr/hyprpaper.conf"
ipc = on
splash = false

EOF
        for m in "${monitors[@]}"; do
            cat <<EOF >> "$HOME/.config/hypr/hyprpaper.conf"
wallpaper {
    monitor = $m
    path = $target_file
    fit_mode = cover
}

EOF
        done

        # Reiniciar hyprpaper de forma atômica para aplicar a nova configuração em todos os monitores
        pkill -x hyprpaper 2>/dev/null || true
        nohup hyprpaper >/dev/null 2>&1 &
    fi

    # Enviar notificação visual discreta se solicitado
    if [ "$send_notify" = true ] && command -v notify-send >/dev/null 2>&1; then
        local disp_name
        disp_name=$(format_display_name "$target_file")
        notify-send \
            -a "Wallpaper" \
            -i "$target_file" \
            -h string:x-canonical-private-synchronous:wallpaper_osd \
            -t 1500 \
            "🌆 Wallpaper Alterado" \
            "$disp_name"
    fi
}

# ------------------------------------------------------------
# 3. COMANDOS PRINCIPAIS
# ------------------------------------------------------------

cmd_current() {
    local current
    current=$(get_current_wallpaper)
    local mode
    mode=$(get_mode)
    echo "Nome: $(basename "$current")"
    echo "Caminho: $current"
    echo "Exibição: $(format_display_name "$current")"
    echo "Modo no boot: $mode"
}

cmd_set() {
    acquire_lock
    local input="$1"
    if [ -z "$input" ]; then
        echo "Uso: wallpaperctl set <arquivo_ou_caminho>" >&2
        exit 1
    fi

    local target=""
    if [ -f "$input" ]; then
        target=$(readlink -f "$input")
    elif [ -f "$WALLPAPER_DIR/$input" ]; then
        target="$WALLPAPER_DIR/$input"
    else
        echo "Erro: Wallpaper '$input' não encontrado." >&2
        exit 1
    fi

    apply_wallpaper "$target" true
    cmd_current
}

cmd_next() {
    acquire_lock
    local current
    current=$(get_current_wallpaper)
    
    local mapfile_walls=()
    while IFS= read -r line; do
        mapfile_walls+=("$line")
    done < <(get_wallpapers)
    
    local total=${#mapfile_walls[@]}
    local current_idx=0

    for i in "${!mapfile_walls[@]}"; do
        if [ "${mapfile_walls[$i]}" = "$current" ]; then
            current_idx=$i
            break
        fi
    done

    local next_idx=$(( (current_idx + 1) % total ))
    local next_wall="${mapfile_walls[$next_idx]}"

    apply_wallpaper "$next_wall" true
    cmd_current
}

cmd_previous() {
    acquire_lock
    local current
    current=$(get_current_wallpaper)
    
    local mapfile_walls=()
    while IFS= read -r line; do
        mapfile_walls+=("$line")
    done < <(get_wallpapers)
    
    local total=${#mapfile_walls[@]}
    local current_idx=0

    for i in "${!mapfile_walls[@]}"; do
        if [ "${mapfile_walls[$i]}" = "$current" ]; then
            current_idx=$i
            break
        fi
    done

    local prev_idx=$(( (current_idx - 1 + total) % total ))
    local prev_wall="${mapfile_walls[$prev_idx]}"

    apply_wallpaper "$prev_wall" true
    cmd_current
}

cmd_random() {
    acquire_lock
    local current
    current=$(get_current_wallpaper)
    
    local mapfile_walls=()
    while IFS= read -r line; do
        mapfile_walls+=("$line")
    done < <(get_wallpapers)
    
    local total=${#mapfile_walls[@]}

    if [ "$total" -eq 1 ]; then
        apply_wallpaper "${mapfile_walls[0]}" true
        cmd_current
        return 0
    fi

    local chosen=""
    while true; do
        local rand_idx=$(( RANDOM % total ))
        chosen="${mapfile_walls[$rand_idx]}"
        if [ "$chosen" != "$current" ]; then
            break
        fi
    done

    apply_wallpaper "$chosen" true
    cmd_current
}

cmd_select() {
    local mapfile_walls=()
    while IFS= read -r line; do
        mapfile_walls+=("$line")
    done < <(get_wallpapers)

    local current
    current=$(get_current_wallpaper)
    local current_mode
    current_mode=$(get_mode)

    local menu_entries=()
    local display_map=()

    for w in "${mapfile_walls[@]}"; do
        local dname
        dname=$(format_display_name "$w")
        local prefix="🖼️"
        if [ "$w" = "$current" ]; then
            prefix="⭐ [Ativo]"
        fi
        menu_entries+=("$prefix $dname")
        display_map+=("$prefix $dname:$w")
    done

    local mode_toggle="🔀 Ativar Modo Aleatório ao Iniciar"
    if [ "$current_mode" = "random" ]; then
        mode_toggle="📌 Ativar Modo Fixo ao Iniciar"
    fi

    menu_entries+=("─────────────────────────────")
    menu_entries+=("$mode_toggle")

    local choice
    if command -v wofi >/dev/null 2>&1; then
        choice=$(printf '%s\n' "${menu_entries[@]}" | wofi --dmenu --prompt "Selecionar Wallpaper..." --width 450 --lines 10)
    else
        echo "Wofi não disponível para seleção visual." >&2
        exit 1
    fi

    [ -z "$choice" ] && exit 0

    if [[ "$choice" == *"Ativar Modo Aleatório"* ]]; then
        cmd_mode "random"
        return 0
    elif [[ "$choice" == *"Ativar Modo Fixo"* ]]; then
        cmd_mode "fixed"
        return 0
    fi

    local selected_file=""
    for pair in "${display_map[@]}"; do
        local key="${pair%%:*}"
        local val="${pair#*:}"
        if [ "$key" = "$choice" ]; then
            selected_file="$val"
            break
        fi
    done

    if [ -n "$selected_file" ]; then
        acquire_lock
        apply_wallpaper "$selected_file" true
        cmd_current
    fi
}

cmd_mode() {
    local target_mode="$1"
    if [ -z "$target_mode" ]; then
        echo "Modo atual de Wallpaper no boot: $(get_mode)"
        echo "Opções: 'random' (wallpaper aleatório ao iniciar) ou 'fixed' (manter wallpaper fixo)"
        return 0
    fi

    case "$target_mode" in
        "random"|"aleatorio"|"aleatório")
            echo "random" > "$MODE_FILE"
            notify-send -a "Wallpaper" -i preferences-desktop-wallpaper "🔀 Modo Wallpaper" "Modo Aleatório ATIVADO: Um wallpaper diferente será sorteado toda vez que você iniciar o computador!" -t 3500
            echo "Modo configurado para: random"
            ;;
        "fixed"|"fixo")
            echo "fixed" > "$MODE_FILE"
            local current
            current=$(get_current_wallpaper)
            local display_name
            display_name=$(format_display_name "$current")
            notify-send -a "Wallpaper" -i "$current" "📌 Modo Wallpaper" "Modo Fixo ATIVADO: Wallpaper fixado em: $display_name" -t 3500
            echo "Modo configurado para: fixed"
            ;;
        *)
            echo "Modo inválido. Escolha 'random' ou 'fixed'." >&2
            exit 1
            ;;
    esac
}

cmd_reload() {
    acquire_lock
    local current
    current=$(get_current_wallpaper)
    apply_wallpaper "$current" false
    cmd_current
}

cmd_init() {
    acquire_lock
    local mode
    mode=$(get_mode)

    if [ "$mode" = "random" ]; then
        local current
        current=$(get_current_wallpaper)
        local mapfile_walls=()
        while IFS= read -r line; do
            mapfile_walls+=("$line")
        done < <(get_wallpapers)

        local total=${#mapfile_walls[@]}
        local chosen="$current"
        if [ "$total" -gt 1 ]; then
            while true; do
                local rand_idx=$(( RANDOM % total ))
                chosen="${mapfile_walls[$rand_idx]}"
                if [ "$chosen" != "$current" ]; then
                    break
                fi
            done
        fi
        apply_wallpaper "$chosen" false
    else
        local current
        current=$(get_current_wallpaper)
        # Inicialização da sessão: restaura sem disparar notificação
        apply_wallpaper "$current" false
    fi
}

# ------------------------------------------------------------
# 4. ROTEAMENTO DE COMANDOS
# ------------------------------------------------------------

case "$1" in
    next)
        cmd_next
        ;;
    previous|prev)
        cmd_previous
        ;;
    random)
        cmd_random
        ;;
    select)
        cmd_select
        ;;
    current)
        cmd_current
        ;;
    mode)
        cmd_mode "$2"
        ;;
    set)
        shift
        cmd_set "$@"
        ;;
    reload)
        cmd_reload
        ;;
    init)
        cmd_init
        ;;
    *)
        echo "Gerenciador de Wallpapers - Hyprland"
        echo "Uso: wallpaperctl <comando>"
        echo ""
        echo "Comandos disponíveis:"
        echo "  next           - Avança para o próximo wallpaper"
        echo "  previous       - Retorna para o wallpaper anterior"
        echo "  random         - Seleciona um wallpaper aleatório (sem repetir o atual)"
        echo "  select         - Abre o seletor visual interativo (Wofi)"
        echo "  mode [random|fixed] - Configura modo aleatório no boot ou fixo"
        echo "  current        - Exibe o wallpaper atualmente ativo e o modo"
        echo "  set <img >     - Define um wallpaper específico"
        echo "  reload         - Reaplica o wallpaper ativo atual"
        echo "  init           - Inicializa o wallpaper no boot (respeita o modo configurado)"
        exit 1
        ;;
esac

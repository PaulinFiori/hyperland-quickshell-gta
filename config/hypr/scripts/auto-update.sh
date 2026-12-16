#!/usr/bin/env bash
# ============================================================
# SCRIPT DE ATUALIZAÇÃO DO SISTEMA (VICE CITY UPDATER)
# Modos: interactive | all | apt | snap | antigravity | (background)
# ============================================================

MODE="${1:-}"

run_apt() {
    echo -e "\033[1;36m[APT] Atualizando índices e pacotes do sistema (.deb)...\033[0m"
    sudo apt update && sudo apt upgrade -y
    echo ""
}

run_snap() {
    echo -e "\033[1;36m[SNAP] Atualizando aplicativos Snap...\033[0m"
    snap refresh 2>/dev/null || true
    echo ""
}

run_antigravity() {
    local script="$HOME/Documentos/comandos/atualizar_antigravity_app.sh"
    if [ -x "$script" ]; then
        echo -e "\033[1;36m[APP] Atualizando Antigravity App (2.0)...\033[0m"
        NO_KITTY=1 bash "$script" --online </dev/null || true
        echo ""
    else
        echo -e "\033[1;33mScript $script não encontrado.\033[0m"
    fi
}

if [ "$MODE" = "interactive" ] || [ "$MODE" = "all" ] || [ "$MODE" = "apt" ] || [ "$MODE" = "snap" ] || [ "$MODE" = "antigravity" ]; then
    clear
    echo -e "\033[1;35m============================================================\033[0m"
    echo -e "\033[1;37m         VICE CITY SYSTEM UPDATER — ATUALIZAÇÃO             \033[0m"
    echo -e "\033[1;35m============================================================\033[0m"
    echo ""

    case "$MODE" in
        apt)
            run_apt
            ;;
        snap)
            run_snap
            ;;
        antigravity)
            run_antigravity
            ;;
        interactive|all)
            run_apt
            run_snap
            if [ -x "$HOME/Documentos/comandos/atualizar_antigravity_app.sh" ]; then
                if python3 /home/paulo/.config/hypr/scripts/check-updates.py 2>/dev/null | grep -q '"source": "app"'; then
                    run_antigravity
                fi
            fi
            ;;
    esac

    echo -e "\033[1;32m✔ Atualização concluída!\033[0m"
    echo ""
    read -rp "Pressione [Enter] para fechar..."
    exit 0
fi

# Modo em segundo plano (boot)
sleep 15

snap refresh 2>/dev/null || true

UPGRADES=$(apt list --upgradable 2>/dev/null | grep -v "Listando" | grep -v "Listing" | grep "/" | wc -l)

if [ "$UPGRADES" -gt 0 ]; then
    ACTION=$(notify-send -i software-update-available \
        -a "Atualizador" \
        -A "open=Ver Atualizações" \
        "Atualizações Disponíveis" \
        "$UPGRADES pacote(s) prontos para atualizar.")

    if [ "$ACTION" = "open" ]; then
        quickshell ipc call updates open 2>/dev/null || \
            kitty --title "Vice City System Updater" -e /bin/bash "$0" interactive
    fi
fi

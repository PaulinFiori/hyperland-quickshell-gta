#!/usr/bin/env bash
# ============================================================
# SCRIPT DE ATUALIZAÇÃO AUTOMÁTICA EM SEGUNDO PLANO
# ============================================================

if [ "$1" == "interactive" ]; then
    # Modo interativo no terminal Kitty
    clear
    echo -e "\033[1;31m============================================================\033[0m"
    echo -e "\033[1;37m        CYBERPUNK SYSTEM UPDATER - ATUALIZAÇÃO GERAL        \033[0m"
    echo -e "\033[1;31m============================================================\033[0m"
    echo ""
    echo -e "\033[1;36m[1/3] Atualizando repositórios APT...\033[0m"
    sudo apt update
    echo ""
    echo -e "\033[1;36m[2/3] Atualizando pacotes do sistema (.deb)...\033[0m"
    sudo apt upgrade -y
    echo ""
    echo -e "\033[1;36m[3/3] Atualizando aplicativos Snap...\033[0m"
    snap refresh 2>/dev/null || true
    echo ""

    # Sincronizar imediatamente a Waybar em todos os monitores
    pkill -SIGRTMIN+9 waybar 2>/dev/null || true

    echo -e "\033[1;32m✓ Todas as atualizações foram concluídas com sucesso!\033[0m"
    echo ""
    read -p "Pressione [Enter] para fechar..."
    pkill -SIGRTMIN+9 waybar 2>/dev/null || true
    exit 0
fi

# Aguardar 15 segundos após o boot para garantir conexão com a internet
sleep 15

# 1. Atualizar aplicativos Snap em background
snap refresh 2>/dev/null || true

# 2. Verificar pacotes APT pendentes
UPGRADES=$(apt list --upgradable 2>/dev/null | grep -v "Listando" | grep -v "Listing" | grep "/" | wc -l)

if [ "$UPGRADES" -gt 0 ]; then
    ACTION=$(notify-send -i software-update-available \
        -a "Atualizador" \
        -A "update=Atualizar Agora" \
        "📦 Atualizações do Sistema" \
        "Existem $UPGRADES pacote(s) prontos para atualizar.")
    if [ "$ACTION" = "update" ]; then
        kitty --title "Cyberpunk System Updater" -e /bin/bash /home/paulo/.config/hypr/scripts/auto-update.sh interactive &
    fi
fi
